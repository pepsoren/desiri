extends "res://tests/net/net_test.gd"
## Sella over a bad connection, on the real map: the server or one scripted client, started by sella.py. Two
## of them (one a crew: a mirror) lob pods, harvest, grow mushrooms and walk on to them, and open the seed
## head; two others walk, shoot and go looking for mushrooms. Everyone writes down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const World := preload("res://abilities/sella_world.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Bot := preload("res://heroes/sella_bot.gd")
const ThingsView := preload("res://abilities/things_view.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const SELLAS: Array[String] = ["gardener", "rival"]
const START := {gardener = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -9), Vector3(-59, 0, 9), Vector3(-64, 0, 6), Vector3(-59, 0, -5), Vector3(-62, 0, 1)]
const LOW := 110.0

# server
var acts: Array = []
var pods_server := {} # "slot:number" -> [ripe from, place]
# clients
var drawn := {} # command tick -> {id: place of the other crew as drawn}
var pods := {} # the same as pods_server, as this screen had them
var mushrooms := {}
var thrown := [] # [slot, born] of every pod this screen was told leaves a hand
var bounced := [] # own command ticks on which this machine threw itself up
var hopped := [] # [born, place] of every own pod this screen saw spring off a mushroom
var filled := 0 # times its own bag has filled
var fixes_log := []
var _rest := 0
var _filling := 0
var _held := 0


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("sella")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 150
		h.abilities[Kit.ONE].wait = 120
		h.abilities[Kit.ULTIMATE].cost = 900
		h.charge = 900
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


func _note_pods(into: Dictionary) -> void:
	for t: RefCounted in Session.things.all:
		if t.ability is Pod and t.health > 0 and not t.extra & (Pod.SWELLING | Pod.RIDES):
			into["%d:%d" % [t.owner, t.id]] = [t.lands, t.pos.x, t.pos.y, t.pos.z] # (its born is only its age, capped)


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("sella") if roles[p.id] in SELLAS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(func(_delta: float, _tick: int) -> void: _note_pods(pods_server))


func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive:
			var to := float(p.hero.health)
			if p.hero.key == "sella":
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


# ---- clients

func _start_client() -> void:
	super._start_client()
	add_child(ThingsView.new()) # what draws the pods, to see where it has them
	Session.told.connect(func(kind: String, data: Array) -> void:
		if measuring and kind == "sella_pod":
			thrown.append([data[0], data[1]]))
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 40:
					fixes_log.append([p._tick, snappedf(m, 0.001), snapped(p.global_position, Vector3.ONE * 0.01), p.kit.phase[Kit.ULTIMATE]])))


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
	if p.hero.key == "sella":
		_sella(p, c)
	else:
		_runner(p, c)


func _process(dt: float) -> void:
	super._process(dt)
	if not measuring or not Session.local or not Session.client:
		return
	for look: Node in get_tree().get_nodes_in_group("things_view"):
		for world: Node in look.get_children():
			if world.get_script() != World:
				continue
			for r: Dictionary in world._pods:
				if r.own and r.hops == 1 and not r.has("noted"):
					r.noted = true
					hopped.append([r.born, [r.from.x, r.from.y, r.from.z]])


## What this machine holds after its last command, and what it saw then.
func _note_own(p: Node) -> void:
	var t: int = p._tick
	var others := {}
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible:
			var at: Vector3 = q.view.global_position
			others[q.id] = [at.x, at.y, at.z] # plain numbers: that is what comes through
	drawn[t + 1] = others
	var thrown_up: bool = p.kit.bounce_rest > _rest
	_rest = p.kit.bounce_rest
	var filling: int = p.kit.memory[Pod.FILLING] if p.hero.key == "sella" else 0
	var full: bool = _filling > 0 and filling == 0
	_filling = filling
	if not measuring:
		return
	if thrown_up:
		bounced.append(t)
	filled += int(full)
	_note_pods(pods)
	for o: RefCounted in Session.things.all:
		if o.ability is Mushroom:
			mushrooms["%d:%d" % [o.owner, o.born]] = [o.pos.x, o.pos.y, o.pos.z]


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


## The nearest mushroom that has grown, or INF.
func _mushroom(p: Node) -> Vector3:
	var best := Vector3.INF
	for t: RefCounted in Session.things.all:
		if t.ability is Mushroom and t.stands(p._tick) and t.health > 0 and p.global_position.distance_to(t.pos) < 12.0 \
				and (best == Vector3.INF or p.global_position.distance_to(t.pos) < p.global_position.distance_to(best)):
			best = t.pos
	return best


## Her own mushroom, for pods to spring off, or INF.
func _own_cap(p: Node) -> Vector3:
	var t: RefCounted = Session.things.of(p.slot, Kit.ONE, p._tick)
	return t.pos if t and t.stands(p._tick) and t.pos.distance_to(p.global_position) > 1.2 else Vector3.INF


## Throws all the time, at whoever is there or at their feet, harvests, plants a mushroom a few steps on and
## walks on to it, and opens the seed head whenever it can, ending every other one early.
func _sella(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var turn: int = (c.tick + p.slot * 101) % 300
	var held: int = turn % 90
	var goal: Vector3 = SPOTS[(c.tick / 100 + p.slot * 2) % SPOTS.size()]
	var mushroom := _mushroom(p)
	if enemy:
		var at: Vector3 = enemy.view.global_position + Vector3(0, 0.9 if turn % 120 < 60 else 0.0, 0)
		c.aim_at(p.eye(), Bot._aim_at(p.eye(), at))
	else:
		c.yaw = sin(c.tick * 0.02 + p.slot) * PI
		c.pitch = -0.2
	if turn % 150 < 45 and _own_cap(p) != Vector3.INF:
		c.aim_at(p.eye(), Bot._aim_at(p.eye(), _own_cap(p) + Vector3(0, Mushroom.TALL, 0)))
	if held < 24 and p.kit.can_use(Kit.ONE): # held, then let go: a mushroom toward where it is going
		var to: Vector3 = (goal - p.global_position) * Vector3(1, 0, 1)
		c.aim_at(p.eye(), p.global_position + to.limit_length(3.0))
		if held < 12:
			c.buttons |= Command.ABILITY_1
		_held = c.tick
	else:
		c.buttons |= Command.FIRE
	_go(p, c, mushroom if mushroom != Vector3.INF and turn < 200 else goal)
	if turn % 100 < 3 and p.kit.can_use(Kit.ALT):
		c.buttons |= Command.ALT
	if c.tick % 170 < 3:
		c.buttons |= Command.JUMP
	if p.kit.can_use(Kit.ULTIMATE) and c.tick % 30 < 2 and c.tick - _held > 60:
		c.buttons |= Command.ULTIMATE
	if p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE:
		c.buttons &= ~Command.JUMP
		if p.slot % 2 == 0 and p.kit.memory[Seed.T] > 150 and p.kit.memory[Seed.T] < 153:
			c.buttons |= Command.ULTIMATE


func _runner(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var mushroom := _mushroom(p)
	var goal: Vector3 = mushroom if mushroom != Vector3.INF else SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 0.7, 0))
		_go(p, c, goal)
		if c.tick % 80 < 20:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)
	if (c.tick + p.slot * 37) % 150 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.fixes_log = fixes_log
	if Session.server:
		result.acts = acts
		result.pods = pods_server
		result.role_ids = roles
	else:
		result.drawn = drawn
		result.pods = pods
		result.mushrooms = mushrooms
		result.thrown = thrown
		result.bounced = bounced
		result.hopped = hopped
		result.filled = filled
	super._finish()
