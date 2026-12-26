extends "res://tests/abilities/rules_test.gd"
## Ines's rules on the real map, one server and no network, ticked by hand. Each check states a number or
## a sentence of kits/BUILD.md ("Ines" and "Rules for all four") or of HEROES.md.
##   tests/abilities/ines.sh            everything
##   tests/abilities/ines.sh reel       one part

const Shots := preload("res://abilities/ines_shots.gd")
const Things := preload("res://abilities/things.gd")
const Gun := preload("res://player/gun.gd")

const EYE := 1.62
const RECALL_WINDUP := 36
const REEL_WINDUP := 21
const ULT_WINDUP := 90

var INES := -1
var _born := 0


## Something of a crew's that can be shot, as a lamp, kite or peg will be.
class Target extends Ability:
	func _init() -> void:
		thing_target = true

	func thing_shape(t: RefCounted, _tick: float) -> Dictionary:
		return {"centre": t.pos, "radius": 0.4, "height": 0.8}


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
	INES = Heroes.find("ines")
	var parts := ["numbers", "miss", "hang", "death", "recall", "stops", "reel", "ultimate", "charge", "refuse", "mirror", "bot"]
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

func ines(crew: int, at: Vector3, look := Vector3.INF) -> Player:
	return someone(crew, at, INES, look)


## One shot from p at `at`, waiting for the gun first.
func shoot(p: Player, at: Vector3) -> void:
	aims[p.id] = at
	var i := 0
	while (p.next_fire > tick + 1 or p.reload_end > tick or p.ammo == 0 and p.reload_end < 0) and i < 300:
		if p.ammo == 0 and p.reload_end < 0:
			keys[p.id] |= Command.FIRE
			run(1)
			keys[p.id] &= ~Command.FIRE
		run(1)
		i += 1
	tap(p, Command.FIRE)


func marks(p: Player) -> Array:
	return Shots.live(p, tick)


func hanging(p: Player) -> Array:
	return Shots.hanging(p, tick)


## Hangs a shot without firing one.
func hang(p: Player, at: Vector3, age := 100) -> void:
	_born += 1
	Shots.add_mark(Session.server, p, tick - age + _born, Wire.round_pos(at))


const Wire := preload("res://net/wire.gd")


func space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state


## A direction from `eye` that hits the map between `lo` and `hi` metres off, or nothing at all if lo < 0.
func way(eye: Vector3, lo: float, hi: float, pitches: Array) -> Vector3:
	for pitch: float in pitches:
		for i in 72:
			var d := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(i * 5 + 0.7))
			var hit := Ground.ray(space(), eye, eye + d * 200.0)
			if lo < 0.0 and not hit:
				return d
			if lo >= 0.0 and hit:
				var far := eye.distance_to(hit.position)
				if far > lo and far < hi and MapData.room_of(0, hit.position) < 0 and MapData.room_of(1, hit.position) < 0 and absf(hit.position.x) < 74.0:
					return d
	return Vector3.ZERO


func windup(p: Player, button: int) -> void:
	keys[p.id] |= button
	run(1)
	keys[p.id] &= ~button


func heal(p: Player, hp := 200) -> void:
	Session.server._seats[p.id].hp = hp
	p.health = mini(hp, p.hero.health)


func rooms_of(p: Vector3) -> bool:
	return MapData.room_of(0, p) >= 0 or MapData.room_of(1, p) >= 0


# ---- the numbers

func _numbers() -> void:
	var s := ines(0, YARD)
	check(INES == 2 and s.hero.key == "ines", "she is the third hero (--hero=ines)")
	check(s.health == 200 and s.ammo == 6, "200 health, 6 shots")
	var e := someone(1, YARD + Vector3(0, 0, -10))
	run(3)
	aims[s.id] = e.center()
	keys[s.id] = Command.FIRE
	var at: Array = []
	var had := 6
	for i in 300:
		run(1)
		if s.ammo < had:
			at.append(tick)
			had = s.ammo
		heal(e)
		if s.ammo == 0:
			break
	check(at.size() == 6 and at[1] - at[0] == 48, "one shot every 0.8 s (%s)" % [at.map(func(t: int) -> int: return t - at[0])])
	run(2)
	var from := tick
	while s.ammo == 0 and tick < from + 400:
		run(1)
	var took: int = tick - at[5]
	check(took >= 108 and took <= 108 + 48, "then 1.8 s of reloading (%.2f s after the sixth)" % (took / 60.0))
	keys[s.id] = 0
	heal(e)
	shoot(s, e.center())
	check(e.health == 130, "70 damage")
	# any range
	fresh()
	var eye := YARD + Vector3(0, EYE, 0)
	var d := way(eye, 45.0, 180.0, [0.4, 1.0, 0.0])
	s = ines(0, YARD)
	var hit := Ground.ray(space(), eye, eye + d * 200.0)
	var there: Vector3 = hit.position - d * 2.0
	e = someone(1, there - Vector3(0, 0.9, 0))
	run(3)
	e.place(there - Vector3(0, 0.9, 0), 0)
	run(1)
	shoot(s, there)
	check(eye.distance_to(there) > 40.0 and e.health == 130, "the same 70 at %.0f m, and no hang there" % eye.distance_to(there))
	check(marks(s).is_empty(), "a hit leaves nothing")
	# spread
	fresh()
	s = ines(0, YARD)
	run(30)
	check(s.hero.gun_spread(s) == 0.0, "no spread while standing")
	keys[s.id] = Command.FORWARD
	run(20)
	check(s.hero.gun_spread(s) > 0.0, "some while she walks (%.1f degrees, our number)" % s.hero.gun_spread(s))


