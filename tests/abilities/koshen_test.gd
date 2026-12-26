extends "res://tests/abilities/rules_test.gd"
## Koshen's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are
## from HEROES.md and kits/BUILD.md. The whole-map check of where holes may lead is koshen_map_test.
##   tests/abilities/koshen.sh            everything
##   tests/abilities/koshen.sh dig        one part

const HeroLink := preload("res://main/heroes_link.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Reveals := preload("res://net/reveals.gd")
const Things := preload("res://abilities/things.gd")

## A lamp or a peg: something the other crew can shoot. Stands in for Merjensy's and Morra's.
class Peg extends "res://abilities/ability.gd":
	func _init() -> void:
		thing_target = true
		thing_radius = 0.3
		thing_height = 0.8


var KOSHEN := Heroes.find("koshen")
var B := Command.ULTIMATE


func _ready() -> void:
	rng.seed = 5
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 3
	game.bot_count = 0
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	map.doors_open = true
	var parts := ["numbers", "claws", "rubble", "dig", "travel", "legal", "rooms", "shut", "listen", "cave", "sunday", "death", "charge", "things", "replay", "pick", "react"]
	var only := OS.get_cmdline_user_args()
	for part: String in parts:
		if only and part not in only:
			continue
		print("== ", part)
		fresh()
		await call("_" + part)
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


# ---- helpers

func koshen(crew := 0, at := YARD) -> Player:
	return someone(crew, at, KOSHEN)


## Looks at `at`, holds E a moment and lets go. Returns the two holes.
func dig(p: Player, at: Vector3) -> Array:
	aims[p.id] = at
	tap(p, Command.ABILITY_2)
	var ends := Dig.ends(Session.things, p.slot, Kit.TWO, tick)
	ends.sort_custom(func(a: Things.Thing, b: Things.Thing) -> bool: return a.extra < b.extra)
	return ends


## Digs from `from` to `to` and waits until the holes are open. Koshen is moved out of the way after.
func holes(k: Player, from: Vector3, to: Vector3) -> Array:
	k.place(from + Vector3(0, 0.02, 0), 0)
	run(2)
	var ends := dig(k, to)
	run(60)
	k.place(from + Vector3(9, 0.02, 9), 0)
	run(2)
	return ends


func put(p: Player, at: Vector3, yaw := 0.0) -> void:
	p.place(at + Vector3(0, 0.02, 0), yaw)
	p.safe_until = 0


## Walks `p` along the way it looks until it goes under or `ticks` pass. True if it went under.
func walk_in(p: Player, to: Vector3, ticks := 90) -> bool:
	aims[p.id] = Vector3(to.x, p.eye().y, to.z)
	keys[p.id] = Command.FORWARD
	for i in ticks:
		run(1)
		if p.kit.under > 0:
			keys[p.id] = 0
			return true
	keys[p.id] = 0
	return false


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func toll(s: Player) -> void:
	full(s)
	tap(s, Command.ULTIMATE)


func bell_on(owner: Player, at: Vector3) -> Things.Thing:
	var t := Session.things.add(owner, Kit.TWO, at, tick - 20, tick, tick + 240, 300)
	run(1)
	return t


# ---- the numbers

func _numbers() -> void:
	var h: RefCounted = Heroes.all()[KOSHEN]
	check(h.health == 250 and h.speed == 7.0 and not h.many and h.gun == null, "250 health, runs like anyone, no gun")
	var claws: Ability = h.abilities[Kit.WEAPON]
	check(claws.damage == 50 and claws.reach == 2.5 and claws.windup + claws.recover == 36, "claws: 50 a swipe, every 0.6 s, 2.5 m")
	var rubble: Ability = h.abilities[Kit.ALT]
	check(rubble.damage == 50 and rubble.windup + rubble.recover == 54 and rubble.speed == 30.0, "rubble: 50, every 0.9 s, 30 m/s")
	var listen: Ability = h.abilities[Kit.ONE]
	check(listen.windup == 24 and listen.active == 180 and listen.wait == 600 and listen.reach == 18.0, "listen: 0.4 s plant, up to 3 s, 10 s wait, 18 m")
	var d: Ability = h.abilities[Kit.TWO]
	check(d.windup == 54 and d.wait == 840 and d.stay == 360, "dig: 0.9 s, open 6 s, 14 s wait")
	var cave: Ability = h.abilities[Kit.ULTIMATE]
	check(cave.cost == 9000 and cave.windup == 120 and cave.damage == 100 and cave.hold == 150 and cave.radius == 6.0 and cave.rise == 1.5 and cave.reach == 20.0,
			"cave-in: 150 s charge, 2 s, 100 damage, held 2.5 s, 6 m, 1.5 m, aimed to 20 m")
	check(Kit.UNDER_TICKS == 36 and Kit.HOLE_REST == 60, "under for 0.6 s, no hole again for 1 s")


# ---- claws

func _claws() -> void:
	var k := koshen()
	var near := someone(1, YARD + Vector3(0, 0, -2.7))
	var side := someone(1, YARD + Vector3(0, 0, -2).rotated(Vector3.UP, deg_to_rad(40)))
	var wide := someone(1, YARD + Vector3(0, 0, -2).rotated(Vector3.UP, deg_to_rad(-80)))
	var far := someone(1, YARD + Vector3(0, 0, -3.3))
	var friend := someone(0, YARD + Vector3(0, 0, -1.3))
	run(5)
	keys[k.id] = Command.FIRE
	var landed: Array = []
	var before := 200
	for i in 90:
		run(1)
		if near.health < before:
			landed.append(i)
			before = near.health
	check(landed.size() >= 2 and landed[0] == 9 and landed[1] - landed[0] == 36, "the first swipe lands 0.15 s in, then one every 0.6 s (ticks %s)" % [landed])
	check(near.health == 200 - 50 * landed.size(), "50 damage each, 2.5 m reaching to the near side of them")
	check(side.health == near.health, "40 degrees to the side is in the sweep, and it hits several at once")
	check(wide.health == 200 and far.health == 200 and friend.health == 200, "not 80 degrees off, not 3.3 m off, not a friend")
	fresh()
	k = koshen(0, Vector3(-58, 0, -12))
	var hidden := someone(1, Vector3(-55.2, 0, -15.1))
	aims[k.id] = hidden.global_position + Vector3(0, 1, 0)
	keys[k.id] = Command.FIRE
	seconds(1)
	check(hidden.health == 200, "a swipe does not go through a wall")


# ---- rubble

func _rubble() -> void:
	var k := koshen()
	var at12 := someone(1, YARD + Vector3(0, 0, -12))
	run(5)
	aims[k.id] = k.eye() + Vector3(0, 0, -10) # level
	var ground := 0.0
	keys[k.id] = Command.ALT
	var thrown := -1
	var hit := -1
	for i in 120:
		run(1)
		if thrown < 0 and acted.any(func(a: Dictionary) -> bool: return a.ability == "rubble_throw"):
			thrown = i
			keys[k.id] = 0
		if hit < 0 and at12.health < 200:
			hit = i
	check(thrown == 18, "it leaves the hand 0.3 s in (tick %d)" % thrown)
	check(at12.health == 150, "50 damage")
	check(hit - thrown in range(21, 27), "30 m/s: 12 m takes 0.4 s (%d ticks)" % (hit - thrown))
	var end: Dictionary = acted.filter(func(a: Dictionary) -> bool: return a.ability == "rubble")[0]
	ground = end.at.y
	check(ground < 0.6, "thrown level at 12 m it has dropped to %.2f m: an arc" % ground)
	# the drop over distance
	fresh()
	k = koshen()
	run(3)
	aims[k.id] = k.eye() + Vector3(0, 0, -10)
	tap(k, Command.ALT)
	run(150)
	end = acted.filter(func(a: Dictionary) -> bool: return a.ability == "rubble")[0]
	check(end.met == "wall" and flat(end.at, YARD) > 12.0 and flat(end.at, YARD) < 17.0, "thrown level it comes down %.1f m out: weak past 12 m" % flat(end.at, YARD))
	# aimed up, it stops at 30 m
	aims[k.id] = k.eye() + Vector3(0, 4, -10)
	acted.clear()
	tap(k, Command.ALT)
	run(200)
	end = acted.filter(func(a: Dictionary) -> bool: return a.ability == "rubble")[0]
	check((end.at as Vector3).distance_to(k.eye()) < 30.2, "nothing past 30 m (ends %.1f m away)" % (end.at as Vector3).distance_to(k.eye()))
	# holding the button: one every 0.9 s
	acted.clear()
	keys[k.id] = Command.ALT
	run(170)
	var throws := acted.filter(func(a: Dictionary) -> bool: return a.ability == "rubble_throw").map(func(a: Dictionary) -> int: return a.tick)
	check(throws.size() == 3 and throws[1] - throws[0] == 54 and throws[2] - throws[1] == 54, "one every 0.9 s (%s)" % [throws])
	# walls stop it
	fresh()
	k = koshen(0, Vector3(-58, 0, -12))
	var hidden := someone(1, Vector3(-55.2, 0, -15.1))
	aims[k.id] = hidden.global_position + Vector3(0, 1.3, 0)
	tap(k, Command.ALT)
	run(60)
	check(hidden.health == 200, "a wall stops it")
	# a bell takes it
	fresh()
	k = koshen()
	var sun := someone(1, YARD + Vector3(0, 0, -9), SUNDAY)
	run(3)
	var bell := bell_on(sun, sun.global_position)
	aims[k.id] = sun.global_position + Vector3(0, 1.4, 0)
	tap(k, Command.ALT)
	run(50)
	check(sun.health == 350 and bell.health == 250, "a bell takes it (%d of 300 left)" % bell.health)


# ---- digging

func _dig() -> void:
	var k := koshen()
	run(5)
	var target := YARD + Vector3(0, 0, -8)
	for d: float in [2.0, 4.0, 8.0, 14.0, 25.0]:
		aims[k.id] = YARD + Vector3(0, 0, -d)
		run(1)
		var c := Command.new()
		c.aim_at(k.eye(), aims[k.id])
		var found := Dig.plan(k, c.yaw, c.pitch, Session.things)
		var want := clampf(d, 4.0, 14.0)
		check(absf(flat(found.exit, k.global_position) - want) < 0.06, "looking at the floor %d m off puts the exit %d m off" % [d, want])
	aims[k.id] = k.eye() + Vector3(0, 2, -10)
	run(1)
	var c := Command.new()
	c.aim_at(k.eye(), aims[k.id])
	check(absf(flat(Dig.plan(k, c.yaw, c.pitch, Session.things).exit, k.global_position) - 14.0) < 0.06, "looking up, 14 m")
	aims[k.id] = target
	keys[k.id] = Command.ABILITY_2
	run(30)
	check(Dig.ends(Session.things, k.slot, Kit.TWO, tick).is_empty() and k.kit.phase[Kit.TWO] == Phase.READY, "holding the key only aims")
	keys[k.id] = 0
	run(1)
	var ends := Dig.ends(Session.things, k.slot, Kit.TWO, tick)
	ends.sort_custom(func(a: Things.Thing, b: Things.Thing) -> bool: return a.extra < b.extra)
	check(ends.size() == 2 and ends[0].pos.distance_to(k.global_position) < 0.05 and ends[1].pos.distance_to(target) < 0.1, "letting go: an entrance at his feet and an exit where he looked")
	var lands: int = ends[0].lands
	check(lands - tick == 54 and ends[0].gone - lands == 360, "0.9 s of scraping, then open for 6 s")
	var stood := k.global_position
	var other := someone(1, YARD + Vector3(0, 0, -2.2))
	keys[k.id] = Command.FORWARD | Command.FIRE | Command.JUMP
	run(40)
	check(k.global_position.distance_to(stood) < 0.02 and other.health == 200, "he stands still while he digs: no walking, jumping or clawing")
	keys[k.id] = 0
	run(20)
	check(ends[0].stands(tick) and ends[1].stands(tick), "both open together")
	run(30)
	check(k.kit.under == 0 and k.global_position.distance_to(stood) < 0.05, "he is standing on it: it does not take him on its own")
	keys[k.id] = Command.JUMP
	run(1)
	keys[k.id] = 0
	var went := false
	for i in 60:
		run(1)
		went = went or k.kit.under > 0
	check(went, "a hop takes him down")
	while tick < ends[0].gone + 1:
		run(1)
	run(1)
	check(k.kit.phase[Kit.TWO] == Phase.WAITING or k.kit.phase[Kit.TWO] == Phase.RECOVER, "the wait starts when the holes close")
	while tick < ends[0].gone + 835:
		run(1)
	check(not k.kit.can_use(Kit.TWO), "not ready 13.9 s after they close")
	run(10)
	check(k.kit.can_use(Kit.TWO), "ready 14 s after")


# ---- going through

func _travel() -> void:
	var k := koshen(0, YARD + Vector3(9, 0, 9))
	var a := YARD
	var b := YARD + Vector3(0, 0, -10)
	var ends := holes(k, a, b)
	var friend := someone(0, YARD + Vector3(0, 0, 2))
	run(2)
	var went := walk_in(friend, a)
	check(went and flat(friend.global_position, a) <= 0.6, "walking onto the middle takes you (%.2f m from it)" % flat(friend.global_position, a))
	var faced := friend.yaw
	var t0 := tick
	var seen_under := false
	var at_exit := -1
	keys[friend.id] = Command.FIRE | Command.FORWARD | Command.JUMP
	var from := friend.global_position
	var enemy := someone(1, a + Vector3(0, 0, 2.3))
	aims[enemy.id] = from + Vector3(0, 0.8, 0)
	keys[enemy.id] = Command.FIRE
	var hurt := friend.health
	for i in 36:
		run(1)
		if friend.kit.under > 0:
			seen_under = seen_under or friend.kit.act() == Kit.ACT_UNDER
		elif at_exit < 0:
			at_exit = tick - t0
			break
	check(seen_under and at_exit in [35, 36], "hidden for 0.6 s (%d ticks)" % at_exit)
	check(flat(friend.global_position, b) < 0.1 and absf(angle_difference(friend.yaw, faced)) < 0.01, "then up out of the other one, facing the same way")
	check(friend.health == hurt, "under, nothing hits you")
	keys[enemy.id] = 0
	keys[friend.id] = 0
	Session._drop(enemy.id)
	run(5)
	keys[friend.id] = Command.JUMP
	run(1)
	keys[friend.id] = 0
	run(40)
	check(friend.kit.under == 0, "no using a hole again for 1 s")
	run(30)
	keys[friend.id] = Command.JUMP
	run(1)
	keys[friend.id] = 0
	var back := false
	for i in 50:
		run(1)
		back = back or friend.kit.under > 0
	run(40)
	check(back and flat(friend.global_position, a) < 0.3, "and both directions")
	# edges of the middle
	var probe := someone(0, b + Vector3(8, 0, 0))
	run(1)
	var exit: Things.Thing = ends[1]
	var c := Command.new()
	c.tick = tick
	for d: float in [0.59, 0.61]:
		probe.global_position = exit.pos + Vector3(d, 0, 0)
		var to: Vector3 = exit.ability.takes(exit, probe, c, exit.pos + Vector3(2, 0, 0), true)
		check((to != Vector3.INF) == (d < 0.6), "%.2f m from the middle %s" % [d, "takes" if d < 0.6 else "does not"])
	# an enemy can use it
	fresh()
	k = koshen(0, YARD + Vector3(9, 0, 9))
	holes(k, a, b)
	var foe := someone(1, a + Vector3(2.5, 0, 0))
	run(2)
	check(walk_in(foe, a), "the other crew can go through it too")
	run(40)
	check(flat(foe.global_position, b) < 0.5, "and comes out at the other end")
	# nothing while under
	fresh()
	k = koshen(0, YARD + Vector3(9, 0, 9))
	holes(k, a, b)
	var sun := someone(1, a + Vector3(2.5, 0, 0), SUNDAY)
	var victim := someone(0, a + Vector3(0, 0, 2.0))
	run(2)
	walk_in(sun, a)
	keys[sun.id] = Command.FIRE | Command.ABILITY_1
	full(sun)
	var acts := acted.size()
	var held_charge := sun.kit.charge
	run(20)
	keys[sun.id] = Command.ULTIMATE
	run(10)
	keys[sun.id] = 0
	check(victim.health == 200 and sun.kit.shield() == 0.0 and sun.kit.charge == held_charge and acted.size() == acts, "under, you cannot do anything")
	# not counted on the point
	fresh()
	game.rules.debug_skip_vote()
	run(1, true)
	var under := someone(1, Vector3(3, 0.4, 3))
	var mine := someone(0, Vector3(-3, 0.4, -3))
	run(30, true)
	check(game.rules.capture == 0.0, "(both crews on the point: nothing moves)")
	under.kit.under = 100
	run(30, true)
	check(game.rules.capture != 0.0, "someone under the ground does not count for the point")


# ---- where a hole may be

func _plan_at(k: Player, from: Vector3, to: Vector3) -> Dictionary:
	put(k, from)
	run(3)
	var d := to - k.global_position
	return Dig.plan(k, atan2(-d.x, -d.z), Dig.pitch_for(flat(to, k.global_position), k.hero.eye), Session.things)


func _why(k: Player, from: Vector3, to: Vector3) -> String:
	var found := _plan_at(k, from, to)
	return "" if found.ok else found.why


func _legal() -> void:
	var k := koshen()
	check(_why(k, YARD, YARD + Vector3(0, 0, -8)) == "", "open ground is fine")
	var on_point := _plan_at(k, Vector3(-12, 0, 0), Vector3(-4, 0, 0))
	check(on_point.ok and absf(on_point.exit.y - 0.4) < 0.05, "so is the point, 0.4 up (%.2f)" % on_point.exit.y)
	check(_why(k, Vector3(-4, 0.4, 0), Vector3(-13, 0, 0)) == "", "and from the point down")
	put(k, YARD + Vector3(0, 3, 0))
	k.step(Command.new())
	check(Dig.plan(k, 0.0, -0.2, Session.things).why == "air", "not from the air")
	# every kind of thing that is too high or too steep
	var decks := 0
	var deck_ok := 0
	var ramps := 0
	var ramp_ok := 0
	for r in MapData.ramps():
		var box: AABB = r.box
		var mid := box.get_center()
		for side: Vector3 in [Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 8), Vector3(0, 0, -8)]:
			var from := Vector3(mid.x, 0, mid.z) + side
			put(k, from)
			run(2)
			if not k.grounded or k.global_position.y > 0.1:
				continue
			ramps += 1
			ramp_ok += int(_why(k, from, Vector3(mid.x, 0, mid.z)) == "")
			break
	check(ramps > 3 and ramp_ok == 0, "never on a ramp or stairs (%d tried, %d let through)" % [ramps, ramp_ok])
	for item: Dictionary in MapData.solid_items():
		var box: AABB = item.box
		if box.end.y < 0.6 or box.size.x < 2.0 or box.size.z < 2.0 or item.kind in ["floor"]:
			continue
		var top := Vector3(box.get_center().x, box.end.y, box.get_center().z)
		for side: Vector3 in [Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 8), Vector3(0, 0, -8)]:
			var from := Vector3(top.x, 0, top.z) + side
			put(k, from)
			run(2)
			if not k.grounded or k.global_position.y > 0.1:
				continue
			decks += 1
			var found := _plan_at(k, from, Vector3(top.x, 0, top.z))
			deck_ok += int(found.ok and found.exit.y > 0.45)
			break
	check(decks >= 8 and deck_ok == 0, "never up on a deck, balcony, roof or block (%d tried, %d let through)" % [decks, deck_ok])
	check(_why(k, Vector3(-70, 0, 0), Vector3(-80, 0, 0)) == "shut", "never into a spawn room")
	check(_why(k, Vector3(-62, 0, 24), Vector3(-62, 0, 29)) in ["no floor", "no room", "out of bounds", "height"], "never through the outer wall")
	var wall_from := Vector3(-72, 0, 20)
	put(k, wall_from)
	run(2)
	check(_why(k, wall_from, wall_from + Vector3(0, 0, 9)) != "", "nor out of bounds from a corner")
	# the cart
	var cart := Vector3(-62, 0.8, -8)
	Session.cart.clear()
	Session.cart._legs.append(Session.Cart.Leg.new())
	for i in 200:
		Session.cart._poses[tick - 50 + i] = Transform3D(Basis.IDENTITY, cart)
	var from := Vector3(-62, 0, 4)
	check(_why(k, from, Vector3(-62, 0, -8)) == "cart", "not inside the cart")
	check(_why(k, from, Vector3(-62, 0, -5.2)) == "cart", "nor within 1 m of its end")
	check(_why(k, from, Vector3(-62, 0, -4.3)) == "", "1.3 m from it is fine")
	Session.cart.clear()
	check(_why(k, Vector3(-62, 0, 4), Vector3(-62, 0, -8)) == "", "(the same spot without a cart)")


