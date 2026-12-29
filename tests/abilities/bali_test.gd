extends "res://tests/abilities/rules_test.gd"
## Bali's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from kits/BALI.md.
##   tests/abilities/bali.sh                  everything
##   tests/abilities/bali.sh vault            one part
##   tests/abilities/bali.sh ground --map=hill

const State := preload("res://abilities/bali_state.gd")
const Stage := State.Stage
const Thrust := preload("res://abilities/bali_thrust.gd")
const Leap := preload("res://abilities/bali_leap.gd")
const Vault := preload("res://abilities/bali_vault.gd")
const Throw := preload("res://abilities/bali_throw.gd")
const Gun := preload("res://player/gun.gd")

const Cards := preload("res://abilities/cards.gd")
const Items := preload("res://abilities/items.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Page := preload("res://ui/kit_page.gd")
const Binds := preload("res://player/binds.gd")
const Place := State.Place

const EYE := 1.64
const W := Kit.WEAPON
const R := Kit.ALT
const Q := State.SPEAR
const U := State.VAULT

var BALI := Heroes.find("bali")
var fwd := Vector3.FORWARD
var side := Vector3.RIGHT
var walls: Array[Node] = []


func _ready() -> void:
	parts = ["numbers", "thrust", "stops", "leap", "leaped", "vault", "dive", "roofs", "cut", "shut", "throw", "fists", "back", "away", "ends", "two", "mirror", "watch", "cards", "keys"]
	if "--map=hill" in OS.get_cmdline_user_args():
		where = "hill"
		parts = ["ground"]
	await super._ready()


func fresh() -> void:
	for w in walls:
		remove_child(w)
		w.queue_free()
	walls.clear()
	super.fresh()


## The first way out of the yard with nothing in it.
func _open_way() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for i in 72:
		var yaw := deg_to_rad(i * 5.0)
		var way := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := way.cross(Vector3.UP)
		var clear := true
		for across: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			for up: float in [0.4, 1.6]:
				var from: Vector3 = YARD + right * across + Vector3(0, up, 0)
				clear = clear and Gun.wall_point(space, from, way, 23.0).distance_to(from) > 22.9
		if clear:
			fwd = way
			side = right
			return
	check(false, "there is an open way out of the yard")


func at(d: float, across := 0.0, up := 0.0) -> Vector3:
	return YARD + fwd * d + side * across + Vector3(0, up, 0)


func bali(crew := 0, from := YARD) -> Player:
	var p := someone(crew, from, BALI, from + Vector3(0, EYE, 0) + fwd * 30.0)
	p.place(from + Vector3(0, 0.02, 0), atan2(-fwd.x, -fwd.z))
	p.safe_until = 0
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	return p


## His vault is over.
func done(p: Player) -> bool:
	return p.kit.phase[U] == Phase.READY


func other(crew: int, where_: Vector3, hero := "gunner") -> Player:
	return someone(crew, where_, Heroes.find(hero), where_ + Vector3(0, 1.6, 0) - fwd * 30.0)


func wall(centre: Vector3, wide := 4.0, high := 4.0, thick := 0.3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Gun.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, thick)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = centre + Vector3(0, high / 2.0, 0)
	body.rotation.y = atan2(-fwd.x, -fwd.z)
	walls.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame


func said(what: String) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what)


func look(p: Player, to: Vector3) -> void:
	aims[p.id] = to


func forth(p: Player, up := 0.0) -> void:
	aims[p.id] = p.eye() + (fwd * cos(up) + Vector3.UP * sin(up)) * 40.0


## Ticks until `done` is true, at most `most`; -1 if it never is.
func until(done: Callable, most := 300) -> int:
	for i in most:
		if done.call():
			return i
		run(1)
	return -1


func whole(p: Player) -> void:
	Session.server.heal(p, 1000)
	p.kit.status.fill(0)
	p.kit.worn.fill(0)


## Ready again, on `from`, looking along the way out of the yard.
func again(p: Player, from := YARD) -> void:
	keys[p.id] = 0
	for slot in 5:
		p.kit.phase[slot] = Phase.READY
		p.kit.left[slot] = 0
	p.kit.memory.fill(0)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	p.place(from + Vector3(0, 0.02, 0), atan2(-fwd.x, -fwd.z))
	whole(p)
	forth(p)
	run(4)
	acted.clear()


func bell_on(owner: Player, at_: Vector3, health := 500) -> RefCounted:
	var t: RefCounted = Session.things.add(owner, Kit.TWO, at_, tick - 20, tick, tick + 900, health)
	run(1)
	return t


## Moda's wall of light.
func light(owner: Player, foot: Vector3) -> RefCounted:
	var t: RefCounted = Session.things.add(owner, Kit.ONE, foot, tick, tick, tick + 900, 500)
	t.extra = roundi(atan2(fwd.x, fwd.z) * 256.0 / TAU) & 255
	run(1)
	return t


func spear(p: Player) -> RefCounted:
	return State.spear_of(p.slot, tick)


func place_of(p: Player) -> int:
	return State.place_of(spear(p)) if spear(p) else -1


## Throws at `to` and waits until the spear is somewhere.
func throw(p: Player, to: Vector3) -> void:
	p.kit.phase[Q] = Phase.READY
	look(p, to)
	run(2)
	tap(p, Command.ABILITY_1)
	until(func() -> bool: return said("stick").size() > 0, 120)
	run(1)


## Vaults, aims at `to` all the way and dives by a click as soon as that counts, or by itself.
func vault(p: Player, to: Vector3, click := false) -> void:
	forth(p, 0.0)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	run(1)
	tap(p, Command.ULTIMATE)
	look(p, to)
	if click:
		until(func() -> bool: return p.global_position.y > YARD.y + 3.2, 80)
		tap(p, Command.FIRE)
	until(func() -> bool: return done(p) or State.stage(p.kit) == Stage.STUCK, 160)
	run(1)


func cards(p: Player, points: Dictionary) -> void:
	var mine := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var list := Cards.list("bali")
	for i in list.size():
		mine[i] = points.get(list[i].key, 0)
	p.kit.mods.own(Items.none(), mine)


func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[BALI]
	check(BALI == Heroes.all().size() - 1 and h.health == 200 and near(h.speed, Tuning.RUN_SPEED * 1.05, 0.001), "last in the list, 200 health, 5% faster than usual")
	check(h.body_height == 1.82 and h.eye == 1.64 and State.LONG == 2.15, "1.82 m tall, eye at 1.64, a spear of 2.15 m")
	check(Thrust.DAMAGE == 55 and State.THRUST_WINDUP == 7 and State.THRUST_EVERY == 36 and State.THRUST_REACH == 3.6 and Thrust.WIDE == 0.3, "Thrust: 55 after 0.12 s, every 0.6 s, 3.6 m, 0.3 m wide")
	check(Leap.DAMAGE == 90 and State.SINK == 11 and Leap.SPEED == 15.0 and State.FLIES == 32 and Leap.WAIT == 8.0 and Leap.POINT == 2.6 and Leap.WIDE == 0.6, "Leap thrust: 90, 0.18 s, 15 m/s for 8 m, 8 s wait, 2.6 m before him, 0.6 m wide")
	check(Vault.HARM == 220 and Vault.NEAR_HARM == 90 and Vault.NEAR == 3.2 and Vault.HIGH == 5.5 and Vault.ON == 4.0 and Vault.REACH == 14.0 and State.DIVES == Vector2(9, 36) and h.abilities[U].cost == 150 * 60, "Vault: 220 and 90 within 3.2 m, 5.5 m up, 4 m on, 14 m, 9 to 36 m/s, 150 s")
	check(Throw.DAMAGE == 40 and Throw.MORE == 0.15 and Throw.OUT == 45 and State.LASTS == 300 and Throw.HOLDS == 24 and Throw.WAIT == 14.0 and h.abilities[Q].cost == 0, "Empty hands: 40, holds 0.4 s, 15% for 5 s, 45 out again, 14 s wait")