# ---- what misses

func _miss() -> void:
	var eye := YARD + Vector3(0, EYE, 0)
	var s := ines(0, YARD)
	run(3)
	var floor_at := YARD + Vector3(3, 0, -5)
	shoot(s, floor_at)
	var m := marks(s)
	var d := (floor_at - eye).normalized()
	check(m.size() == 1 and near(m[0].pos.distance_to(floor_at - d * 0.25), 0.0, 0.06), "a miss hangs 0.25 m short of where it struck the map (%.2f m off)" % (m[0].pos.distance_to(floor_at) if m else -1.0))
	# nothing in the way: 30 m
	var sky := way(eye, -1.0, 0.0, [40.0, 30.0])
	shoot(s, eye + sky * 100.0)
	m = marks(s)
	check(m.size() == 2 and near(m[1].pos.distance_to(eye), 30.0, 0.1), "struck nothing: at 30 m along the line (%.2f)" % m[-1].pos.distance_to(eye))
	var long := way(eye, 45.0, 190.0, [0.5, 1.0, 2.0])
	shoot(s, eye + long * 100.0)
	m = marks(s)
	check(m.size() == 3 and near(m[2].pos.distance_to(eye), 30.0, 0.1), "struck the map past 30 m: at 30 m (%.2f)" % m[-1].pos.distance_to(eye))
	# people
	fresh()
	s = ines(0, YARD)
	var friend := someone(0, YARD + Vector3(0, 0, -6))
	run(3)
	shoot(s, friend.center())
	m = marks(s)
	check(friend.health == 200 and m.size() == 1 and eye.distance_to(m[0].pos) > 7.0, "friends don't stop shots: it goes on and hangs beyond (%.1f m)" % (eye.distance_to(m[0].pos) if m else 0.0))
	var e := someone(1, YARD + Vector3(4, 0, -8))
	run(3)
	shoot(s, e.center())
	check(e.health == 130 and marks(s).size() == 1, "touching an enemy is a hit: nothing hangs")
	# the other crew's lamp, kite or peg
	var spot := YARD + Vector3(-4, 1.5, -8)
	var lamp: Things.Thing = Session.things.add(e, Kit.ONE, spot, tick, tick, tick + 600, 200)
	lamp.ability = Target.new()
	run(2)
	shoot(s, lamp.pos)
	check(lamp.health == 130 and marks(s).size() == 1, "hitting an enemy object is a hit: it does not hang (%d of 200)" % lamp.health)
	var own: Things.Thing = Session.things.add(friend, Kit.ONE, spot + Vector3(-1.5, 0, 0), tick, tick, tick + 600, 200)
	own.ability = Target.new()
	run(2)
	shoot(s, own.pos)
	check(own.health == 200 and marks(s).size() == 2, "her own crew's is not in the way")
	# the bell
	fresh()
	s = ines(0, YARD)
	var sunday := someone(1, YARD + Vector3(-3, 0, -1), SUNDAY)
	run(3)
	var bell = drop(sunday, YARD + Vector3(0, 0, -8))
	run(45)
	shoot(s, YARD + Vector3(0, 1.2, -8))
	check(bell and bell.health < 300 and marks(s).is_empty(), "an enemy bell is an enemy object: a hit")
	fresh()
	s = ines(0, YARD)
	sunday = someone(0, YARD + Vector3(-3, 0, -1), SUNDAY)
	run(3)
	bell = drop(sunday, YARD + Vector3(0, 0, -8))
	run(45)
	shoot(s, YARD + Vector3(0, 1.2, -8))
	check(bell and bell.health == 300 and marks(s).size() == 1, "her own crew's bell is not the enemy's: the shot stops and hangs there")
	# the ring
	fresh()
	s = ines(0, YARD)
	sunday = someone(1, YARD + Vector3(0, 0, -14), SUNDAY, YARD + Vector3(0, 1, 0))
	run(3)
	tap(sunday, Command.ABILITY_1)
	run(40)
	shoot(s, sunday.center())
	check(sunday.kit.shield() > 0 and marks(s).is_empty() and sunday.health == 350, "Sunday's Ring destroys a shot: it does not hang, and leaves no ember")
	# rooms
	fresh()
	var inside := Vector3(-79, 1.0, 0)
	check(Shots.barred(inside) and Shots.barred(Vector3(79, 1, 5)), "nothing is put in a base spawn room")
	var barred := true
	for crew in 2:
		for i in 2:
			for spot2: Vector3 in MapData.tunnel_spots(crew, i):
				barred = barred and Shots.barred(spot2 + Vector3(0, 1, 0))
	check(barred and not Shots.barred(YARD + Vector3(0, 1, 0)), "nor in a tunnel room")
	s = ines(0, Vector3(-70, 0, 0))
	run(3)
	shoot(s, inside)
	check(marks(s).all(func(t: Things.Thing) -> bool: return not Shots.barred(t.pos) and t.pos.x > -76.0), "a shot at a spawn barrier never gets inside (%s)" % [marks(s).map(func(t: Things.Thing) -> Vector3: return t.pos)])


