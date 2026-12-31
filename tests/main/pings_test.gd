extends Node3D
## What a ping marks, who gets it, how often and how long. Ticked by hand, no network: what goes over the
## wire is tests/net/pings.sh. The players stand on a floor of the test's own, high over the city.

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Pings := preload("res://main/pings.gd")
const Gun := preload("res://player/gun.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Ability := preload("res://abilities/ability.gd")
const MAP := preload("res://map/map.tscn")

const HIGH := 60.0

var game: Game
var map: Node3D
var tick := 0
var passed := 0
var failed := 0
var me: Player
var mate: Player
var foe: Player
var other: Player # the rest, out of the way


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func _ready() -> void:
	get_tree().create_timer(50).timeout.connect(func() -> void: get_tree().quit(1))
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 4
	add_child(game)
	_solid(Vector3(0, HIGH - 0.5, 0), Vector3(80, 1, 60))
	for i in 3:
		await get_tree().physics_frame
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	game.test = {"skip_vote": true}
	_run(1)
	var left := 40 * 60
	while game.rules.phase != RoundRules.Phase.PLAY and left > 0:
		_run(1)
		left -= 1
	check(game.rules.phase == RoundRules.Phase.PLAY, "a round is on")
	Session.server.auto_respawn = false
	var plain := Heroes.game_index(Heroes.find("sunday"))
	for p: Player in Session.players.values():
		p.brain = Callable() # everyone stands still and holds fire
		Session.set_hero(p, plain)
		if p.crew == 0 and not me:
			me = p
		elif p.crew == 0 and not mate:
			mate = p
		elif p.crew == 1 and not foe:
			foe = p
	Session.local = me
	_apart()

	await _places()
	await _enemies()
	await _cart()
	_limits()
	_garbage()
	await _ends()

	print("%d passed, %d failed" % [passed, failed])
	Session.local = null
	get_tree().quit(1 if failed else 0)


func _places() -> void:
	print("places")
	var spot := Vector3(0, HIGH, 2)
	var got := await _ping(spot)
	check(got.get("kind") == Pings.PLACE and got.at.distance_to(spot) < 0.3, "the ground you look at %s" % [got])
	got = await _ping(me.eye() + Vector3(0, 30, -20))
	check(got.is_empty(), "the sky marks nothing")
	got = await _ping(Vector3(0, HIGH, -200))
	check(got.is_empty() or got.at.distance_to(me.eye()) <= Pings.REACH + 0.2, "nothing past %d m" % int(Pings.REACH))
	got = await _ping(mate.center())
	check(got.get("kind") != Pings.ENEMY, "a crew mate on the crosshair is no enemy")


func _enemies() -> void:
	print("enemies")
	var chest := foe.center()
	var got := await _ping(chest)
	var over := foe.global_position + Vector3(0, foe.hero.body_height + Pings.OVER, 0)
	check(got.get("kind") == Pings.ENEMY and got.at.distance_to(over) < 0.15, "an enemy on the crosshair, marked over their head %s" % [got])
	var was: Vector3 = got.get("at", Vector3.ZERO)
	foe.place(Vector3(6, HIGH, -5), 0)
	await _settle()
	check(game.pings.live.has(me.id) and game.pings.live[me.id].at == was, "the mark stays where they were and does not follow them")
	_apart()
	await _settle()
	var away := me.eye().distance_to(chest)
	got = await _ping(chest + Vector3(foe.hero.body_radius + away * tan(0.035), 0, 0))
	check(got.get("kind") == Pings.ENEMY, "2 degrees beside them still takes them")
	got = await _ping(chest + Vector3(foe.hero.body_radius + away * tan(0.1), 0, 0))
	check(got.get("kind") != Pings.ENEMY, "6 degrees beside them does not")

	var wall := _solid(Vector3(0, HIGH + 2, 0), Vector3(6, 5, 0.4))
	await _settle()
	got = await _ping(chest)
	check(got.get("kind") == Pings.PLACE and absf(got.at.z - 0.25) < 0.2, "behind a wall: the wall is marked, not them %s" % [got])
	Session.reveals.show(me.crew, foe.slot, 0, 120)
	got = await _ping(chest)
	check(got.get("kind") == Pings.ENEMY, "outlined through the wall for this crew: the crew sees them already")
	Session.reveals.clear()
	wall.free()

	wall = _solid(Vector3(0, HIGH + 2, -9), Vector3(10, 5, 0.4)) # something to hit behind them
	await _settle()
	Session.set_hero(foe, Heroes.game_index(Heroes.find("reva")))
	foe.place(Vector3(0, HIGH, -5), 0)
	await _settle()
	chest = foe.center()
	got = await _ping(chest)
	check(got.get("kind") == Pings.ENEMY, "Reva seen as usual")
	var unseen := -1
	for slot: int in foe.hero.used:
		foe.kit.phase[slot] = Ability.Phase.ACTIVE
		if foe.kit.unseen():
			unseen = slot
			break
		foe.kit.phase[slot] = Ability.Phase.READY
	got = await _ping(chest, false)
	check(unseen >= 0 and got.get("kind") == Pings.PLACE and got.at.z < -8.0, "unseen: what is behind them is marked %s" % [got])
	foe.kit.reset()
	foe.kit.under = 30
	got = await _ping(chest, false)
	check(got.get("kind") == Pings.PLACE, "below ground: nobody to mark")
	foe.kit.under = 0
	Session.set_hero(foe, Heroes.game_index(Heroes.find("sunday")))
	wall.free()
	_apart()
	await _settle()


func _cart() -> void:
	print("cart")
	var cart: Vector3 = Session.cart.at(tick).origin
	me.place(cart + Vector3(0, 0.05, 9), 0)
	await _settle()
	var got := await _ping(cart + Vector3(0, 0.9, 0))
	check(got.get("kind") == Pings.CART, "the cart %s" % [got])
	_apart()
	await _settle()


func _limits() -> void:
	print("limits")
	var spot := Vector3(0, HIGH, 2)
	_fresh()
	_ask_at(spot)
	var first: Vector3 = game.pings.live.get(me.id, {}).get("at", Vector3.INF)
	_ask_at(Vector3(3, HIGH, 2))
	check(game.pings.live[me.id].at == first, "a second one at once is dropped")
	_run(Pings.GAP - 1)
	_ask_at(Vector3(3, HIGH, 2))
	check(game.pings.live[me.id].at == first, "and within 0.4 s")
	_run(1)
	_ask_at(Vector3(3, HIGH, 2))
	check(game.pings.live[me.id].at.distance_to(Vector3(3, HIGH, 2)) < 0.3, "after 0.4 s the new one takes its place")
	check(game.pings.live.size() == 1, "one mark at a time for each")
	for i in 2:
		_run(Pings.GAP)
		_ask_at(Vector3(-3 + i, HIGH, 2))
	var fourth: Vector3 = game.pings.live[me.id].at
	_run(Pings.GAP)
	_ask_at(Vector3(5, HIGH, 2))
	check(game.pings.live[me.id].at == fourth, "the fifth within 6 s is dropped")
	_run(Pings.WINDOW)
	_ask_at(Vector3(5, HIGH, 2))
	check(game.pings.live.get(me.id, {}).get("at", Vector3.ZERO).distance_to(Vector3(5, HIGH, 2)) < 0.3, "after 6 s they come again")


func _garbage() -> void:
	print("garbage")
	_fresh()
	var view := float(Session.server.now())
	for bad: Array in [[NAN, 0.0, view], [0.0, INF, view], [0.0, -0.3, NAN], [1000.0, -0.3, view], [0.0, 3.0, view], [-INF, -0.3, view]]:
		game.pings._decide(me, bad[0], bad[1], bad[2])
	check(game.pings.live.is_empty() and game.pings._asked.is_empty(), "nothing that is not a number or a direction does anything")
	game.pings._decide(me, 0.0, -0.3, 1e12)
	check(game.pings.live.has(me.id), "a view from the future is only clamped")
	_fresh()
	me.alive = false
	_ask_at(Vector3(0, HIGH, 2))
	me.alive = true
	check(game.pings.live.is_empty(), "the dead mark nothing")
	game.rules.phase = RoundRules.Phase.VOTE
	_ask_at(Vector3(0, HIGH, 2))
	game.rules.phase = RoundRules.Phase.PLAY
	check(game.pings.live.is_empty(), "nor anybody during the vote")
	_fresh()
	var aim := _aim(foe, Vector3(3, HIGH, -2))
	game.pings._decide(foe, aim.x, aim.y, view)
	check(game.pings._made.has(foe.id) and game.pings.live.is_empty(), "the other crew's ping never comes here")


func _ends() -> void:
	print("ends")
	_fresh()
	_ask_at(Vector3(0, HIGH, 2))
	_run(int(Pings.LASTS * 60) - 2)
	check(game.pings.live.has(me.id), "still there just short of 5 s")
	_run(3)
	check(not game.pings.live.has(me.id) and game.pings._made.is_empty(), "and gone after")

	_fresh()
	_ask_at(foe.center())
	check(game.pings.live.get(me.id, {}).get("kind") == Pings.ENEMY, "an enemy marked")
	var friend := _aim(mate, Vector3(2, HIGH, 2))
	game.pings._decide(mate, friend.x, friend.y, float(Session.server.now()))
	Session.server.damage(foe, 9999, me.id)
	check(not game.pings.live.has(me.id), "and gone when they die")
	check(game.pings.live.has(mate.id), "a place stays")
	Session.server.respawn(foe)
	_apart()
	await _settle()

	game.pings._on_removed(mate)
	check(not game.pings.live.has(mate.id) and not game.pings._made.has(mate.id), "gone when its owner leaves")

	_fresh()
	_ask_at(Vector3(0, HIGH, 2))
	game.rules._end_round(0, 1, "delivered")
	_run(2)
	check(not game.pings.live.has(me.id), "gone when the round ends")


# ----

func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Gun.WORLD_LAYER
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)
	body.position = at
	return body


