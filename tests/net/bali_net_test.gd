extends "res://tests/net/net_test.gd"
## Bali over a bad connection, on the real map: the server or one scripted client, started by bali.py. Two of them (one a
## crew) thrust, leap, vault and throw the spear at each other and at two plain ones, who walk and shoot. Everyone writes
## down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/bali_state.gd")
const Thrust := preload("res://abilities/bali_thrust.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const BALIS: Array[String] = ["keeper", "rival"]
const START := {keeper = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10),
		late = Vector3(-64, 0.05, -10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -7), Vector3(-59, 0, 7), Vector3(-64, 0, 4), Vector3(-59, 0, -5), Vector3(-62, 0, 0)]
const LOW := 150.0
const TURN := 540 # commands of one round of what a Bali does
const EVERY := 6 # ticks between two notes of what stands


## His own guess of what a blow meets, written down.
class Noted:
	extends "res://abilities/bali_thrust.gd"
	var log := []

	func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
		if moment == Moment.LAND:
			log.append([c.tick, _meets(session, p, c, eye, c.view).met])
		return super(session, p, c, moment, eye)


# server
var acts: Array = []
var stood := {} # tick -> what of theirs stood, by the server
# clients
var seen := {} # own command tick -> what of theirs stood on this machine
var fixes_log := []
var shown := [] # [slot, word, tick on this screen]: what a look, an effect or an ear would have been told
var _eyes := {} # player id -> State.Watch
var _since := 0 # commands since this machine (re)joined
var _noted := Noted.new()


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("bali")]
	_noted.slot = Kit.WEAPON
	h.abilities[Kit.WEAPON] = _noted
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ALT].wait = 150
		h.abilities[Kit.ONE].wait = 200
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
		h.abilities[Kit.ULTIMATE].cost = 1000000 if "--cheat=poor" in OS.get_cmdline_user_args() else 500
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


## What of the Balis' stands at `tick`, as one line.
static func _things(tick: int) -> String:
	var out := []
	for t: RefCounted in Session.things.all:
		if t.gone > tick and t.hero == Heroes.find("bali") and t.slot == Kit.ONE:
			out.append("%d:%d:%d" % [t.owner, State.place_of(t), t.extra & 255 if State.in_person(t) else -1])
	out.sort()
	return " ".join(out)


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
				Session.set_hero(p, Heroes.find("bali") if roles[p.id] in BALIS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(func(_delta: float, tick: int) -> void:
		_heal()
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
	out.now = Session.server.now()
	acts.append(out)


# ---- clients

func _start_client() -> void:
	super._start_client()
	Session.player_added.connect(func(p: Node) -> void:
		if p == Session.local:
			p.corrected.connect(func(m: float) -> void:
				if measuring and fixes_log.size() < 400:
					fixes_log.append([p._tick, snappedf(m, 0.001)])))
	if role == "late":
		_come_and_go()


## Leaves and joins again all the time: some of it while a spear is in somebody.
func _come_and_go() -> void:
	while true:
		await get_tree().create_timer(3.3).timeout
		if not measuring:
			continue
		Session.leave()
		_since = 0
		_eyes.clear()
		await get_tree().create_timer(0.3).timeout
		Session.join("127.0.0.1", int(args.port))
		result.came = result.get("came", 0) + 1


func _process(_dt: float) -> void:
	if not measuring or not Session.client:
		return
	if not result.has("began"):
		result.began = NetworkTime.tick
	for p: Node in Session.players.values():
		if p.hero.key != "bali":
			continue
		if not _eyes.has(p.id):
			_eyes[p.id] = State.Watch.new()
		var w: RefCounted = _eyes[p.id]
		var now := State.time_of(p)
		w.follow(p, now)
		for word: String in ["struck", "leaped", "landed", "cut", "thrown", "sticks", "torn", "gripped", "home"]:
			if w.get(word):
				shown.append([p.slot, word, snappedf(now, 0.1), p == Session.local])
		if w.vault == "plant" and w.plant != Vector3.INF:
			shown.append([p.slot, "plant", snappedf(now, 0.1), p == Session.local])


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
	if p.hero.key == "bali":
		_bali(p, c)
	else:
		_gun(p, c)


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible \
				and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.3:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## Thrusts, a leap, a vault onto somebody and one at the ground, and the spear thrown: half the time he takes it back himself.
func _bali(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var turn: int = (c.tick + p.slot * 131) % TURN
	var lap: int = (c.tick + p.slot * 131) / TURN
	if not p.alive:
		return
	if args.has("cheat"): # says it has the charge
		p.kit.charge = p.kit.mods.cost(p.hero.abilities[Kit.ULTIMATE])
		if c.tick % 90 < 40:
			result.tried = result.get("tried", 0) + 1
	if enemy:
		var there: Vector3 = enemy.view.global_position
		c.aim_at(p.eye(), there + Vector3(0, 1.1, 0))
		var far := there.distance_to(p.global_position)
		if turn < 130:
			c.buttons |= Command.FIRE
			_go(p, c, there if far > 3.4 else SPOTS[(lap + p.slot) % SPOTS.size()])
		elif turn < 200:
			_go(p, c, SPOTS[(c.tick / 110 + p.slot * 2) % SPOTS.size()])
			if turn in range(150, 156):
				c.buttons |= Command.ALT
		elif turn < 330:
			_go(p, c, there)
			if turn in range(200, 206):
				c.buttons |= Command.ULTIMATE
			c.aim_at(p.eye(), there + (Vector3(0, 0.3, 0) if lap % 2 else Vector3(3, 0, 3)))
			if turn > 245 and turn < 250 and lap % 3 == 0:
				c.buttons |= Command.FIRE
		else:
			if turn in range(330, 336):
				c.buttons |= Command.ABILITY_1
			if turn > 370:
				c.buttons |= Command.FIRE
				_go(p, c, there if far > 1.8 else SPOTS[lap % SPOTS.size()])
			if turn in range(400, 406):
				c.buttons |= Command.ALT
			if turn > 440 and lap % 2 and c.tick % 4 < 2:
				c.buttons |= Command.ABILITY_1
	if args.has("cheat") and c.tick % 90 < 40:
		c.buttons |= Command.ULTIMATE


func _gun(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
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
	if Session.server:
		result.acts = acts
		result.stood = stood
		result.role_ids = roles
	else:
		result.seen = seen
		result.shown = shown
		result.guesses = _noted.log
	super._finish()