## Every spot inside every tunnel room, from all round it, both ends of the map.
func _rooms() -> void:
	var k := koshen()
	var tried := 0
	var through := 0
	var into := 0
	var barred := 0
	for open: bool in [true, false]:
		map.doors_open = open
		for crew in 2:
			for room: Dictionary in MapData._ROOMS:
				for b: Array in room.space:
					var box := AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]))
					if crew == 1:
						box = MapData.rotate_box(box)
					var x := box.position.x + 0.5
					while x < box.end.x:
						var z := box.position.z + 0.5
						while z < box.end.z:
							var inside := Vector3(x, 0, z)
							z += 1.5
							if MapData.room_of(crew, inside + Vector3(0, 0.1, 0)) < 0:
								continue
							for i in 8:
								var from := inside + Vector3(9, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
								if MapData.room_of(crew, from) >= 0 or MapData.segment_blocked(from + Vector3(0, 2.0, 0), from + Vector3(0, 0.3, 0)):
									continue
								k.global_position = from + Vector3(0, 0.02, 0)
								k.grounded = true
								var d := inside - from
								var found := Dig.plan(k, atan2(-d.x, -d.z), Dig.pitch_for(9.0, k.hero.eye), Session.things)
								tried += 1
								into += int(found.ok)
							# and from inside, to anywhere
							for i in 8:
								k.global_position = inside + Vector3(0, 0.02, 0)
								k.grounded = true
								var found := Dig.plan(k, i * TAU / 8.0, Dig.pitch_for(10.0, k.hero.eye), Session.things)
								through += int(found.ok)
							barred += 1
						x += 1.5
	map.doors_open = true
	check(tried > 200 and into == 0, "no hole leads into a tunnel room, doors open or shut (%d aimed in)" % tried)
	check(barred > 50 and through == 0, "nor can one be dug from inside (%d spots)" % barred)
	# the cave-in too
	var cave: Ability = k.hero.abilities[Kit.ULTIMATE]
	var cave_tried := 0
	var cave_ok := 0
	for crew in 2:
		for room in 2:
			for spot: Vector3 in MapData.tunnel_spots(crew, room):
				k.global_position = spot + Vector3(0, 0.02, 0)
				for i in 8:
					var found: Dictionary = cave.plan(k, i * TAU / 8.0, -0.35, Session.things)
					if found.ok:
						cave_ok += int(MapData.room_of(0, found.at) >= 0 or MapData.room_of(1, found.at) >= 0)
					cave_tried += 1
	check(cave_tried > 100 and cave_ok == 0, "a cave-in cannot be aimed into a room (%d aims)" % cave_tried)


# ---- what shuts and closes

func _shut() -> void:
	var k := koshen(0, YARD + Vector3(9, 0, 9))
	var a := YARD
	var b := YARD + Vector3(0, 0, -10)
	for over: Vector3 in [a, b]:
		fresh()
		k = koshen(0, YARD + Vector3(9, 0, 9))
		var ends := holes(k, a, b)
		var owner := someone(1, YARD + Vector3(-6, 0, 8), SUNDAY)
		run(2)
		var bell := bell_on(owner, over)
		var p := someone(0, a + Vector3(0, 0, 3.5))
		run(2)
		var went := false
		if over == a: # from inside the bell
			put(p, a + Vector3(1.2, 0, 0))
			run(20)
			went = walk_in(p, a, 40)
		else:
			went = walk_in(p, a, 40)
		check(not went, "a bell over the %s shuts the way" % ("entrance" if over == a else "exit"))
		bell.gone = tick
		run(2)
		put(p, a + Vector3(0, 0, 2.5))
		run(5)
		check(walk_in(p, a), "and it works again when the bell has gone")
		if over == b:
			fresh()
			k = koshen(0, YARD + Vector3(9, 0, 9))
			holes(k, a, b)
			owner = someone(1, YARD + Vector3(-6, 0, 8), SUNDAY)
			p = someone(0, a + Vector3(0, 0, 2.5))
			run(2)
			walk_in(p, a)
			bell = bell_on(owner, b)
			run(50)
			check(Session.things.over(p.global_position, tick) == bell, "someone already under comes up inside a bell that fell on the exit")
	# the cart
	fresh()
	k = koshen(0, YARD + Vector3(9, 0, 9))
	var ends := holes(k, a, b)
	var p := someone(0, a + Vector3(0, 0, 2.5))
	run(2)
	walk_in(p, a)
	var back := Transform3D(Basis.IDENTITY, b + Vector3(0, 0.8, 2.6)).affine_inverse()
	ends[0].ability.meets_cart(Session.things, ends[1], back, tick)
	run(50)
	check(ends[0].gone <= tick and ends[1].gone <= tick, "the cart rolls over one: both close")
	check(flat(p.global_position, b) < 0.5, "whoever was under still comes out")
	# the real cart, rolled onto the entrance
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	var path := MapData.route_path(0, game.rules.routes[0])
	var ahead := MapData.path_point(path, game.rules.cart_s + 6.0)
	var holder := someone(0, game.rules.cart_pos + Vector3(0, 0, 3))
	k = koshen(0, ahead + Vector3(8, 0, 8))
	var made := [Session.things.add(k, Kit.TWO, ahead, tick, tick + 1, tick + 400), Session.things.add(k, Kit.TWO, ahead + Vector3(10, 0, 0), tick, tick + 1, tick + 400)]
	made[1].extra = 1
	var closed := -1
	for i in 300:
		holder.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
		run(1, true)
		if closed < 0 and made[0].gone - tick <= 12:
			closed = i
	check(closed >= 0 and made[1].gone <= tick, "a moving cart closes them (after %d ticks)" % closed)


# ---- listening

func _listen() -> void:
	var k := koshen()
	var walker := someone(1, YARD + Vector3(10, 0, 0))
	var still := someone(1, YARD + Vector3(0, 0, 10))
	var jumper := someone(1, YARD + Vector3(-8, 0, 0))
	var far := someone(1, YARD + Vector3(0, 0, -19))
	var friend := someone(0, YARD + Vector3(3, 0, 3))
	run(5)
	var stood := k.global_position
	tap(k, Command.ABILITY_1)
	check(k.kit.phase[Kit.ONE] == Phase.WINDUP, "Q plants the sign")
	keys[k.id] = Command.FORWARD | Command.JUMP | Command.FIRE | Command.ALT
	keys[walker.id] = Command.FORWARD
	keys[far.id] = Command.FORWARD
	keys[friend.id] = Command.FORWARD
	aims[walker.id] = walker.eye() + Vector3(0, 0, 5)
	aims[far.id] = far.eye() + Vector3(5, 0, 0)
	run(20)
	check(acted.filter(func(a: Dictionary) -> bool: return a.ability == "pulse").is_empty(), "nothing is heard while it is being planted (0.4 s)")
	run(10)
	var pulses := func() -> Array: return acted.filter(func(a: Dictionary) -> bool: return a.ability == "pulse")
	check(pulses.call().size() >= 1, "then it listens")
	var from_z := walker.global_position.z
	for i in 60:
		aims[walker.id] = walker.eye() + Vector3(0, 0, 5 if i / 15 % 2 == 0 else -5)
		run(1)
	check(k.global_position.distance_to(stood) < 0.02 and not acted.any(func(a: Dictionary) -> bool: return a.ability in ["swing", "rubble_throw"]), "he stays put: no walking, jumping, clawing or throwing")
	var list: Array = pulses.call()
	check(list.size() >= 4 and list[1].tick - list[0].tick == 18 and list[2].tick - list[1].tick == 18, "one pulse every 0.3 s")
	var heard := {}
	for a: Dictionary in list:
		for id: int in a.heard:
			heard[id] = true
	check(heard.has(walker.id), "an enemy walking within 18 m is heard")
	check(not heard.has(still.id), "one standing still is not")
	check(not heard.has(far.id), "nor one 19 m off")
	check(not heard.has(friend.id), "nor a friend")
	var mine: Array = Session.reveals.said(0, tick)
	check(mine.size() > 0 and Session.reveals.said(1, tick).is_empty(), "the spots go to his crew and nobody else")
	check(mine.all(func(s: Array) -> bool: return (s[0] as Vector3).distance_to(walker.global_position) < 4.0), "each is where the walker stood a moment ago")
	keys[walker.id] = 0
	run(130)
	check(k.kit.phase[Kit.ONE] == Phase.WAITING or k.kit.phase[Kit.ONE] == Phase.RECOVER, "3 s at most")
	k.kit.phase[Kit.ONE] = Phase.READY
	keys[k.id] = 0
	put(k, YARD)
	run(5)
	tap(k, Command.ABILITY_1)
	run(50)
	acted.clear()
	keys[jumper.id] = Command.JUMP
	run(1)
	keys[jumper.id] = 0
	var air := {}
	var landed := {}
	for i in 70:
		run(1)
		for a: Dictionary in acted:
			if jumper.id in a.get("heard", []):
				(air if not jumper.grounded else landed)[a.tick] = true
		acted.clear()
	check(air.is_empty() and not landed.is_empty(), "in the air does not count; landing does")
	# how long, and stopping early
	fresh()
	k = koshen()
	run(3)
	tap(k, Command.ABILITY_1)
	run(21)
	var began := tick
	while k.kit.phase[Kit.ONE] != Phase.ACTIVE:
		run(1)
	began = tick
	while k.kit.phase[Kit.ONE] == Phase.ACTIVE:
		run(1)
	check(tick - began == 180, "it lasts 3 s (%d ticks)" % (tick - began))
	check(absi(k.kit.left[Kit.ONE] - 600) <= 1, "then 10 s wait")
	fresh()
	k = koshen()
	run(3)
	tap(k, Command.ABILITY_1)
	run(60)
	tap(k, Command.ABILITY_1)
	check(k.kit.phase[Kit.ONE] != Phase.ACTIVE, "Q again stops it early")
	keys[k.id] = Command.FORWARD
	var from := k.global_position
	run(30)
	check(k.global_position.distance_to(from) > 1.0, "and he can move at once")
	# not a room or a bell
	fresh()
	k = koshen(0, Vector3(-60, 0, -10))
	var inside := someone(1, MapData.tunnel_spots(0, 0)[0])
	var bel := someone(1, Vector3(-66, 0, -10))
	var owner := someone(0, Vector3(-66, 0, 8), SUNDAY)
	run(3)
	bell_on(owner, bel.global_position)
	var near := flat(inside.global_position, k.global_position)
	tap(k, Command.ABILITY_1)
	for i in 90:
		keys[inside.id] = Command.FORWARD if i % 20 < 10 else Command.BACK
		keys[bel.id] = keys[inside.id]
		run(1)
	var spots: Array = Session.reveals.said(0, tick)
	check(near < 18.0 and spots.all(func(s: Array) -> bool: return MapData.room_of(0, s[0]) < 0 and flat(s[0], bel.global_position) > 2.0),
			"nobody in a tunnel room or under a bell is given away")


# ---- the floor gives way

func _cave_at(k: Player, at: Vector3) -> Things.Thing:
	full(k)
	aims[k.id] = at
	tap(k, Command.ULTIMATE)
	return Session.things.of(k.slot, Kit.ULTIMATE, tick)


func _cave() -> void:
	var k := koshen()
	var at := YARD + Vector3(0, 0, -12)
	var inside := someone(1, at + Vector3(-5.8, 0, 0))
	var out := someone(1, at + Vector3(0, 0, 6.2))
	var friend := someone(0, at + Vector3(0, 0, 2))
	var runner := someone(1, at + Vector3(0, 0, -4))
	var safe := someone(1, at + Vector3(2, 0, 0))
	safe.safe_until = tick + 2000
	run(5)
	var t := _cave_at(k, at)
	check(t != null and flat(t.pos, at) < 0.3, "it goes where he looks")
	check(t.lands - tick == 120 and t.gone - t.lands == 180, "2 s of cracking, a sunken look for 3 s")
	check(k.kit.charge == k.hero.charge, "the charge is not spent until it falls")
	aims[runner.id] = at + Vector3(0, 1.6, -30)
	keys[runner.id] = Command.FORWARD
	run(100)
	check(inside.health == 200, "nothing happens before")
	run(25)
	check(inside.health == 100 and inside.kit.status[Kit.HELD] > 0, "then 100 damage and held, at 5.8 m")
	check(out.health == 200, "not at 6.2 m")
	check(friend.health == 200 and safe.health == 200 and safe.kit.status[Kit.HELD] == 0, "not a friend, not someone protected")
	check(runner.health == 200, "whoever walked out in time is out")
	check(k.kit.charge < 200, "150 s of charge spent")
	var stood := inside.global_position
	var shot := someone(0, at + Vector3(-5.8, 0, 6))
	keys[inside.id] = Command.FORWARD | Command.JUMP | Command.FIRE
	aims[inside.id] = shot.global_position + Vector3(0, 1.2, 0)
	aims[shot.id] = shot.global_position
	var held := 0
	for i in 200:
		run(1)
		if inside.kit.status[Kit.HELD] <= 1:
			break
		held += 1
	check(held in range(138, 151), "for 2.5 s (%d ticks left after landing)" % held)
	check(inside.global_position.distance_to(stood) < 0.05, "held: no walking or jumping")
	check(shot.health < 200, "but aim and gun work")
	run(20)
	check(inside.global_position.distance_to(stood) > 0.5, "then free")
	# inside() at its edges
	var cave: Ability = k.hero.abilities[Kit.ULTIMATE]
	check(cave.inside(Vector3(5.99, 1.49, 0), Vector3.ZERO) and not cave.inside(Vector3(6.01, 0, 0), Vector3.ZERO) \
			and not cave.inside(Vector3(0, 1.51, 0), Vector3.ZERO) and cave.inside(Vector3(0, -1.49, 0), Vector3.ZERO), "6 m across, 1.5 m up or down")
	# holes: held people cannot use them
	fresh()
	k = koshen(0, YARD + Vector3(9, 0, 9))
	holes(k, YARD, YARD + Vector3(0, 0, -10))
	var p := someone(1, YARD + Vector3(0, 0, 1.2))
	run(2)
	p.kit.affect(Kit.HELD, 150)
	keys[p.id] = Command.JUMP
	run(10)
	p.global_position = YARD + Vector3(0, 0.02, 0)
	var took := false
	for i in 30:
		run(1)
		took = took or p.kit.under > 0
	check(not took, "held, a hole does not take you")
	# aiming
	fresh()
	k = koshen()
	run(3)
	for d: float in [15.0, 19.9, 30.0]:
		var c := Command.new()
		c.aim_at(k.eye(), YARD + Vector3(0, 0, -d))
		var found: Dictionary = cave.plan(k, c.yaw, c.pitch, Session.things)
		check(found.ok and flat(found.at, YARD) < 20.1, "aimed %d m off it lands %.1f m off: 20 m at most" % [d, flat(found.at, YARD)])
	var behind := Vector3(-58, 0, -12)
	k.place(behind + Vector3(0, 0.02, 0), 0)
	run(3)
	var c := Command.new()
	c.aim_at(k.eye(), Vector3(-55.2, 0.1, -15.1))
	var found: Dictionary = cave.plan(k, c.yaw, c.pitch, Session.things)
	check(not found.ok or MapData.segment_blocked(k.eye(), Vector3(-55.2, 0.3, -15.1)) and flat(found.at, Vector3(-55.2, 0, -15.1)) > 0.5, "only floor he can see")
	# raised floors are allowed
	var raised := 0
	for item: Dictionary in MapData.solid_items():
		if item.kind != "raised":
			continue
		var box: AABB = item.box
		var top := Vector3(box.get_center().x, box.end.y, box.get_center().z)
		k.global_position = top + Vector3(-3, 0.02, 0)
		var cc := Command.new()
		cc.aim_at(k.eye(), top)
		var f: Dictionary = cave.plan(k, cc.yaw, cc.pitch, Session.things)
		raised += int(f.ok and f.at.y > 1.0)
	check(raised > 0, "balconies and rooftops too (%d)" % raised)
	# floors under a balcony are untouched
	fresh()
	k = koshen()
	var above := someone(1, YARD + Vector3(0, 0, -10))
	var t2 := Session.things.add(k, Kit.ULTIMATE, YARD + Vector3(0, 3.4, -10), tick, tick + 20, tick + 200)
	run(30)
	check(above.health == 200 and t2 != null, "a floor 3.4 m above does nothing to the ground below")


# ---- with Sunday

func _sunday() -> void:
	# the Toll stops what he is winding up
	var s := someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	var k := koshen()
	run(5)
	toll(s) # it strikes about 104 ticks on
	run(70)
	aims[k.id] = YARD + Vector3(8, 0, 0)
	tap(k, Command.ABILITY_2)
	run(40)
	check(Dig.ends(Session.things, k.slot, Kit.TWO, tick).is_empty() and k.kit.phase[Kit.TWO] == Phase.WAITING and k.kit.left[Kit.TWO] > 700,
			"a Toll stops the digging: no holes, and the ordinary wait (%d ticks left)" % k.kit.left[Kit.TWO])
	check(k.kit.status[Kit.SILENCE] > 0 and not k.kit.can_use(Kit.ONE), "no abilities while silenced")
	var before := s.health
	aims[k.id] = s.global_position + Vector3(0, 1.0, 0)
	tap(k, Command.ALT)
	run(60)
	check(s.health < before, "rubble is a weapon: it still throws")
	# in the last 0.2 s it opens anyway
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	k = koshen()
	run(5)
	toll(s)
	run(52) # when it strikes he has a few ticks left
	var ends := dig(k, YARD + Vector3(8, 0, 0))
	run(70)
	check(ends.size() == 2 and ends[0].stands(tick), "in the last 0.2 s it is too late to stop")
	# listen
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	k = koshen()
	run(5)
	toll(s)
	run(60)
	tap(k, Command.ABILITY_1)
	run(52)
	check(k.kit.phase[Kit.ONE] != Phase.ACTIVE and k.kit.phase[Kit.ONE] != Phase.WINDUP, "a Toll stops his listening")
	# cave-in: interrupted, half the charge
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	k = koshen()
	var victim := someone(1, YARD + Vector3(0, 0, -13))
	run(5)
	toll(s)
	run(20)
	var t := _cave_at(k, victim.global_position)
	run(140)
	check(victim.health == 200 and (t.gone < t.lands), "a Toll stops the cave-in")
	check(absi(k.kit.charge - k.hero.charge / 2) < 200, "and half the charge is gone (%d of %d)" % [k.kit.charge, k.hero.charge])
	# Toll's slow does not apply inside a rumbling circle
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	k = koshen(0, YARD + Vector3(12, 0, 0))
	var other := koshen(1, YARD + Vector3(0, 0, 8))
	var caught := someone(0, YARD)
	var clear := someone(0, YARD + Vector3(-8, 0, -1))
	run(5)
	toll(s)
	run(92)
	var circle := Session.things.add(other, Kit.ULTIMATE, caught.global_position, tick - 20, tick + 100, tick + 280)
	run(20)
	check(caught.kit.status[Kit.SLOW] > 0 and clear.kit.status[Kit.SLOW] > 0 and circle != null, "(both are slowed by the Toll)")
	var a := caught.global_position
	var b := clear.global_position
	keys[caught.id] = Command.FORWARD
	keys[clear.id] = Command.FORWARD
	run(30)
	var fast := flat(a, caught.global_position)
	var slow := flat(b, clear.global_position)
	check(fast > slow * 1.3, "inside a rumbling circle the slow does nothing (%.2f m against %.2f m)" % [fast, slow])
	# the ring stops rubble
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -12), SUNDAY)
	k = koshen()
	run(3)
	tap(s, Command.ABILITY_1)
	run(40)
	aims[k.id] = s.global_position + Vector3(0, 1.6, 0)
	tap(k, Command.ALT)
	run(60)
	var end: Array = acted.filter(func(x: Dictionary) -> bool: return x.ability == "rubble")
	check(s.health == 350 and end.size() == 1 and end[0].met == "ring", "Sunday's Ring stops rubble")
	# a cave-in cannot reach under a bell
	fresh()
	s = someone(1, YARD + Vector3(0, 0, -12), SUNDAY)
	k = koshen()
	var under := someone(1, YARD + Vector3(0.5, 0, -12))
	run(3)
	var spot := under.global_position
	_cave_at(k, YARD + Vector3(0, 0, -8))
	run(70)
	bell_on(s, spot)
	run(60)
	check(under.health == 200 and under.kit.status[Kit.HELD] == 0, "a cave-in does not reach into a bell")