## Me, a mate beside me, one enemy 15 m ahead and everyone else far off.
func _apart() -> void:
	var i := 0
	for p: Player in Session.players.values():
		if p == me:
			p.place(Vector3(0, HIGH + 0.02, 10), 0)
		elif p == mate:
			p.place(Vector3(2.5, HIGH + 0.02, 7), 0)
		elif p == foe:
			p.place(Vector3(0, HIGH + 0.02, -5), PI)
		else:
			p.place(Vector3(-30 + i * 2.5, HIGH + 0.02, 25), 0)
			i += 1


func _run(ticks: int) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)


## New things stand, and everyone's past has caught up.
func _settle() -> void:
	for i in 2:
		await get_tree().physics_frame
	_run(20)


func _fresh() -> void:
	game.pings.reset()
	_run(1)


func _aim(p: Player, point: Vector3) -> Vector2:
	var d := point - p.eye()
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _ask_at(point: Vector3) -> void:
	var aim := _aim(me, point)
	game.pings._decide(me, aim.x, aim.y, float(Session.server.now()))


## One fresh ping at `point`: what came of it.
func _ping(point: Vector3, settle := true) -> Dictionary:
	if settle:
		await _settle()
	game.pings.reset()
	_ask_at(point)
	return game.pings.live.get(me.id, {})
