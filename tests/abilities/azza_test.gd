extends "res://tests/abilities/rules_test.gd"
## Azza's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/AZZA.md. The network is tests/net/azza.py and what bots do with her is azza_bots_test.
##   tests/abilities/azza.sh                  everything
##   tests/abilities/azza.sh ball             one part
##   tests/abilities/azza.sh slopes --map=hill

const Fireball := preload("res://abilities/azza_fireball.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")
const Cards := preload("res://abilities/cards.gd")
const Gun := preload("res://player/gun.gd")
const Things := preload("res://abilities/things.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Binds := preload("res://player/binds.gd")
const Items := preload("res://abilities/items.gd")
# compiled here because a headless game never loads them
const LookScript := preload("res://heroes/azza_look.gd")
const BodyScript := preload("res://heroes/azza_body.gd")
const ViewScript := preload("res://abilities/azza_view.gd")
const OrbScript := preload("res://vfx/azza_orb.gd")
const ApplyScript := preload("res://ui/apply.gd")
const SettingsScript := preload("res://ui/settings.gd")

var AZZA := Heroes.find("azza")
var MERJENSY := Heroes.find("merjensy")
var KOSHEN := Heroes.find("koshen")
var MODA := Heroes.find("moda")
var MORRA := Heroes.find("morra")
var REVA := Heroes.find("reva")
var fwd := Vector3.FORWARD # from the yard, a way with nothing in it for 24 m
var side := Vector3.RIGHT
var walls: Array[Node] = []


func _ready() -> void:
	parts = ["numbers", "ball", "splash", "stopped", "timing", "frost", "frosted", "frost_stopped", "drain", "light", "drain_stopped",
			"black", "burst", "kept", "flames", "cut", "others", "mirror", "death", "cards", "sleeves"]
	if "--map=hill" in OS.get_cmdline_user_args():
		where = "hill"
		parts = ["slopes"]
	await super._ready()


func fresh() -> void:
	for w in walls:
		remove_child(w) # out of the physics world at once: no frame passes between two parts
		w.queue_free()
	walls.clear()
	super.fresh()


# ---- helpers

## The first way out of the yard with nothing in it, looked for once.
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


func yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


## Azza of `crew` at `from`, looking along `way` (level).
func azza(crew := 0, from := YARD, way := Vector3.ZERO) -> Player:
	way = fwd if way == Vector3.ZERO else way
	var p := someone(crew, from, AZZA, from + Vector3(0, 1.62, 0) + way * 30.0)
	p.place(from + Vector3(0, 0.02, 0), yaw_of(way))
	p.safe_until = 0
	return p


func foe(where_: Vector3, hero := 0, crew := 1) -> Player:
	return someone(crew, where_, hero, where_ + Vector3(0, 1.62, 0) - fwd * 30.0)


func look(p: Player, way: Vector3) -> void:
	aims[p.id] = p.eye() + way * 30.0


## Turns them to the middle of a point.
func aim(p: Player, point: Vector3) -> void:
	aims[p.id] = point


func chest(q: Player) -> Vector3:
	return q.global_position + Vector3(0, 1.0, 0)


func wall(centre: Vector3, way: Vector3, wide := 4.0, high := 4.0, thick := 0.3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Gun.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, thick)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = centre + Vector3(0, high / 2.0, 0)
	body.rotation.y = yaw_of(way)
	walls.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame


func bell_on(owner: Player, at_: Vector3) -> Things.Thing:
	var t := Session.things.add(owner, Kit.TWO, at_, tick - 20, tick, tick + 600, 500)
	run(1)
	return t


## Moda's wall of light with its foot at `foot`, facing `faces`.
func wall_of(owner: Player, foot: Vector3, faces: Vector3) -> Things.Thing:
	var t := Session.things.add(owner, Kit.ONE, foot, tick - 20, tick, tick + 900, 500)
	t.extra = Wall.yaw_byte(yaw_of(faces))
	run(1)
	return t


func said(what: String, of: Player = null) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what and (of == null or a.player == of.id))


## Runs until `what` has been said, at most `most` ticks. Returns how many it took, -1 if never.
func until(what: String, most := 600, of: Player = null) -> int:
	for i in most:
		if said(what, of):
			return i
		run(1)
	return most if said(what, of) else -1


## Throws one ball at `point` and waits for it to end. Returns what bolt_end said, {} if it never did.
func ball(p: Player, point: Vector3) -> Dictionary:
	aim(p, point)
	p.kit.reset()
	run(2)
	acted.clear()
	tap(p, Command.FIRE)
	until("bolt_end", 150, p)
	var ends := said("bolt_end", p)
	return ends[0] if ends else {}


## The orb of her Q, at `point`; waits for it to end.
func drain(p: Player, point: Vector3) -> Dictionary:
	aim(p, point)
	run(2)
	acted.clear()
	tap(p, Command.ABILITY_1)
	until("bolt_end", 150, p)
	var ends := said("bolt_end", p)
	return ends[0] if ends else {}


## Her E at `point`, up to when the orb leaves. Returns the tick it left on.
func call_black(p: Player, point: Vector3) -> int:
	aim(p, point)
	run(2)
	acted.clear()
	full(p)
	tap(p, Command.ULTIMATE)
	until("blackfire", 120, p)
	return tick


## Her E at `point`, and waits for the burst. Returns what black_burst said, {} if it never did.
func black(p: Player, point: Vector3) -> Dictionary:
	call_black(p, point)
	until("black_burst", 400, p)
	var bursts := said("black_burst", p)
	return bursts[0] if bursts else {}


## Lays frost on `spot` and waits for it to be there.
func frost(p: Player, spot: Vector3) -> Things.Thing:
	aim(p, spot)
	run(2)
	keys[p.id] |= Command.ALT
	run(3)
	keys[p.id] &= ~Command.ALT
	run(2)
	var t: Things.Thing = Session.things.of(p.slot, Kit.ALT, tick)
	if t:
		while tick < t.lands:
			run(1)
	return t


func slowed(q: Player) -> bool:
	return q.kit.status[Kit.SLOW] > 0


# ---- the numbers

