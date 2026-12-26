extends "res://tests/net/net_test.gd"
## Moda over a bad connection, on the real map: the server or one scripted client, started by moda.py.
## Two Modas (one a crew: a mirror) and two gunners beside a cart that goes forward, stands and comes back.
## Every process writes down what it knew and when; moda.py compares them.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Ability := preload("res://abilities/ability.gd")
const Cart := preload("res://sim/cart.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")

const MODAS: Array[String] = ["moda", "other"]
## Each role's place by the cart, in the cart's own frame: -z is its way out.
const OFFSET := {moda = Vector3(2.6, 0, 1.5), mate = Vector3(0, 0, 4.0), shooter = Vector3(1.4, 0, -8.5), other = Vector3(-1.6, 0, -9.0)}
const AT := 0.35 # of the route, where it starts

var command: Command

# both
var places := {} # "owner:id@lands" -> {tick: [x, y, z]}, where each shield stood
var walls := {} # "owner:id@lands" -> {lands, gone, extra, hp: [each health it had]}
var guns := {} # own command tick -> [spin, heat, steam] (server: per player id)
var extras := {} # own extra health, each value it had (server: per player id)
var hp := {} # own health, each value it had (server: per player id)
var shot_met := {} # own command tick -> [stopped on a shield, who was hit] (server: per player id)

var fixes_log := [] # client: [own command tick, metres, alive, health, gun]

# server
var acts: Array = []
var through := 0 # shots that went through a friendly shield and on
var sizes := {snapshot = 0, things = 0}
var _rules := RoundRules.new(3)
var _cart_from := -1
var _length := 0.0


func _ready() -> void:
	var moda: RefCounted = Heroes.all()[Heroes.find("moda")]
	moda.abilities[Kit.ALT].wait = 150 # less waiting, more to compare. The same on every machine
	moda.abilities[Kit.ONE].wait = 100
	moda.abilities[Kit.ONE].active = 300
	moda.abilities[Kit.ULTIMATE].cost = 200
	moda.charge = 200
	moda.charge_per_damage = 0.0 # what damage earns, the owner cannot foresee
	moda.charge_per_stopped = 0.0
	phase = "all" # what net_test files corrections under
	super._ready()
	NetworkTime.after_tick.connect(_after_tick)
	if Session.client:
		Session.player_added.connect(func(q: Node) -> void:
			if q.is_local:
				q.corrected.connect(func(m: float) -> void:
					if measuring:
						fixes_log.append([q._tick, snappedf(m, 0.01), q.alive, q.health, _gun(q) if q.hero.key == "moda" else []])))
	get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
		if Session.client:
			Session.client.kit_fixes = 0)


func _build() -> void:
	var map: Node3D = preload("res://map/map.tscn").instantiate()
	map.doors_open = true
	add_child(map)


static func _start_pose() -> Transform3D:
	var path: Array = Cart._path(0)
	return MapData.cart_pose(path[0], path[1] * AT)


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		var pose := _start_pose()
		out.origin = pose * OFFSET[roles[p.id]] + Vector3(0, 0.1, 0)
		return out
	Session.player_added.connect(func(p: Node) -> void:
		(func() -> void: Session.set_hero(p, Heroes.find("moda") if roles[p.id] in MODAS else 0)).call_deferred())
	Session.server.acted.connect(_on_acted)
	_length = Cart._path(0)[1]
	_rules.path_crew = 0
	_rules.routes.assign([0, 0])
	_rules.cart_s = _length * AT


## The cart: out for 5 s, stands 2 s, back for 5 s, stands 2 s.
func _drive(now: int) -> void:
	if _cart_from < 0:
		_cart_from = now
	var at := (now - _cart_from) % 840
	var out := at < 300
	var back := at >= 420 and at < 720
	_rules.holder = 0 if not back else 1
	_rules.cart_moving = out or back
	if _rules.cart_moving:
		_rules.cart_s += (1.0 if out else -1.0) * _length / (Tuning.HAUL_TIME * 60.0)
	Session.cart.follow(_rules, now)


func _on_judged(i: Dictionary) -> void:
	for p: Node in Session.players.values(): # nobody dies
		if Session.server._seats.has(p.id) and p.alive and Session.server._seats[p.id].hp < 150.0:
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
	if not measuring:
		return
	shot_met.get_or_add(str(i.shooter), {})[i.tick] = [i.stopped == "screen", i.victim]
	shot_ticks.get_or_add(i.shooter, []).append(NetworkTime.tick)
	rewound[0] += NetworkTime.tick - i.used
	rewound[1] += 1
	var shooter: Node = Session.players[i.shooter]
	for t: Things.Thing in Session.things.all:
		if t.ability is Wall and t.crew == shooter.crew and t.stands(i.tick) and t.health > 0 \
				and t.ability.screen_hit(t, i.from, i.to, Session.cart, float(i.tick)) >= 0.0:
			through += 1


func _on_acted(i: Dictionary) -> void:
	if not measuring:
		return
	var note := {ability = i.ability, player = i.player, tick = i.tick, role = roles.get(i.player, "")}
	for key: String in ["pellets", "reached", "stopped"]:
		if i.has(key):
			note[key] = i[key]
	acts.append(note)


# ---- every tick, everywhere