# ---- hanging

func _hang() -> void:
	var s := ines(0, YARD)
	run(3)
	var spots: Array = []
	for i in 7:
		var at := YARD + Vector3(-6 + i, 0, -7)
		spots.append(at)
		shoot(s, at)
	check(hanging(s).size() == 6 and marks(s).size() == 7, "at most 6 hang")
	var still := func(at: Vector3) -> bool: return hanging(s).any(func(h: Dictionary) -> bool: return h.at.distance_to(at) < 0.45)
	check(not still.call(spots[0]) and still.call(spots[1]) and still.call(spots[6]), "a seventh removes the oldest")
	fresh()
	s = ines(0, YARD)
	run(3)
	shoot(s, YARD + Vector3(0, 0, -7))
	var born: int = marks(s)[0].lands
	run(born + 479 - tick)
	check(hanging(s).size() == 1, "it still hangs after 7.98 s")
	run(1)
	check(hanging(s).is_empty() and marks(s).size() == 1, "and not after 8 s; its place is still remembered")
	var was: Vector3 = marks(s)[0].pos
	map.doors_open = false
	run(30)
	map.doors_open = true
	check(marks(s)[0].pos == was, "it stays where it is when a door closes (nothing ties it to the map or the cart)")


# ---- dying

func _death() -> void:
	var s := ines(0, YARD)
	run(3)
	for i in 3:
		shoot(s, YARD + Vector3(-2 + i * 2, 0, -7))
	Session.server.damage(s, 999)
	run(2)
	check(marks(s).is_empty() and hanging(s).is_empty(), "on death every hanging shot and ember disappears")
	# already flying
	fresh()
	s = ines(0, YARD)
	var e := someone(1, YARD + Vector3(0, 0, -5))
	run(3)
	hang(s, YARD + Vector3(0, 1.17, -20))
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 2)
	Session.server.damage(s, 999)
	run(60)
	check(e.health == 200, "including ones already flying")
	# half the charge in the wind-up
	fresh()
	s = ines(0, YARD)
	run(3)
	hang(s, YARD + Vector3(0, 1.0, -9))
	full(s)
	windup(s, Command.ULTIMATE)
	run(40)
	check(s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP, "(winding up)")
	Session.server.damage(s, 999)
	run(2)
	check(near(s.kit.charge, s.hero.charge / 2.0, 60), "killed in the wind-up: half the charge is lost (%d of %d)" % [s.kit.charge, s.hero.charge])


# ---- recall

