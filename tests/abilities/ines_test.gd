extends "res://tests/abilities/rules_test.gd"
## Ines's rules on the real map, one server and no network, ticked by hand. Each check states a number or
## a sentence of kits/BUILD.md ("Ines" and "Rules for all four") or of HEROES.md.
##   tests/abilities/ines.sh            everything
##   tests/abilities/ines.sh reel       one part

const Shots := preload("res://abilities/ines_shots.gd")
const Things := preload("res://abilities/things.gd")
const Gun := preload("res://player/gun.gd")
const Shoulder := preload("res://motion/shoulder.gd")

const EYE := 1.62
const RECALL_WINDUP := 36
const REEL_WINDUP := 21
const Bore := preload("res://abilities/ines_bore.gd")
const ULT := Bore.FIRST + 2 * Bore.NEXT # ticks from the press to the third blast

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
	var parts := ["numbers", "miss", "hang", "death", "recall", "stops", "reel", "ultimate", "charge", "refuse", "mirror", "bot", "behind"]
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
	for i in 380:
		run(1)
		if s.ammo < had:
			at.append(tick)
			had = s.ammo
		heal(e)
		if s.ammo == 0:
			break
	check(at.size() == 6 and at[1] - at[0] == 60, "one shot every 1.0 s (%s)" % [at.map(func(t: int) -> int: return t - at[0])])
	run(2)
	var from := tick
	while s.ammo == 0 and tick < from + 400:
		run(1)
	var took: int = tick - at[5]
	check(took >= 108 and took <= 108 + 60, "then 1.8 s of reloading (%.2f s after the sixth)" % (took / 60.0))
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
	check(sunday.kit.shield() > 0 and marks(s).is_empty() and sunday.health == 400, "Sunday's Ring destroys a shot: it does not hang")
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
		var at := YARD + Vector3(-3 + i, 0, -7)
		spots.append(at)
		shoot(s, at)
	check(hanging(s).size() == 6 and marks(s).size() == 6, "at most 6 hang")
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
	check(hanging(s).is_empty(), "and not after 8 s")
	run(Shots.LATE + 2)
	check(marks(s).is_empty(), "and nothing of it is remembered")
	shoot(s, YARD + Vector3(0, 0, -7))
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
	check(marks(s).is_empty() and hanging(s).is_empty(), "on death every hanging shot disappears")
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
	run(Shots.LATE)
	check(marks(s).is_empty(), "(and nothing is left of it)")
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
			check(victim.health == 200 and sunday.health == 400, "a Ring stops a recalled shot from outside")
			check(sunday.kit.charge > had + 110, "and Sunday gains from what it stopped")
		else:
			check(victim.health == 160 and sunday.health == 360, "one that starts inside flies out")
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

func bores() -> Array:
	return acted.filter(func(x: Dictionary) -> bool: return x.ability == "bore")


## Full Bore from the yard towards `to`, the whole of it.
func bore(s: Player, to: Vector3) -> void:
	full(s)
	aims[s.id] = to
	acted.clear()
	windup(s, Command.ULTIMATE)
	run(ULT + 3)