func _thrust() -> void:
	var p := bali()
	var foe := other(1, at(3.8))
	var behind := other(1, at(4.6))
	run(3)
	forth(p)
	keys[p.id] = Command.FIRE
	var hits := []
	var before := foe.health
	var start := tick
	for i in 100:
		run(1)
		if foe.health < before:
			hits.append([tick - start, before - foe.health])
			before = foe.health
	keys[p.id] = 0
	check(hits.size() == 3 and hits.all(func(h: Array) -> bool: return h[1] == 55), "each thrust takes 55: %s" % [hits])
	check(hits.size() == 3 and near(hits[0][0], 8, 1) and near(hits[1][0] - hits[0][0], 36, 1), "the first after 0.12 s, then one every 0.6 s")
	check(behind.health == 200, "it goes no further than the first it meets")
	run(60)
	whole(foe)
	foe.place(at(4.25), 0)
	run(20)
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 200, "nothing beyond 3.6 m and their skin (%d)" % foe.health)
	look(p, at(3.2, 0.0, 1.1)) # chest high: at the shoulders a body is round
	foe.place(at(3.2, 0.62), 0)
	run(20)
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 200, "0.62 m beside the line it misses")
	foe.place(at(3.2, 0.5), 0)
	run(20)
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 145, "0.5 m beside the line it hits")
	whole(foe)
	foe.place(at(3.4), 0)
	await wall(at(2.0))
	run(20)
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 200, "a wall stops it")


func _leap() -> void:
	var p := bali()
	run(3)
	forth(p)
	tap(p, Command.ALT)
	var from := p.global_position
	check(p.kit.phase[R] == Phase.WINDUP, "he sinks first")
	var ticks := until(func() -> bool: return p.kit.phase[R] == Phase.WAITING)
	var far := (p.global_position - from).dot(fwd)
	check(near(ticks, 41, 3) and near(far, 8.4, 0.6), "0.18 s and 8 m: %d ticks, %.2f m" % [ticks, far])
	check(near(p.kit.left[R], 480, 2), "then 8 s wait")
	p.kit.reset()
	p.place(YARD + Vector3(0, 0.02, 0), 0)
	var foe := other(1, at(7))
	run(10)
	tap(p, Command.ALT)
	until(func() -> bool: return p.kit.phase[R] == Phase.WAITING)
	check(foe.health == 110, "the first the point meets takes 90 (%d)" % foe.health)
	run(3)
	var gap := (foe.global_position - p.global_position).dot(fwd)
	check(gap > 2.4 and gap < 3.4 and p.grounded and p.velocity.length() < 1.0, "and he stops there on his feet, %.2f m before them" % gap)


func _vault() -> void:
	var p := bali()
	run(3)
	forth(p, deg_to_rad(-30))
	var from := p.global_position
	tap(p, Command.ULTIMATE)
	check(p.kit.phase[U] == Phase.WINDUP, "he plants the spear")
	run(13)
	check(near(p.global_position.distance_to(from), 0.0, 0.05), "0.25 s on the spot")
	run(36)
	check(near(p.global_position.y - from.y, 5.5, 0.15) and near((p.global_position - from).dot(fwd), 4.0, 0.35), "0.6 s later 5.5 m up and 4 m on: %.2f, %.2f" % [p.global_position.y - from.y, (p.global_position - from).dot(fwd)])
	var foe := other(1, at(14))
	var to: Dictionary = p.hero.abilities[U].plan(p, p.yaw, p.pitch)
	check(to.ok, "a place to dive to is found: %s" % [to])
	until(func() -> bool: return State.stage(p.kit) == Stage.STUCK, 60)
	check(not foe.alive, "whoever the spear meets takes 220 (%d)" % foe.health)


func _throw() -> void:
	var p := bali()
	var foe := other(1, at(12))
	run(3)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	look(p, at(12, 0, 1.2))
	tap(p, Command.ABILITY_1)
	check(p.kit.phase[Q] == Phase.WINDUP, "he winds up")
	run(60)
	var t: RefCounted = State.spear_of(p.slot, tick)
	check(foe.health == 200 - Throw.DAMAGE and t and State.place_of(t) == State.Place.PERSON and State.has_spear(foe, tick) == [p], "40, and the spear is in them")
	print("   ", acted)
	Session.server.damage(foe, 50, p.id)
	check(foe.health == 200 - Throw.DAMAGE - 57, "he alone does 15%% more to them (%d)" % foe.health)
	until(func() -> bool: return not State.empty(p.kit), 460)
	check(p.kit.phase[Q] == Phase.WAITING and near(p.kit.left[Q], 840, 2) and State.spear_of(p.slot, tick) == null, "and it comes back to his hand, 14 s wait")
	print("   ", acted)


## What the look, the effects and the sounds read, tick by tick, from what everybody is sent.
func _watch() -> void:
	var p := bali()
	var foe := other(1, at(13), "sunday")
	run(3)
	var seen := State.Watch.new()
	var log := []
	var last := {}
	var follow := func(ticks: int) -> void:
		for i in ticks:
			run(1)
			seen.follow(p, tick)
			for key: String in ["what", "leap", "vault", "empty", "spear"]:
				if last.get(key) != seen.get(key):
					last[key] = seen.get(key)
					log.append([key, seen.get(key)])
			for key: String in ["struck", "leaped", "landed", "cut", "thrown", "sticks", "torn", "gripped", "home"]:
				if seen.get(key):
					log.append([key, seen.hit if key == "landed" else seen.blow if key == "struck" else true])
	follow.call(2)
	log.clear()
	forth(p)
	keys[p.id] = Command.FIRE
	follow.call(9)
	keys[p.id] = 0
	follow.call(40)
	print("   ", log)
	check(log == [["what", "thrust"], ["struck", "thrust"], ["what", ""]], "a thrust")
	log.clear()
	keys[p.id] = Command.ALT
	follow.call(2)
	keys[p.id] = 0
	follow.call(60)
	print("   ", log)
	check(log.filter(func(l: Array) -> bool: return l[0] in ["leaped", "landed"]) == [["leaped", true], ["landed", false]], "a leap that meets nobody")
	p.place(YARD + Vector3(0, 0.02, 0), 0)
	look(p, at(13))
	follow.call(5)
	log.clear()
	keys[p.id] = Command.ULTIMATE
	follow.call(2)
	keys[p.id] = 0
	check(seen.plant != Vector3.INF and near(seen.plant.y, 0, 0.02) and near(seen.plant_way.dot(fwd), 1, 0.001), "the butt is on the ground")
	follow.call(140)
	print("   ", log)
	check(log.filter(func(l: Array) -> bool: return l[0] in ["vault", "landed", "cut"]) == [["vault", "plant"], ["vault", "rise"], ["vault", "top"], ["vault", "dive"], ["vault", "stuck"], ["landed", true], ["vault", ""]], "a vault that meets somebody")
	whole(foe)
	for hand: bool in [false, true]:
		p.place(YARD + Vector3(0, 0.02, 0), 0)
		foe.place(at(12), 0)
		p.kit.phase[Q] = Phase.READY
		look(p, at(12, 0, 1.2))
		follow.call(5)
		log.clear()
		keys[p.id] = Command.ABILITY_1
		follow.call(2)
		keys[p.id] = 0
		follow.call(60)
		check(seen.spear == State.Spear.PERSON and seen.spear_in == foe and near(seen.spear_left, 4.7, 0.1), "in them for %.1f s more" % seen.spear_left)
		if hand:
			p.place(at(9.5), 0)
			look(p, foe.global_position + Vector3(0, 1.1, 0))
			run(3)
			keys[p.id] = Command.ABILITY_1
		follow.call(400)
		keys[p.id] = 0
		print("   ", log)
		var after := log.filter(func(l: Array) -> bool: return l[0] in ["spear", "thrown", "sticks", "torn", "gripped", "home"])
		var S := State.Spear
		check(after == [["spear", S.AIR], ["thrown", true], ["spear", S.PERSON], ["sticks", true]] + ([["spear", S.GRIP], ["gripped", true]] if hand else [["spear", S.CORD], ["torn", true]]) + [["spear", S.HAND], ["home", true]], "the spear goes and comes back %s" % ("by hand" if hand else "on the cord"))
		whole(foe)
	for script: String in ["res://heroes/bali_look.gd", "res://abilities/bali_view.gd"]:
		check(load(script).can_instantiate(), script)