func _after_tick(_delta: float, _at: int) -> void:
	var now := NetworkTime.tick
	if Session.server:
		_drive(now)
	if Session.cart.is_here():
		for t: Things.Thing in Session.things.all:
			if not t.ability is Wall or t.gone <= t.lands:
				continue
			var key := "%d:%d@%d" % [t.owner, t.id, t.lands]
			if not walls.has(key):
				walls[key] = {lands = t.lands, gone = t.gone, extra = t.extra, hp = [t.health]}
			walls[key].gone = t.gone
			if walls[key].hp[-1] != t.health:
				walls[key].hp.append(t.health)
			if measuring and t.stands(now):
				var at := Wall.pose(t, Session.cart, now).origin
				places.get_or_add(key, {})[now] = [at.x, at.y, at.z]
	if Session.server:
		var all: Array = Session.players.values()
		var block := Wire.write_players(now, all).size() + Session.things.write(now).size() + Session.cart.write(now).size()
		for p: Node in all:
			if not Session.server._seats.has(p.id):
				continue
			if measuring:
				sizes.snapshot = maxi(sizes.snapshot, block + Wire.write_own(Session.server._seats[p.id].last, p.save()).size())
				sizes.things = maxi(sizes.things, Session.things.write(now)[0])
			if p.hero.key == "moda":
				guns.get_or_add(str(p.id), {})[p._tick] = _gun(p)
			_changed(hp.get_or_add(str(p.id), []), p.health)
			_changed(extras.get_or_add(str(p.id), []), Session.things.extra_health(p, now))
		return
	var me: Node = Session.local
	if not me or not measuring:
		return
	if me.hero.key == "moda":
		guns[me._tick] = _gun(me)
	_changed(hp.get_or_add("own", []), me.health)
	_changed(extras.get_or_add("own", []), Session.things.extra_health(me, me._tick))


static func _gun(p: Node) -> Array:
	return [p.kit.memory[Minigun.SPIN], p.kit.memory[Minigun.HEAT], p.kit.memory[Minigun.STEAM]]


static func _changed(list: Array, value: int) -> void:
	if list.is_empty() or list[-1] != value:
		list.append(value)


# ---- clients

func _on_own_shot(from: Vector3, _to: Vector3) -> void:
	if not measuring or not Session.client:
		return
	var p: Node = Session.local
	var direction := Gun.spread(command.look_direction(), p.slot, command.tick, p.hero.gun_spread(p))
	var met: Dictionary = Session.client.trace(p, command, from, direction, p.hero.gun.max_range)
	shot_met[command.tick] = [met.met == "screen", met.victim.id if met.victim else 0]


func _think(p: Node, c: Command) -> void:
	command = c
	if measuring and Session.client:
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		ticks[phase] = ticks.get(phase, 0) + 1
	if not Session.cart.is_here():
		return
	var pose := Session.cart.at(c.tick)
	match role:
		"moda": _moda(p, c, pose, 0)
		"other": _moda(p, c, pose, 210)
		"shooter": _gunner(p, c, pose, true)
		"mate": _gunner(p, c, pose, false)


func _enemy(p: Node, turn: int) -> Node:
	var found: Array = Session.players.values().filter(func(q: Node) -> bool: return q.crew != p.crew and q.alive)
	found.sort_custom(func(a: Node, b: Node) -> bool: return a.slot < b.slot)
	return found[turn % found.size()] if found else null


func _go(p: Node, c: Command, to: Vector3) -> void:
	var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
	if d.length() > 0.4:
		c.set_direction(d.normalized().rotated(c.yaw))


## One round of 8 s: the shield, the minigun until it overheats, the shotgun, Rally. And walks by the cart.
func _moda(p: Node, c: Command, pose: Transform3D, shift: int) -> void:
	var at: int = (c.tick + shift) % 480
	var enemy := _enemy(p, c.tick / 160)
	var eye: Vector3 = p.eye(p.drawn_frac)
	var along := -pose.basis.z if p.crew == 0 else pose.basis.z
	if at < 24:
		c.aim_at(p.eye(), p.eye() + along * 10.0)
		if at >= 8 and at < 14:
			c.buttons |= Command.ABILITY_1
	elif enemy:
		c.aim_at(eye, enemy.view.global_position + Vector3(0, 1, 0))
		if at < 380:
			c.buttons |= Command.FIRE
		elif at >= 384 and at < 402 and p.crew == 0: # only at the gunner: whoever it pushes is pulled back a little
			var gunner: Node = _enemy(p, 0) if _enemy(p, 0).hero.key != "moda" else _enemy(p, 1)
			c.aim_at(eye, gunner.view.global_position + Vector3(0, 1, 0))
			if at >= 390 and at < 396:
				c.buttons |= Command.ALT
		elif at >= 420 and at < 426:
			c.buttons |= Command.ULTIMATE
	var home: Vector3 = OFFSET[role]
	home.x += sin(c.tick * 0.03 + p.slot) * 0.7
	_go(p, c, pose * home)


## Shoots at what it sees of the other crew: mostly straight at it, sometimes wide of it.
func _gunner(p: Node, c: Command, pose: Transform3D, walks_in: bool) -> void:
	var enemy := _enemy(p, c.tick / 100)
	if enemy:
		var at: Vector3 = enemy.view.global_position + Vector3(0, 1, 0)
		if c.tick % 200 >= 150:
			at += pose.basis.x * 1.6
		c.aim_at(p.eye(p.drawn_frac), at)
		c.buttons |= Command.FIRE
	var home: Vector3 = OFFSET[role]
	home.x += sin(c.tick * 0.05 + p.slot) * 1.5
	if walks_in: # close to the shotgun now and then
		var turn: int = c.tick % 480
		if turn >= 340 and turn < 440:
			home = Vector3(2.6, 0, -3.5)
	_go(p, c, pose * home)


func _finish() -> void:
	result.places = places
	result.walls = walls
	result.guns = guns
	result.extras = extras
	result.hp = hp
	result.shot_met = shot_met
	result.acts = acts
	result.fixes_log = fixes_log
	result.through = through
	result.sizes = sizes
	super._finish()