# ---- dying

func _death() -> void:
	var a := YARD
	var b := YARD + Vector3(0, 0, -10)
	var k := koshen(0, YARD + Vector3(9, 0, 9))
	var ends := holes(k, a, b)
	var p := someone(0, a + Vector3(0, 0, 2.5))
	run(2)
	walk_in(p, a)
	Session.server.damage(k, 999)
	run(50)
	check(ends[0].gone <= tick and ends[1].gone <= tick, "he dies: the holes close")
	check(flat(p.global_position, b) < 0.5 and p.alive, "whoever is under still comes out")
	for left: int in [40, 6]:
		fresh()
		k = koshen()
		run(3)
		ends = dig(k, b)
		while k.kit.left[Kit.TWO] > left:
			run(1)
		Session.server.damage(k, 999)
		run(80)
		check(ends[0].gone <= tick and ends[1].gone <= tick and not ends.any(func(t: Things.Thing) -> bool: return t.stands(tick)),
				"dying %d ticks before they open: no holes" % left)
	# listening ends
	fresh()
	k = koshen()
	run(3)
	tap(k, Command.ABILITY_1)
	run(40)
	Session.server.damage(k, 999)
	run(3)
	check(k.kit.phase[Kit.ONE] == Phase.WAITING, "dying ends the listening")
	# the cave-in
	for left: int in [60, 6]:
		fresh()
		k = koshen()
		var victim := someone(1, b)
		run(3)
		var t := _cave_at(k, b)
		while k.kit.left[Kit.ULTIMATE] > left:
			run(1)
		Session.server.damage(k, 999)
		run(80)
		if left > 12:
			check(victim.health == 200 and t.gone < t.lands and absi(k.kit.charge - k.hero.charge / 2) < 200, "dying while it cracks stops it, at half the charge")
		else:
			check(victim.health == 100, "in the last 0.2 s it falls anyway")