## What stops a thrust, as it stops other blows.
func _stops() -> void:
	var p := bali()
	var foe := other(1, at(3.4))
	var owner := other(1, at(2, 12), "sunday")
	var moda := other(1, at(4, 12), "moda")
	run(3)
	forth(p)
	var bell := bell_on(owner, at(3.6))
	tap(p, Command.FIRE)
	run(40)
	check(foe.health == 200 and bell.health == 445, "a bell stops it and takes the 55 (%d)" % bell.health)
	Session.things.all.clear()
	var screen := light(moda, at(2.0))
	tap(p, Command.FIRE)
	run(40)
	check(foe.health == 200 and screen.health == 445, "so does the wall of the other crew (%d)" % screen.health)
	Session.things.all.clear()
	var mine := other(0, at(2, -12), "moda")
	light(mine, at(2.0))
	tap(p, Command.FIRE)
	run(40)
	check(foe.health == 145, "not one of his own crew")
	Session.things.all.clear()
	whole(foe)
	foe.safe_until = tick + 100
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 200, "nobody protected is hurt")
	foe.safe_until = 0
	var mate := other(0, at(2.0))
	run(80)
	tap(p, Command.FIRE)
	run(30)
	check(mate.health == 200 and foe.health == 145, "it goes past a friend")
	# Anka's magnet does not catch a blow
	fresh()
	p = bali()
	var anka := other(1, at(3.6), "anka")
	run(3)
	forth(p)
	keys[anka.id] = Command.ALT
	run(30)
	acted.clear()
	tap(p, Command.FIRE)
	run(20)
	check(anka.kit.phase[R] == Phase.ACTIVE and anka.health == 450 - 55, "her magnet does not catch it (%d)" % anka.health)
	# the cart
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var cart: Vector3 = game.rules.cart_pos
	p = someone(0, cart + Vector3(0, 0, 3.0), BALI)
	foe = other(1, cart + Vector3(0, 0, -1.9))
	look(p, cart + Vector3(0, 0.8, 0))
	run(3)
	tap(p, Command.FIRE)
	run(20)
	check(said("thrust").size() == 1 and said("thrust")[0].met == "cart" and foe.health == 200, "the cart stops it: %s" % [said("thrust")])


func _leaped() -> void:
	var p := bali()
	run(3)
	# up at most 25 degrees, never down
	forth(p, deg_to_rad(70))
	var from := p.global_position
	var top := 0.0
	tap(p, Command.ALT)
	for i in 45:
		run(1)
		top = maxf(top, p.global_position.y - from.y)
	check(near(top, 8.0 * sin(deg_to_rad(25)), 0.4), "looking up 70 degrees he goes up 25 (%.2f m high)" % top)
	run(60)
	again(p)
	forth(p, deg_to_rad(-60))
	run(2)
	tap(p, Command.ALT)
	run(44)
	check(near((p.global_position - YARD).dot(fwd), 8.4, 0.7) and absf(p.global_position.y) < 0.1, "looking down he keeps to the ground")
	# in the air as well
	again(p)
	keys[p.id] = Command.JUMP
	run(12)
	keys[p.id] = 0
	check(not p.grounded, "(in the air)")
	forth(p, 0.0)
	tap(p, Command.ALT)
	run(20)
	check(p.kit.phase[R] == Phase.ACTIVE and p.kit.memory[State.FLAGS] & State.LEAPING != 0, "it works in the air as well")
	run(60)
	# held
	again(p)
	p.kit.affect(Kit.HELD, 40)
	run(1)
	tap(p, Command.ALT)
	run(5)
	check(p.kit.phase[R] == Phase.READY, "held: not possible")
	# a wall
	again(p)
	await wall(at(5.0), 6.0)
	tap(p, Command.ALT)
	run(60)
	check(p.kit.phase[R] == Phase.WAITING and (p.global_position - YARD).dot(fwd) < 4.7, "a wall stops him (%.2f m)" % (p.global_position - YARD).dot(fwd))
	var foe := other(1, at(5.9))
	again(p)
	tap(p, Command.ALT)
	run(60)
	check(foe.health == 200, "and he hurts nobody behind it")
	# whom it meets: the first, 0.6 m wide, one only
	fresh()
	p = bali()
	var one := other(1, at(6.0, 0.6))
	var two := other(1, at(6.9))
	run(3)
	forth(p)
	tap(p, Command.ALT)
	run(60)
	check(one.health == 110 and two.health == 200, "the first of two, though 0.6 m to the side (%d, %d)" % [one.health, two.health])
	fresh()
	p = bali()
	one = other(1, at(6.0, 1.0))
	run(3)
	forth(p)
	tap(p, Command.ALT)
	run(60)
	check(one.health == 200, "1 m to the side it goes past them")
	# bells and walls of the other crew
	fresh()
	p = bali()
	var sunday := other(1, at(2, 14), "sunday")
	run(3)
	forth(p)
	var bell := bell_on(sunday, at(7.5))
	tap(p, Command.ALT)
	run(60)
	check(bell.health == 410 and (p.global_position - YARD).dot(fwd) < 5.0, "a bell stops him and takes the 90 (%d, %.1f m)" % [bell.health, (p.global_position - YARD).dot(fwd)])
	# stunned in the air
	again(p)
	Session.things.all.clear()
	tap(p, Command.ALT)
	run(20)
	p.kit.affect(Kit.SILENCE, 40)
	run(2)
	var there := p.global_position
	run(30)
	check(p.kit.phase[R] == Phase.WAITING and p.global_position.distance_to(there) < 0.4, "stunned in it he drops where he is")