func _recall() -> void:
	var far := YARD + Vector3(0, 1.17, -20)
	var s := ines(0, YARD)
	var a := someone(1, YARD + Vector3(0, 0, -5))
	var b := someone(1, YARD + Vector3(0, 0, -12))
	var off := someone(1, YARD + Vector3(3, 0, -8))
	run(3)
	hang(s, far)
	acted.clear()
	windup(s, Command.ABILITY_1)
	var t: Things.Thing = marks(s)[0]
	check(t.extra & Shots.RECALL, "at the start of the wind-up each shot is shown drawing its line")
	run(RECALL_WINDUP - 2)
	check(acted.is_empty() and a.health == 200, "0.6 s of wind-up")
	run(3)
	check(acted.size() == 1 and acted[0].ability == "recall", "then it flies")
	run(40)
	check(a.health == 160 and b.health == 160 and off.health == 200, "40 damage, through enemies, each once")
	check(hanging(s).is_empty(), "recalled shots are gone")
	check(marks(s).size() == 1, "(its place is still an ember)")
	# speed
	fresh()
	s = ines(0, YARD)
	run(3)
	hang(s, far)
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 1)
	var flight: Array = Session.things.all.filter(func(x: Things.Thing) -> bool: return x.extra & Shots.KIND == Shots.FLIGHT)
	var length := far.distance_to(s.global_position + Vector3(0, Shots.CHEST, 0))
	check(flight.size() == 1 and near(flight[0].gone - flight[0].lands, length / 40.0 * 60.0, 2.0), "40 m/s (%.0f m in %d ticks)" % [length, flight[0].gone - flight[0].lands if flight else -1])
	# she moves: that is aiming
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(3, 0, -10))
	run(3)
	hang(s, far)
	windup(s, Command.ABILITY_1)
	run(10)
	s.place(YARD + Vector3(6, 0.02, 0), 0)
	run(80)
	check(a.health == 160, "moving during the wind-up is aiming: the line goes where she ends up")
	# stepping off a locked line
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(0, 0, -5))
	run(3)
	hang(s, far)
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 1)
	a.place(YARD + Vector3(2.5, 0.02, -5), 0)
	s.place(YARD + Vector3(5, 0.02, 0), 0)
	run(60)
	check(a.health == 200, "an enemy who steps off a locked line is safe, and she cannot steer it any more")
	# three at most
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(0, 0, -5))
	b = someone(1, YARD + Vector3(0, 0, -9))
	run(3)
	for i in 5:
		hang(s, YARD + Vector3(0, 1.17, -14 - i))
	windup(s, Command.ABILITY_1)
	run(90)
	check(a.health == 80 and b.health == 80, "one person takes at most 3 hits per Recall, 120 (%d, %d)" % [a.health, b.health])
	# nothing hanging
	fresh()
	s = ines(0, YARD)
	run(3)
	tap(s, Command.ABILITY_1)
	run(5)
	check(s.kit.phase[Kit.ONE] == Phase.READY and s.kit.can_use(Kit.ONE), "with nothing hanging it does nothing and costs nothing")
	hang(s, far)
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 2)
	var back := 0
	while s.kit.phase[Kit.ONE] != Phase.READY and back < 700:
		run(1)
		back += 1
	check(near((back + 2) / 60.0, 8.0, 0.1), "8 s wait (%.2f s)" % ((back + 2) / 60.0))
	# she can shoot while the lines are drawn, and that shot stays
	fresh()
	s = ines(0, YARD)
	run(3)
	hang(s, far)
	windup(s, Command.ABILITY_1)
	run(5)
	shoot(s, YARD + Vector3(4, 0, -6))
	run(RECALL_WINDUP)
	check(hanging(s).size() == 1, "a shot fired during the wind-up is not part of it and stays hanging")
	# Toll
	fresh()
	s = ines(0, YARD)
	var sunday := someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	run(3)
	full(sunday)
	tap(sunday, Command.ULTIMATE)
	run(70)
	hang(s, far)
	windup(s, Command.ABILITY_1)
	acted.clear()
	run(40)
	check(acted.filter(func(x: Dictionary) -> bool: return x.ability == "recall").is_empty() and s.kit.phase[Kit.ONE] == Phase.WAITING, "a Toll stops the wind-up, and it waits its normal time")
	check(hanging(s).size() == 1 and not marks(s)[0].extra & Shots.RECALL, "and the shot stays hanging")