# ---- charge

func _charge() -> void:
	var k := koshen()
	var p := someone(1, YARD + Vector3(0, 0, -2))
	run(3)
	k.kit.charge = 0
	k.kit.bonus = 0
	run(60)
	var per_tick := k.kit.charge
	check(per_tick == 60, "a second of play is a second of charge")
	p.kit.charging = false
	var before := k.kit.charge
	Session.server.damage(p, 40, k.id)
	check(k.kit.charge - before == 60, "40 damage takes 1 s off (%d ticks)" % (k.kit.charge - before))
	for i in 60:
		p.health = 200
		Session.server._seats[p.id].hp = 200
		Session.server.damage(p, 40, k.id)
	before = k.kit.charge
	check(absf(k.kit.bonus - 1800.0) < 1.0 and before <= 60 + 1800 + 1, "at most 30 s off per charge (%d ticks)" % int(k.kit.bonus))
	Session.server.damage(k, 999)
	run(2)
	check(k.kit.charge >= before, "dying keeps the charge")
	fresh()
	k = koshen()
	run(3)
	full(k)
	k.kit.bonus = 1800
	_cave_at(k, YARD + Vector3(0, 0, -12))
	run(130)
	check(k.kit.bonus == 0 and k.kit.charge < 200, "spending it starts the count again")