func _dive() -> void:
	var p := bali()
	var foe := other(1, at(11), "sunday")
	var beside := other(1, at(11, 2.9))
	var out := other(1, at(11, 4.2))
	run(3)
	vault(p, foe.global_position + Vector3(0, 0.4, 0))
	run(2)
	check(foe.health == 180 and beside.health == 110 and out.health == 200, "220 to the one, 90 to others within 3.2 m, nothing beyond (%d, %d, %d)" % [foe.health, beside.health, out.health])
	check(done(p) and p.kit.charge < 700, "on a hit he is free at once; the charge is used (%d)" % p.kit.charge)
	check(said("dive").size() == 1 and (said("dive")[0].at as Vector3).distance_to(foe.global_position) < 1.0, "it came down where he looked")
	check(p.health == 200, "no falling harm")
	# a dive that meets nobody
	fresh()
	p = bali()
	beside = other(1, at(11, 1.9))
	run(3)
	vault(p, at(11, 0, 0.1))
	run(2)
	check(beside.health == 110 and State.stage(p.kit) == Stage.STUCK, "somebody 1.9 m off takes 90, and the point is stuck (%d)" % beside.health)
	var there := p.global_position
	keys[p.id] = Command.FORWARD | Command.JUMP | Command.FIRE
	look(p, p.eye() + side * 20.0)
	acted.clear()
	var moved := [0.0]
	var stuck := until(func() -> bool:
		if done(p):
			return true
		moved[0] = maxf(moved[0], p.global_position.distance_to(there))
		return false, 60)
	check(near(stuck, 24, 4) and moved[0] < 0.05 and said("thrust").is_empty(), "0.45 s in which he can only turn (%d more ticks)" % stuck)
	check(absf(wrapf(p.yaw - atan2(-side.x, -side.z), -PI, PI)) < 0.05, "and he did turn")
	keys[p.id] = 0
	# by click above 3 m
	fresh()
	p = bali()
	foe = other(1, at(8), "sunday")
	run(3)
	forth(p)
	run(1)
	tap(p, Command.ULTIMATE)
	look(p, foe.global_position + Vector3(0, 0.4, 0))
	run(18) # low yet
	var low := p.global_position.y
	tap(p, Command.FIRE)
	check(low < 3.0 and State.stage(p.kit) == Stage.RISE, "a click at %.1f m does nothing yet" % low)
	var at_dive := [0.0]
	until(func() -> bool:
		if State.stage(p.kit) == Stage.RISE:
			at_dive[0] = p.global_position.y
		return State.stage(p.kit) == Stage.TOP, 60)
	check(at_dive[0] >= 2.7 and at_dive[0] < 3.6, "but counts as soon as he is above 3 m (%.2f)" % at_dive[0])
	var tips := until(func() -> bool: return State.stage(p.kit) == Stage.DIVE, 60)
	check(tips > 2 and tips < 10, "he slows and tips over (%d ticks)" % tips)
	var speeds := []
	for i in 60:
		var was := p.global_position
		run(1)
		if State.stage(p.kit) != Stage.DIVE:
			break
		speeds.append(p.global_position.distance_to(was) * 60.0)
	check(speeds.size() > 8 and speeds[0] < 16.0 and near(speeds[7], 28.0, 1.5) and range(1, speeds.size()).all(func(i: int) -> bool: return speeds[i] > speeds[i - 1] - 0.05), "falls faster and faster: %s" % [speeds.map(func(x: float) -> int: return roundi(x))])
	check(foe.health == 180, "and it hurts as much (%d)" % foe.health)
	# by itself
	fresh()
	p = bali()
	run(3)
	forth(p, deg_to_rad(-35))
	tap(p, Command.ULTIMATE)
	until(func() -> bool: return State.stage(p.kit) == Stage.TOP, 90)
	var waits := until(func() -> bool: return State.stage(p.kit) == Stage.DIVE, 90)
	check(near(waits, 21, 2), "by itself 0.35 s after the top (%d ticks)" % waits)
	# steering, and he cannot turn round
	fresh()
	p = bali()
	run(3)
	forth(p)
	run(1)
	tap(p, Command.ULTIMATE)
	keys[p.id] = Command.RIGHT
	run(50)
	check(near((p.global_position - YARD).dot(side), 1.8, 0.45), "he steers 3 m/s (%.2f m in 0.6 s)" % (p.global_position - YARD).dot(side))
	keys[p.id] = 0
	look(p, YARD - fwd * 6.0)
	until(func() -> bool: return State.stage(p.kit) == Stage.STUCK or p.grounded, 90)
	var ahead: float = (p.global_position - YARD).dot(fwd)
	check(ahead > 3.0, "aimed behind him he does not come down behind him (%.1f m on)" % ahead)
	# far
	fresh()
	p = bali()
	run(3)
	vault(p, at(40, 0, 0))
	var from: Vector3 = said("dive")[0].from if said("dive") else Vector3.ZERO
	check(said("dive").size() == 1 and from.distance_to(said("dive")[0].at) <= 14.01 and from.distance_to(said("dive")[0].at) > 12.0, "14 m at most (%.1f)" % (from.distance_to(said("dive")[0].at) if said("dive") else -1.0))
	# the mark is there for others from the dive on
	fresh()
	p = bali()
	run(3)
	forth(p, deg_to_rad(-30))
	tap(p, Command.ULTIMATE)
	var marks := func() -> Array: return Session.things.all.filter(func(t: RefCounted) -> bool: return t.owner == p.slot and t.extra >> 14 == State.KIND_DIVE and t.gone > tick)
	run(40)
	check(marks.call().is_empty(), "no mark on the ground while he rises")
	until(func() -> bool: return State.stage(p.kit) == Stage.DIVE, 90)
	run(1)
	check(marks.call().size() == 1 and marks.call()[0].lands > tick, "but from the moment he dives")
	# he can be shot
	fresh()
	p = bali()
	foe = other(1, at(16))
	run(3)
	tap(p, Command.ULTIMATE)
	keys[foe.id] = Command.FIRE
	for i in 60:
		look(foe, p.global_position + Vector3(0, 1.0, 0))
		run(1)
	check(p.health < 200, "he can be shot up there (%d)" % p.health)


## Under ceilings, in front of walls, over the cart, on roofs.
func _roofs() -> void:
	var usual := [fwd, side]
	await _over_things()
	fwd = usual[0]
	side = usual[1]


func _shut() -> void:
	var usual := [fwd, side]
	_at_doors()
	fwd = usual[0]
	side = usual[1]


func _over_things() -> void:
	var p := bali()
	# a ceiling at 3.4 m: too low
	var lid := func(up: float) -> void:
		await wall(at(3.0, 0, up), 12.0, 0.3, 12.0)
	await lid.call(3.4)
	run(3)
	tap(p, Command.ULTIMATE)
	run(3)
	check(p.kit.phase[U] == Phase.READY, "no room over his head: not possible")
	var a: RefCounted = p.hero.abilities[U]
	check(a.why_not(p) == "NO ROOM", "and it says so")
	fresh()
	p = bali()
	await lid.call(6.0)
	run(3)
	forth(p, deg_to_rad(-25))
	tap(p, Command.ULTIMATE)
	var top := 0.0
	for i in 140:
		run(1)
		top = maxf(top, p.global_position.y)
	check(top > 3.5 and top <= 4.25 and p.grounded and done(p), "under a ceiling at 6 m he gets less high (%.2f) and still comes down" % top)
	# a wall in front
	fresh()
	p = bali()
	await wall(at(2.2), 10.0, 8.0)
	run(3)
	forth(p, deg_to_rad(-20))
	tap(p, Command.ULTIMATE)
	run(170)
	check(p.grounded and (p.global_position - YARD).dot(fwd) < 1.95, "a wall in front of him: up along it and down before it (%.2f)" % (p.global_position - YARD).dot(fwd))
	# a wall he can get over
	fresh()
	p = bali()
	var foe := other(1, at(9))
	await wall(at(3.6), 10.0, 2.6)
	run(3)
	vault(p, foe.global_position + Vector3(0, 0.4, 0))
	run(2)
	check(not foe.alive, "over a wall of 2.6 m onto somebody behind it (%d)" % foe.health)
	# a pillar he may not stand on
	fresh()
	p = bali()
	await wall(at(9), 4.0, 4.9, 4.0)
	run(3)
	vault(p, at(9, 0, 5.0))
	run(80)
	check(p.global_position.y < 0.2, "never on top of something nobody gets onto (%.2f)" % p.global_position.y)
	# the cart
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var cart: Vector3 = game.rules.cart_pos
	for way: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		fwd = -way
		side = fwd.cross(Vector3.UP)
		p = bali(0, cart + way * 7.0)
		run(3)
		if not p.grounded or p.global_position.y > cart.y + 0.3:
			continue
		vault(p, cart + Vector3(0, 0.8, 0))
		run(60)
		check(not game.rules.cart_pos.distance_to(p.global_position) < 0.9 and p.grounded and p.global_position.y < cart.y + 0.6, "aimed at the cart he comes down beside it (%.1f m off, %.2f up)" % [cart.distance_to(p.global_position), p.global_position.y - cart.y])
	# the city: from many places, in many ways, never higher than somebody can walk
	var high := 0.0
	var wrong := []
	var tried := 0
	var stands: PackedVector3Array = game.bots.nav.stands
	for i in 80:
		var spot := stands[i * stands.size() / 80]
		if MapData.kept(spot) or absf(spot.x) > 67.0 and absf(spot.z) > 12.0: # those lie outside the walls
			continue
		for turn in 3:
			fresh()
			fwd = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 3.0 + i)
			side = fwd.cross(Vector3.UP)
			p = bali(0, spot)
			run(3)
			forth(p, deg_to_rad(-10.0 - turn * 12.0))
			tap(p, Command.ULTIMATE)
			if p.kit.phase[U] != Phase.WINDUP:
				continue
			keys[p.id] = Command.FORWARD
			until(func() -> bool: return done(p), 150)
			keys[p.id] = 0
			run(50)
			until(func() -> bool: return p.grounded, 30)
			tried += 1
			if p.grounded:
				high = maxf(high, p.global_position.y)
			if not p.alive or not p.grounded or p.global_position.y > Vault.CITY_TOP + 0.05 or MapData.kept(p.global_position) or not MapData.BOUNDS.grow(0.1).has_point(p.global_position + Vector3(0, 0.6, 0)):
				wrong.append([spot, turn, p.global_position, p.grounded, p.kit.phase[U]])
	check(tried > 60 and wrong.is_empty(), "%d vaults all over the city: down on their feet, never higher than %.1f m %s" % [tried, high, wrong.slice(0, 4)])
	wrong.clear()
	tried = 0
	for i in 80:
		var spot := stands[i * stands.size() / 80]
		if MapData.kept(spot) or spot.y < 1.0 and i % 4 or absf(spot.x) > 67.0 and absf(spot.z) > 12.0:
			continue
		for turn in 8:
			fresh()
			fwd = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			p = bali(0, spot)
			run(3)
			forth(p, deg_to_rad(40))
			keys[p.id] = Command.JUMP
			run(22)
			tap(p, Command.ALT)
			keys[p.id] = 0
			run(120)
			tried += 1
			if not p.alive or not p.grounded or p.global_position.y > Vault.CITY_TOP + 0.05 or MapData.kept(p.global_position):
				wrong.append([spot, turn, p.global_position, p.grounded])
	check(tried > 100 and wrong.is_empty(), "%d leaps at the top of a jump: the same %s" % [tried, wrong.slice(0, 4)])


