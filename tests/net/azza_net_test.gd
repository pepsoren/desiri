extends "res://tests/net/net_test.gd"
## Azza over a bad connection, on the real map: the server or one scripted client, started by azza.py. Two of
## them (one a crew: a mirror) throw, lay frost, drain and call Blackfire, bursting every other one early; two
## others walk, jump and shoot at them. Everyone writes down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const AZZAS: Array[String] = ["caster", "rival"]
const START := {caster = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -9), Vector3(-59, 0, 9), Vector3(-64, 0, 6), Vector3(-59, 0, -5), Vector3(-62, 0, 1)]
const LOW := 110.0 # an Azza is left this hurt at most, so that there is something for Drain to heal

# server
var acts: Array = []
var slowed_server := {} # id -> {own command tick: slowed}
# clients
var slowed := {} # own command tick -> slowed
var drawn := {} # command tick -> {id: place of the other crew as drawn}
var pressed := [] # [command the orb left on, how many commands later E came again]
var things := {} # "ability:owner:born" of hers that this screen has had
var shots := {} # "owner:born:slot" of flights this screen has drawn
var heal_states := {} # "phase" transitions seen, for how often each was used
var fixes_log := []
var _was := 0
var _born := 0
var _cut := false


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("azza")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 200
		h.abilities[Kit.ONE].wait = 90
		h.abilities[Kit.ULTIMATE].cost = 200
		h.charge = 200
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
	phase = "all"
	super._ready()
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("azza") if roles[p.id] in AZZAS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(_note_server)


func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive:
			var to := float(p.hero.health)
			if p.hero.key == "azza":
				if Session.server._seats[p.id].hp >= LOW:
					continue
				to = LOW
			Session.server._seats[p.id].hp = to
			p.health = ceili(to)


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


func _note_server(_delta: float, _tick: int) -> void:
	for p: Node in Session.players.values():
		if p.hero.key == "azza":
			slowed_server.get_or_add(p.id, {})[p._tick] = int(p.kit.status[Kit.SLOW] > 0)


# ---- clients

func _start_client() -> void:
	super._start_client()
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 40:
					fixes_log.append([p._tick, snappedf(m, 0.001), snapped(p.global_position, Vector3.ONE * 0.01), p.kit.phase[Kit.ULTIMATE]])))


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key # kept: by the end the server has gone and taken the players with it
	result.crew = p.crew
	result.slot = p.slot
	_note_own(p, c)
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
	if p.hero.key == "azza":
		_azza(p, c)
	else:
		_runner(p, c)


## What this machine holds after its last command, and what it saw then.
func _note_own(p: Node, c: Command) -> void:
	var t: int = p._tick
	var others := {}
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible:
			var at: Vector3 = q.view.global_position
			others[q.id] = [at.x, at.y, at.z] # plain numbers: that is what comes through
	drawn[t + 1] = others
	if not measuring:
		return
	for o: RefCounted in Session.things.all:
		if o.ability is Frost or o.ability is Drain or o.ability is Blackfire:
			things["%s:%d:%d" % [o.ability.title, o.owner, o.born]] = o.gone > o.lands
	for s: RefCounted in Session.drawn_flights.all:
		shots["%d:%d:%d" % [s.owner, s.born, s.slot]] = true
	if p.hero.key == "azza" and p.alive:
		slowed[t] = int(p.kit.status[Kit.SLOW] > 0)


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.8:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## Throws all the time, lays frost under whoever is there, drains, and calls Blackfire whenever it is full.
func _azza(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
	else:
		c.yaw = sin(c.tick * 0.02 + p.slot) * PI
	_go(p, c, SPOTS[(c.tick / 100 + p.slot * 2) % SPOTS.size()])
	var turn: int = (c.tick + p.slot * 101) % 300
	c.buttons |= Command.FIRE
	var held: int = turn % 60
	if held < 24 and p.kit.can_use(Kit.ALT): # held, then let go at their feet
		if enemy:
			c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 0.05, 0))
		if held < 16:
			c.buttons |= Command.ALT
	if turn % 75 < 3 and p.kit.can_use(Kit.ONE):
		c.buttons |= Command.ABILITY_1
	if c.tick % 170 < 3:
		c.buttons |= Command.JUMP
	# E: to call it, and every other time again while it flies
	var now: int = p.kit.phase[Kit.ULTIMATE]
	if p.kit.can_use(Kit.ULTIMATE) and c.tick % 30 < 2:
		c.buttons |= Command.ULTIMATE
	if now == Phase.ACTIVE:
		if _was != Phase.ACTIVE:
			_born = p.kit.memory[Blackfire.BORN]
			_cut = not _cut
		var age: int = (c.tick - _born) & 0xFFFF
		if _cut and age == 40:
			c.buttons |= Command.ULTIMATE
			if measuring:
				pressed.append([_born, age])
	if _was == Phase.WINDUP and enemy: # aimed high over them now and then, to fly on
		if _cut:
			c.pitch = maxf(c.pitch, 0.15)
	_was = now


func _runner(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var goal: Vector3 = SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
		_go(p, c, goal)
		if c.tick % 80 < 20:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)
	if (c.tick + p.slot * 37) % 110 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.fixes_log = fixes_log
	if Session.server:
		result.acts = acts
		result.slowed = slowed_server
		result.role_ids = roles
	else:
		result.slowed = slowed
		result.drawn = drawn
		result.pressed = pressed
		result.things = things
		result.shots = shots.keys()
	super._finish()
