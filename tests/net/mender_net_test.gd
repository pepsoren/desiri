extends "res://tests/net/net_test.gd"
## Jubal over a bad connection, on the real map: the server or one scripted client, started by mender.py. Two of them
## (one a crew: a mirror) spit, throw quills at friends and at the sky, leap and send Pinto; two plain ones shoot at
## them. Everyone writes down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/mender_state.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const MENDERS: Array[String] = ["keeper", "rival"]
const START := {keeper = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10),
		late = Vector3(-64, 0.05, -10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -7), Vector3(-59, 0, 7), Vector3(-64, 0, 4), Vector3(-59, 0, -5), Vector3(-62, 0, 0)]
const LOW := 120.0
const TURN := 420 # commands of one round of what a Jubal does
const EVERY := 6 # ticks between two notes of what stands

# server
var acts: Array = []
var stood := {} # tick -> what of theirs stood, by the server
# both: command ticks at which this player's quill was ready again
var readies := {} # player id -> Array
# clients
var seen := {} # own command tick -> what of theirs stood on this machine
var runs := {} # "owner:lands" of every run this machine has known
var fixes_log := []
var _was_ready := {}
var _since := 0 # commands since this machine (re)joined


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("mender")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 150
		h.abilities[Kit.ONE].wait = 150
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
		h.abilities[Kit.ULTIMATE].cost = 1000000 if "--cheat=poor" in OS.get_cmdline_user_args() else 400
		h.charge = h.abilities[Kit.ULTIMATE].cost
	phase = "all"
	super._ready()
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


## What of the Jubals' stands at `tick`, as one line.
static func _things(tick: int) -> String:
	var out := []
	for t: RefCounted in Session.things.all:
		if t.stands(tick) and t.hero == Heroes.find("mender"):
			out.append("%d:%d:%d" % [t.owner, t.slot, t.extra])
	out.sort()
	return " ".join(out)


func _quill_ready(p: Node) -> void:
	var ready: bool = p.kit.phase[Kit.ALT] == Phase.READY
	if ready and not _was_ready.get(p.id, true) and measuring:
		readies.get_or_add(p.id, []).append(p._tick)
	_was_ready[p.id] = ready


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	var order: int = args.order.split(",").size()
	Session.spawn_point = func(p: Node) -> Transform3D:
		var is_new := not roles.has(p.id)
		var out: Transform3D = place.call(p)
		if is_new and roles.size() > order:
			roles[p.id] = "late" # the only one who ever comes back
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void:
			if is_instance_valid(p):
				Session.set_hero(p, Heroes.find("mender") if roles[p.id] in MENDERS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(func(_delta: float, tick: int) -> void:
		_heal()
		for p: Node in Session.players.values():
			if p.hero.key == "mender":
				_quill_ready(p)
		if measuring:
			stood[tick] = _things(tick))


## Nobody dies of it.
func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive and Session.server._seats[p.id].hp < LOW:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health


func _on_acted(i: Dictionary) -> void:
	if not measuring:
		return
	var out := {}
	for key: String in i:
		var v: Variant = i[key]
		out[key] = [v.x, v.y, v.z] if v is Vector3 else v
	acts.append(out)


# ---- clients

func _start_client() -> void:
	super._start_client()
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 200:
					fixes_log.append([p._tick, snappedf(m, 0.001)])))
	if role == "late":
		_come_and_go()


## Leaves and joins again all the time: some of it while quills are in people.
func _come_and_go() -> void:
	while true:
		await get_tree().create_timer(3.3).timeout
		if not measuring:
			continue
		Session.leave()
		_since = 0
		await get_tree().create_timer(0.3).timeout
		Session.join("127.0.0.1", int(args.port))
		result.came = result.get("came", 0) + 1


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key
	result.crew = p.crew
	result.slot = p.slot
	_since += 1
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		if c.tick % EVERY == 0 and _since > 60:
			seen[c.tick] = _things(c.tick)
	for t: RefCounted in Session.things.all: # before this one began to measure too: the server may have
		if t.hero == Heroes.find("mender") and t.slot == Kit.ULTIMATE and t.extra & State.MARK == 0:
			runs["%d:%d" % [t.owner, t.lands]] = true
	if p.hero.key == "mender":
		_quill_ready(p)
		_mender(p, c)
	else:
		_gun(p, c)


func _who(p: Node, friend: bool) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q != p and (q.crew == p.crew) == friend and q.alive and q.view.visible \
				and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.3:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## Spit, a quill at a friend, another at the sky, a leap, and Pinto whenever it is charged.
func _mender(p: Node, c: Command) -> void:
	var enemy := _who(p, false)
	var mate := _who(p, true)
	var turn: int = (c.tick + p.slot * 97) % TURN
	var goal: Vector3 = SPOTS[(c.tick / 110 + p.slot * 2) % SPOTS.size()]
	if not p.alive:
		return
	if args.has("cheat"): # says it has the charge for Pinto
		p.kit.charge = p.kit.mods.cost(p.hero.abilities[Kit.ULTIMATE])
		if c.tick % 90 < 40:
			result.tried = result.get("tried", 0) + 1
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.3, 0))
		if turn < 120:
			c.buttons |= Command.FIRE
		elif turn < 150 and mate:
			c.aim_at(p.eye(), mate.view.global_position + Vector3(0, 1.3, 0))
			if turn > 135:
				c.buttons |= Command.ALT
		elif turn >= 320 and turn < 350: # nobody up there
			c.pitch = 1.2
			if turn > 335:
				c.buttons |= Command.ALT
		elif turn >= 350:
			c.buttons |= Command.FIRE
	if turn >= 180 and turn < 186:
		c.buttons |= Command.ABILITY_1
	if enemy and c.tick % 90 < 40: # held a moment, let go: there
		c.aim_at(p.eye(), enemy.view.global_position)
		if c.tick % 90 < 20:
			c.buttons |= Command.ULTIMATE
	_go(p, c, goal)


func _gun(p: Node, c: Command) -> void:
	var enemy := _who(p, false)
	var goal: Vector3 = SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
		_go(p, c, goal)
		if c.tick % 80 < 50:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)


func _finish() -> void:
	result.fixes_log = fixes_log
	result.readies = readies
	if Session.server:
		result.acts = acts
		result.stood = stood
		result.role_ids = roles
	else:
		result.seen = seen
		result.runs = runs.keys()
	super._finish()