func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[AZZA]
	check(Heroes.all()[h.index].key == "azza" and h.index == AZZA, "in the hero list")
	check(h.health == 200 and near(h.speed, Tuning.RUN_SPEED, 0.001), "200 health, normal speed")
	check(h.gun == null and not h.many, "no gun or magazine; one of her a crew")
	check(h.abilities[Kit.TWO] == null and h.abilities[Kit.MOVE] == null, "no way to escape: no moving ability")
	var f: Ability = h.abilities[Kit.WEAPON]
	check(Fireball.DAMAGE == 75 and Fireball.SPLASH == 30 and Fireball.BURST == 2.0 and Fireball.SPEED == 34.0 and Fireball.REACH == 40.0 and f.windup == 6 and f.windup + f.recover == 60,
			"fireball: 75, 30 within 2 m, 34 m/s to 40 m, leaves 0.1 s after the click, one each 1.0 s")
	var fr: Ability = h.abilities[Kit.ALT]
	check(Frost.THROW == 18.0 and fr.windup == 24 and Frost.CREEP == 24 and Frost.HOLD == 4.0 and Frost.RADIUS == 4.0 and Frost.SLOW_TO == 55 and Frost.LINGER == 19 and fr.wait == 720 and fr.on_release,
			"cold field: 18 m, 0.4 s wind-up, 0.4 s creeping, 4 s, 4 m, 45% slower and 0.3 s after, 12 s wait")
	var d: Ability = h.abilities[Kit.ONE]
	check(d.windup == 18 and Drain.RADIUS == 0.25 and Drain.SPEED == 16.0 and Drain.REACH == 22.0 and Drain.DAMAGE == 50 and Drain.BACK == 18.0 and Drain.HEAL == 60 and d.wait == 600,
			"drain: 0.3 s wind-up, a 0.5 m orb at 16 m/s to 22 m, 50, back at 18 m/s, heals 60, 10 s wait")
	var u: Ability = h.abilities[Kit.ULTIMATE]
	check(u.windup == 78 and u.windup_speed == 0.5 and Blackfire.RADIUS == 0.6 and Blackfire.SPEED == 9.0 and Blackfire.REACH == 32.0 and Blackfire.BURST == 7.0
			and Blackfire.MIDDLE == 150 and Blackfire.EDGE == 70 and Blackfire.BURNS == 4.0 and Blackfire.FLAMES == 5.0 and Blackfire.BITE * 60 / Blackfire.EVERY == 25 and u.cost == 9000,
			"blackfire: 1.3 s at half speed, a 1.2 m orb at 9 m/s to 32 m, 7 m burst 150 to 70, flames 5 m for 4 s at 25 a second, 150 s of charge")
	check(Blackfire.damage_at(0.0) == 150 and Blackfire.damage_at(7.0) == 70 and Blackfire.damage_at(3.5) == 110, "150 in the middle falling evenly to 70 at the edge")
	for slot: int in h.used:
		var a: Ability = h.abilities[slot]
		check(a.sound != "" and a.sound != "none" and not a.other_sounds().is_empty(), "%s asks for its sounds by name: %s, %s" % [a.title, a.sound, a.other_sounds()])
	var binds: Dictionary = Binds.HEROES["azza"] if "HEROES" in Binds else {}
	check(binds.size() == 3 and binds[Kit.ALT] == Binds.FIRST and binds[Kit.ONE] == Binds.SECOND and binds[Kit.ULTIMATE] == Binds.ULT, "right click, Q and E")
	var wishes: Array = Shop.BUILDS["azza"]
	check(Cards.list("azza").size() == 8 and wishes.all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "8 cards and a build of known items")
	var sum := 0
	for n: int in Cards.READY_MADE["azza"]:
		sum += n
	var others_sum := 0
	for n: int in Cards.READY_MADE["sunday"]:
		others_sum += n
	check(Cards.READY_MADE["azza"].size() == 8 and sum == others_sum, "a ready-made set that spends as many points as the others (%d)" % sum)
	for icon: String in ["fireball", "frost", "drain", "blackfire"]:
		check(ResourceLoader.exists("res://ui/icons/azza-%s.png" % icon), "icon azza-%s" % icon)


# ---- the fireball

func _ball() -> void:
	var s := azza()
	var e := foe(at(17.0))
	var behind := foe(at(21.0))
	run(3)
	aim(s, chest(e))
	run(2)
	keys[s.id] = Command.FIRE
	var wind := 0
	while said("fireball").is_empty() and wind < 20:
		run(1)
		wind += 1
	keys[s.id] = 0
	check(wind == 7, "it leaves 0.1 s after the click (%d ticks after the click's own)" % (wind - 1))
	var from: Vector3 = said("fireball")[0].from
	check(from.distance_to(s.eye()) < 0.05, "judged from the eye, drawn from the staff's head")
	var flew := until("bolt_end", 90)
	check(near(flew / 60.0, 17.0 / 34.0, 0.05), "34 m a second: 17 m in %.2f s" % (flew / 60.0))
	check(e.health == 200 - 75 and behind.health == 200, "75 to whom it hits, and it goes no further (%d)" % e.health)
	# straight, and to 40 m
	fresh()
	s = azza()
	run(3)
	var up := (fwd + Vector3.UP * 0.7).normalized()
	var end := ball(s, s.eye() + up * 30.0)
	var went: Vector3 = end.at - said("fireball")[0].from
	check(near(went.length(), 40.0, 0.1) and went.normalized().dot(up) > 0.9999, "straight, and it reaches 40 m (%.1f)" % went.length())
	# a wide miss
	fresh()
	s = azza()
	e = foe(at(10.0, 0.8))
	run(3)
	ball(s, at(20.0, 0.0, 1.62))
	check(e.health == 200, "a small ball: 0.8 m to the side is a miss, no burst in passing")
	fresh()
	s = azza()
	var mate := foe(at(8.0), 0, 0)
	e = foe(at(12.0))
	run(3)
	ball(s, chest(e))
	check(mate.health == 200 and e.health == 125, "through her own crew")
	# held
	fresh()
	s = azza()
	run(3)
	keys[s.id] = Command.FIRE
	run(300)
	keys[s.id] = 0
	var thrown := said("fireball")
	check(thrown.size() == 5 and range(1, thrown.size()).all(func(i: int) -> bool: return thrown[i].tick - thrown[i - 1].tick == 60),
			"held, the next goes as soon as it is ready: %d in 5 s, each 1.0 s after the last" % thrown.size())


func _splash() -> void:
	var s := azza()
	var e := foe(at(14.0))
	var near_one := foe(at(14.0, 1.6))
	var edge := foe(at(14.0, -2.3))
	var out := foe(at(14.0, 2.9))
	var mate := foe(at(14.6, 1.0), 0, 0)
	run(3)
	ball(s, chest(e))
	check(e.health == 125, "75 to whom it hits, not the splash on top (%d)" % e.health)
	check(near_one.health == 170 and edge.health == 170, "30 to others within 2 m of where it bursts (%d, %d)" % [near_one.health, edge.health])
	check(out.health == 200 and mate.health == 200, "not 2.9 m off, and nobody of her own")
	# on the floor, beside her own feet
	fresh()
	s = azza()
	e = foe(at(1.2))
	run(3)
	var hp := s.health
	ball(s, at(0.6, 0.0, 0.0))
	check(s.health == hp and e.health == 170, "on the floor at her feet: the other is splashed, she is not")
	# a wall between the burst and somebody
	fresh()
	await wall(at(12.0, 0.9), side, 0.3, 4.0, 3.0)
	s = azza()
	e = foe(at(12.0))
	var shy := foe(at(12.0, 1.6))
	run(3)
	ball(s, at(12.0, -0.3, 1.0))
	check(e.health == 125 and shy.health == 200, "walls stop the splash (%d, %d)" % [e.health, shy.health])


func _stopped() -> void:
	# a wall, on which it bursts
	await wall(at(10.0), fwd)
	var s := azza()
	var behind := foe(at(10.9))
	var beside := foe(at(9.2, 1.4))
	run(3)
	var end := ball(s, at(10.0, 0.0, 1.0))
	check(end.stopped == "wall" and behind.health == 200 and beside.health == 170, "it bursts on a wall: those before it are splashed, nobody behind")
	# Sunday's ring
	fresh()
	s = azza()
	var sun := foe(at(16.0), SUNDAY)
	run(3)
	tap(sun, Command.ABILITY_1)
	run(40)
	var charge := sun.kit.charge
	end = ball(s, chest(sun))
	check(end.stopped == "ring" and sun.health == sun.hero.health and sun.kit.charge > charge, "Sunday's ring stops it and is paid for it")
	# the bell
	fresh()
	s = azza()
	sun = foe(at(20.0), SUNDAY)
	var inside := foe(at(12.0, 0.5))
	run(3)
	var bell := bell_on(sun, at(12.0))
	var had := bell.health
	end = ball(s, at(12.0, 0.0, 1.0))
	check(end.stopped == "bell" and had - bell.health == 75 and inside.health == 200, "the bell takes it (%d), not who is inside" % (had - bell.health))
	# Moda's wall of light
	fresh()
	s = azza()
	var moda := foe(at(20.0), MODA)
	var behind_shield := foe(at(12.0))
	run(3)
	var shield := wall_of(moda, at(9.0), -fwd)
	ball(s, chest(behind_shield))
	check(shield.health == 500 - 75 and behind_shield.health == 200, "Moda's wall takes it, nothing gets past (%d left)" % shield.health)
	# the cart
	fresh()
	var away := await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	s = azza(0, cart + away * 6.0, -away)
	var hid := foe(cart - away * 3.0)
	run(2)
	end = ball(s, cart + Vector3(0, 1.0, 0))
	check(end.stopped == "cart" and hid.health == 200, "the solid cart stops it")


