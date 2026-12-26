extends "res://tests/net/net_test.gd"
## Koshen over a bad connection, on the real map: the server or one scripted client, started by koshen.py.
## Two of them (one a crew: a mirror) dig, go through, listen, drop the floor, claw and throw; two others
## walk about, stand, and use whatever holes they find. Everyone writes down what it knew and when.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Reveals := preload("res://net/reveals.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const MOLES: Array[String] = ["digger", "mole"]
const START := {digger = Vector3(-63, 0.05, -2), mole = Vector3(-59, 0.05, 4), friend = Vector3(-64, 0.05, -8), walker = Vector3(-60, 0.05, 9)}
const SPOTS: Array[Vector3] = [Vector3(-63, 0, -9), Vector3(-59, 0, 9), Vector3(-64, 0, 6), Vector3(-59, 0, -5), Vector3(-62, 0, 1)]

var holes := {} # "id@lands" -> {at, lands, gone, first, late, extra}
var unders := [] # [own command tick, below ground]
var helds := [] # [own command tick, held]
var drawn := [] # [server tick drawn, id, x, y, z]: others as this screen had them
var news := [] # [kind, what, x, y, z, slot] as told to this machine
var fixes_log := []
var _crew := -1
var _joined := -1
var _press := 0
var _button := 0
var _spot := Vector3.ZERO

# server
var acts: Array = []
var pulses: Array = [] # {crew, tick, heard: [[x, y, z]], told: [ids]}
var under_truth := {}
var held_truth := {}
var places := {} # tick -> {id: [x, y, z, below]}
var _was := {}


func _ready() -> void:
	var h: RefCounted = Heroes.all()[Heroes.find("koshen")]
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		h.abilities[Kit.ONE].wait = 120
		h.abilities[Kit.TWO].wait = 60
		h.abilities[Kit.TWO].stay = 200
		h.abilities[Kit.ULTIMATE].cost = 240
		h.charge = 240
		h.charge_per_damage = 0.0 # nobody can foresee these: the server's word comes later
	phase = "all" # what net_test files corrections under
	super._ready()
	Session.told.connect(_on_news)
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)
	if Session.client:
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				p.corrected.connect(func(m: float) -> void:
					fixes_log.append([p._tick, snappedf(m, 0.001), snapped(p.global_position, Vector3.ONE * 0.01), p.kit.under])))


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


func _on_news(kind: String, data: Array) -> void:
	if kind == "reveal":
		news.append([kind, data[0], snappedf(data[2].x, 0.001), snappedf(data[2].y, 0.001), snappedf(data[2].z, 0.001), data[1]])
	elif kind == "seen":
		news.append([kind, data[0], 0, 0, 0, data.size()])


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], out.origin)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("koshen") if roles[p.id] in MOLES else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)


func _heal() -> void:
	for p: Node in Session.players.values():
		if Session.server._seats.has(p.id) and p.alive:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health


func _on_judged(_i: Dictionary) -> void:
	_heal()


func _on_acted(i: Dictionary) -> void:
	_heal()
	var p: Node = Session.players[i.player]
	if i.ability == "pulse":
		var there := []
		var ears := []
		for q: Node in Session.players.values():
			if q.crew != p.crew and q.alive and q.kit.under == 0 and Vector2(q.global_position.x - p.global_position.x, q.global_position.z - p.global_position.z).length() <= 18.0:
				ears.append(q.id)
			if q.id in i.heard:
				there.append([snappedf(q.global_position.x, 0.001), snappedf(q.global_position.y, 0.001), snappedf(q.global_position.z, 0.001)])
		pulses.append({crew = p.crew, tick = NetworkTime.tick, heard = there, told = ears, measured = measuring})
	if measuring:
		acts.append({ability = i.ability, player = i.player, role = roles[i.player], tick = NetworkTime.tick, alive = p.alive})


func _watch_server() -> void:
	super._watch_server()
	var at := {}
	for p: Node in Session.players.values():
		var t: Array = [p.global_position.x, p.global_position.y, p.global_position.z, int(p.kit.under > 0)]
		at[p.id] = t
		for pair: Array in [[under_truth, p.kit.under > 0, "u"], [held_truth, p.kit.status[Kit.HELD] > 0, "h"]]:
			var key: String = pair[2] + str(p.id)
			if pair[1] != _was.get(key, false):
				_was[key] = pair[1]
				pair[0].get_or_add(p.id, []).append([p._tick, pair[1]])
	places[NetworkTime.tick] = at
	_note_holes()


# ---- everyone

func _note_holes() -> void:
	for t: Things.Thing in Session.things.all:
		var key := "%d@%d" % [t.id, t.lands]
		var now := NetworkTime.tick
		if not holes.has(key):
			holes[key] = {at = [t.pos.x, t.pos.y, t.pos.z], lands = t.lands, gone = t.gone, first = now, late = 0, extra = t.extra, slot = t.slot}
		elif holes[key].gone != t.gone:
			holes[key].gone = t.gone
			holes[key].late = maxi(holes[key].late, now - maxi(t.gone, t.lands))


# ---- clients