# ---- things that can be shot (Merjensy's lamps, Morra's peg)

func _peg(p: Player, at: Vector3, health := 100) -> Things.Thing:
	var t := Session.things.add(p, Kit.TWO, at, tick - 20, tick, tick + 2000, health)
	var peg := Peg.new()
	peg.slot = Kit.TWO
	t.ability = peg
	return t


func _things() -> void:
	var k := koshen()
	var enemy := someone(1, YARD + Vector3(0, 0, 20))
	var mate := someone(0, YARD + Vector3(0, 0, 22))
	run(3)
	var lamp := _peg(enemy, YARD + Vector3(0, 0, -2))
	var ours := _peg(mate, YARD + Vector3(0.6, 0, -2))
	aims[k.id] = lamp.pos + Vector3(0, 0.4, 0)
	tap(k, Command.FIRE)
	run(20)
	check(lamp.health == 50 and ours.health == 100, "claws tear at the other crew's things (%d left)" % lamp.health)
	var far := _peg(enemy, YARD + Vector3(0, 0, -9))
	lamp.gone = tick
	ours.gone = tick
	aims[k.id] = far.pos + Vector3(0, 1.0, 0)
	run(20)
	tap(k, Command.ALT)
	run(60)
	check(far.health == 50, "rubble hits them (%d left)" % far.health)
	var in_circle := _peg(enemy, YARD + Vector3(2, 0, -12))
	var kept := _peg(mate, YARD + Vector3(-2, 0, -12))
	var outside := _peg(enemy, YARD + Vector3(8, 0, -12))
	_cave_at(k, YARD + Vector3(0, 0, -12))
	run(130)
	check(in_circle.health == 0 and kept.health == 100 and outside.health == 100, "a cave-in breaks the other crew's in the circle")


