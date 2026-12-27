extends "res://tests/net/net_test.gd"
## Korda over a bad connection, on the real map: the server or one scripted client, started by korda.py. Two
## of them (one a crew: a mirror) tie, flip, lash, throw the Loop and the strip, shoot their echoes and play
## the last reel; a Moda and a plain one walk, shoot and stand in the circles. Everyone writes down what it
## knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/korda_state.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Playback := preload("res://abilities/korda_playback.gd")
const Reel := preload("res://abilities/korda_reel.gd")
const ThingsView := preload("res://abilities/things_view.gd")

const KORDAS: Array[String] = ["keeper", "rival"]
const START := {keeper = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -7), Vector3(-59, 0, 7), Vector3(-64, 0, 4), Vector3(-59, 0, -5), Vector3(-62, 0, 0)]
const LOW := 120.0

# server
var acts: Array = []
var things_server := {} # "owner:born:kind" -> [lands, x, y, z, extra]
# clients
var sides: Array = [] # [own command tick, the side from then on]
var shots := {} # own command tick -> speed of the shot this screen let go
var told := {} # kind -> how many times this machine was told
var things := {}
var shown := {} # slot shown to this crew through walls -> true
var mates: Array = [] # slots of one's own crew
var fixes_log := []
var _side := 0


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("korda")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 150
		h.abilities[Kit.ONE].wait = 180
		h.abilities[Kit.TWO].wait = 150
		h.abilities[Kit.ULTIMATE].cost = 900
		h.charge = 900
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
	phase = "all"
	process_priority = -10 # ahead of what draws the shots, which drops one that is there already
	super._ready()
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


func _note_things(into: Dictionary) -> void:
	for t: RefCounted in Session.things.all:
		if t.ability is Loop or t.ability is Playback or t.ability is Reel:
			var kind := "loop" if t.ability is Loop else "echo" if t.ability is Playback else "dome"
			into["%d:%d:%s" % [t.owner, t.id, kind]] = [t.lands, t.pos.x, t.pos.y, t.pos.z, t.extra if t.ability is Playback else 0]


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		var hero := "korda" if roles[p.id] in KORDAS else "moda" if roles[p.id] == "friend" else ""
		(func() -> void: Session.set_hero(p, Heroes.find(hero) if hero else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(func(_delta: float, _tick: int) -> void:
		if measuring:
			_note_things(things_server))


## Nobody dies of it: there is more to see that way.
func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive and Session.server._seats[p.id].hp < LOW:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health


func _on_judged(_i: Dictionary) -> void:
	_heal()


func _on_acted(i: Dictionary) -> void:
	_heal()
	if measuring:
		var out := {}
		for key: String in i:
			var v: Variant = i[key]
			out[key] = [v.x, v.y, v.z] if v is Vector3 else v
		acts.append(out)


# ---- clients

func _start_client() -> void:
	super._start_client()
	add_child(ThingsView.new())
	Session.told.connect(func(kind: String, _data: Array) -> void:
		if measuring:
			told[kind] = told.get(kind, 0) + 1)
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 200:
					fixes_log.append([p._tick, snappedf(m, 0.001)])))


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key # kept: by the end the server has gone and taken the players with it
	result.crew = p.crew
	result.slot = p.slot
	_note_own(p)
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
	if p.hero.key == "korda":
		_korda(p, c)
	else:
		_mate(p, c)


## Every shot of their own this screen has let go, noted before one that lands at once is dropped.
func _process(dt: float) -> void:
	super._process(dt)
	if not measuring or not Session.local or not Session.client:
		return
	for s: RefCounted in Session.drawn_flights.all:
		if s.owner == Session.local.slot:
			shots[s.born] = s.speed


## What this machine holds after its last command.
func _note_own(p: Node) -> void:
	var t: int = p._tick
	if p.hero.key == "korda":
		var side: int = p.kit.memory[State.SIDE]
		if side != _side:
			_side = side
			if measuring:
				sides.append([t, side])
	if not measuring:
		return
	mates.clear()
	for q: Node in Session.players.values():
		if q.crew == p.crew:
			mates.append(q.slot)
		if q != p and Session.reveals.outlined(q.slot):
			shown[q.slot] = true
	_note_things(things)


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.3:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## Needles till somebody is tied, the machine down between them, over to the far side, up close with the Lash
## and the strip, their echo shot, and back; the last reel whenever it is there.
func _korda(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var turn: int = (c.tick + p.slot * 97) % 480
	var goal: Vector3 = SPOTS[(c.tick / 110 + p.slot * 2) % SPOTS.size()]
	var far := State.far(p.kit)
	var echo: RefCounted = null
	for t: RefCounted in Session.things.all:
		if t.ability is Playback and t.owner == p.slot and t.stands(p._tick) and t.health > 0:
			echo = t
	if enemy:
		var at: Vector3 = enemy.view.global_position + Vector3(0, 1.0, 0)
		if echo and turn % 90 < 45:
			at = echo.pos + Vector3(0, 1.0, 0)
		c.aim_at(p.eye(), at)
		if far and enemy.view.global_position.distance_to(p.global_position) > 7.0:
			goal = enemy.view.global_position
	else:
		c.yaw = sin(c.tick * 0.02 + p.slot) * PI
		c.pitch = -0.05
	c.buttons |= Command.FIRE
	if not far:
		if turn >= 60 and turn < 100 and p.kit.can_use(Kit.ONE): # held, then let go
			var to: Vector3 = (enemy.view.global_position if enemy else goal) - p.global_position
			c.aim_at(p.eye(), p.global_position + (to * Vector3(1, 0, 1)).limit_length(6.0))
			c.buttons &= ~Command.FIRE
			if turn % 40 >= 20 and turn % 40 < 32:
				c.buttons |= Command.ABILITY_1
		if turn >= 220 and turn < 250 and c.tick % 8 < 2:
			c.buttons |= Command.ALT
	else:
		if turn % 160 < 30 and p.kit.can_use(Kit.TWO) and c.tick % 8 < 3:
			c.buttons &= ~Command.FIRE
			c.buttons |= Command.ABILITY_2
		if turn >= 440 and c.tick % 8 < 2:
			c.buttons |= Command.ALT
	if p.kit.can_use(Kit.ULTIMATE) and c.tick % 40 < 2:
		c.buttons |= Command.ULTIMATE
	_go(p, c, goal)
	if c.tick % 190 < 3:
		c.buttons |= Command.JUMP


## The Moda and the plain one: into the nearest circle of their own crew, shooting and using what they have.
func _mate(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var goal: Vector3 = SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	for t: RefCounted in Session.things.all:
		if t.ability is Loop and t.crew == p.crew and t.stands(p._tick) and t.health > 0:
			goal = t.pos
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 0.7, 0))
		_go(p, c, goal)
		if c.tick % 80 < 25:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)
	if p.hero.key == "moda" and c.tick % 90 < 3:
		c.buttons |= Command.ABILITY_1
	if (c.tick + p.slot * 37) % 170 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.fixes_log = fixes_log
	if Session.server:
		result.acts = acts
		result.things = things_server
		result.role_ids = roles
	else:
		result.sides = sides
		result.shots = shots
		result.told = told
		result.things = things
		result.shown = shown.keys()
		result.mates = mates
	super._finish()
