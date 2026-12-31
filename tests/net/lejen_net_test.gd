extends "res://tests/net/net_test.gd"
## Lejen over a bad connection, on the real map: the server or one scripted client, started by lejen.py. Two of them
## (one a crew: a mirror) shoot, empty the gun, walk and take all hands, every other time together with the walk; two
## runners shoot at them and fall to them. Everyone writes down what it knew after each command.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/lejen_state.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const LEJENS: Array[String] = ["gunman", "rival"]
const START := {gunman = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -9), Vector3(-59, 0, 9), Vector3(-64, 0, 6), Vector3(-59, 0, -5), Vector3(-62, 0, 1)]

var acts: Array = [] # server
var volleys := [] # server: [player, tick of the shot, how the gun fired, clicks left after it]
var states := {} # own command tick -> [clicks left, shots of the burst left, in the gun, whether he walks]. On the server by id
var seen := {} # client: "slot:what others show" -> true
var fixes_log := []
var _turn := 0 # client: how many All hands so far
var _was := 0


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("lejen")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 150
		h.abilities[Kit.ONE].wait = 200
		h.abilities[Kit.ULTIMATE].cost = 420
		h.charge = 420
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


## What he has after the command he has just been moved by.
static func _state(p: Node) -> Array:
	var m: PackedInt32Array = p.kit.memory
	return [m[State.LEFT], m[State.BURST], p.ammo, int(State.walking(p.kit))]


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("lejen") if roles[p.id] in LEJENS else 0)).call_deferred())
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if measuring:
			acts.append(i.duplicate()))
	NetworkTime.after_tick.connect(_note_server)


## The gunmen never fall; the runners do, so that a kill fills the gun now and then.
func _on_judged(i: Dictionary) -> void:
	for p: Node in Session.players.values():
		if p.hero.key == "lejen" and p.alive and Session.server._seats.has(p.id):
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
	var by: Node = Session.players.get(i.shooter)
	if measuring and by and by.hero.key == "lejen":
		volleys.append([by.id, i.tick, by.kit.memory[State.WAY], by.kit.memory[State.LEFT]])


func _note_server(_delta: float, _tick: int) -> void:
	for p: Node in Session.players.values():
		if p.hero.key == "lejen" and p.alive:
			states.get_or_add(p.id, {})[p._tick] = _state(p)


# ---- clients

func _start_client() -> void:
	super._start_client()
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 40:
					fixes_log.append([p._tick, snappedf(m, 0.001), int(State.walking(p.kit)) if p.hero.key == "lejen" else 0])))


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key # kept: by the end the server has gone and taken the players with it
	result.crew = p.crew
	result.slot = p.slot
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		if p.hero.key == "lejen" and p.alive:
			states[p._tick] = _state(p)
		for q: Node in Session.players.values():
			if q != p and q.hero.key == "lejen":
				seen["%d:%d" % [q.slot, State.bits_of(q)]] = true
	var enemy := _enemy(p)
	var spot: Vector3 = SPOTS[(c.tick / 110 + p.slot * 2) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
	_go(p, c, spot)
	if (c.tick + p.slot * 37) % 130 < 3:
		c.buttons |= Command.JUMP
	if p.hero.key == "lejen":
		_lejen(p, c)
	elif enemy and c.tick % 80 < 20:
		c.buttons |= Command.FIRE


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


## Holds the trigger, but clicks faster than the guns can in All hands. The walk goes with every other All hands, begun
## just before it or in the middle of it.
func _lejen(p: Node, c: Command) -> void:
	var now: int = p.kit.phase[Kit.ULTIMATE]
	if now == Phase.ACTIVE and _was != Phase.ACTIVE:
		_turn += 1
	_was = now
	if now == Phase.ACTIVE:
		if c.tick % 9 < 4:
			c.buttons |= Command.FIRE
	else:
		c.buttons |= Command.FIRE
	var together := _turn % 2 == 0
	if p.kit.can_use(Kit.ULTIMATE) and c.tick % 30 < 2 and (not together or p.kit.can_use(Kit.ONE) or State.walking(p.kit)):
		c.buttons |= Command.ULTIMATE
	var soon: bool = p.kit.can_use(Kit.ULTIMATE) or now != Phase.READY
	if p.kit.can_use(Kit.ONE) and c.tick % 20 < 2 and (soon if together or now == Phase.ACTIVE else not soon):
		c.buttons |= Command.ABILITY_1
	if p.kit.can_use(Kit.ALT) and c.tick % 70 < 2:
		c.buttons |= Command.ALT


func _finish() -> void:
	result.fixes_log = fixes_log
	result.states = states
	if Session.server:
		result.acts = acts
		result.volleys = volleys
		result.role_ids = roles
	else:
		result.seen = seen.keys()
	super._finish()