## Puts the cart out on the road and returns a way from it with 7 m of room.
func _by_the_cart() -> Vector3:
	game.rules.debug_skip_vote()
	run(1, true)
	game.rules.debug_set_cart(0, 0.4)
	run(2, true)
	await get_tree().physics_frame
	var cart: Vector3 = game.rules.cart_pos
	var space := get_world_3d().direct_space_state
	for i in 16:
		var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		if Gun.wall_point(space, cart + Vector3(0, 1.0, 0), w, 7.0).distance_to(cart + Vector3(0, 1.0, 0)) > 6.9:
			return w
	return Vector3(1, 0, 0)


func _timing() -> void:
	var s := azza()
	run(3)
	check(Fireball.full(s.kit) == 1.0, "the core is full")
	keys[s.id] = Command.FIRE
	run(7)
	keys[s.id] = 0
	check(said("fireball").size() == 1 and Fireball.full(s.kit) < 0.05, "it goes out as the ball leaves")
	run(27)
	check(near(Fireball.full(s.kit), 0.5, 0.05), "and fills: half after half a second")
	run(28)
	check(Fireball.full(s.kit) == 1.0, "full again when the next can go")
	# a click too soon does nothing
	acted.clear()
	tap(s, Command.FIRE)
	run(10)
	acted.clear()
	tap(s, Command.FIRE)
	run(20)
	check(said("fireball").is_empty(), "a click before it is ready throws nothing")
	# Rally
	fresh()
	s = azza()
	var moda := foe(at(-3.0), MODA, 0)
	run(3)
	full(moda)
	tap(moda, Command.ULTIMATE)
	run(90)
	keys[s.id] = Command.FIRE
	run(260)
	var thrown := said("fireball")
	var gap: int = thrown[2].tick - thrown[1].tick if thrown.size() > 2 else 0
	check(gap > 40 and gap < 55, "Moda's Rally makes the wait shorter, like any weapon's (%d ticks)" % gap)


# ---- the cold field

func _frost() -> void:
	var s := azza()
	var e := foe(at(10.0))
	run(3)
	aim(s, at(10.0))
	run(2)
	keys[s.id] = Command.ALT
	run(30)
	check(Session.things.of(s.slot, Kit.ALT, tick) == null and s.kit.phase[Kit.ALT] == Phase.READY, "held, it only shows where it will go")
	keys[s.id] = 0
	run(2)
	var t: Things.Thing = Session.things.of(s.slot, Kit.ALT, tick)
	check(t != null and t.pos.distance_to(at(10.0)) < 0.2, "let go, it is aimed at that spot on the ground")
	var cast := t.born
	check(t.lands - cast == 48 and t.gone - t.lands == 240, "0.4 s wind-up, 0.4 s of creeping, then 4 s (%d, %d ticks)" % [t.lands - cast, t.gone - t.lands])
	while tick < t.lands - 1:
		run(1)
	check(not slowed(e), "nobody is slowed while it still creeps")
	run(3)
	check(slowed(e) and s.kit.status[Kit.SLOW] == 0, "then an enemy in it is, not she")
	check(e.health == 200, "no damage")
	while tick < t.gone + 30:
		run(1)
	check(not slowed(e), "and it is gone after 4 s")
	# out of reach
	fresh()
	s = azza()
	run(3)
	var spot := Frost.aim(s, (at(21.0) - s.eye()).normalized(), tick)
	check(spot == Vector3.INF or Vector2(spot.x - s.global_position.x, spot.z - s.global_position.z).length() <= 18.4, "it goes no further than 18 m")
	# one at a time, and the wait
	var first := frost(s, at(8.0))
	check(first != null, "(one laid)")
	var from := tick
	aim(s, at(5.0))
	tap(s, Command.ALT)
	run(3)
	check(Session.things.all.filter(func(x: Things.Thing) -> bool: return x.ability is Frost and x.gone > x.lands).size() == 1, "one at a time")
	while s.kit.phase[Kit.ALT] != Phase.READY and tick < from + 900:
		run(1)
	var wait := (tick - (first.born + 24)) / 60.0
	check(near(wait, 12.0, 0.2), "12 s wait from when it is thrown (%.1f s)" % wait)


func _frosted() -> void:
	var s := azza()
	var e := foe(at(12.0, -3.9))
	var edge := foe(at(12.0, 4.4))
	var mate := foe(at(12.0, 1.0), 0, 0)
	run(3)
	frost(s, at(12.0))
	run(3)
	check(slowed(e) and e.kit.slow_to == 55, "3.9 m from the middle: 45% slower")
	check(not slowed(edge) and not slowed(mate), "4.4 m off not, nor her own crew")
	# how fast they walk, and that they can still jump and shoot
	var went: Array = []
	for in_it: bool in [false, true]:
		fresh()
		s = azza()
		var w := foe(at(13.5))
		run(3)
		if in_it:
			frost(s, at(12.0))
		aim(w, w.eye() - fwd * 30.0)
		keys[w.id] = Command.FORWARD
		run(12)
		var from := w.global_position
		run(30)
		went.append(Vector2(w.global_position.x - from.x, w.global_position.z - from.z).length())
		if in_it:
			keys[w.id] = Command.JUMP
			var floor_y := w.global_position.y
			var top := floor_y
			for i in 20:
				run(1)
				top = maxf(top, w.global_position.y)
			judged.clear()
			keys[w.id] = Command.FIRE
			run(20)
			check(top - floor_y > 0.7 and not judged.is_empty(), "they can still jump (%.2f m) and shoot" % (top - floor_y))
	check(near(went[1] / went[0], 0.55, 0.03), "55%% as fast in it (%.2f against %.2f m)" % [went[1], went[0]])
	# 0.3 s after leaving
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	frost(s, at(12.0))
	run(10)
	e.place(at(20.0) + Vector3(0, 0.02, 0), 0)
	var held := 0
	while slowed(e) and held < 60:
		run(1)
		held += 1
	check(near(held, 19, 2), "0.3 s more after leaving (%d ticks)" % held)
	# the status wears off like any: after 3 s on end
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	var t := frost(s, at(12.0))
	var on := 0
	var free := 0
	while tick < t.gone:
		run(1)
		on += int(slowed(e))
		free += int(not slowed(e))
	check(on >= 175 and on <= 200 and free >= 40, "like any slow it wears off after 3 s on end (slowed %d of %d ticks)" % [on, on + free])
	# a harder slow keeps its strength
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	frost(s, at(12.0))
	e.kit.affect(Kit.SLOW, 90, 30)
	run(3)
	check(e.kit.slow_to == 30, "it does not soften a harder slow that is running")


func _frost_stopped() -> void:
	await wall(at(12.0, 1.5), side, 0.3, 4.0, 5.0)
	var s := azza()
	var open := foe(at(12.0, -1.0))
	var behind := foe(at(12.0, 2.4))
	run(3)
	frost(s, at(12.0))
	run(3)
	check(slowed(open) and not slowed(behind), "it does not creep through a wall")
	# a bell
	fresh()
	s = azza()
	var sun := foe(at(20.0), SUNDAY)
	var inside := foe(at(12.0, 2.0))
	run(3)
	bell_on(sun, at(12.0, 2.0))
	frost(s, at(12.0))
	run(3)
	check(not slowed(inside), "nor into a bell")
	# the cart
	fresh()
	var away := await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	s = azza(0, cart + away * 6.0, -away)
	run(3)
	var spot := Frost.aim(s, (cart + Vector3(0, 0.9, 0) - s.eye()).normalized(), tick)
	check(spot == Vector3.INF or not Session.cart.covers(spot, 0.3, 1.2, tick), "it is never put on the cart, so it does not ride it")
	# Toll in the wind-up
	fresh()
	s = azza()
	sun = foe(at(3.0), SUNDAY)
	run(3)
	full(sun)
	tap(sun, Command.ULTIMATE)
	aim(s, at(10.0))
	while sun.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and sun.kit.left[Kit.ULTIMATE] > 10:
		run(1)
	tap(s, Command.ALT)
	run(30)
	var t: Things.Thing = Session.things.of(s.slot, Kit.ALT, tick)
	check((t == null or t.gone <= t.lands) and s.kit.status[Kit.SILENCE] > 0, "Toll breaks its wind-up and no frost comes")