## Stopped in the plant and up there.
func _cut() -> void:
	var p := bali()
	run(3)
	for kind: int in [Kit.SILENCE, Kit.HELD]:
		again(p)
		tap(p, Command.ULTIMATE)
		run(4)
		p.kit.affect(kind, 40)
		run(16)
		check(done(p) and near(p.kit.charge, p.hero.charge / 2.0, 100) and p.global_position.y < 0.1, "%s in the plant: it stops, half the charge is left (%d)" % ["held" if kind == Kit.HELD else "stunned", p.kit.charge])
		run(60)
	again(p)
	p.kit.affect(Kit.HELD, 30)
	run(1)
	tap(p, Command.ULTIMATE)
	check(p.kit.phase[U] == Phase.READY, "held: not possible")
	run(60)
	again(p)
	keys[p.id] = Command.JUMP
	run(8)
	keys[p.id] = Command.ULTIMATE
	run(1)
	check(p.kit.phase[U] != Phase.WINDUP, "nor in the air")
	keys[p.id] = 0
	run(60)
	again(p)
	forth(p, deg_to_rad(-20))
	tap(p, Command.ULTIMATE)
	run(40)
	var up := p.global_position
	keys[p.id] = Command.FORWARD | Command.ALT
	p.kit.affect(Kit.SILENCE, 20)
	run(2)
	check(done(p) and near(p.kit.charge, p.hero.charge / 2.0, 100), "stunned up there: it is over, half the charge is left (%d)" % p.kit.charge)
	until(func() -> bool: return p.grounded, 120)
	check(Vector2(p.global_position.x - up.x, p.global_position.z - up.z).length() < 0.7, "and he falls straight down (%.2f m)" % Vector2(p.global_position.x - up.x, p.global_position.z - up.z).length())
	check(p.health == 200, "unhurt by that")
	keys[p.id] = 0
	run(30)
	again(p)
	tap(p, Command.ULTIMATE)
	run(40)
	Session.server.damage(p, 5000)
	run(2)
	check(not Session.things.all.any(func(t: RefCounted) -> bool: return t.owner == p.slot and t.gone > tick), "his death leaves nothing standing")
	# a closed way is no way for a dive that has begun
	fresh()
	p = bali()
	var sunday := other(1, at(11, 6), "sunday")
	run(3)
	forth(p)
	var bell := bell_on(sunday, at(11))
	vault(p, at(11, 0, 0.3))
	run(40)
	check(p.global_position.distance_to(bell.pos) > 1.5 and p.grounded, "he does not dive into a bell (%.1f m off)" % p.global_position.distance_to(bell.pos))


## Never into a base or a room of the other crew, nor through a closed door.
func _at_doors() -> void:
	var tried := 0
	var wrong := []
	var doors: Array = MapData.barriers().duplicate()
	doors.append_array(MapData.doors())
	for d: Dictionary in doors:
		var out: Vector3 = -d.pose.basis.z
		for far: float in [3.0, 6.5]:
			var down := Ground.ray(get_world_3d().direct_space_state, d.pose.origin + out * far + Vector3(0, 1.0, 0), d.pose.origin + out * far - Vector3(0, 4, 0))
			if not down or MapData.kept(down.position):
				continue
			for crew in 2:
				for what: int in [Command.ALT, Command.ULTIMATE]:
					fresh()
					fwd = -out
					side = fwd.cross(Vector3.UP)
					var p := bali(crew, down.position)
					run(3)
					if MapData.kept(p.global_position):
						continue
					forth(p, 0.0 if what == Command.ALT else deg_to_rad(-15))
					tap(p, what)
					if p.kit.phase[U] == Phase.WINDUP:
						keys[p.id] = Command.FORWARD
						until(func() -> bool: return done(p), 150)
						keys[p.id] = 0
					run(45)
					tried += 1
					if MapData.kept(p.global_position) and MapData.room_of(1 - crew, p.global_position) < 0 and MapData.base_of(p.global_position) != crew \
							or MapData.room_of(crew, p.global_position) >= 0 or MapData.base_of(p.global_position) == 1 - crew or not p.alive:
						wrong.append([d.pose.origin, far, crew, what, p.global_position])
	check(tried > 12 and wrong.is_empty(), "%d leaps and vaults at gates and doors: never through %s" % [tried, wrong.slice(0, 3)])