# ---- the same commands, run again

func _replay() -> void:
	for case: String in ["travel", "held"]:
		fresh()
		var k := koshen(0, YARD + Vector3(9, 0, 9))
		holes(k, YARD, YARD + Vector3(0, 0, -10))
		var s := someone(0, YARD + Vector3(0, 0, 2.0), SUNDAY)
		var owner := koshen(1, YARD + Vector3(9, 0, -9))
		run(5)
		if case == "held":
			Session.things.add(owner, Kit.ULTIMATE, YARD + Vector3(0, 0, 2.0), tick, tick + 20, tick + 200)
		var states := []
		var commands := []
		for i in 110:
			var c := Command.new()
			c.tick = tick + i
			c.buttons = Command.FORWARD | (Command.JUMP if i in [40, 80] else 0)
			states.append(s.save())
			commands.append(c)
			s.step(c)
		var end := s.save()
		var same := 0
		var worst := 0.0
		for from in states.size():
			s.load_state(states[from])
			for i in range(from, commands.size()):
				s.step(commands[i])
			var off: float = (end[0] as Vector3).distance_to(s.global_position)
			worst = maxf(worst, off)
			same += int(off < 0.02 and s.save()[8] == end[8])
			if not (off < 0.02 and s.save()[8] == end[8]):
				print("      from ", from, " off ", off, " under ", (states[from][8] as PackedByteArray).hex_encode(), " ", (end[8] as PackedByteArray).hex_encode(), " ", s.save()[8].hex_encode(), " at ", states[from][0], " v ", states[from][1], " g ", states[from][2])
		check(same == states.size(), "%s: run again from any moment of it, it ends in the same place (%d of %d, %.1f cm off at worst)" % [case, same, states.size(), worst * 100])