func _slopes() -> void:
	var terrain: Variant = MapData.terrain
	check(terrain != null and where == "hill", "the hill")
	var space := get_world_3d().direct_space_state
	var found := 0
	var tried := 0
	var climbed := 0.0
	var rng_ := RandomNumberGenerator.new()
	rng_.seed = 11
	var stands: PackedVector3Array = MapData.terrain.stands()
	while found < 25 and tried < 12000:
		tried += 1
		var from: Vector3 = stands[rng_.randi_range(0, stands.size() - 1)]
		var to: Vector3 = stands[rng_.randi_range(0, stands.size() - 1)]
		var flat := Vector2(to.x - from.x, to.z - from.z).length()
		if flat < 6.0 or flat > 15.0 or absf(to.y - from.y) < 0.5 or absf(to.y - from.y) > 4.0:
			continue
		fresh()
		var s := azza(0, from, ((to - from) * Vector3(1, 0, 1)).normalized())
		run(3)
		if s.global_position.distance_to(from) > 1.0:
			continue
		var spot := Frost.aim(s, (to + Vector3(0, 0.05, 0) - s.eye()).normalized(), tick)
		if spot == Vector3.INF or spot.distance_to(to) > 0.6:
			continue
		# somebody 2.5 m from the middle, on the floor there, up or down the slope
		var there := Vector3.INF
		for k in 12:
			var p := spot + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * 2.5
			var down := Ground.ray(space, p + Vector3(0, 1.5, 0), p - Vector3(0, 2.0, 0))
			if down and down.normal.y > 0.7 and absf(down.position.y - spot.y) > 0.2 and not Ground.ray(space, spot + Vector3(0, 1.1, 0), down.position + Vector3(0, 1.1, 0)):
				there = down.position
				break
		if there == Vector3.INF:
			continue
		var e := foe(there)
		var t := frost(s, to + Vector3(0, 0.05, 0))
		if not t:
			continue
		run(4)
		if absf(e.global_position.y - there.y) > 0.4:
			continue
		if not slowed(e):
			check(false, "slowed 2.5 m out on a slope at %s (frost at %s, feet %s)" % [there, t.pos, e.global_position])
		found += 1
		climbed = maxf(climbed, absf(there.y - spot.y))
	check(found >= 25, "it follows slopes and terraces: somebody 2.5 m out, up or down, in %d places (up to %.1f m of height)" % [found, climbed])
	# flames on slopes
	found = 0
	tried = 0
	while found < 8 and tried < 8000:
		tried += 1
		var from: Vector3 = stands[rng_.randi_range(0, stands.size() - 1)]
		var to: Vector3 = stands[rng_.randi_range(0, stands.size() - 1)]
		var flat := Vector2(to.x - from.x, to.z - from.z).length()
		if flat < 8.0 or flat > 14.0 or absf(to.y - from.y) > 3.0:
			continue
		fresh()
		var s := azza(0, from, ((to - from) * Vector3(1, 0, 1)).normalized())
		run(3)
		if s.global_position.distance_to(from) > 1.0 or Ground.ray(space, s.eye(), to + Vector3(0, 0.3, 0)):
			continue
		var got := black(s, to)
		if got.is_empty() or not got.floor or got.flames.distance_to(to) > 1.0:
			continue
		var p: Vector3 = got.flames + Vector3.FORWARD * 3.0
		var down := Ground.ray(space, p + Vector3(0, 1.5, 0), p - Vector3(0, 2.0, 0))
		if not down or down.normal.y <= 0.7 or absf(down.position.y - got.flames.y) < 0.2 or Ground.ray(space, got.flames + Vector3(0, 0.5, 0), down.position + Vector3(0, 0.5, 0)):
			continue
		var e := foe(down.position)
		var had := e.health
		run(30)
		if absf(e.global_position.y - down.position.y) > 0.4:
			continue
		if e.health >= had:
			check(false, "burnt 3 m out on a slope at %s (flames at %s)" % [down.position, got.flames])
		found += 1
	check(found >= 8, "and the black flames lie on slopes too (%d places)" % found)


# ---- the drain