## Where a recalled shot stops.
func _stops() -> void:
	var s := ines(0, YARD)
	# a wall between: it flies and dies on it
	var wall := Vector3.INF
	var chest := YARD + Vector3(0, 1.17, 0)
	for i in 400:
		var w := YARD + Vector3(i % 20 - 10, 1.2, i / 20 - 10) * Vector3(2, 1, 2)
		if _flat(w, YARD) > 8.0 and Ground.ray(space(), w, chest) and not Ground.ray(space(), w, w + Vector3(0, -0.6, 0)) and not rooms_of(w):
			var hit := Ground.ray(space(), w, chest)
			if w.distance_to(hit.position) > 2.0 and absf(w.x) < 74.0:
				wall = w
				break
	check(wall != Vector3.INF, "(there is a place behind a wall)")
	var hit := Ground.ray(space(), wall, chest)
	var near_shot: Vector3 = wall.lerp(hit.position, 0.6)
	var near_me: Vector3 = hit.position.lerp(chest, 0.6)
	var a := someone(1, near_shot - Vector3(0, 1.0, 0))
	var b := someone(1, near_me - Vector3(0, 1.0, 0))
	run(3)
	a.place(near_shot - Vector3(0, 1.0, 0), 0)
	b.place(near_me - Vector3(0, 1.0, 0), 0)
	a.brain = func(_p: Player, _c: Command) -> void: pass
	run(1)
	hang(s, wall)
	var a_at := a.global_position
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 90)
	var past: bool = Gun.body_hit(wall, hit.position, a_at, a.hero.body_radius, a.hero.body_height) >= 0.0
	check(s.kit.phase[Kit.ONE] == Phase.WAITING and (a.health == 160 or not past), "a shot with no clear line still flies (%d)" % a.health)
	check(b.health == 200, "and dies on the wall: nobody past it is hurt")
	# a floor
	fresh()
	s = ines(0, YARD)
	run(3)
	check(Shots.path(s, YARD + Vector3(0, 2, -5), YARD + Vector3(0, -2, -5)) < 2.1, "floors and decks stop them")
	# a closed door: barriers stop all of it
	map.doors_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	var door: AABB = MapData.doors()[0].box
	var mid := door.get_center()
	var across := Vector3(3, 0, 0) if door.size.x < door.size.z else Vector3(0, 0, 3)
	check(Shots.path(s, mid - across, mid + across) < 3.5, "a closed door stops them (%.2f m of 6)" % Shots.path(s, mid - across, mid + across))
	map.doors_open = true
	await get_tree().physics_frame
	# the ring, from outside only
	for case: String in ["outside", "inside"]:
		fresh()
		s = ines(0, YARD)
		var sunday := someone(1, YARD + Vector3(0, 0, -10), SUNDAY, YARD + Vector3(0, 1, 0))
		run(3)
		tap(sunday, Command.ABILITY_1)
		run(40)
		var victim := someone(1, YARD + Vector3(0, 0, -3))
		run(2)
		hang(s, YARD + Vector3(0, 1.17, -20 if case == "outside" else -13))
		var had: int = sunday.kit.charge
		windup(s, Command.ABILITY_1)
		run(RECALL_WINDUP + 60)
		if case == "outside":
			check(victim.health == 200 and sunday.health == 350, "a Ring stops a recalled shot from outside")
			check(sunday.kit.charge > had + 110, "and Sunday gains from what it stopped")
		else:
			check(victim.health == 160 and sunday.health == 310, "one that starts inside flies out")
	# the bell: nothing in or out
	for case: String in ["own", "enemy"]:
		fresh()
		s = ines(0, YARD)
		var sunday := someone(1 if case == "enemy" else 0, YARD + Vector3(-3, 0, -1), SUNDAY)
		var inside := someone(1, YARD + Vector3(0, 0, -9))
		var front := someone(1, YARD + Vector3(0, 0, -4))
		run(3)
		var bell = drop(sunday, YARD + Vector3(0, 0, -9))
		run(45)
		hang(s, YARD + Vector3(0, 1.0, -16))
		windup(s, Command.ABILITY_1)
		run(RECALL_WINDUP + 60)
		check(bell and inside.health == 200 and front.health == 200, "a bell stops recalled shots (%s crew's)" % case)
		check(bell.health == (300 - 40 if case == "enemy" else 300), "and the enemy's takes the damage, not her crew's (%d)" % bell.health)
	# enemy objects
	fresh()
	s = ines(0, YARD)
	var e := someone(1, YARD + Vector3(0, 0, -6))
	run(3)
	var lamp: Things.Thing = Session.things.add(e, Kit.ONE, YARD + Vector3(0, 1.17, -10), tick, tick, tick + 900, 200)
	lamp.ability = Target.new()
	hang(s, YARD + Vector3(0, 1.17, -20))
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 60)
	check(lamp.health == 160 and e.health == 160, "a recalled shot hurts an enemy object and flies on (%d)" % lamp.health)


# ---- reel