# ---- who plays what

func _pick() -> void:
	check(Heroes.find("koshen") == KOSHEN and Heroes.all()[KOSHEN].key == "koshen", "--hero=koshen finds him")
	game.bot_heroes = true
	game.bot_count = 10
	run(3, true)
	var ids: Array = game.bots.brains.keys().filter(func(id: int) -> bool: return Session.players[id].crew == 0)
	var people: Array[Player] = []
	game.bot_count = 8
	for i in 2:
		game.bots.brains.erase(ids[i])
		Session._drop(ids[i])
		game.picks.remove(ids[i])
		people.append(Session._add(100 + i, 0))
		people[i].brain = _brain
	run(2, true)
	var ask := func(who: int) -> bool: return game.picks.rules.request(people[who].id, HeroLink.find("koshen"), true, tick)
	check(ask.call(0), "a person can pick Koshen in the vote")
	check(not ask.call(1), "not two on one crew")
	game.rules.debug_skip_vote()
	run(3, true)
	check(people[0].hero.index == KOSHEN and people[0].health == 250, "and plays them when the round starts")
	game.bot_heroes = false
	# two of them, each with their own holes
	fresh()
	var one := koshen(0, YARD)
	var two := koshen(1, YARD + Vector3(0, 0, -20))
	run(3)
	var a := dig(one, YARD + Vector3(8, 0, 0))
	var b := dig(two, YARD + Vector3(8, 0, -20))
	run(60)
	check(a.size() == 2 and b.size() == 2 and Dig.partner(Session.things, a[0]) == a[1] and Dig.partner(Session.things, b[0]) == b[1], "both crews' holes, each pair its own")
	var p := someone(1, YARD + Vector3(0, 0, 2.5))
	run(2)
	walk_in(p, YARD)
	run(45)
	check(flat(p.global_position, a[1].pos) < 0.5, "going into one comes out of its own partner")