func _fists() -> void:
	var p := bali()
	var foe := other(1, at(2.6), "sunday")
	run(3)
	throw(p, at(20, 9, 0.0))
	until(func() -> bool: return p.kit.phase[Q] == Phase.ACTIVE and place_of(p) == Place.WORLD)
	forth(p)
	run(25)
	acted.clear()
	keys[p.id] = Command.FIRE
	var hits := []
	var before := foe.health
	var from := foe.global_position
	for i in 90:
		run(1)
		if foe.health < before:
			hits.append([tick, before - foe.health])
			before = foe.health
			if hits.size() == 3:
				break
	keys[p.id] = 0
	check(hits.map(func(h: Array) -> int: return h[1]) == [35, 35, 55], "right 35, left 35, kick 55: %s" % [hits])
	check(hits.size() == 3 and near(hits[1][0] - hits[0][0], 20, 1) and near(hits[2][0] - hits[1][0], 20, 1), "0.34 s apart")
	check(said("right").size() == 1 and said("left").size() == 1 and said("kick").size() == 1, "in that order")
	run(25)
	check((foe.global_position - from).dot(fwd) > 1.4, "the kick pushes back (%.2f m)" % (foe.global_position - from).dot(fwd))
	run(40)
	foe.place(at(2.6), 0)
	acted.clear()
	tap(p, Command.FIRE)
	run(20)
	tap(p, Command.FIRE)
	run(70) # more than 0.9 s
	tap(p, Command.FIRE)
	run(20)
	check(said("right").size() == 2 and said("left").size() == 1 and said("kick").is_empty(), "after 0.9 s he begins anew: %s" % [acted.map(func(a: Dictionary) -> String: return a.ability)])
	# reach
	fresh()
	p = bali()
	foe = other(1, at(3.0))
	run(3)
	throw(p, at(20, 9, 0.0))
	forth(p)
	run(3)
	tap(p, Command.FIRE)
	run(12)
	check(foe.health == 200, "2.2 m: not somebody at 3.0")
	foe.place(at(2.5, 0.0), 0)
	run(20)
	tap(p, Command.FIRE)
	run(12)
	check(foe.health == 165, "but at 2.5, skin and all (%d)" % foe.health)
	# the flying kick
	fresh()
	p = bali()
	foe = other(1, at(6.5))
	run(3)
	p.kit.phase[R] = Phase.WAITING
	p.kit.left[R] = 300
	throw(p, at(20, 9, 0.0))
	check(p.kit.phase[R] == Phase.READY, "with the throw the leap is there again")
	forth(p)
	run(2)
	acted.clear()
	tap(p, Command.ALT)
	run(45)
	check(foe.health == 150 and said("leap_hit").size() == 1 and said("leap_hit")[0].kick, "as a flying kick it takes 50 (%d)" % foe.health)
	check((foe.global_position - at(6.5)).dot(fwd) > 1.4, "and pushes (%.2f m)" % (foe.global_position - at(6.5)).dot(fwd))
	check(near(p.hero.speed * p.kit.speed(), p.hero.speed * 1.1, 0.01), "he walks 10%% faster (%.3f)" % p.kit.speed())
	tap(p, Command.ULTIMATE)
	run(2)
	check(p.kit.phase[U] == Phase.READY and p.hero.abilities[U].why_not(p) == "NO SPEAR", "no vault without the spear")


func _back() -> void:
	# by hand out of somebody
	var p := bali()
	var foe := other(1, at(8), "sunday")
	run(3)
	throw(p, at(8, 0, 1.2))
	check(foe.health == foe.hero.health - Throw.DAMAGE and foe.kit.status[Kit.HELD] > 18, "40, and they are pinned (%d ticks more)" % foe.kit.status[Kit.HELD])
	var was := foe.global_position
	keys[foe.id] = Command.RIGHT
	run(18)
	check(foe.global_position.distance_to(was) < 0.05, "where they stand")
	run(12)
	check(foe.global_position.distance_to(was) > 0.05, "for 0.4 s")
	keys[foe.id] = 0
	tap(p, Command.ABILITY_1)
	run(3)
	check(p.kit.phase[Q] == Phase.ACTIVE, "too far off to take it back")
	p.place(foe.global_position - fwd * 2.9, p.yaw)
	look(p, foe.global_position + Vector3(0, 1.1, 0))
	run(25)
	check(p.hero.abilities[Q].face(p).get("title") == "Take back", "beside them the key shows it")
	var before := foe.health
	tap(p, Command.ABILITY_1)
	var took := until(func() -> bool: return foe.health < before, 60)
	check(before - foe.health == int(Throw.OUT * 1.15) and near(took, 14, 2), "45 and the 15%%: %d, after 0.25 s (%d ticks)" % [before - foe.health, took])
	run(2)
	check(p.kit.phase[Q] == Phase.WAITING and not State.empty(p.kit) and spear(p) == null, "and his hands are full")
	# out of a wall
	fresh()
	p = bali()
	foe = other(1, at(4.0, 1.5))
	await wall(at(4.6), 3.0)
	run(3)
	throw(p, at(4.6, 0, 1.4))
	check(place_of(p) == Place.WORLD and near((spear(p).pos - YARD).dot(fwd), 4.45, 0.2), "it stands in the wall")
	run(100)
	check(spear(p) != null, "and stays there")
	p.place(at(2.0), p.yaw)
	run(3)
	before = foe.health
	tap(p, Command.ABILITY_1)
	run(18)
	check(not State.empty(p.kit) and foe.health == before and said("grip").size() == 1, "taken out of a wall for nothing")
	# not through a wall
	fresh()
	p = bali()
	foe = other(1, at(8), "sunday")
	run(3)
	throw(p, at(8, 0, 1.2))
	p.place(at(5.6), p.yaw)
	await wall(at(6.8), 5.0)
	run(20)
	tap(p, Command.ABILITY_1)
	run(3)
	check(p.kit.phase[Q] == Phase.ACTIVE, "not through a wall")
	# by the cord at the end
	before = foe.health
	var ends := until(func() -> bool: return p.kit.phase[Q] == Phase.RECOVER, 420)
	check(ends > 0 and said("cord").size() == 1, "at the end he tears it back on the cord")
	var home := until(func() -> bool: return not State.empty(p.kit), 60)
	check(near(home, 21, 2) and foe.health >= before, "in 0.35 s, for no damage (%d ticks)" % home)


## 15% more, from him alone and only while it is in them.
func _away() -> void:
	var p := bali()
	var foe := other(1, at(10), "sunday")
	var mate := other(0, at(3, 5))
	run(3)
	var hurt := func(q: Player, n: int, by: Player) -> int:
		var was: int = q.health
		Session.server.damage(q, n, by.id)
		return was - q.health
	check(hurt.call(foe, 50, p) == 50, "before it 50 are 50")
	throw(p, at(10, 0, 1.2))
	check(hurt.call(foe, 50, p) == 57 and hurt.call(foe, 50, mate) == 50, "with it 57 from him, 50 from others")
	var second := other(1, at(12, 3))
	check(hurt.call(second, 50, p) == 50, "and nobody else takes more")
	var began := tick
	until(func() -> bool: return p.kit.phase[Q] != Phase.ACTIVE, 420)
	check(near(tick - began, 300, 6), "for 5 s (%d ticks)" % (tick - began))
	run(30)
	whole(foe)
	check(hurt.call(foe, 50, p) == 50, "out again: 50")
	# who takes it out of the air
	fresh()
	p = bali()
	foe = other(1, at(14))
	var sunday := other(1, at(3, 12), "sunday")
	run(3)
	var bell := bell_on(sunday, at(8))
	throw(p, at(14, 0, 1.2))
	check(said("stick")[0].met == "bell" and bell.health == 500 - Throw.DAMAGE and foe.health == 200 and place_of(p) == Place.WORLD, "a bell takes it, and it stays there (%d)" % bell.health)
	bell.health = 1
	Session.server.hurt_thing(bell, 100, p)
	run(20)
	check(spear(p).pos.y < 0.1, "the bell breaks: it falls to the floor (%.2f)" % spear(p).pos.y)
	fresh()
	p = bali()
	foe = other(1, at(14))
	var moda := other(1, at(3, 12), "moda")
	run(3)
	var screen := light(moda, at(8))
	throw(p, at(14, 0, 1.2))
	check(said("stick")[0].met == "screen" and screen.health == 500 - Throw.DAMAGE and foe.health == 200, "so does Moda's wall (%d)" % screen.health)
	fresh()
	p = bali()
	var anka := other(1, at(12), "anka")
	run(3)
	keys[anka.id] = Command.ALT
	run(30)
	throw(p, at(12, 0, 1.2))
	check(said("stick")[0].met == "player" and anka.health == 450 - Throw.DAMAGE, "it goes past Anka's magnet, which takes what a left click sends (%d)" % anka.health)
	fresh()
	p = bali()
	sunday = other(1, at(11), "sunday")
	foe = other(1, at(13))
	run(3)
	tap(sunday, Command.ABILITY_1)
	run(34)
	throw(p, at(13, 0, 1.2))
	check(said("stick")[0].met == "ring" and sunday.health == sunday.hero.health and spear(p).pos.y < 0.1, "a Ring lets it fall")
	# the cart carries it along
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	var pusher := other(0, game.rules.cart_pos + Vector3(0, 0, 2.6))
	run(3, true)
	var cart: Vector3 = game.rules.cart_pos
	p = someone(0, cart + Vector3(0, 0, 6.0), BALI)
	run(2, true)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	look(p, cart + Vector3(0, 0.9, 0))
	pusher.place(cart + Vector3(1.0, 0.05, 2.6), 0)
	run(2, true)
	keys[p.id] = Command.ABILITY_1
	run(2, true)
	keys[p.id] = 0
	for i in 60:
		look(p, game.rules.cart_pos + Vector3(0, 0.9, 0))
		run(1, true)
	check(said("stick").size() == 1 and said("stick")[0].met == "cart" and place_of(p) == Place.CART, "the cart takes it: %s" % [said("stick")])
	if place_of(p) == Place.CART:
		var pose: Transform3D = Session.cart.at(tick)
		var spot: Vector3 = pose * spear(p).pos
		for i in 120:
			pusher.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
			run(1, true)
		var then: Vector3 = Session.cart.at(tick) * spear(p).pos
		check(then.distance_to(spot) > 0.8 and near(then.distance_to(spot), Session.cart.at(tick).origin.distance_to(pose.origin), 0.5), "and it rides along (%.1f m)" % then.distance_to(spot))