func _reel() -> void:
	var eye := YARD + Vector3(0, EYE, 0)
	var s := ines(0, YARD)
	run(3)
	for case: Array in [[19.8, 0.0, true], [20.4, 0.0, false], [12.0, 2.5, true], [12.0, 3.6, false]]:
		fresh()
		s = ines(0, YARD)
		run(3)
		var d := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(8))
		hang(s, eye + d * case[0])
		var aim := d.rotated(Vector3.UP, deg_to_rad(case[1]))
		aims[s.id] = eye + aim * case[0]
		run(1)
		windup(s, Command.ABILITY_2)
		check((s.kit.phase[Kit.TWO] == Phase.WINDUP) == case[2], "a shot %.1f m off, %.1f degrees from the crosshair: %s" % [case[0], case[1], "yes" if case[2] else "no"])
	# clear sight
	fresh()
	s = ines(0, YARD)
	run(3)
	var through := way(eye, 4.0, 12.0, [0.0, -2.0])
	var hit := Ground.ray(space(), eye, eye + through * 200.0)
	var behind: Vector3 = hit.position + through * 2.0
	hang(s, behind)
	aims[s.id] = behind
	run(1)
	windup(s, Command.ABILITY_2)
	check(s.kit.phase[Kit.TWO] == Phase.READY, "not through a wall")
	# the flight
	fresh()
	s = ines(0, YARD)
	run(3)
	var at := eye + Vector3(0, 3.5, -14)
	var e := someone(1, YARD + Vector3(1.5, 0, -22))
	hang(s, at)
	aims[s.id] = at
	run(1)
	var start := s.global_position
	windup(s, Command.ABILITY_2)
	run(REEL_WINDUP - 2)
	check(s.global_position.distance_to(start) < 0.05 and hanging(s).size() == 1, "0.35 s of wind-up")
	run(3)
	check(s.pulled() and hanging(s).is_empty(), "then she goes, and the shot is used")
	var p0 := s.global_position
	run(10)
	check(near(s.global_position.distance_to(p0), 3.0, 0.1), "18 m/s straight (%.2f m in 1/6 s)" % s.global_position.distance_to(p0))
	var before: int = s.ammo
	shoot(s, e.center())
	check(s.ammo == before - 1 and e.health == 130, "she can shoot while flying (%d)" % e.health)
	var i := 0
	while s.pulled() and i < 90:
		run(1)
		i += 1
	check(s.global_position.distance_to(Wire.round_pos(at) - Vector3(0, 0.9, 0)) < 0.35, "she arrives: her middle at the shot (%.2f m)" % s.global_position.distance_to(Wire.round_pos(at) - Vector3(0, 0.9, 0)))
	var end := s.global_position
	var top := end.y
	for k in 60:
		run(1)
		top = maxf(top, s.global_position.y)
	check(s.grounded and s.global_position.y < 0.1, "then she comes down by herself")
	var on := Vector2(s.global_position.x - end.x, s.global_position.z - end.z).length()
	check(top > end.y + 0.2 and top < end.y + 1.4 and on > 2.0 and on < 7.0, "after a small swing on past the shot, the way she looks (%.2f m up, %.1f m on)" % [top - end.y, on])
	check(not s.flung, "and walks as ever")
	var waited := 0
	fresh()
	s = ines(0, YARD)
	run(3)
	hang(s, eye + Vector3(0, 0, -8))
	aims[s.id] = eye + Vector3(0, 0, -8)
	run(1)
	windup(s, Command.ABILITY_2)
	while s.kit.phase[Kit.TWO] != Phase.WAITING and waited < 200:
		run(1)
		waited += 1
	var left := 0
	while s.kit.phase[Kit.TWO] == Phase.WAITING and left < 700:
		run(1)
		left += 1
	check(near(left / 60.0, 10.0, 0.1), "10 s wait (%.2f s)" % (left / 60.0))
	# stopped early
	fresh()
	s = ines(0, YARD)
	var sunday := someone(1, YARD + Vector3(-3, 0, -1), SUNDAY)
	run(3)
	var bell = drop(sunday, YARD + Vector3(0, 0, -6))
	run(45)
	hang(s, eye + Vector3(0, 0.3, -12))
	aims[s.id] = eye + Vector3(0, 0.3, -12)
	run(1)
	windup(s, Command.ABILITY_2)
	check(bell and s.kit.phase[Kit.TWO] == Phase.READY, "she cannot see through a bell to Reel")
	hang(s, eye + Vector3(0, 3.0, -12))
	aims[s.id] = eye + Vector3(0, 3.0, -12)
	run(1)
	windup(s, Command.ABILITY_2)
	run(120)
	check(bell and s.global_position.z > -4.55 and not s.pulled() and hanging(s).size() == 1, "over it she can, and her body stops at the first thing it cannot pass; the shot is used up all the same (z %.2f)" % s.global_position.z)
	# a wall
	fresh()
	s = ines(0, YARD)
	run(3)
	s.pull(YARD + through * 30.0, 18.0)
	run(120)
	check(not s.pulled() and Vector2(s.global_position.x - YARD.x, s.global_position.z - YARD.z).length() < eye.distance_to(hit.position), "a wall stops the pull")
	# held
	fresh()
	s = ines(0, YARD)
	run(3)
	s.kit.status.resize(3)
	s.kit.status[Kit.HELD] = 60
	hang(s, eye + Vector3(0, 0, -8))
	aims[s.id] = eye + Vector3(0, 0, -8)
	run(1)
	windup(s, Command.ABILITY_2)
	s.pull(YARD + Vector3(0, 0, -8), 18.0)
	check(s.kit.phase[Kit.TWO] == Phase.READY and not s.pulled(), "someone held cannot Reel or be pulled")
	# Toll
	fresh()
	s = ines(0, YARD)
	sunday = someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	run(3)
	full(sunday)
	tap(sunday, Command.ULTIMATE)
	run(80)
	hang(s, eye + Vector3(0, 0, -10))
	aims[s.id] = eye + Vector3(0, 0, -10)
	windup(s, Command.ABILITY_2)
	run(30)
	check(not s.pulled() and s.kit.phase[Kit.TWO] == Phase.WAITING and hanging(s).size() == 1, "a Toll stops the wind-up, it waits its normal time, the shot stays")


