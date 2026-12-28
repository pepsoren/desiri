extends "res://tests/net/net_test.gd"
## Anka over a bad connection, on the real map: the server or one scripted client, started by anka.py. Two of them
## (one a crew: a mirror) hold up the magnet, swing, charge at each other, die and start their hearts again; two plain
## ones shoot at them. Everyone writes down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const State := preload("res://abilities/anka_state.gd")
const Hold := preload("res://abilities/anka_hold.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const ANKAS: Array[String] = ["keeper", "rival"]
const START := {keeper = Vector3(-63, 0.05, -5), rival = Vector3(-60, 0.05, 6), friend = Vector3(-64, 0.05, -10), walker = Vector3(-59, 0.05, 10),
		late = Vector3(-64, 0.05, -10)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -7), Vector3(-59, 0, 7), Vector3(-64, 0, 4), Vector3(-59, 0, -5), Vector3(-62, 0, 0)]
const LOW := 120.0
const TURN := 420 # commands of one round of what an Anka does
const EVERY := 6 # ticks between two notes of how somebody lies there

# server
var acts: Array = []
var before: Array = [] # the same from before the server began to measure: the clients begin a little earlier
var downs := {} # "tick:slot" -> State.Down, by the server
var stops := {} # shooter -> {command tick -> what stopped the shot, "victim" or ""}
# clients
var ups: Array = [] # [own command tick, life, health] whenever this machine's own player gets up
var seen_downs := {} # "tick:slot" -> State.Down, as seen on this screen
var own_stops := {} # own command tick -> the same as stops
var pairs: Array = [] # [own tick, metres from her to them along her way, metres beside it, 1 on her own screen]
var steps := [0.0, 0.0] # fastest the other one of a pair was drawn moving, and the own view while carried
var held_starts: Array = [] # own ticks at which this screen took somebody along
var fixes_log := []
var _alive := true
var _watch := {}
var _holding := false
var _was := {} # slot -> [when, where]
var _down_for := 0
var _up_for := 0


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("anka")]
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


# ---- server