func _ultimate() -> void:
	var eye := YARD + Vector3(0, EYE, 0)
	check(Bore.SHOTS == 3 and Bore.FIRST == 60 and Bore.NEXT == 42, "three blasts: the first charges 1.0 s, the others 0.7 s each")
	# when, and how much
	var s := ines(0, YARD)
	var a := someone(1, YARD + Vector3(0, 0, -10))
	run(3)
	check(s.hero.abilities[Kit.ULTIMATE].cost == 9000, "150 s of charge")
	full(s)
	aims[s.id] = a.center()
	acted.clear()
	var from := tick
	windup(s, Command.ULTIMATE)
	var at := []
	var took := []
	var badges := []
	for i in ULT + 40:
		heal(a)
		var n := bores().size()
		badges.append(s.hero.abilities[Kit.ULTIMATE].badge(s))
		run(1)
		if bores().size() > n:
			at.append(tick - from)
			took.append(200 - a.health)
	check(at.size() == 3 and near(at[0], 60, 1) and at[1] - at[0] == 42 and at[2] - at[1] == 42, "they go off by themselves (%s)" % [at])
	check(took == [150, 150, 150], "150 each (%s)" % [took])
	check(badges[0] == 3 and badges.has(2) and badges.has(1) and badges[-1] == -1, "she sees how many are still to come")
	check(s.ammo == 6 and near(s.kit.charge, ULT + 450 * 1.5, 60), "they cost no bullets, the charge is spent, and what they hurt counts for the next (%d)" % s.kit.charge)
	check(marks(s).is_empty(), "one that hit leaves nothing")
	# two kill a healthy one, one does not
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(0, 0, -10))
	run(3)
	full(s)
	aims[s.id] = a.center()
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 5)
	check(a.alive and a.health == 50, "one blast cannot kill a healthy one (%d left)" % a.health)
	run(Bore.NEXT)
	check(not a.alive, "two do")
	# locked in place
	fresh()
	s = ines(0, YARD)
	run(3)
	full(s)
	windup(s, Command.ULTIMATE)
	run(20) # she comes to a stop
	var stood := s.global_position
	acted.clear()
	keys[s.id] = Command.FORWARD | Command.JUMP | Command.FIRE
	aims[s.id] = s.eye() + Vector3(30, 0, 0)
	run(ULT - 22)
	check(s.global_position.distance_to(stood) < 0.02 and s.is_on_floor(), "her feet are planted: no walking, no jumping (%.2f m)" % s.global_position.distance_to(stood))
	check(s.ammo == 6, "and no ordinary shots meanwhile")
	var turned: Vector3 = (bores()[0].to - bores()[0].from).normalized()
	check(turned.dot(Vector3.RIGHT) > 0.98, "but she can turn and aim")
	run(10)
	check(s.ammo == 6 and s.global_position.distance_to(stood) > 0.1, "afterwards she walks at once")
	run(Bore.AFTER)
	check(s.ammo == 5, "and shoots 0.4 s later")
	# each goes where she aims when it goes off
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(-5, 0, -9))
	var b := someone(1, YARD + Vector3(0, 0, -9))
	var d := someone(1, YARD + Vector3(5, 0, -9))
	run(3)
	full(s)
	aims[s.id] = d.center()
	windup(s, Command.ULTIMATE)
	run(30)
	aims[s.id] = a.center()
	run(35)
	aims[s.id] = b.center()
	run(Bore.NEXT)
	aims[s.id] = d.center()
	run(Bore.NEXT)
	check([a.health, b.health, d.health] == [50, 50, 50], "each goes where she aims as it goes off, three people if she turns (%s)" % [[a.health, b.health, d.health]])
	# through everyone in line, friends too
	fresh()
	s = ines(0, YARD)
	a = someone(1, YARD + Vector3(0, 0, -5))
	b = someone(1, YARD + Vector3(0, 0, -9))
	var friend := someone(0, YARD + Vector3(0, 0, -7))
	run(3)
	var lamp: Things.Thing = Session.things.add(a, Kit.ONE, YARD + Vector3(0, 1.4, -11), tick, tick, tick + 900, 400)
	lamp.ability = Target.new()
	full(s)
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 3)
	check(a.health == 50 and b.health == 50 and friend.health == 200, "through everyone in line, and past friends (%d, %d, %d)" % [a.health, b.health, friend.health])
	check(lamp.health == 250, "and through what they have put up, for the same 150 (%d of 400)" % lamp.health)
	# how wide
	for case: Array in [[0.30, true], [0.75, false]]:
		fresh()
		s = ines(0, YARD)
		a = someone(1, YARD + Vector3(0, 0, -10))
		run(3)
		full(s)
		aims[s.id] = a.center() + Vector3(a.hero.body_radius + case[0], 0, 0)
		windup(s, Command.ULTIMATE)
		run(Bore.FIRST + 3)
		check((a.health == 50) == case[1], "%.2f m beside a body %s" % [case[0], "hits" if case[1] else "misses"])
	# a wall
	fresh()
	s = ines(0, YARD)
	var through := way(eye, 4.0, 12.0, [0.0, -2.0])
	var wall := Ground.ray(space(), eye, eye + through * 200.0)
	b = someone(1, YARD)
	run(3)
	b.brain = func(_p: Player, _c: Command) -> void: pass
	b.place(wall.position + through * 1.5 - Vector3(0, 1.0, 0), 0)
	bore(s, eye + through * 50.0)
	check(b.health == 200 and bores().size() == 3 and bores()[0].to.distance_to(wall.position) < 0.1, "walls stop them")
	check(hanging(s).size() == 3 and bores().all(func(x: Dictionary) -> bool: return x.hung), "and one that met nobody hangs like any miss (%d)" % hanging(s).size())
	# beside the edge of a wall: wide as it is, it does not reach round
	fresh()
	s = ines(0, YARD)
	b = someone(1, YARD)
	b.brain = func(_p: Player, _c: Command) -> void: pass
	run(3)
	var checked := 0
	var leaked := 0
	for i in 720:
		var along := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(i * 0.5))
		var on := eye + along * 200.0
		var hit := Ground.ray(space(), eye, on)
		var side := along.cross(Vector3.UP) * 0.65
		for far: float in [3.0, 4.0, 5.5, 7.0, 8.5, 10.0, 12.0, 15.0]:
			var middle := eye + along * far + side
			if checked >= 12 or hit and eye.distance_to(hit.position) < far + 1.0 or not Ground.ray(space(), eye + along * far, middle):
				continue
			b.place(middle - Vector3(0, b.hero.body_height * 0.6, 0), 0)
			var got: Dictionary = s.hero.abilities[Kit.ULTIMATE]._meets(Session, s, _looks(along), eye, along, tick, tick, tick, func(q: Node) -> Vector3: return q.global_position)
			checked += 1
			leaked += int(b in got.people)
	check(checked >= 5 and leaked == 0, "and it does not reach round corners (%d places, %d reached)" % [checked, leaked])
	# a bell, a ring, a wall of Moda's
	fresh()
	s = ines(0, YARD)
	var sunday := someone(1, YARD + Vector3(-3, 0, -1), SUNDAY)
	a = someone(1, YARD + Vector3(0, 0, -12))
	run(3)
	var bell = drop(sunday, YARD + Vector3(0, 0, -8))
	run(45)
	full(s)
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 3)
	check(a.health == 200 and bell and bell.health == 150, "a bell stops one and takes the 150 (%d of 300)" % (bell.health if bell else -1))
	fresh()
	s = ines(0, YARD)
	sunday = someone(1, YARD + Vector3(0, 0, -10), SUNDAY, YARD + Vector3(0, 1, 0))
	a = someone(1, YARD + Vector3(0, 0, -13))
	run(3)
	full(s)
	windup(s, Command.ULTIMATE)
	run(25)
	keys[sunday.id] = Command.ABILITY_1
	run(20)
	acted.clear()
	var had: int = sunday.kit.charge
	run(20)
	check(bores().size() == 1 and bores()[0].met == "ring" and a.health == 200 and sunday.health == 400 and not bores()[0].hung, "so does a Ring, and nothing hangs there")
	check(sunday.kit.charge > had + 90, "and Sunday gains from it (%d)" % (sunday.kit.charge - had))
	fresh()
	s = ines(0, YARD)
	var moda := someone(1, YARD + Vector3(0, 0, -10), Heroes.find("moda"), YARD + Vector3(0, 1.7, 0))
	run(3)
	tap(moda, Command.ABILITY_1)
	run(25)
	var shield: Things.Thing = Session.things.of(moda.slot, Kit.ONE, tick)
	full(s)
	aims[s.id] = moda.center()
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 3)
	check(shield and shield.health == 350 and moda.health == moda.hero.health, "and Moda's shield, which takes the 150 (%d of 500)" % (shield.health if shield else -1))
	# the cart
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var cart: Vector3 = game.rules.cart_pos
	var rails := MapData.route_path(0, game.rules.routes[0])
	s = ines(0, MapData.path_point(rails, game.rules.cart_s + 8.0) + Vector3(0, 0.1, 0))
	a = someone(1, MapData.path_point(rails, game.rules.cart_s - 5.0) + Vector3(0, 0.1, 0))
	run(5, true)
	full(s)
	aims[s.id] = cart + Vector3(0, 1.2, 0)
	acted.clear()
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 3, true)
	check(bores().size() == 1 and bores()[0].met == "cart" and a.health == 200, "the cart stops them (%s)" % [bores().map(func(x: Dictionary) -> String: return "%s %s %s cart %s" % [x.met, x.from, x.to, game.rules.cart_pos])])
	# misses can be called back
	fresh()
	s = ines(0, YARD)
	run(3)
	bore(s, YARD + Vector3(0, 0, -9))
	check(hanging(s).size() == 3, "three misses, three shots to call back")
	a = someone(1, YARD + Vector3(0, 0, -4))
	run(3)
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 40)
	check(a.health == 80, "and Recall brings them through people as usual (%d)" % a.health)
	# a Toll before the first and after it; death
	for case: Array in [[60, 0], [15, 1]]:
		fresh()
		s = ines(0, YARD)
		sunday = someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
		run(3)
		full(sunday)
		tap(sunday, Command.ULTIMATE)
		run(case[0])
		full(s)
		acted.clear()
		windup(s, Command.ULTIMATE)
		run(ULT + 10)
		check(bores().size() == case[1], "a Toll %s (%d)" % ["after the first stops the other two" if case[1] else "in the first charge stops them all", bores().size()])
		if case[1] == 0:
			check(near(s.kit.charge, s.hero.charge / 2.0, 200), "and half the charge is lost (%d)" % s.kit.charge)
		else:
			check(s.kit.charge < 400, "and the charge is spent (%d)" % s.kit.charge)
	fresh()
	s = ines(0, YARD)
	run(3)
	full(s)
	acted.clear()
	windup(s, Command.ULTIMATE)
	run(Bore.FIRST + 10)
	Session.server.damage(s, 999)
	run(ULT)
	check(bores().size() == 1, "dead, she fires no more")