## What ends it.
func _ends() -> void:
	var begin := func() -> Array:
		fresh()
		var p := bali()
		var foe := other(1, at(8), "sunday")
		run(3)
		throw(p, at(8, 0, 1.2))
		return [p, foe]
	var both: Array = begin.call()
	Session.server.damage(both[1], 5000, both[0].id)
	run(3)
	check(place_of(both[0]) == Place.WORLD or place_of(both[0]) == Place.CORD, "they die: it comes loose")
	var home := until(func() -> bool: return not State.empty(both[0].kit), 80)
	check(home > 0 and home < 50, "and he tears it back: 0.4 s in which it lies there, then the cord (%d ticks)" % home)
	both = begin.call()
	Session._drop(both[1].id)
	await get_tree().process_frame
	home = until(func() -> bool: return not State.empty(both[0].kit), 80)
	check(home > 0 and home < 50, "they leave: the same (%d)" % home)
	both = begin.call()
	Session.set_hero(both[1], 0)
	home = until(func() -> bool: return not State.empty(both[0].kit), 80)
	check(home > 0 and home < 50, "they become somebody else: the same (%d)" % home)
	for what: String in ["dies", "becomes somebody else", "leaves"]:
		both = begin.call()
		var p: Player = both[0]
		var slot := p.slot
		match what:
			"dies": Session.server.damage(p, 5000, both[1].id)
			"leaves": Session._drop(p.id)
			_: Session.set_hero(p, 0)
		await get_tree().process_frame
		run(4)
		check(not Session.things.all.any(func(t: RefCounted) -> bool: return t.owner == slot and t.gone > tick), "he %s: the spear is gone" % what)
		var friend := other(0, at(3, 3))
		var was: int = both[1].health
		Session.server.damage(both[1], 50, friend.id)
		check(was - both[1].health == 50, "and nobody does more")
	both = begin.call()
	Session.things.clear(-1, tick) # as Game does it before a round
	both[0].kit.reset()
	run(5)
	check(spear(both[0]) == null and not State.empty(both[0].kit), "a new round: he has it in his hand")
	# he dies while it flies, and it hurts nobody
	fresh()
	var p := bali()
	var foe := other(1, at(28))
	run(3)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	look(p, at(28, 0, 2.0))
	tap(p, Command.ABILITY_1)
	until(func() -> bool: return said("throw").size() > 0, 60)
	run(4)
	Session.server.damage(p, 5000, foe.id)
	run(60)
	check(foe.health == 200, "he falls while it flies: nothing comes of it")
	# stopped while he winds up
	fresh()
	p = bali()
	run(3)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	tap(p, Command.ABILITY_1)
	run(10)
	p.kit.affect(Kit.SILENCE, 30)
	run(2)
	check(p.kit.phase[Q] == Phase.WAITING and not State.empty(p.kit) and spear(p) == null, "stunned while he winds up: he waits, the spear is not lost")


## Two of them do not mix.
func _two() -> void:
	var a := bali(0)
	var b := bali(1, at(16))
	var foe := other(1, at(8, 0.0), "sunday")
	var mine := other(0, at(12, 0.0), "sunday")
	run(3)
	throw(a, at(8, 0, 1.2))
	acted.clear()
	throw(b, at(12, 0, 1.2))
	check(State.has_spear(foe, tick) == [a] and State.has_spear(mine, tick) == [b], "each in his own")
	var n := func(q: Player, by: Player) -> int:
		var was: int = q.health
		Session.server.damage(q, 50, by.id)
		return was - q.health
	check(n.call(foe, a) == 57 and n.call(mine, b) == 57, "each does 15% more there")
	var c := bali(0, at(0, 6))
	check(n.call(foe, c) == 50, "a third does not")
	b.place(at(6.0), 0)
	look(b, foe.global_position + Vector3(0, 1.1, 0))
	run(20)
	tap(b, Command.ABILITY_1)
	run(20)
	check(State.has_spear(foe, tick) == [a] and State.empty(b.kit), "nor can one take the other's")
	Session.server.damage(a, 5000, b.id)
	run(3)
	check(State.has_spear(foe, tick).is_empty() and State.has_spear(mine, tick) == [b], "one falls: the other's stays")
	# their thrusts at the same time
	fresh()
	a = bali(0)
	b = bali(1, at(3.4))
	look(b, at(0, 0, 1.6))
	run(3)
	forth(a)
	run(1)
	keys[a.id] = Command.FIRE
	keys[b.id] = Command.FIRE
	run(12)
	check(a.health == 145 and b.health == 145, "both thrust: both are hit")


## The same commands on another copy give the same.
func _mirror() -> void:
	var p := bali()
	run(3)
	p.kit.charge = p.kit.mods.charge_full(p.hero)
	var start: Array = p.save()
	var commands: Array = []
	for i in 620:
		var c := Command.new()
		c.tick = tick + 1 + i
		c.view = c.tick - 1.0
		c.yaw = atan2(-fwd.x, -fwd.z) + sin(i * 0.05) * 0.4
		c.pitch = -0.4
		c.buttons = Command.FORWARD
		if i < 60: c.buttons |= Command.FIRE
		elif i in range(70, 74): c.buttons |= Command.ALT
		elif i in range(150, 153): c.buttons |= Command.ULTIMATE
		elif i in range(200, 203): c.buttons |= Command.FIRE
		elif i in range(320, 324): c.buttons |= Command.ABILITY_1
		elif i in range(380, 480): c.buttons |= Command.FIRE
		elif i in range(500, 503): c.buttons |= Command.ALT
		commands.append(c)
	var ends: Array = []
	for turn in 2:
		p._tick = tick
		p.load_state(start)
		var way := []
		for c: Command in commands:
			p.step(c)
			way.append([p.global_position, p.kit.save()])
		ends.append(way)
	var off := -1
	for i in commands.size():
		if ends[0][i][1] != ends[1][i][1] or (ends[0][i][0] as Vector3).distance_to(ends[1][i][0]) > 0.001:
			off = i
			break
	check(off < 0, "played twice it is the same all the way (%d)" % off)