func _drain() -> void:
	var s := azza()
	var e := foe(at(12.0))
	var behind := foe(at(15.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	aim(s, chest(e))
	run(2)
	keys[s.id] = Command.ABILITY_1
	run(1)
	keys[s.id] = 0
	var wind := 1
	while said("drain").is_empty() and wind < 40:
		run(1)
		wind += 1
	check(near(wind - 1, 18, 1), "0.3 s wind-up (%d ticks)" % (wind - 1))
	var from: Vector3 = said("drain")[0].from
	var flew := until("bolt_end", 90)
	check(near(flew / 60.0, (12.0 - 0.55) / 16.0, 0.08), "16 m a second (%.2f s to 12 m)" % (flew / 60.0))
	check(e.health == 150 and behind.health == 200, "the first enemy it touches takes 50, the next nothing")
	check(s.health == 100 and said("drain_back").is_empty(), "no healing yet: it has to get back")
	var back := until("drain_back", 120)
	check(near(back / 60.0, 12.0 / 18.0, 0.12), "it flies back at 18 m a second (%.2f s from 12 m)" % (back / 60.0))
	var got: Dictionary = said("drain_back")[0]
	check(s.health == 160 and near(got.got, 60, 0.1) and got.how == "home", "and heals her 60 as it arrives (%d)" % s.health)
	check(near(s.kit.left[Kit.ONE] / 60.0, 10.0 - (flew + back) / 60.0, 0.2), "10 s wait (%.1f s left)" % (s.kit.left[Kit.ONE] / 60.0))
	check(from.distance_to(s.eye()) < 0.05, "judged from the eye")
	# the orb is half a metre: it touches what a line would miss
	fresh()
	s = azza()
	e = foe(at(10.0, 0.55))
	run(3)
	drain(s, at(20.0, 0.0, 1.62))
	check(e.health == 150, "0.55 m beside their middle still touches them (the orb is 0.5 m across)")
	fresh()
	s = azza()
	run(3)
	var up := (fwd + Vector3.UP * 0.7).normalized()
	var end := drain(s, s.eye() + up * 30.0)
	var went: float = (end.at - said("drain")[0].from).length()
	check(near(went, 22.0, 0.1), "it reaches 22 m (%.1f)" % went)
	# her own crew
	fresh()
	s = azza()
	var mate := foe(at(6.0), 0, 0)
	e = foe(at(10.0))
	run(3)
	drain(s, chest(e))
	check(mate.health == 200 and e.health == 150, "it passes her own crew")


func _light() -> void:
	var s := azza()
	var e := foe(at(12.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	drain(s, chest(e))
	var lights: Array = Session.things.all.filter(func(t: Things.Thing) -> bool: return t.ability is Drain and t.gone > tick)
	check(lights.size() == 1, "the stolen life is a light in the world, for everyone")
	# she moves, it follows; a wall does not stop it
	await wall(at(5.0), fwd, 8.0, 5.0)
	s.place(at(2.0, 3.0) + Vector3(0, 0.02, 0), 0)
	until("drain_back", 120)
	check(said("drain_back")[0].how == "home" and s.health == 160, "it follows where she goes, through walls")
	# never over full
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 20, e.id)
	drain(s, chest(e))
	until("drain_back", 120)
	check(s.health == 200 and near(said("drain_back")[0].got, 20, 0.1), "not more than full health")
	# dead by then
	fresh()
	s = azza()
	e = foe(at(14.0))
	run(3)
	drain(s, chest(e))
	Session.server.damage(s, 999, e.id)
	run(3)
	var back := said("drain_back")
	check(not s.alive and back.size() == 1 and back[0].how == "lost" and back[0].got == 0.0, "nothing if she is dead by then")
	# a bell round her: nothing goes in
	fresh()
	s = azza()
	var sun := foe(at(20.0), SUNDAY)
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	drain(s, chest(e))
	bell_on(sun, s.global_position)
	until("drain_back", 120)
	check(said("drain_back")[0].how == "bell" and s.health == 100, "a bell dropped round her keeps it out")
	# Salt
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 150, e.id)
	drain(s, chest(e))
	s.kit.mods.salted(45, tick)
	var healed: float = s.kit.mods.healed(tick)
	until("drain_back", 120)
	check(near(said("drain_back")[0].got, 60 * healed, 0.2), "it is healing like any: what cuts or raises healing does so here (%.0f%%)" % (healed * 100))


func _drain_stopped() -> void:
	await wall(at(8.0), fwd)
	var s := azza()
	var e := foe(at(9.0))
	run(3)
	var end := drain(s, chest(e))
	run(60)
	check(end.stopped == "wall" and e.health == 200 and said("drain_back").is_empty(), "a wall stops the orb on its way out")
	fresh()
	s = azza()
	var moda := foe(at(20.0), MODA)
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	var shield := wall_of(moda, at(8.0), -fwd)
	drain(s, chest(e))
	run(90)
	check(shield.health == 450 and e.health == 200 and s.health == 100, "Moda's wall takes the 50 and gives nothing back")
	fresh()
	s = azza()
	var sun := foe(at(14.0), SUNDAY)
	run(3)
	Session.server.damage(s, 100, sun.id)
	tap(sun, Command.ABILITY_1)
	run(40)
	drain(s, chest(sun))
	run(90)
	check(sun.health == sun.hero.health and s.health == 100, "Sunday's ring too")
	# somebody protected
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	e.safe_until = tick + 600
	drain(s, chest(e))
	run(90)
	check(e.health == 200 and s.health == 100 and said("drain_back").is_empty(), "from somebody protected there is nothing to take")


# ---- blackfire

func _black() -> void:
	var s := azza()
	run(3)
	full(s)
	aim(s, at(20.0, 0.0, 1.62))
	run(2)
	keys[s.id] = Command.ULTIMATE | Command.FORWARD
	run(1)
	keys[s.id] = Command.FORWARD
	var from := s.global_position
	run(60)
	var went := Vector2(s.global_position.x - from.x, s.global_position.z - from.z).length()
	check(near(went / (60 / 60.0), Tuning.RUN_SPEED * 0.5, 0.35), "she walks at half speed in the wind-up (%.2f m in a second)" % went)
	keys[s.id] = 0
	var wind := 61
	while said("blackfire").is_empty() and wind < 120:
		run(1)
		wind += 1
	check(near(wind - 1, 78, 1), "1.3 s wind-up (%d ticks)" % (wind - 1))
	check(s.kit.charge < 20, "it takes the whole charge")
	# speed and end of the way
	fresh()
	s = azza()
	run(3)
	var up := (fwd + Vector3.UP * 0.7).normalized()
	var got := black(s, s.eye() + up * 30.0)
	var left: Vector3 = said("blackfire")[0].from
	check(near(got.at.distance_to(left), 32.0, 0.2), "it bursts after 32 m (%.1f)" % got.at.distance_to(left))
	check(near(got.age / 60.0, 32.0 / 9.0, 0.05) and near(got.at.distance_to(left) / (got.age / 60.0), 9.0, 0.1), "at 9 m a second (%.2f s)" % (got.age / 60.0))
	check(not got.floor, "burst in the air, high up: no flames on the ground")
	# on the ground, on a wall, on somebody
	fresh()
	s = azza()
	run(3)
	got = black(s, at(12.0))
	check(got.met == "wall" and got.at.distance_to(at(12.0)) < 1.4 and got.floor and got.flames.distance_to(at(12.0)) < 1.5, "it bursts on the ground")
	fresh()
	await wall(at(10.0), fwd, 6.0)
	s = azza()
	run(3)
	got = black(s, at(10.0, 0.0, 1.8))
	check(got.met == "wall" and got.at.distance_to(at(10.0, 0.0, 1.8)) < 1.0, "on a wall")
	fresh()
	s = azza()
	var e := foe(at(12.0))
	run(3)
	got = black(s, chest(e))
	check(got.direct == e.id and e.health == 200 - 150, "on an enemy, who takes all 150 (%d left)" % e.health)


func _burst() -> void:
	var s := azza()
	var a := foe(at(14.0))
	var b := foe(at(14.0, 3.5))
	var c := foe(at(8.0, -2.8))
	var d := foe(at(22.5))
	var mate := foe(at(14.0, 2.0), 0, 0)
	run(3)
	var got := black(s, chest(a))
	var mid: Vector3 = got.at
	var expect := func(q: Player) -> int:
		var far := maxf(0.0, Geometry3D.get_closest_point_to_segment(mid, q.global_position + Vector3(0, q.hero.body_radius, 0),
				q.global_position + Vector3(0, q.hero.body_height - q.hero.body_radius, 0)).distance_to(mid) - q.hero.body_radius)
		return Blackfire.damage_at(far) if far <= 7.0 else 0
	check(a.health == 50, "150 to the one it hits")
	check(absi((200 - b.health) - expect.call(b)) <= 2 and b.health < 100, "3.5 m beside: %d" % (200 - b.health))
	check(absi((200 - c.health) - expect.call(c)) <= 2 and 200 - c.health >= 70 and 200 - c.health <= 92, "nearly 6 m: %d, towards 70 at the edge" % (200 - c.health))
	check(d.health == 200, "8.5 m: nothing")
	check(mate.health == 200 and s.health == 200, "not her own crew, and not herself")
	fresh()
	s = azza()
	run(3)
	var me := s.health
	black(s, at(2.0))
	run(150)
	check(s.health == me, "burst at her own feet, she is untouched by it and its flames")


func _kept() -> void:
	await wall(at(12.0, 1.5), side, 0.3, 5.0, 4.0)
	var s := azza()
	var open := foe(at(12.0, -3.0))
	var hid := foe(at(12.0, 3.0))
	run(3)
	black(s, at(12.0))
	check(open.health < 200 and hid.health == 200, "walls protect from the burst")
	run(120)
	check(hid.health == 200, "and from the flames")
	# a ring
	fresh()
	s = azza()
	var sun := foe(at(13.0, 4.0), SUNDAY)
	var a := foe(at(13.0))
	run(3)
	call_black(s, chest(a))
	run(20)
	tap(sun, Command.ABILITY_1)
	var charge := sun.kit.charge
	until("black_burst", 200)
	check(sun.health == sun.hero.health and sun.kit.charge > charge, "a ring shields whoever is in it, and is paid")
	# Moda's wall
	fresh()
	s = azza()
	var moda := foe(at(20.0, 0.0), MODA)
	var behind := foe(at(13.0))
	run(3)
	var shield := wall_of(moda, at(9.0), -fwd)
	var got := black(s, at(13.0, 0.0, 1.0))
	check(behind.health == 200 and shield.health < 500 and got.at.distance_to(at(9.0, 0.0, 1.5)) < 2.0, "Moda's wall: it bursts there, the wall takes it (%d left), nobody behind" % shield.health)
	# a bell
	fresh()
	s = azza()
	sun = foe(at(22.0), SUNDAY)
	var inside := foe(at(12.0, 0.3))
	run(3)
	var bell := bell_on(sun, at(12.0))
	var had := bell.health
	black(s, at(12.0, 0.0, 1.0))
	run(100)
	check(inside.health == 200 and had - bell.health >= 100, "a bell takes it (%d) and keeps burst and flames out" % (had - bell.health))
	# the cart
	fresh()
	var away := await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	s = azza(0, cart + away * 6.5, -away)
	var hidden_one := foe(cart - away * 3.2)
	run(2)
	black(s, cart + Vector3(0, 1.0, 0))
	check(hidden_one.health == 200, "the cart is in the way of it too")


func _flames() -> void:
	var s := azza()
	var e := foe(at(30.0))
	var mate := foe(at(30.0, 2.0), 0, 0)
	run(3)
	var got := black(s, at(12.0))
	var mid: Vector3 = got.flames
	var born := tick
	var t: Things.Thing = Session.things.of(s.slot, Kit.ULTIMATE, tick)
	check(t != null and t.gone - t.born == 240, "flames stay 4 s")
	e.place(mid + side * 4.0 + Vector3(0, 0.02, 0), 0)
	mate.place(mid - side * 2.0 + Vector3(0, 0.02, 0), 0)
	run(60)
	check(near(200 - e.health, 25, 5), "25 damage a second to who stands in them (%d in 1 s, 4 m out)" % (200 - e.health))
	check(mate.health == 200, "not her own crew")
	e.place(mid + side * 5.6 + Vector3(0, 0.02, 0), 0)
	var hp := e.health
	run(60)
	check(e.health == hp, "nothing 5.6 m out")
	e.place(mid + side * 1.0 + Vector3(0, 0.02, 0), 0)
	while tick < born + 260:
		run(1)
	hp = e.health
	run(60)
	check(e.health == hp, "and nothing when they are gone")
	fresh()
	s = azza()
	e = foe(at(30.0))
	run(3)
	got = black(s, at(12.0))
	e.place(got.flames + Vector3(0, 0.02, 0), 0)
	run(260)
	check(near(200 - e.health, 100, 6), "all 4 s: %d" % (200 - e.health))
	# a lamp burns, thrown into them or caught by the burst
	fresh()
	s = azza()
	var m := foe(at(20.0), MERJENSY)
	run(3)
	aim(m, at(12.0, 2.5))
	tap(m, Command.ABILITY_2)
	run(50)
	var lamp: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	m.place(at(30.0) + Vector3(0, 0.02, 0), 0)
	black(s, at(12.0))
	check(lamp != null and lamp.health <= 0, "the burst breaks a lamp 2.5 m off")
	fresh()
	s = azza()
	m = foe(at(20.0), MERJENSY)
	run(3)
	black(s, at(12.0))
	aim(m, at(12.0, 2.5))
	tap(m, Command.ABILITY_2)
	run(50)
	lamp = Session.things.of(m.slot, Kit.TWO, tick)
	var had := lamp.health if lamp else 0
	run(48)
	check(lamp != null and had - lamp.health >= 15, "and the flames eat at one that stands in them (%d to %d)" % [had, lamp.health if lamp else -1])


func _cut() -> void:
	var s := azza()
	var e := foe(at(9.0, 3.0))
	run(3)
	call_black(s, at(20.0, 0.0, 1.62))
	var from: Vector3 = said("blackfire")[0].from
	run(60)
	check(said("black_burst").is_empty(), "(still flying)")
	tap(s, Command.ULTIMATE)
	run(3)
	var got: Dictionary = said("black_burst")[0] if said("black_burst") else {}
	check(not got.is_empty() and got.met == "cut" and near(got.at.distance_to(from), 9.0, 0.5), "E again bursts it where it is (%.1f m after 1 s)" % got.at.distance_to(from))
	check(e.health < 200, "and hurts what is there (%d)" % (200 - e.health))
	# the key held from the call does not burst it
	fresh()
	s = azza()
	run(3)
	full(s)
	aim(s, at(20.0, 0.0, 1.62))
	run(2)
	keys[s.id] = Command.ULTIMATE
	run(150)
	check(not said("blackfire").is_empty() and said("black_burst").is_empty(), "the key still down from calling it does not burst it")
	keys[s.id] = 0
	# silenced after it is off: E still works
	fresh()
	s = azza()
	run(3)
	call_black(s, at(20.0, 0.0, 1.62))
	s.kit.status[Kit.SILENCE] = 120
	run(20)
	tap(s, Command.ULTIMATE)
	run(3)
	check(not said("black_burst").is_empty(), "silence does not stop her bursting it")
	# Toll in the wind-up
	fresh()
	s = azza()
	var sun := foe(at(3.0), SUNDAY)
	run(3)
	full(sun)
	tap(sun, Command.ULTIMATE)
	run(30)
	full(s)
	aim(s, at(20.0, 0.0, 1.62))
	tap(s, Command.ULTIMATE)
	run(120)
	check(said("blackfire", s).is_empty() and near(s.kit.charge, 4500, 200), "interrupted in the wind-up, half is lost (%d ticks left)" % s.kit.charge)
	# free to do other things while it flies
	fresh()
	s = azza()
	e = foe(at(10.0, 2.0))
	run(3)
	call_black(s, at(20.0, 0.0, 1.62))
	acted.clear()
	ball(s, chest(e))
	check(not said("fireball").is_empty() and e.health < 200, "she throws balls while the orb is on its way")


# ---- with the others

func _others() -> void:
	# gone under the floor
	var s := azza()
	var k := foe(at(12.0), KOSHEN)
	var e := foe(at(12.0, 2.0))
	run(3)
	k.kit.under = 400
	frost(s, at(12.0))
	run(3)
	black(s, at(12.0))
	run(60)
	check(k.health == k.hero.health and not slowed(k) and e.health < 200, "somebody gone under is not slowed, burst or burnt")
	# the cave-in's rumbling ring frees of the slow
	fresh()
	s = azza()
	k = foe(at(20.0), KOSHEN, 0)
	e = foe(at(12.0))
	run(3)
	var free: bool = not Session.things.frees_slow(e.global_position, tick)
	check(free, "(no cave-in yet)")
	frost(s, at(12.0))
	full(k)
	aim(k, at(12.0))
	k.place(at(14.0) + Vector3(0, 0.02, 0), 0)
	tap(k, Command.ULTIMATE)
	aim(e, e.eye() - fwd * 30.0)
	keys[e.id] = Command.FORWARD
	var went: Array = []
	var from := e.global_position
	for i in 60:
		run(1)
		if Session.things.frees_slow(e.global_position, tick):
			went.append(Vector2(e.global_position.x - from.x, e.global_position.z - from.z).length())
		from = e.global_position
	keys[e.id] = 0
	var fast: float = went.max() * 60.0 if went else 0.0
	check(went.size() > 10 and fast > Tuning.RUN_SPEED * 0.9, "frost does not slow inside a rumbling cave-in (%.1f m/s)" % fast)
	# an unseen Reva is still burnt and splashed
	fresh()
	s = azza()
	var r := foe(at(12.0), REVA)
	run(3)
	full(r)
	tap(r, Command.ULTIMATE)
	run(40)
	check(Session.server.hidden(s, r), "(unseen)")
	ball(s, at(12.0, 1.0, 0.0))
	check(r.health == r.hero.health - 30, "an unseen Reva is splashed like anyone, and shows for it")
	# Morra's kite, peg and Merjensy's lamps can be hurt
	fresh()
	s = azza()
	var mo := foe(at(14.0), MORRA)
	run(20)
	var kite: Things.Thing = null
	for t: Things.Thing in Session.things.all:
		if t.owner == mo.slot and t.ability.thing_target and t.health > 0:
			kite = t
	if kite:
		var had := kite.health
		var shape: Dictionary = kite.ability.thing_shape(kite, tick)
		ball(s, shape.centre)
		check(had - kite.health == 75, "a ball hits Morra's kite for 75 (%d to %d)" % [had, kite.health])
	else:
		check(false, "Morra's kite is up to be shot at")
	fresh()
	s = azza()
	var m := foe(at(22.0), MERJENSY)
	run(3)
	aim(m, at(10.0, 0.0))
	tap(m, Command.ABILITY_2)
	run(50)
	var lamp: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	if lamp:
		var had := lamp.health
		var shape: Dictionary = lamp.ability.thing_shape(lamp, tick)
		var end := drain(s, shape.centre)
		check(end.get("stopped", "") == "thing" and had - lamp.health == mini(had, 50) and said("drain_back").is_empty(), "the drain orb hurts a lamp and takes nothing from it (%d to %d)" % [had, lamp.health])
	else:
		check(false, "a lamp to throw at")
	# a protected tunnel room
	fresh()
	var doors := MapData.room_doors(0, 0)
	if not doors.is_empty():
		s = azza()
		e = foe(at(12.0))
		run(3)
		e.from_room = true
		e.safe_until = tick + 600
		ball(s, chest(e))
		check(e.health == 200, "somebody protected is not hurt")


func _mirror() -> void:
	var a := azza(0, at(0))
	var b := azza(1, at(14.0), -fwd)
	run(3)
	aim(a, chest(b))
	aim(b, chest(a))
	run(2)
	keys[a.id] = Command.FIRE
	keys[b.id] = Command.FIRE
	run(45)
	keys[a.id] = 0
	keys[b.id] = 0
	check(a.health == 125 and b.health == 125, "two of them throw at each other and both are hit (%d, %d)" % [a.health, b.health])
	drain(a, chest(b))
	until("drain_back", 120, a)
	drain(b, chest(a))
	until("drain_back", 120, b)
	check(a.health == 135 and b.health == 135, "and drain each other (%d, %d)" % [a.health, b.health])
	fresh()
	a = azza(0, at(0))
	b = azza(1, at(14.0), -fwd)
	run(3)
	var one := frost(a, at(7.0))
	var two := frost(b, at(7.0))
	check(one != null and two != null and one.crew != two.crew, "a field each")
	full(a)
	full(b)
	aim(a, chest(b))
	aim(b, chest(a))
	acted.clear()
	tap(a, Command.ULTIMATE)
	tap(b, Command.ULTIMATE)
	run(200)
	check(said("black_burst").size() == 2 and a.health < 200 and b.health < 200, "and a Blackfire each (%d, %d)" % [a.health, b.health])


func _death() -> void:
	var s := azza()
	var e := foe(at(12.0))
	run(3)
	full(s)
	aim(s, chest(e))
	tap(s, Command.ULTIMATE)
	run(30)
	Session.server.damage(s, 999, e.id)
	run(120)
	check(said("blackfire").is_empty(), "dying in the wind-up: no orb")
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	call_black(s, chest(e))
	Session.server.damage(s, 999, e.id)
	until("black_burst", 200)
	check(not said("black_burst").is_empty() and e.health < 200, "an orb already off flies on and bursts")
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	aim(s, chest(e))
	run(2)
	keys[s.id] = Command.FIRE
	run(3)
	Session.server.damage(s, 999, e.id)
	keys[s.id] = 0
	run(60)
	check(said("fireball").is_empty() and e.health == 200, "dying before it leaves: no ball")


# ---- cards

func _cards() -> void:
	var none := PackedByteArray([0, 0, 0, 0, 0, 0])
	var own := func(who: Player, i: int, n: int) -> void:
		var c := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
		c[i] = n
		who.kit.mods.own(none, c)
	var s := azza()
	run(3)
	own.call(s, 0, 3)
	var end := ball(s, s.eye() + (fwd + Vector3.UP * 0.7).normalized() * 30.0)
	check(near((end.at - said("fireball")[0].from).length(), 43.0, 0.1), "Far Fire: 1 m a point (%.1f at three)" % (end.at - said("fireball")[0].from).length())
	fresh()
	s = azza()
	var e := foe(at(14.0))
	var out := foe(at(14.0, 2.75))
	run(3)
	own.call(s, 1, 3)
	ball(s, chest(e))
	check(out.health == 170, "Wide Burst: 0.15 m a point (%d)" % (200 - out.health))
	fresh()
	s = azza()
	e = foe(at(12.0, 4.35))
	run(3)
	own.call(s, 2, 3)
	var t := frost(s, at(12.0))
	run(3)
	check(near(Frost.radius_of(t), 4.45, 0.02) and slowed(e), "Wide Frost: 0.15 m a point (%.2f m)" % Frost.radius_of(t))
	fresh()
	s = azza()
	run(3)
	own.call(s, 3, 3)
	t = frost(s, at(12.0))
	check(t.gone - t.lands == 276, "Long Frost: 0.2 s a point (%d ticks)" % (t.gone - t.lands))
	for case: Array in [[4, Kit.ALT, Command.ALT, 720 - 90, "Quick Frost: 0.5 s a point"], [5, Kit.ONE, Command.ABILITY_1, 600 - 72, "Quick Drain: 0.4 s a point"]]:
		fresh()
		s = azza()
		run(3)
		own.call(s, case[0], 3)
		aim(s, at(12.0))
		tap(s, case[2])
		while s.kit.phase[case[1]] == Phase.WINDUP:
			run(1)
		check(near(s.kit.left[case[1]], case[3], 2), "%s (%d ticks left)" % [case[4], s.kit.left[case[1]]])
	fresh()
	s = azza()
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 150, e.id)
	own.call(s, 6, 3)
	drain(s, chest(e))
	until("drain_back", 120)
	check(near(said("drain_back")[0].got, 72, 0.2), "Deep Drain: 4 more a point (%.0f)" % said("drain_back")[0].got)
	fresh()
	s = azza()
	run(3)
	own.call(s, 7, 3)
	black(s, at(12.0))
	t = Session.things.of(s.slot, Kit.ULTIMATE, tick)
	check(t.gone - t.born == 285, "Long Flames: 0.25 s a point (%d ticks)" % (t.gone - t.born))


# ---- her own view: the sleeves end in mid air, so their ends stay out of sight
## Every move goes through azza_body.gd and motion/own.gd as in the game, so this holds whatever is posed there.
##   tests/abilities/azza.sh sleeves

const DT := 1.0 / 60.0
const VIEWS := [70.0, 90.0, 110.0] # the field of view setting
const SHAPES := {"16:9": 16.0 / 9.0, "21:9": 3440.0 / 1440.0}
const CLEAR := 0.01 # metres past the edge of her view, at least


## The end of each arm of her own: the longest edge with nothing across that hangs on the upper arm, and on a
## sleeve closed there, whatever of it reaches furthest back.
func _ends(figure: Node3D) -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin:
			continue
		var bones: Skeleton3D = mi.get_node(mi.skeleton)
		var binds := PackedInt32Array()
		for b in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(b)
			binds.append(bone if bone >= 0 else bones.find_bone(mi.skin.get_bind_name(b)))
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := joints.size() / v.size()
			var on := PackedInt32Array() # the bone each vertex hangs on most
			for i in v.size():
				var most := 0
				for k in per:
					if weights[i * per + k] > weights[i * per + most]:
						most = k
				on.append(binds[joints[i * per + most]])
			var loops := _open_edges(v, a[Mesh.ARRAY_INDEX])
			for arm: String in ["R", "L"]:
				var upper := bones.find_bone("upperarm" + arm)
				var rim := []
				for loop: Array in loops:
					if loop.size() > maxi(rim.size(), 16) and loop.filter(func(i: int) -> bool: return on[i] == upper).size() > loop.size() / 2:
						rim = loop
				var open_ := not rim.is_empty()
				if not open_:
					var root := bones.get_bone_global_rest(upper).origin
					var along := (bones.get_bone_global_rest(bones.find_bone("forearm" + arm)).origin - root).normalized()
					var back := INF
					for i in v.size():
						if on[i] == upper:
							back = minf(back, (v[i] - root).dot(along))
					rim = range(v.size()).filter(func(i: int) -> bool: return on[i] == upper and (v[i] - root).dot(along) < back + 0.02)
				if not rim.is_empty() and (not out.has(arm) or open_ and not out[arm].open):
					out[arm] = {"mesh": mi, "arrays": a, "loop": rim, "open": open_}
	return out


## The loops of edges that have a face on one side only, as vertex numbers.
func _open_edges(v: PackedVector3Array, index: PackedInt32Array) -> Array:
	var spot := {}
	var same := PackedInt32Array()
	var first := PackedInt32Array()
	for i in v.size():
		var key := Vector3i((v[i] * 10000.0).round())
		if not spot.has(key):
			spot[key] = first.size()
			first.append(i)
		same.append(spot[key])
	var edges := {}
	for t in range(0, index.size(), 3):
		for k in 3:
			var x := same[index[t + k]]
			var y := same[index[t + (k + 1) % 3]]
			if x != y:
				var e := Vector2i(mini(x, y), maxi(x, y))
				edges[e] = edges.get(e, 0) + 1
	var next := {}
	for e: Vector2i in edges:
		if edges[e] == 1:
			next.get_or_add(e.x, []).append(e.y)
			next.get_or_add(e.y, []).append(e.x)
	var out := []
	var seen := {}
	for from: int in next:
		if seen.has(from):
			continue
		var loop := []
		var todo := [from]
		seen[from] = true
		while todo:
			var x: int = todo.pop_back()
			loop.append(first[x])
			for y: int in next[x]:
				if not seen.has(y):
					seen[y] = true
					todo.append(y)
		out.append(loop)
	return out


## Where the vertices of one end are now, in the head's own measure: the view field squeezes it from there.
func _skinned(end: Dictionary, p: Player) -> PackedVector3Array:
	var mi: MeshInstance3D = end.mesh
	var bones: Skeleton3D = mi.get_node(mi.skeleton)
	var skin := mi.skin
	var poses: Array[Transform3D] = []
	for b in skin.get_bind_count():
		var bone := skin.get_bind_bone(b)
		if bone < 0:
			bone = bones.find_bone(skin.get_bind_name(b))
		poses.append(bones.get_bone_global_pose(bone) * skin.get_bind_pose(b))
	var v: PackedVector3Array = end.arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = end.arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = end.arrays[Mesh.ARRAY_WEIGHTS]
	var per := joints.size() / v.size()
	var to := p.head.global_transform.affine_inverse() * bones.global_transform
	var out := PackedVector3Array()
	for i: int in end.loop:
		var at_ := Vector3.ZERO
		for k in per:
			if weights[i * per + k] > 0.0:
				at_ += poses[joints[i * per + k]] * v[i] * weights[i * per + k]
		out.append(to * at_)
	return out


## How far (m) a whole end is outside what she sees: of the sides of her view the one it is furthest past.
## Below 0 some of it may be in the picture. `squeeze` and `fov` are what ui/apply.gd set, `shape` the screen.
func _outside(points: PackedVector3Array, squeeze: Vector3, camera: Camera3D, shape: float) -> float:
	var t := tan(deg_to_rad(camera.fov) / 2.0)
	var w := t * shape
	var seen := camera.transform.orthonormalized().affine_inverse()
	var past := [INF, INF, INF, INF, INF]
	for q in points:
		var c := seen * (q * squeeze)
		past[0] = minf(past[0], (c.y + t * c.z) / sqrt(1.0 + t * t)) # above
		past[1] = minf(past[1], (-c.y + t * c.z) / sqrt(1.0 + t * t)) # below
		past[2] = minf(past[2], (c.x + w * c.z) / sqrt(1.0 + w * w)) # right
		past[3] = minf(past[3], (-c.x + w * c.z) / sqrt(1.0 + w * w)) # left
		past[4] = minf(past[4], c.z + camera.near) # behind
	return past.max()


## One frame of her own arms. `how`: see `ways` below.
func _arm_frame(body: Node3D, p: Player, how: int, i: int, slot: int, phase: int, t: float) -> void:
	var time := i * DT
	p.velocity = Vector3.ZERO
	p.grounded = true
	p.view.rotation.y = 0.0
	p.head.rotation.x = 0.0
	if how == 1:
		p.view.rotation.y = 2.4 * sin(time * 7.0)
		p.head.rotation.x = 0.4 * sin(time * 5.3)
	elif how == 2: # flicked right up, right down and round
		var beat := int(time / 0.4)
		p.head.rotation.x = [1.55, -1.55, 0.0, 1.55, 0.0, -1.55][beat % 6]
		p.view.rotation.y = [0.0, 1.6, -1.2, 0.4, -2.0][beat % 5]
	elif how == 3:
		var hop := fmod(time, 1.1)
		p.grounded = hop > 0.6
		p.velocity = Vector3(6.0 * signf(sin(time * 2.1)), 0.0 if p.grounded else 7.0 - 24.0 * hop, -7.0 * signf(sin(time * 1.3)))
	elif how == 4 and i % 20 == 0:
		body._on_hurt(90)
	body.show_act(slot, phase, t, DT)


func _sleeves() -> void:
	seed(7)
	var p := azza(0, at(0.0))
	p.is_local = true
	var body: Node3D = BodyScript.new()
	body.player = p
	add_child(body)
	var views: Node = ApplyScript.new() # not in the tree: only its view field is wanted
	views.settings = SettingsScript.new()
	var ends := _ends(body.figure)
	check(ends.size() == 2, "both of her own arms have an end to watch (%s)" %
			[", ".join(ends.keys().map(func(k: String) -> String: return "%s: %d vertices, %s" % [k, ends[k].loop.size(), "open" if ends[k].open else "closed"]))])
	var moves := {"nothing for 15 s": -1, "a fireball": Kit.WEAPON, "the cold field": Kit.ALT, "Drain": Kit.ONE,
			"Blackfire": Kit.ULTIMATE, "going down": -2}
	var ways := ["standing", "turning fast", "looking right up and down", "running and jumping", "being shot"]
	for move: String in moves:
		var slot: int = moves[move]
		var worst := INF
		var when := ""
		for how in ways.size():
			var steps: Array = [] # [slot, phase, seconds into it]
			if slot >= 0:
				var a: Ability = p.hero.abilities[slot]
				for n in 2:
					for k in a.windup:
						steps.append([slot, Ability.Phase.WINDUP, k * DT])
					for k in a.active:
						steps.append([slot, Ability.Phase.ACTIVE, k * DT])
					for k in a.recover:
						steps.append([slot, Ability.Phase.RECOVER, k * DT])
					for k in 100:
						steps.append([-1, 0, 0.0])
			else:
				for k in (900 if move.begins_with("nothing") else 240):
					steps.append([-1, 0, 0.0])
			p.alive = true
			for i in 90: # settled first, then watched
				_arm_frame(body, p, 0, i, -1, 0, 0.0)
			p.alive = slot != -2
			for i in steps.size():
				_arm_frame(body, p, how, i, steps[i][0], steps[i][1], steps[i][2])
				if not body.figure.visible:
					continue
				var here := {}
				for arm: String in ends:
					here[arm] = _skinned(ends[arm], p)
				for view: float in VIEWS:
					views.settings.view = view
					views.look_through(p)
					for shape: String in SHAPES:
						for arm: String in ends:
							var by := _outside(here[arm], p.head.scale, p.camera, SHAPES[shape])
							if by < worst:
								worst = by
								when = "%s sleeve, %s, %.2f s in, view %d, %s" % [arm, ways[how], i * DT, view, shape]
				p.head.scale = Vector3.ONE
		check(worst > CLEAR, "%-22s sleeve ends out of sight: worst %+.3f m (%s)" % [move + ":", worst, when])
	p.alive = true
	p.velocity = Vector3.ZERO
	p.grounded = true
	p.is_local = false
	body.queue_free()
	views.free()