# ---- everything at once

func _ultimate() -> void:
	var s := ines(0, YARD)
	run(3)
	for i in 18:
		hang(s, YARD + Vector3(-9 + i, 1.0, -9), 100)
	check(marks(s).size() == 16 and hanging(s).size() == 6, "embers: the newest 16 places")
	# faded ones count, from real shots
	fresh()
	s = ines(0, YARD)
	run(3)
	shoot(s, YARD + Vector3(0, 0, -7))
	run(600)
	full(s)
	check(hanging(s).is_empty() and s.kit.can_use(Kit.ULTIMATE), "faded ones are still embers")
	var a := someone(1, YARD + Vector3(0, 0, -4))
	run(3)
	acted.clear()
	windup(s, Command.ULTIMATE)
	run(ULT_WINDUP - 2)
	check(acted.is_empty() and s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP, "1.5 s of wind-up")
	run(3)
	check(acted.size() == 1 and acted[0].ability == "finale" and acted[0].shots == 1, "then they fly")
	run(40)
	check(a.health == 170, "30 damage (%d)" % a.health)
	check(marks(s).is_empty() and s.kit.charge < 100, "and are spent")
	# half speed, no shooting
	fresh()
	s = ines(0, YARD)
	run(3)
	hang(s, YARD + Vector3(0, 1.0, -9))
	full(s)
	keys[s.id] = Command.FORWARD
	aims[s.id] = YARD + Vector3(100, EYE, 0)
	run(30)
	var from := s.global_position
	run(30)
	var walk := s.global_position.distance_to(from) * 2.0
	keys[s.id] = Command.FORWARD | Command.ULTIMATE
	run(1)
	keys[s.id] = Command.FORWARD | Command.FIRE
	run(20)
	from = s.global_position
	run(30)
	var slow := s.global_position.distance_to(from) * 2.0
	check(near(slow / walk, 0.5, 0.05), "half speed while it winds up (%.1f of %.1f m/s)" % [slow, walk])
	check(s.ammo == 6, "and no shooting")
	run(ULT_WINDUP - 52) # to the tick it lets go
	var before_shot := s.ammo
	run(1)
	check(before_shot == 6 and s.ammo == 6, "not even on the tick it lets go")
	keys[s.id] = 0
	run(60)
	# to where she is at the end
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(3, 0, -10))
	run(3)
	hang(s, YARD + Vector3(0, 1.17, -20))
	full(s)
	windup(s, Command.ULTIMATE)
	run(60)
	s.place(YARD + Vector3(6, 0.02, 0), 0)
	run(31)
	var flight: Array = Session.things.all.filter(func(x: Things.Thing) -> bool: return x.extra & Shots.KIND == Shots.FLIGHT)
	var length := Vector3(0, 1.17, -20).distance_to(Vector3(6, Shots.CHEST, 0))
	check(flight.size() == 1 and near(flight[0].gone - flight[0].lands, length / 30.0 * 60.0, 2.0), "at 30 m/s (%d ticks for %.0f m)" % [flight[0].gone - flight[0].lands if flight else -1, length])
	run(60)
	check(a.health == 170, "to where she is when the wind-up ends")
	# at most 5
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(0, 0, -5))
	run(3)
	for i in 16:
		hang(s, YARD + Vector3(0, 1.17, -8 - i * 0.6))
	full(s)
	windup(s, Command.ULTIMATE)
	run(ULT_WINDUP + 90)
	check(a.health == 50, "at most 5 hits on one person, 150: it cannot kill a healthy one (%d)" % a.health)
	# walls stop them
	fresh()
	s = ines(0, YARD)
	var eye := YARD + Vector3(0, EYE, 0)
	var through := way(eye, 4.0, 12.0, [0.0, -2.0])
	var hit := Ground.ray(space(), eye, eye + through * 200.0)
	var behind: Vector3 = hit.position + through * 1.5
	var b := someone(1, hit.position.lerp(eye, 0.4) - Vector3(0, 1.0, 0))
	run(3)
	b.place(hit.position.lerp(eye, 0.4) - Vector3(0, 1.0, 0), 0)
	b.brain = func(_p: Player, _c: Command) -> void: pass
	hang(s, behind)
	full(s)
	windup(s, Command.ULTIMATE)
	run(ULT_WINDUP + 60)
	check(b.health == 200 and marks(s).is_empty(), "walls stop them")
	check(s.hero.abilities[Kit.ULTIMATE].cost == 9000, "150 s of charge")
	# a Toll
	fresh()
	s = ines(0, YARD)
	var sunday := someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	run(3)
	full(sunday)
	tap(sunday, Command.ULTIMATE)
	run(60)
	hang(s, YARD + Vector3(0, 1.0, -9))
	full(s)
	windup(s, Command.ULTIMATE)
	acted.clear()
	run(100)
	check(acted.filter(func(x: Dictionary) -> bool: return x.ability == "finale").is_empty() and near(s.kit.charge, s.hero.charge / 2.0, 120) and marks(s).size() == 1,
			"a Toll stops the ultimate: half the charge is lost and the embers stay (%d)" % s.kit.charge)