## A command that looks along `to`.
func _looks(to: Vector3) -> Command:
	var c := Command.new()
	c.tick = tick
	c.aim_at(Vector3.ZERO, to * 10.0)
	return c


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
	aims[s.id] = s.eye() + Vector3(30, 0, 0)
	windup(s, Command.ULTIMATE)
	run(ULT + 2)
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
	check(s.kit.phase[Kit.ONE] == Phase.READY and s.kit.phase[Kit.TWO] == Phase.READY, "with no shot hanging neither Recall nor Reel starts")
	check(s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP, "and Full Bore needs none")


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
	windup(s, Command.ABILITY_1)
	run(RECALL_WINDUP + 2)
	check(hanging(s).is_empty() and hanging(r).size() == 1, "and calls only her own")


# ---- the bot

func _bot() -> void:
	var Bot = load("res://heroes/ines_bot.gd")
	check(Bot != null and Bot.new().has_method("step"), "a bot can play her")


# ---- the view behind her

## From behind her shoulder: never inside a wall, never on the far side of one, the crosshair on what she aims at,
## and back in her eyes afterwards.
func _behind() -> void:
	var p := ines(0, Vector3.ZERO)
	var foe := someone(1, Vector3(0, 0, -8))
	run(2)
	foe.view.hide() # not yet: the crosshair goes to an enemy in the line
	var s := Shoulder.new()
	var stands := 0
	var inside := 0
	var across := 0
	var off := 0.0
	var worst := Vector3.ZERO
	var tight := 0
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	for spot: Vector3 in MapData.waypoints():
		var down := Ground.ray(space(), spot + Vector3(0, 1.0, 0), spot - Vector3(0, 2.0, 0))
		if not down:
			continue
		stands += 1
		p.global_position = down.position
		p.view.global_position = down.position
		for i in 12:
			p.view.rotation.y = TAU * i / 12.0
			p.head.rotation.x = [-0.9, -0.25, 0.0, 0.5][i % 4]
			for k in 60:
				s.step(p, true, 1.0 / 60.0)
			var at: Vector3 = p.camera.global_position
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform = Transform3D(Basis.IDENTITY, at)
			q.collision_mask = Gun.WORLD_LAYER
			inside += int(not space().intersect_shape(q, 1).is_empty())
			across += int(not Ground.ray(space(), p.head.global_position, at).is_empty())
			tight += int(p.camera.position.length() < 0.75)
			var to := Gun.wall_point(space(), p.head.global_position, -p.head.global_basis.z, 90.0)
			if p.head.global_position.distance_to(to) > Shoulder.NEAREST:
				var miss: float = (to - at).cross(-p.camera.global_basis.z).length() / at.distance_to(to)
				if miss > off:
					off = miss
					worst = down.position
	print("  %d spots, 12 ways each; %d times too tight to show her" % [stands, tight])
	check(stands > 60, "%d spots tried" % stands)
	check(inside == 0 and across == 0, "never in a wall (%d) nor behind one (%d)" % [inside, across])
	check(off < 0.004, "the crosshair lies on what she aims at: %.2f degrees off at most, at %s" % [rad_to_deg(off), worst])
	var field := Vector3.INF # room for both
	for spot: Vector3 in MapData.waypoints():
		var eye := Vector3(spot.x, EYE, spot.z)
		if absf(spot.y) < 0.6 and not Ground.ray(space(), eye + Vector3(-1.5, 0, 2.5), eye + Vector3(-1.5, 0, -14)) and not Ground.ray(space(), eye + Vector3(0, 0, 2.5), eye + Vector3(0, 0, -14)):
			field = Vector3(spot.x, 0, spot.z)
			break
	p.global_position = field
	p.view.global_position = field
	p.view.rotation.y = 0.0
	p.head.rotation.x = 0.0
	foe.view.show()
	foe.view.global_position = field + Vector3(0, 0, -8)
	for k in 90:
		s.step(p, true, 1.0 / 60.0)
	var aimed: Vector3 = foe.view.global_position + Vector3(0, EYE, 0.4)
	check((aimed - p.camera.global_position).normalized().dot(-p.camera.global_basis.z) > 0.99985, "somebody in the line is under the crosshair, not the wall behind them")
	var ticks := 0
	while s.step(p, false, 1.0 / 60.0):
		ticks += 1
	check(p.camera.transform.is_equal_approx(Transform3D.IDENTITY) and ticks <= 12, "back in her eyes after %d ticks" % ticks)
	# with her back to the cart, all round it
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var in_cart := 0
	var near := 0
	for i in 16:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		p.global_position = Session.cart.outside(game.rules.cart_pos + out * 0.1, 0.5, p._tick)
		p.global_position.y = game.rules.cart_pos.y
		p.view.global_position = p.global_position
		p.view.rotation.y = atan2(-out.x, -out.z)
		p.head.rotation.x = 0.0
		for k in 40:
			s.step(p, true, 1.0 / 60.0)
		in_cart += int(Session.cart.blocks(p.head.global_position, p.camera.global_position, p._tick) >= 0.0)
		near += int(p.camera.position.length() < Shoulder.PLACE.length() * 0.9)
	check(in_cart == 0 and near > 0, "never in the cart either: %d of 16 ways, %d held short by it" % [in_cart, near])