func _think(p: Node, c: Command) -> void:
	if Session.client:
		_crew = p.crew
		if _joined < 0:
			_joined = c.tick
		_note_holes()
		for pair: Array in [[unders, p.kit.under > 0, "u"], [helds, p.kit.status[Kit.HELD] > 0, "h"]]:
			var key: String = pair[2]
			if pair[1] != _was.get(key, false):
				_was[key] = pair[1]
				pair[0].append([p._tick, pair[1]])
	if measuring and Session.client:
		ticks["all"] = ticks.get("all", 0) + 1
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		for q: Node in Session.players.values():
			if not q.is_local and q.view.visible:
				var v: Vector3 = q.view.global_position
				drawn.append([snappedf(p.drawn_tick + p.drawn_frac - 1.0, 0.01), q.id, snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)])
	if role in MOLES:
		_mole(p, c)
	else:
		_walker(p, c)


func _enemy(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


func _hole(p: Node, c: Command) -> Things.Thing:
	var best: Things.Thing = null
	for t: Things.Thing in Session.things.all:
		if t.ability is Dig and t.stands(c.tick) and (not best or t.pos.distance_to(p.global_position) < best.pos.distance_to(p.global_position)):
			best = t
	return best


## Onto a hole: walk at it, and hop if already standing on it.
func _into(p: Node, c: Command, t: Things.Thing) -> void:
	var d: Vector3 = t.pos - p.global_position
	c.yaw = atan2(-d.x, -d.z)
	if Vector2(d.x, d.z).length() > 0.35:
		c.buttons |= Command.FORWARD
	elif p.grounded and c.tick % 30 < 3:
		c.buttons |= Command.JUMP


func _mole(p: Node, c: Command) -> void:
	var kit: Kit = p.kit
	if kit.under > 0:
		c.buttons = Command.FORWARD | Command.FIRE # held down while under: nothing may come of it
		return
	var enemy := _enemy(p)
	if _press > 0:
		var d: Vector3 = _spot - p.global_position
		c.yaw = atan2(-d.x, -d.z)
		c.pitch = Dig.pitch_for(Vector2(d.x, d.z).length(), p.hero.eye)
		if _button == Command.ULTIMATE:
			c.aim_at(p.eye(), _spot)
		_press -= 1
		if _press > 0:
			c.buttons |= _button
		return
	if kit.phase[Kit.ONE] == Phase.ACTIVE or kit.phase[Kit.ONE] == Phase.WINDUP:
		c.yaw = sin(c.tick * 0.03) * PI # he may look about
		c.buttons = Command.FORWARD | Command.JUMP | Command.FIRE # and nothing else comes of the keys
		if kit.left[Kit.ONE] < 60 and c.tick % 2:
			c.buttons |= Command.ABILITY_1
		return
	var hole := _hole(p, c)
	var turn: int = (c.tick + p.slot * 137) % 420
	if hole and kit.hole_rest == 0 and turn < 260:
		_into(p, c, hole)
		return
	if enemy:
		c.aim_at(p.eye(p.drawn_frac), enemy.global_position + Vector3(0, 1.0, 0))
	if kit.can_use(Kit.ULTIMATE) and enemy and c.tick % 90 < 3:
		_spot = enemy.global_position + Vector3(0, 0.02, 0)
		_button = Command.ULTIMATE
		_press = 6
	elif kit.can_use(Kit.TWO) and p.grounded and c.tick % 45 < 2:
		for i in SPOTS.size():
			var at: Vector3 = SPOTS[(c.tick / 45 + i + p.slot) % SPOTS.size()]
			var far := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
			if far > 5.0 and far < 13.0:
				_spot = at
				_button = Command.ABILITY_2
				_press = 8
				break
	elif kit.can_use(Kit.ONE) and p.grounded and turn > 300 and c.tick % 20 == 0:
		c.buttons |= Command.ABILITY_1
	else:
		var goal: Vector3 = SPOTS[(c.tick / 150 + p.slot * 2) % SPOTS.size()]
		var d: Vector3 = goal - p.global_position
		if Vector2(d.x, d.z).length() > 1.0:
			var local := Basis(Vector3.UP, -c.yaw) * Vector3(d.x, 0, d.z).normalized()
			c.set_direction(Vector2(local.x, local.z))
		if enemy:
			c.buttons |= Command.FIRE if p.global_position.distance_to(enemy.global_position) < 3.0 else (Command.ALT if c.tick % 60 < 4 else 0)


## Paces the yard, stands a while (still is hidden), jumps, and goes down any hole it comes across.
func _walker(p: Node, c: Command) -> void:
	if p.kit.under > 0:
		return
	var hole := _hole(p, c)
	if hole and p.kit.hole_rest == 0 and (c.tick + p.slot * 91) % 300 < 200:
		_into(p, c, hole)
		return
	var turn: int = (c.tick / 90 + p.slot) % 4
	if turn == 3:
		return # stand
	_walk(p, c, SPOTS[(c.tick / 150 + p.slot) % SPOTS.size()])
	if (c.tick + p.slot * 37) % 110 < 3:
		c.buttons |= Command.JUMP


func _finish() -> void:
	result.holes = holes
	result.unders = unders
	result.helds = helds
	result.drawn = drawn
	result.news = news
	result.fixes_log = fixes_log.slice(0, 40)
	result.slot = Session.local.slot if Session.local else -1
	result.crew = _crew
	result.joined = _joined
	result.acts = acts
	result.pulses = pulses
	result.under_truth = under_truth
	result.held_truth = held_truth
	result.places = places
	result.role_ids = roles
	super._finish()