# ---- what a bot of the other crew makes of it

func _react() -> void:
	var k := koshen(0, YARD)
	var well := someone(1, YARD + Vector3(0, 0, -11))
	var hurt := someone(1, YARD + Vector3(3, 0, -9))
	var fit := someone(1, YARD + Vector3(-3, 0, -9))
	run(3)
	hurt.health = 100
	var ends := dig(k, YARD + Vector3(0, 0, -5))
	run(60)
	var exit: Things.Thing = ends[1]
	var brains := {}
	for p: Player in [well, hurt, fit]:
		brains[p.id] = preload("res://bots/brain.gd").new()
		brains[p.id].nav = preload("res://bots/nav.gd").new(get_world_3d().direct_space_state)
	var think := func(p: Player) -> Vector3:
		var c := Command.new()
		c.tick = tick + 60
		return exit.ability.bot_react(p, c, brains[p.id], exit, Vector3.ZERO)
	var to: Vector3 = (exit.pos - well.global_position).normalized()
	check((think.call(well) as Vector3).dot(to) > 0.9, "a bot with over 100 health and nobody to shoot goes to the exit")
	check(think.call(hurt) == Vector3.ZERO, "one with 100 or less does not")
	put(well, exit.pos + Vector3(0, 0, -3))
	run(2)
	check(think.call(well) == Vector3.ZERO, "and waits there, 3 m off")
	put(well, exit.pos + Vector3(0, 0, -1))
	run(2)
	check((think.call(well) as Vector3).z < -0.9, "not on the hole itself")
	# walking out of a circle
	var circle := Session.things.add(k, Kit.ULTIMATE, fit.global_position + Vector3(1, 0, 0), tick, tick + 120, tick + 300)
	var c := Command.new()
	c.tick = tick + 10
	check(circle.ability.bot_react(fit, c, brains[fit.id], circle, Vector3.ZERO) == Vector3.ZERO, "a bot takes a moment to notice the floor")
	c.tick = tick + 60
	var away: Vector3 = circle.ability.bot_react(fit, c, brains[fit.id], circle, Vector3.ZERO)
	check(away.x < -0.9, "then walks straight out")
	check(circle.ability.bot_react(k, c, brains[fit.id], circle, Vector3.ZERO) == Vector3.ZERO, "his own crew stays")