func _start_server() -> void:
	super._start_server()
	Session.server.respawn_ticks = 360 # as in the game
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
				Session.set_hero(p, Heroes.find("anka") if roles[p.id] in ANKAS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	NetworkTime.after_tick.connect(func(_delta: float, tick: int) -> void:
		if measuring:
			for p: Node in Session.players.values():
				if p.hero.key == "anka" and p.track.sample(tick):
					downs["%d:%d" % [tick, p.slot]] = _down(p.track))


static func _down(t: RefCounted) -> int:
	return State.Down.UP if t.alive else State.Down.RISING if t.shown & State.SHOWN_RISING else State.Down.CAN if t.shown & State.SHOWN_CAN else State.Down.GONE


## The Ankas die of it, the two with guns do not.
func _heal() -> void:
	for p: Node in Session.players.values():
		if p.hero.key != "anka" and Session.server._seats.has(p.id) and p.alive and Session.server._seats[p.id].hp < LOW:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health


func _on_judged(i: Dictionary) -> void:
	_heal()
	if measuring:
		stops.get_or_add(i.shooter, {})[i.tick] = i.stopped if i.stopped else "victim" if i.victim else ""


func _on_acted(i: Dictionary) -> void:
	_heal()
	var out := {}
	for key: String in i:
		var v: Variant = i[key]
		out[key] = [v.x, v.y, v.z] if v is Vector3 else v
	if i.ability in ["rise", "restart"]:
		out.health = Session.players[i.player].health
		out.life = Session.players[i.player].life
	(acts if measuring else before).append(out)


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


## Leaves and joins again all the time: some of it while somebody lies there.
func _come_and_go() -> void:
	while true:
		await get_tree().create_timer(3.3).timeout
		if not measuring:
			continue
		Session.leave()
		_watch.clear()
		await get_tree().create_timer(0.3).timeout
		Session.join("127.0.0.1", int(args.port))
		result.came = result.get("came", 0) + 1


func _think(p: Node, c: Command) -> void:
	result.hero = p.hero.key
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
	if p.hero.key == "anka":
		_anka(p, c)
	else:
		_gun(p, c)


func _note_own(p: Node) -> void:
	if p.alive and not _alive and measuring:
		ups.append([p._tick, p.life, p.health])
	_alive = p.alive


func _on_own_shot(from: Vector3, _to: Vector3) -> void:
	if not measuring or not Session.client:
		return
	var p: Node = Session.local
	var c := Command.new()
	c.tick = p._tick
	c.view = p.drawn_tick
	c.yaw = p.yaw
	c.pitch = p.pitch
	var m: Dictionary = Session.client.trace(p, c, from, Gun.spread(c.look_direction(), p.slot, c.tick, p.hero.gun_spread(p)), p.hero.gun.max_range)
	own_stops[p._tick] = m.met if m.met else "victim" if m.victim else ""


## What is drawn: whoever lies there, and the two of a charge.
func _process(dt: float) -> void:
	super._process(dt)
	var me: Node = Session.local
	if not measuring or not me or not Session.client:
		return
	for q: Node in Session.players.values():
		if q == me or q.hero.key != "anka" or q.track.newest < 0:
			continue
		var w: RefCounted = _watch.get_or_add(q.slot, State.Watch.new())
		w.follow(q, me.drawn_tick)
		seen_downs["%d:%d" % [floori(me.drawn_tick), q.slot]] = w.down
	var now := Time.get_ticks_usec() * 0.000001
	var holding := false
	for q: Node in Session.players.values():
		var pair: RefCounted = Hold._pairs.get(q.id)
		if q == me or not pair:
			_was.erase(q.id)
			continue
		var was: Variant = _was.get(q.id)
		if was and dt > 0.004:
			steps[0] = maxf(steps[0], q.view.global_position.distance_to(was[1]) / (now - was[0]))
		if not was or dt > 0.004:
			_was[q.id] = [now, q.view.global_position]
		if not pair.on or now - pair.let_go > 0.001 and pair.let_go != pair.drawn:
			continue
		holding = true
		if not _holding:
			held_starts.append([me._tick, q.id])
		if now - pair.since > Hold.INTO:
			var hers: bool = me.kit.phase[Kit.ONE] == Phase.ACTIVE if me.hero.key == "anka" else false
			var off: Vector3 = (q.view.global_position - me.view.global_position) * (1.0 if hers else -1.0)
			pairs.append([me._tick, snappedf(off.dot(pair.way), 0.01), snappedf(absf(off.dot(pair.way.cross(Vector3.UP))), 0.01), int(hers)])
	_holding = holding


func _enemy(p: Node, only_anka := false) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible and (not only_anka or q.hero.key == "anka") \
				and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d: Vector3 = to - p.global_position
	if Vector2(d.x, d.z).length() > 0.3:
		var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
		c.set_direction(Vector2(local.x, local.z))


## The magnet before the guns, the hammer, a charge at whoever is near, and once more; dead, up again.
func _anka(p: Node, c: Command) -> void:
	var enemy := _enemy(p)
	var turn: int = (c.tick + p.slot * 97) % TURN
	var goal: Vector3 = SPOTS[(c.tick / 110 + p.slot * 2) % SPOTS.size()]
	if not p.alive:
		_down_for += 1
		_up_for = 0
		if args.has("cheat"):
			_cheat_up(p, c)
		elif p.kit.memory[State.LEFT] > 0 and _down_for > 30 + p.life % 3 * 40:
			c.buttons |= Command.ULTIMATE
		return
	_up_for += 1
	if _up_for > 20: # not only by this machine's own word
		_down_for = 0
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.1, 0))
		var far: float = enemy.view.global_position.distance_to(p.global_position)
		if turn < 130:
			c.buttons |= Command.ALT
		elif turn < 230 or turn >= 330:
			goal = enemy.view.global_position
			c.buttons |= Command.FIRE
		elif far < 9.0 and turn % 12 < 3:
			c.buttons |= Command.ABILITY_1
	_go(p, c, goal)
	if c.tick % 190 < 3:
		c.buttons |= Command.JUMP


## A machine that says she can: without the charge for it (poor), or long after the four seconds are over (late).
func _cheat_up(p: Node, c: Command) -> void:
	if args.cheat == "late" and (_down_for < 250 + 60 or _down_for > 350):
		return
	p.kit.charge = p.kit.mods.cost(p.hero.abilities[Kit.ULTIMATE])
	p.kit.memory[State.LEFT] = 200
	if _down_for % 3 == 0: # and as if it were nearly done
		p.kit.phase[Kit.ULTIMATE] = Phase.WINDUP
		p.kit.left[Kit.ULTIMATE] = 1
	if _down_for % 4 < 2:
		c.buttons |= Command.ULTIMATE
	result.tried = result.get("tried", 0) + 1


func _gun(p: Node, c: Command) -> void:
	var enemy := _enemy(p, true)
	var goal: Vector3 = SPOTS[(c.tick / 130 + p.slot) % SPOTS.size()]
	if enemy:
		c.aim_at(p.eye(), enemy.view.global_position + Vector3(0, 1.0, 0))
		_go(p, c, goal)
		if c.tick % 80 < 50:
			c.buttons |= Command.FIRE
	else:
		_walk(p, c, goal)
	if (c.tick + p.slot * 37) % 170 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.fixes_log = fixes_log
	if Session.server:
		result.acts = acts
		result.before = before
		result.downs = downs
		result.stops = stops
		result.role_ids = roles
	else:
		result.ups = ups
		result.seen_downs = seen_downs
		result.own_stops = own_stops
		result.pairs = pairs
		result.steps = steps
		result.held_starts = held_starts
	super._finish()