# ---- charge

func _charge() -> void:
	var s := ines(0, YARD)
	var e := someone(1, YARD + Vector3(0, 0, -6))
	run(3)
	var had: int = s.kit.charge
	run(60)
	check(s.kit.charge - had == 60, "a second of charge a second")
	had = s.kit.charge
	shoot(s, e.center())
	var gained: int = s.kit.charge - had
	check(near(gained, 70 * 1.5 + 2, 2), "each 40 damage takes 1 s off (%d ticks for 70)" % gained)
	had = s.kit.charge
	var from := tick
	for i in 40:
		heal(e)
		Session.server.damage(e, 100, s.id)
	gained = s.kit.charge - had - (tick - from)
	check(near(gained + 105, 1800, 2), "at most 30 s off per charge (%d ticks more)" % gained)
	full(s)
	hang(s, YARD + Vector3(0, 1.0, -9))
	windup(s, Command.ULTIMATE)
	run(ULT_WINDUP + 2)
	had = s.kit.charge
	heal(e)
	Session.server.damage(e, 100, s.id)
	check(s.kit.charge - had == 150, "and the next charge counts afresh")


# ---- refusals cost nothing

func _refuse() -> void:
	var s := ines(0, YARD)
	run(3)
	full(s)
	for button: int in [Command.ABILITY_1, Command.ABILITY_2, Command.ULTIMATE]:
		tap(s, button)
	run(5)
	check(s.kit.phase[Kit.ONE] == Phase.READY and s.kit.phase[Kit.TWO] == Phase.READY and s.kit.phase[Kit.ULTIMATE] == Phase.READY and s.kit.charge == s.hero.charge, "with no shot and no ember nothing starts and nothing is spent")


# ---- both crews

func _mirror() -> void:
	var s := ines(0, YARD + Vector3(0, 0, 4))
	var r := ines(1, YARD + Vector3(0, 0, -18), YARD + Vector3(0, 1, 0))
	run(3)
	shoot(s, YARD + Vector3(-6, 0, -8))
	shoot(r, YARD + Vector3(6, 0, -8))
	check(hanging(s).size() == 1 and hanging(r).size() == 1 and marks(s)[0].crew == 0 and marks(r)[0].crew == 1, "each crew's Ines has her own shots")
	aims[s.id] = marks(r)[0].pos
	run(1)
	windup(s, Command.ABILITY_2)
	check(s.kit.phase[Kit.TWO] == Phase.READY, "she cannot Reel to the other's")
	full(s)
	windup(s, Command.ULTIMATE)
	run(ULT_WINDUP + 2)
	check(marks(s).is_empty() and marks(r).size() == 1, "and calls only her own")


# ---- the bot

func _bot() -> void:
	var Bot = load("res://heroes/ines_bot.gd")
	check(Bot != null and Bot.new().has_method("step"), "a bot can play her")