func _cards() -> void:
	var h: RefCounted = Heroes.all()[BALI]
	check(Cards.list("bali").size() == 8 and Cards.legal("bali", Cards.ready_made("bali")), "eight cards and a set that may be played")
	for c: Dictionary in Cards.list("bali"):
		check(ResourceLoader.exists("res://ui/icons/%s.png" % c.icon), "card %s: %s" % [c.key, Cards.says(c, 4)])
	check(Shop.BUILDS["bali"].all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "a build of known items")
	var rules := Shop.new()
	rules.add(1, 0, true)
	rules.give(1, 100000.0)
	var bought: Array = Shop.BUILDS["bali"].filter(func(w: String) -> bool: return rules.buy(1, Items.find("plate" if w == "armour" else w)))
	check(bought.size() == Shop.BUILDS["bali"].size(), "every step of it can be bought (%d)" % bought.size())
	var p := bali()
	cards(p, {"long_arm": 4, "hard_hands": 4, "quick_feet": 4})
	var foe := other(1, at(4.25))
	run(3)
	forth(p)
	tap(p, Command.FIRE)
	run(30)
	check(foe.health == 145, "Long Arm: 40 cm further")
	check(p.kit.mods.wait(h.abilities[R]) == 420, "Quick Feet: 7 s")
	foe.place(at(2.6), 0)
	throw(p, at(20, 9, 0.0))
	forth(p)
	run(5)
	whole(foe)
	tap(p, Command.FIRE)
	run(12)
	check(foe.health == 200 - 43, "Hard Hands: 43 (%d)" % foe.health)
	fresh()
	p = bali()
	cards(p, {"swift_feet": 4, "quick_hands": 4, "deep_spear": 4})
	foe = other(1, at(7))
	run(3)
	forth(p)
	Session.server.damage(foe, 140)
	tap(p, Command.ALT)
	until(func() -> bool: return p.kit.phase[R] == Phase.WAITING, 60)
	run(2)
	check(not foe.alive and near(p.kit.left[R], 480 - 180, 6), "On to the Next: 3 s off after a takedown (%d)" % p.kit.left[R])
	check(p.kit.mods.wait(h.abilities[Q]) == 840 - 96, "Quick Hands: 12.4 s")
	foe = other(1, at(9), "sunday")
	run(3)
	throw(p, at(9, 0, 1.2))
	var began := tick
	until(func() -> bool: return p.kit.phase[Q] != Phase.ACTIVE, 500)
	check(near(tick - began, 360, 6), "Deep Spear: 6 s (%d ticks)" % (tick - began))
	fresh()
	p = bali()
	cards(p, {"long_dive": 4, "loose_point": 4})
	run(3)
	vault(p, at(40, 0, 0))
	var d: Dictionary = said("dive")[0] if said("dive") else {}
	check(d and (d.from as Vector3).distance_to(d.at) > 14.5 and (d.from as Vector3).distance_to(d.at) <= 16.01, "Long Dive: up to 16 m (%.1f)" % ((d.from as Vector3).distance_to(d.at) if d else -1.0))
	var stuck := until(func() -> bool: return done(p), 60)
	check(near(stuck, 12, 4), "Loose Point: 0.25 s (%d ticks more)" % stuck)


func _keys() -> void:
	check(Binds.HEROES["bali"].size() == 3, "keys of his own")
	var rows := Page.rows(Link.find("bali"))
	check(rows.size() == 4 and rows.all(func(r: Dictionary) -> bool: return r.text != "" and not "{" in r.text), "four lines on his page, every number filled in")
	for r: Dictionary in rows:
		print("        %-12s %-4s %.0f s  %s" % [r.title, r.key, r.wait, r.text])
		check(ResourceLoader.exists("res://ui/icons/%s.png" % r.icon), "icon %s" % r.icon)
	var info := Link.hero(Link.find("bali"))
	check(info.role == "flank" and info.title == "Bali", "a flank by the name of Bali")
	var p := bali()
	var foe := other(1, at(8), "sunday")
	run(3)
	var shown := func() -> Dictionary:
		var out := {}
		for a: Dictionary in Link.abilities(p):
			out[a.slot] = a
		return out
	var k: Dictionary = shown.call()
	check(k[W].title == "Thrust" and k[R].title == "Leap thrust" and k[U].title == "Vault" and k[Q].title == "Empty hands" and k[U].state == "ready" and k[Q].state == "ready", "Thrust, Leap thrust, Vault, Empty hands")
	throw(p, at(8, 0, 1.2))
	run(2)
	k = shown.call()
	check(k[W].title == "Fists" and k[R].title == "Flying kick" and k[U].state == "blocked" and k[Q].state == "use" and k[Q].title == "Empty hands", "with empty hands: Fists, Flying kick, no Vault (%s, %s, %s, %s)" % [k[W].title, k[R].title, k[U].state, k[Q].state])
	for slot: int in [W, R, Q]:
		check(ResourceLoader.exists("res://ui/icons/%s.png" % k[slot].icon), "icon %s" % k[slot].icon)
	p.place(at(5.6), p.yaw)
	look(p, foe.global_position + Vector3(0, 1.1, 0))
	run(5)
	k = shown.call()
	check(k[Q].title == "Take back" and ResourceLoader.exists("res://ui/icons/%s.png" % k[Q].icon), "near it Q is to take it back")
	tap(p, Command.ABILITY_1)
	run(25)
	k = shown.call()
	check(k[W].title == "Thrust" and k[U].state == "ready" and k[Q].state == "wait", "and everything is as before")


## The hill: slopes, edges, gates.
func _ground() -> void:
	await get_tree().physics_frame
	var stands: Array = Array(MapData.terrain.stands())
	var tried := {Command.ALT: 0, Command.ULTIMATE: 0}
	var bad := []
	var dived := 0
	for i in 60:
		var spot: Vector3 = stands[i * stands.size() / 60]
		if MapData.kept(spot):
			continue
		for turn in 3:
			for what: int in tried:
				fresh()
				fwd = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 3.0 + i)
				side = fwd.cross(Vector3.UP)
				var p := bali(i % 2, spot)
				run(10)
				if not p.alive or not p.grounded:
					continue
				var from := p.global_position
				forth(p, 0.0 if what == Command.ALT else deg_to_rad(-12.0 - turn * 12.0))
				tap(p, what)
				if what == Command.ULTIMATE and p.kit.phase[U] != Phase.WINDUP:
					continue
				if what == Command.ULTIMATE:
					keys[p.id] = Command.FORWARD
					until(func() -> bool: return done(p), 150)
					keys[p.id] = 0
				else:
					run(60)
				run(40)
				until(func() -> bool: return p.grounded or not p.alive, 90) # straight down from a wall he hung on takes a while
				tried[what] += 1
				dived += said("dive").size()
				var trodden := false
				for n in 17: # a step away at most: on the edge of a terrace he stands beside the way, not on it
					trodden = trodden or MapData.terrain.trodden(p.global_position + (Vector3.RIGHT.rotated(Vector3.UP, n * TAU / 8.0) * (0.0 if n == 16 else 0.6 if n < 8 else 1.1)))
				var under := p.global_position
				under.y = MapData.terrain.floor_below(under + Vector3(0, 0.6, 0), 3.5) # on the rim of something, with the way beneath his middle
				trodden = trodden or MapData.terrain.trodden(under)
				var bar := true # or balanced on a bar no wider than a hand, with the way beneath it all around: one step and he is down
				for n in 8:
					var by: Vector3 = p.global_position + Vector3.RIGHT.rotated(Vector3.UP, n * TAU / 8.0) * 0.3
					by.y = MapData.terrain.floor_below(by + Vector3(0, 0.3, 0), 6.0)
					bar = bar and by.y < p.global_position.y - 0.5 and MapData.terrain.trodden(by)
				trodden = trodden or bar
				if not p.alive or not p.grounded or MapData.kept(p.global_position) and MapData.base_of(p.global_position) != p.crew or not trodden:
					bad.append([what, spot, turn, from, p.global_position, p.alive, p.grounded, MapData.kept(p.global_position), trodden])
	check(tried[Command.ALT] > 60 and tried[Command.ULTIMATE] > 40 and bad.is_empty(), "%s leaps and vaults, %d dives: everybody still where one can walk %s" % [tried.values(), dived, " | ".join(bad.slice(0, 12).map(func(b: Array) -> String: return str(b)))])
	_at_doors()
