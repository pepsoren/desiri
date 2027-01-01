extends Node
## The practice yard's game: one person among dummies on a server nobody can reach (Session.alone()), in a
## yard of its own (map/yard/). Players, abilities, damage, things and statuses are the match's own code; there
## are no rules and no round, and this node does what stands in for them: it puts the dummies up and brings
## them back, turns the cart round its loop, and works the panel's switches.
## A child of the game node while somebody practises; `game.practice` is this. Nothing here goes over the
## network, and every switch does nothing unless the server is the one this node made itself.

const Yard := preload("res://map/yard/yard.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Gun := preload("res://player/gun.gd")
const Gunner := preload("res://heroes/gunner.gd")
const Items := preload("res://abilities/items.gd")
const Heroes := preload("res://heroes/list.gd")
const Hero := preload("res://heroes/hero.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Restart := preload("res://abilities/anka_restart.gd")

const BACK_AFTER := 180 # ticks after the last hit: whole again, and where they belong
const GONE_FOR := 120 # ticks a dead one is away
const DRAIN := 12.0 # health a second a friend loses
const DOWN_TO := 0.3 # and where that stops, as a share of full
const SHOT_EVERY := 80 # ticks between shots of the one that shoots back
const SHOT_DAMAGE := 12 # softly: something to block and heal, not to lose to
const SHOT_SEES := 34.0 # metres
const SHOT_WAITS := 30 # ticks in sight before it shoots
const LULL := 180 # ticks without a hit after which the readout starts over
const SPEEDS := {"walk": 2.8, "run": Tuning.RUN_SPEED, "jump": 4.5}

signal changed ## A switch or the hero: the panel shows it.

## One dummy: what it does and where it belongs.
class Dummy:
	var kind := "still" # still, walk, run, jump, friend, shooter
	var home := Vector3.ZERO
	var yaw := 0.0
	var ends := Vector2.ZERO # z from and to, of one that goes to and fro
	var going := 1
	var hurt_at := -100000
	var seen_since := -1
	var next_shot := 0


## A burst of damage or healing: how much, and over how long.
class Burst:
	var total := 0.0
	var first := 0
	var last := -100000

	func add(amount: float, now: int) -> void:
		if amount <= 0.0:
			return
		if now - last > LULL:
			total = 0.0
			first = now
		total += amount
		last = now

	func per_second() -> float:
		return total / maxf(1.0, (last - first) / 60.0)


var game: Node
var allows_panel := true ## The panel of switches. The tutorial (main/tutorial.gd) has none,
var allows_shop := false ## lets one buy when it says so,
var shows_match := false ## and shows the score and the cart's mark while it has the cart out.
var no_waits := false
var dummies_shoot := false
var cart_moves := false
var dummies := {} # id -> Dummy
var rules: RoundRules # only for the cart: where it is on its loop
var dealt := Burst.new()
var healed := Burst.new()

var _server: RefCounted # the one made for this: nothing is done to any other
var _was_map := ""
var _coming: Dummy # the one being added, so that it appears where it belongs
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Practice"
	NetworkTime.on_tick.connect(func(_dt: float, at: int) -> void: tick(at))
	Session.left.connect(_on_left)


## Ends whatever game there is and stands the player in the yard as `hero` (a key of heroes/list.gd).
func enter(hero: String) -> void:
	Session.leave()
	game.reset()
	_was_map = MapData.key
	game.use_map(MapData.YARD)
	Session.spawn_point = _spawn
	game.practice = self
	rules = RoundRules.new(0)
	rules.phase = RoundRules.Phase.PLAY
	rules.holder = 0
	rules.path_crew = 0
	rules.routes = [0, 0]
	Session.alone()
	_server = Session.server
	_server.respawn_ticks = GONE_FOR
	_server.harmed.connect(_on_harmed)
	_server.healed.connect(_on_healed)
	_publish()
	set_hero(hero)
	_put_up()


func _on_left(_why: String) -> void:
	if game.practice != self:
		return
	game.practice = null
	_server = null
	Session.spawn_point = game._spawn
	game.use_map(_was_map)
	queue_free()


## Whether the game under way is the yard's own: only then does anything here act.
func here() -> bool:
	return _server != null and Session.server == _server and Session.enet == null and MapData.key == MapData.YARD


# ---- the panel

func set_hero(key: String) -> void:
	var index := Heroes.find(key)
	if not here() or not Session.local or index < 0:
		return
	_dress_as(key)
	Session.set_hero(Session.local, index)
	wear()
	changed.emit()


## In what they last wore as that hero.
func _dress_as(key: String) -> void:
	Session.local.wear(key, game.locker.wearing(key, "outfit"), game.locker.wearing(key, "weapon"))


## The cards of the preset in use, for the hero stood in. The tutorial teaches without cards.
func wear() -> void:
	if not here() or not Session.local or not allows_panel:
		return
	Session.local.kit.mods.own(Items.none(), game.shop.presets.points(Session.local.hero.key))


func set_no_waits(on: bool) -> void:
	if not here():
		return
	no_waits = on
	changed.emit()


func set_shooting(on: bool) -> void:
	if not here():
		return
	dummies_shoot = on
	changed.emit()


func set_cart(on: bool) -> void:
	if not here():
		return
	cart_moves = on
	changed.emit()


func fill_ultimate() -> void:
	if not here() or not Session.local:
		return
	var p := Session.local
	if p.hero.charge > 0:
		p.kit.charge = p.kit.mods.charge_full(p.hero)


## As it was on the way in: everyone home and whole, nothing lying about, the cart at its start.
func reset_all() -> void:
	if not here():
		return
	no_waits = false
	dummies_shoot = false
	cart_moves = false
	rules.cart_s = 0.0
	Session.cart.clear()
	Session.things.clear(-1, _server.now())
	_server.drop_shots()
	dealt = Burst.new()
	healed = Burst.new()
	for p: Player in Session.players.values():
		p.kit.reset()
		_server.respawn(p)
	changed.emit()


# ---- dummies

## Those that stand in the yard, by what they are for.
static func places() -> Array[Dummy]:
	var out: Array[Dummy] = []
	var add := func(kind: String, home: Vector3, faces: Vector3) -> Dummy:
		var d := Dummy.new()
		d.kind = kind
		d.home = home
		var to := faces - home
		d.yaw = atan2(-to.x, -to.z)
		out.append(d)
		return d
	for l in Yard.LANE: # down the lane, facing the line
		var home := Vector3(Yard.LINE.x + sqrt(l.x * l.x - l.y * l.y), 0, Yard.LINE.z + l.y)
		add.call("still", home, Yard.LINE)
	for w: Array in Yard.WALKERS:
		var d: Dummy = add.call(w[3], Vector3(w[0], 0, w[1]), Vector3(w[0], 0, w[2]))
		d.ends = Vector2(w[1], w[2])
	for offset in Yard.GROUP:
		add.call("still", Yard.PIT + Vector3(offset.x, 0, offset.y), Yard.PIT + Vector3(-10, 0, offset.y))
	for home in Yard.FRIENDS:
		add.call("friend", home, Vector3(-27, 0, 0))
	add.call("shooter", Yard.SHOOTER, Vector3(-27, 0, 0))
	return out


func _put_up() -> void:
	var made := {}
	for d in places():
		var kind := d.kind
		var speed: float = SPEEDS.get(kind, 0.0)
		var hero_of_it := "%s:%.1f" % [kind, speed]
		if not made.has(hero_of_it):
			var h: Hero = Gunner.make()
			h.ready(0)
			if speed > 0.0:
				h.speed = speed
			if kind == "shooter":
				h.gun.damage = SHOT_DAMAGE
			made[hero_of_it] = h
		_add_dummy(d, made[hero_of_it])


## One dummy in the yard, as `h`; null if there is no room.
func _add_dummy(d: Dummy, h: Hero) -> Player:
	_coming = d
	var p := Session.add_bot(_mind.bind(d), 0 if d.kind == "friend" else 1)
	_coming = null
	if not p:
		return null
	dummies[p.id] = d
	p.hero = h
	p.kit.set_hero(h)
	_server.refit(p)
	p.ammo = h.gun.mag
	if d.kind == "friend":
		p.set_meta("quiet_loss", true) # no hit spark for what drains by itself (vfx/people.gd)
	if game.roster.has(p.id):
		game.roster[p.id].name = "" # a bar over its head, no name
	_dress(p, d)
	return p


## The stuffed figure in place of a body.
func _dress(p: Player, d: Dummy) -> void:
	for path: String in ["View/Body", "View/Head/Visor", "View/Head/Gun"]:
		p.get_node(path).hide()
	if DisplayServer.get_name() != "headless":
		p.view.add_child(load("res://map/yard/dummy.gd").new(d.kind, p.friendly))


## Where a player appears: a dummy where it belongs, the one practising on the deck.
func _spawn(p: Player) -> Transform3D:
	var d: Dummy = dummies.get(p.id, _coming if p.id < 0 else null)
	if d:
		return Transform3D(Basis(Vector3.UP, d.yaw), d.home + Vector3(0, 0.05, 0))
	return Transform3D(Basis(Vector3.UP, -PI / 2), MapData.base_spawns(0)[0] + Vector3(0, 0.05, 0))


## What a dummy does with its tick, in the same commands a player sends.
func _mind(p: Player, c: Command, d: Dummy) -> void:
	c.yaw = d.yaw
	if not p.alive:
		return
	match d.kind:
		"walk", "run", "jump":
			var end := d.ends[d.going]
			if absf(p.global_position.z - end) < 0.4:
				d.going = 1 - d.going
				end = d.ends[d.going]
			var to := Vector3(d.home.x, 0, end) - p.global_position
			c.yaw = atan2(-to.x, -to.z)
			c.buttons |= Command.FORWARD
			if d.kind == "jump" and p.grounded and c.tick % 75 < 2:
				c.buttons |= Command.JUMP
		"shooter":
			_shoot(p, c, d)


func _shoot(p: Player, c: Command, d: Dummy) -> void:
	var me: Player = Session.local
	if not dummies_shoot or not me or not me.alive or me.kit.unseen() or me.kit.under > 0 or _server.hidden(p, me):
		d.seen_since = -1
		return
	var from := p.eye()
	var to := me.center()
	if from.distance_to(to) > SHOT_SEES or MapData.segment_blocked(from, to):
		d.seen_since = -1
		return
	if d.seen_since < 0:
		d.seen_since = c.tick
	c.aim_at(from, to + Vector3(_rng.randfn(0.0, 0.12), _rng.randfn(0.0, 0.12), _rng.randfn(0.0, 0.12)))
	if c.tick - d.seen_since >= SHOT_WAITS and c.tick >= d.next_shot:
		d.next_shot = c.tick + SHOT_EVERY
		c.buttons |= Command.FIRE


func _on_harmed(by: int, victim: int, amount: float) -> void:
	var d: Dummy = dummies.get(victim)
	if d:
		d.hurt_at = _server.now()
		if by == 1:
			dealt.add(amount, _server.now())


func _on_healed(info: Dictionary) -> void:
	if info.healer == 1:
		healed.add(info.amount, _server.now())


# ---- every tick, after the server's

func tick(now: int) -> void:
	if not here():
		return
	_publish()
	if Session.local:
		_dress_as(Session.local.hero.key)
	for p: Player in Session.players.values():
		p.safe_until = 0 # nobody stands protected in a yard
		var d: Dummy = dummies.get(p.id)
		if d:
			_look_after(p, d, now)
			continue
		if no_waits:
			_no_waits(p)
		_try_heart(p)
	_turn_cart(now)


func _look_after(p: Player, d: Dummy, now: int) -> void:
	if not p.alive:
		return
	if d.kind == "friend":
		_server.bleed(p, DRAIN / 60.0, p.hero.health * DOWN_TO)
	if now - d.hurt_at < BACK_AFTER:
		return
	if d.kind != "friend" and p.health < p.max_health():
		_server.heal(p, p.max_health())
	var off: bool
	if d.kind in ["walk", "run", "jump"]:
		off = absf(p.global_position.x - d.home.x) > 0.6 or p.global_position.z < d.ends.x - 1.0 or p.global_position.z > d.ends.y + 1.0
	else:
		off = Vector2(p.global_position.x - d.home.x, p.global_position.z - d.home.z).length() > 0.3 or absf(p.global_position.y - d.home.y) > 0.6
	if off and not p.pulled() and p.grounded:
		p.place(d.home + Vector3(0, 0.05, 0), d.yaw)


## Everything that only asks for time is ready at once: waits, magazines, lamps, the pod bag, the hot barrels.
func _no_waits(p: Player) -> void:
	var kit := p.kit
	for slot: int in p.hero.used:
		if kit.phase[slot] == Ability.Phase.WAITING:
			kit.phase[slot] = Ability.Phase.READY
			kit.left[slot] = 0
		var a: Ability = p.hero.abilities[slot]
		if a is Lamp:
			for i in Lamp.COUNT:
				if Lamp.state(kit, i) == Lamp.REBUILD:
					Lamp._put(kit, i, Lamp.RACK, Lamp.generation(kit, i), 0)
		elif a is Pod and (kit.memory[Pod.FILLING] > 0 or kit.memory[Pod.SPENT] >= Pod.BAG):
			kit.memory[Pod.FILLING] = 0
			kit.memory[Pod.SPENT] = 0
		elif a is Minigun:
			kit.memory[Minigun.HEAT] = 0
			kit.memory[Minigun.STEAM] = 0
	if p.reload_end >= 0:
		p.reload_end = -1
		p.ammo = p.hero.gun.mag


## Anka's ultimate only works dead and nothing in here kills anybody quickly: with it charged, letting go of its key drops her
## where she stands, and she has the time she has in a match to press it again.
func _try_heart(p: Player) -> void:
	var a := p.hero.abilities[Kit.ULTIMATE] as Restart
	if not a:
		return
	if not p.alive:
		if a.can_press(p.kit):
			_server.keep_down(p, 2)
	elif p.kit.refused_slot == Kit.ULTIMATE and p.kit.refused_tick == p._tick - 1 and p.kit.charge >= p.kit.mods.cost(a):
		_server.damage(p, p.max_health() * 4)


## The cart stands on its loop, or goes round it at a match's pace.
func _turn_cart(now: int) -> void:
	var length := MapData.route_length(0)
	rules.cart_moving = cart_moves
	if cart_moves:
		rules.cart_s += length / (Tuning.HAUL_TIME * 60.0)
		if rules.cart_s >= length:
			rules.cart_s = 0.0
	rules.cart_pos = MapData.path_point(MapData.route_path(0, 0), rules.cart_s)
	Session.cart.follow(rules, now)
	game._cart_meets_bells(rules)
	game._cart_meets_things()


## What the screens read of a match: play, the cart on its way, nothing to say.
func _publish() -> void:
	var s := rules.public_state(0)
	s.tick = game.now
	s.people = 1
	game.state = s
