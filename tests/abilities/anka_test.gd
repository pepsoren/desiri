extends "res://tests/abilities/rules_test.gd"
## Anka's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/ANKA.md. The network is tests/net/anka.py, what bots do with them anka_bots_test.
##   tests/abilities/anka.sh                  everything
##   tests/abilities/anka.sh magnet           one part
##   tests/abilities/anka.sh ground --map=hill

const State := preload("res://abilities/anka_state.gd")
const Hammer := preload("res://abilities/anka_hammer.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const Charge := preload("res://abilities/anka_charge.gd")
const Restart := preload("res://abilities/anka_restart.gd")
const KordaState := preload("res://abilities/korda_state.gd")
const Things := preload("res://abilities/things.gd")
const Cards := preload("res://abilities/cards.gd")
const Items := preload("res://abilities/items.gd")
const Gun := preload("res://player/gun.gd")
const Binds := preload("res://player/binds.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Page := preload("res://ui/kit_page.gd")
const Rules_ := preload("res://sim/round_rules.gd")
# compiled here because a headless game never loads them
const LookScript := preload("res://heroes/anka_look.gd")
const BodyScript := preload("res://heroes/anka_body.gd")

var ANKA := Heroes.find("anka")
var fwd := Vector3.FORWARD # from the yard, a way with nothing in it for 24 m
var side := Vector3.RIGHT
var walls: Array[Node] = []
var home := YARD ## where at() counts from


func _ready() -> void:
	parts = ["numbers", "hammer", "built", "magnet", "kinds", "order", "blast", "dropped", "carry", "slam", "aside", "escape", "shut",
			"restart", "never", "again", "over", "shown", "others", "cards", "mirror"]
	if "--map=hill" in OS.get_cmdline_user_args():
		where = "hill"
		parts = ["ground"]
	await super._ready()


func fresh() -> void:
	for w in walls:
		remove_child(w) # out of the physics world at once: no frame passes between two parts
		w.queue_free()
	walls.clear()
	map.doors_open = true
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
	return home + fwd * d + side * across + Vector3(0, up, 0)


func yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


func anka(crew := 0, from := YARD) -> Player:
	var p := someone(crew, from, ANKA, from + Vector3(0, 1.72, 0) + fwd * 30.0)
	p.place(from + Vector3(0, 0.02, 0), yaw_of(fwd))
	p.safe_until = 0
	return p


## Somebody of the other crew who looks back at her.
func foe(where_: Vector3, hero := "", crew := 1) -> Player:
	var p := someone(crew, where_, Heroes.find(hero) if hero else 0, where_ + Vector3(0, 1.62, 0) - fwd * 30.0)
	p.place(where_ + Vector3(0, 0.02, 0), yaw_of(-fwd))
	p.safe_until = 0
	return p


func chest(q: Player) -> Vector3:
	return q.global_position + Vector3(0, q.hero.body_height * 0.6, 0)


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


func light(owner: Player, foot: Vector3, faces: Vector3) -> Things.Thing:
	var t: Things.Thing = Session.things.add(owner, Kit.ONE, foot, tick, tick, tick + 600, 300)
	t.extra = roundi(yaw_of(faces) * 256.0 / TAU) & 255
	run(1)
	return t


## A lit lamp of `m`'s standing exactly there.
func lamp_at(m: Player, spot: Vector3) -> Things.Thing:
	aims[m.id] = m.global_position + fwd * 3.0
	tap(m, Command.ABILITY_2)
	for i in 60:
		run(1)
		for t: Things.Thing in Session.things.all:
			if t.owner == m.slot and t.stands(tick) and t.slot == Kit.TWO:
				t.pos = spot
				run(1)
				return t
	return null


func said(what: String, of: Player = null) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what and (of == null or a.player == of.id))


func give(p: Player, what: Dictionary) -> void:
	var points := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var list := Cards.list(p.hero.key)
	for i in list.size():
		points[i] = what.get(list[i].key, 0)
	p.kit.mods.own(p.kit.mods.items, points)


func ready_(p: Player) -> void:
	for slot: int in p.hero.used:
		p.kit.phase[slot] = Phase.READY
		p.kit.left[slot] = 0


func load_(p: Player) -> int:
	return p.kit.memory[State.LOAD]


## Lifts the hammer and holds it.
func lift(p: Player) -> void:
	keys[p.id] |= Command.ALT
	run(State.LIFT + 2)


## Lets go and waits until it has gone off.
func let_go(p: Player) -> void:
	keys[p.id] &= ~Command.ALT
	run(State.BLAST_AFTER + 6)


## Charges and runs to the end of it. Returns how many ticks she ran.
func charge(p: Player, most := 120) -> int:
	tap(p, Command.ABILITY_1)
	var ran := 0
	for i in most:
		run(1)
		ran += int(p.kit.phase[Kit.ONE] == Phase.ACTIVE)
		if not p.kit.phase[Kit.ONE] in [Phase.WINDUP, Phase.ACTIVE]:
			break
	return ran


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func kill(p: Player, by: Player = null) -> void:
	Session.server.damage(p, 2000, by.id if by else 0)
	run(1)


# ---- the numbers

func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[ANKA]
	check(h.key == "anka" and h.index == ANKA, "in the hero list")
	check(h.health == 450 and near(h.speed, Tuning.RUN_SPEED * 0.92, 0.001), "450 health, a little slower")
	check(near(h.body_radius, Heroes.all()[SUNDAY].body_radius, 0.001) and h.eye > 1.6, "as wide as Sunday")
	check(State.SWING_WINDUP == 23 and State.SWING_EVERY == 60 and Hammer.DAMAGE == 65 and Hammer.SWEEP == 110.0 and Hammer.REACH == 3.8 and Hammer.BUILT == 2 and Hammer.WALKS == 0.85,
			"Hammer: 0.38 s, one a second, 65, 110 degrees, 3.8 m, double to what was built, 85% walk")
	check(State.LIFT == 12 and State.HOLD == 180 and State.HOLDS == 160 and Magnet.WIDE == 3.4 and Magnet.TALL == 2.6 and Magnet.AHEAD == 1.1 and Magnet.WALKS == 0.6,
			"Magnet: 0.2 s, 3 s, 160, 3.4 by 2.6 m at 1.1 m, 60% walk")
	check(State.BLAST_AFTER == 9 and Magnet.CONE == 40.0 and Magnet.REACH == 11.0 and Magnet.damage_of(160) == 79.0 and Magnet.WAIT == 9.0, "blast: 0.15 s, 40 degrees, 11 m, 79 at most, 9 s wait")
	check(State.CHARGE_WINDUP == 18 and near(Charge.SPEED * State.CHARGE_TICKS / 60.0, 11.0, 0.1) and Charge.DAMAGE == 30 and Charge.SLAM == 60 and Charge.TO_BUILT == 120 and Charge.WAIT == 11.0,
			"Charge: 0.3 s, 11 m at 15 m/s, 30 and 60, 120 to what was built, 11 s wait")
	check(Restart.COST == 150.0 and State.WINDOW == 240 and State.RESTART == 120 and Restart.HEALTH == 240 and Restart.WIDE == 6.0 and Restart.DAMAGE == 50 and Restart.EDGE == 25 and Restart.PUSH == 4.0,
			"Restart: 150 s, 4 s to press, 2 s, 240 health, 6 m, 50 to 25, pushed 4 m")
	check(Cards.list("anka").size() == 8 and Cards.legal("anka", Cards.ready_made("anka")), "eight cards and a set that may be played")
	check(Shop.BUILDS.has("anka") and Shop.BUILDS["anka"].all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "a build of known items")
	var binds: Dictionary = Binds.HEROES["anka"]
	check(binds.size() >= 3, "keys of her own")
	for i in Heroes.all().size():
		if Link.hero(i).get("key", "") == "anka":
			var rows := Page.rows(i)
			check(rows.size() == 4 and rows.all(func(r: Dictionary) -> bool: return r.text != "" and not "{" in r.text), "four lines on her page, every number filled in")
			for r: Dictionary in rows:
				print("        %-8s %-6s %.0f s  %s" % [r.title, r.key, r.wait, r.text])
				check(ResourceLoader.exists("res://ui/icons/%s.png" % r.icon), "icon %s" % r.icon)


# ---- the hammer

func _hammer() -> void:
	await _open_way()
	var a := anka()
	var ahead := foe(at(3.6))
	var beside := foe(YARD + fwd.rotated(Vector3.UP, deg_to_rad(50)) * 3.0)
	var wide := foe(YARD + fwd.rotated(Vector3.UP, deg_to_rad(-85)) * 3.0)
	var far := foe(at(4.8))
	var mate := foe(at(2.0, 0.6), "", 0)
	run(5)
	keys[a.id] = Command.FIRE
	var landed: Array = []
	var sides: Array = []
	var before := 200
	for i in 150:
		run(1)
		if ahead.health < before:
			landed.append(i)
			before = ahead.health
			sides.append(a.kit.memory[State.SIDE] & 1)
	keys[a.id] = 0
	check(landed.size() >= 2 and near(landed[0], 23, 1) and landed[1] - landed[0] == 60, "the first lands 0.38 s in, then one a second (%s)" % [landed])
	check(200 - ahead.health == 65 * landed.size(), "65 each")
	check(sides.size() >= 2 and sides[0] == 1 and sides[1] == 0, "right to left and back, in turn (%s)" % [sides])
	check(beside.health == ahead.health, "50 degrees to the side is in the sweep, and it hits several at once")
	check(wide.health == 200 and far.health == 200 and mate.health == 200, "85 degrees is not, nor 4.8 m, nor a friend")
	# and after a pause from her right again, whichever way the last one went
	sides.clear()
	for wait: int in [90, 90, 62, 75]:
		run(wait)
		tap(a, Command.FIRE)
		sides.append(a.kit.memory[State.SIDE] & 1)
	check(sides == [1, 1, 0, 1], "after a pause it comes from her right again (%s)" % [sides])
	# the walk
	fresh()
	a = anka()
	run(3)
	tap(a, Command.FIRE)
	check(near(a.kit.speed(), 0.85, 0.001), "85% while she winds up")
	# a wall between
	fresh()
	await wall(at(1.6), fwd)
	a = anka()
	var e := foe(at(3.0))
	run(3)
	tap(a, Command.FIRE)
	run(40)
	check(e.health == 200, "not through a wall")
	# finished once begun; not by a stagger
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	tap(a, Command.FIRE)
	keys[a.id] = Command.ALT
	run(30)
	check(e.health == 135, "a swing that has begun is finished, whatever else is pressed")
	keys[a.id] = 0
	run(40)
	ready_(a)
	tap(a, Command.FIRE)
	run(5)
	a.kit.affect(Kit.SILENCE, 60)
	run(30)
	check(e.health == 135, "unless she is staggered")
	run(40)
	check(a.kit.can_use(Kit.WEAPON), "and can swing again after it")


func _built() -> void:
	await _open_way()
	var moda := someone(1, at(18.0, 5.0), Heroes.find("moda"))
	var sun := someone(1, at(18.0, -5.0), SUNDAY)
	var merj := someone(1, at(18.0, 8.0), Heroes.find("merjensy"))
	var a := anka()
	run(3)
	var w := light(moda, at(2.5), -fwd)
	var was := w.health
	tap(a, Command.FIRE)
	run(30)
	check(was - w.health == 130, "Moda's wall loses 130 (%d)" % (was - w.health))
	run(40)
	Session.things.all.clear()
	var b := bell_on(sun, at(4.0))
	was = b.health
	tap(a, Command.FIRE)
	run(30)
	check(was - b.health == 130, "a bell loses 130 (%d)" % (was - b.health))
	run(40)
	Session.things.all.clear()
	var lamp := lamp_at(merj, at(2.5))
	run(2)
	tap(a, Command.FIRE)
	run(30)
	check(lamp.health <= 0, "one swing breaks a lamp")
	check(said("swing", a).size() == 3, "three swings")


# ---- the magnet

func _magnet() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(9.0))
	var mate := foe(at(-3.0), "", 0)
	run(5)
	aims[e.id] = chest(mate)
	acted.clear()
	keys[a.id] = Command.ALT
	run(11)
	check(a.kit.phase[Kit.ALT] == Phase.WINDUP, "0.2 s to lift it")
	run(3)
	check(a.kit.phase[Kit.ALT] == Phase.ACTIVE, "then it is up")
	keys[e.id] = Command.FIRE
	run(30)
	keys[e.id] = 0
	run(2)
	var got := said("caught", a)
	check(got.size() >= 3 and a.health == 450 and mate.health == 200, "a pistol's shots go into it, nobody behind it is hurt (%d caught)" % got.size())
	check(load_(a) == got.size() * 20, "20 each is weighed (%d)" % load_(a))
	check(near(a.kit.pace(), 0.6, 0.001), "she walks at 60%")
	keys[a.id] |= Command.FIRE
	run(30)
	check(said("swing", a).is_empty(), "and cannot swing")
	keys[a.id] = Command.ALT
	# over the head and to the side it passes
	var had := load_(a)
	aims[e.id] = a.global_position + Vector3(0, 3.6, 0)
	tap(e, Command.FIRE)
	run(12)
	aims[e.id] = at(1.1, 2.3, 1.2)
	tap(e, Command.FIRE)
	run(12)
	check(load_(a) == had, "not what goes over it or past it")
	# until 3 s
	var up := 0
	while a.kit.phase[Kit.ALT] == Phase.ACTIVE and up < 300:
		run(1)
		up += 1
	check(up < 180 and said("magnet_off", a).size() == 1, "it lets go by itself")
	fresh()
	a = anka()
	run(3)
	keys[a.id] = Command.ALT
	run(13)
	up = 0
	while a.kit.phase[Kit.ALT] == Phase.ACTIVE:
		run(1)
		up += 1
	check(near(up, 180, 2), "after 3 s (%d ticks)" % up)
	# from behind and the side
	fresh()
	a = anka()
	var back := foe(at(-8.0))
	var flank := foe(at(0.0, 8.0))
	run(3)
	aims[back.id] = chest(a)
	aims[flank.id] = chest(a)
	lift(a)
	tap(back, Command.FIRE)
	run(4)
	check(a.health < 450 and load_(a) == 0, "a shot from behind passes")
	var hp := a.health
	tap(flank, Command.FIRE)
	run(4)
	check(a.health < hp and load_(a) == 0, "and one from the side")
	# full
	fresh()
	a = anka()
	e = foe(at(9.0))
	run(3)
	aims[e.id] = chest(a)
	lift(a)
	Session.server.damage(a, 100)
	a.kit.memory[State.LOAD] = 150
	acted.clear()
	keys[e.id] = Command.FIRE
	run(3)
	check(load_(a) == 160 and a.health == 355, "160 and it is full, and half of the ten that still fitted healed her (%d)" % a.health)
	check(a.kit.shown() & State.LOW == State.LOW, "everyone sees that")
	run(20)
	check(a.health == 355 and said("caught", a).size() > 1 and load_(a) == 160, "it still stops them, holds no more and heals no more")
	check(a.kit.stopped > 0.0, "what it took builds the ultimate")
	# two crews, a bell on her: no double
	fresh()
	a = anka(0, at(0.0))
	var b := anka(0, at(-2.5))
	e = foe(at(9.0))
	run(3)
	aims[e.id] = chest(b)
	lift(a)
	lift(b)
	tap(e, Command.FIRE)
	run(4)
	check(load_(a) == 20 and load_(b) == 0, "of two magnets in a row the nearer takes it, once")
	# her own crew's shots
	mate = foe(at(6.0, 0.5), "", 0)
	aims[mate.id] = at(-10.0, 0.0, 1.2)
	tap(mate, Command.FIRE)
	run(4)
	check(load_(a) == 20, "a friend's shots pass")


## Each kind of shot there is, fired at her with the magnet up.
func _kinds() -> void:
	await _open_way()
	# hero, key, metres, ticks held, taken?, ticks to wait
	for k: Array in [
			["gunner", Command.FIRE, 9.0, 8, true, 10], ["ines", Command.FIRE, 12.0, 8, true, 10], ["moda", Command.FIRE, 9.0, 90, true, 10],
			["moda", Command.ALT, 5.0, 4, false, 30], ["korda", Command.FIRE, 10.0, 30, true, 30], ["korda far", Command.FIRE, 10.0, 12, true, 40],
			["azza", Command.FIRE, 10.0, 6, true, 80], ["azza", Command.ABILITY_1, 9.0, 4, false, 120], ["sella", Command.FIRE, 8.0, 6, true, 80],
			["morra", Command.FIRE, 12.0, 4, true, 60], ["koshen", Command.ALT, 9.0, 4, true, 90], ["reva", Command.FIRE, 9.0, 4, true, 60],
			["koshen", Command.FIRE, 1.9, 6, false, 20], ["sunday", Command.FIRE, 3.6, 6, false, 30], ["merjensy", Command.FIRE, 8.0, 30, true, 5]]:
		fresh()
		var a := anka()
		var key: String = k[0].get_slice(" ", 0)
		var e := foe(at(k[2]), "" if key == "gunner" else key)
		var mate := foe(at(-2.0), "", 0)
		run(4)
		if k[0] == "korda far":
			e.kit.memory[KordaState.SIDE] = 1
		aims[e.id] = chest(a)
		if key in ["sella", "koshen"] and k[2] > 4.0:
			aims[e.id] += Vector3(0, 0.6, 0)
		lift(a)
		acted.clear()
		keys[e.id] |= k[1]
		var least := 160
		var up := true
		for i in k[3] + k[5]:
			run(1)
			if i == k[3]:
				keys[e.id] = 0
			up = up and a.kit.phase[Kit.ALT] == Phase.ACTIVE
			least = mini(least, load_(a))
		var name: String = "%s's %s" % [k[0], "attack" if k[1] == Command.FIRE else "other shot"]
		var got := said("caught", a)
		var weighed := 0
		for g: Dictionary in got:
			weighed += g.amount
		if k[4]:
			check(got.size() > 0 and a.health == 450 and mate.health == 200 and load_(a) == mini(160, weighed),
					"%s goes in: %d times, %d in all, she is at %d" % [name, got.size(), weighed, a.health])
		else:
			check(got.is_empty() and a.health < 450, "%s does not (%d)" % [name, a.health])
	# what an ultimate sends, and Ines's marks that come back from behind
	fresh()
	var a := anka()
	var z := foe(at(10.0), "azza")
	run(4)
	full(z)
	aims[z.id] = chest(a)
	tap(z, Command.ULTIMATE)
	while z.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		run(1)
	lift(a)
	acted.clear()
	for i in 150:
		run(1)
		if a.health < 450:
			break
	check(said("caught", a).is_empty() and a.health < 450, "an ultimate's orb does not (%d)" % a.health)
	fresh()
	a = anka()
	var i_ := foe(at(12.0), "ines")
	run(4)
	full(i_)
	aims[i_.id] = chest(a)
	tap(i_, Command.ULTIMATE)
	while i_.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		run(1)
	lift(a)
	acted.clear()
	keys[i_.id] |= Command.FIRE
	run(120)
	check(said("caught", a).is_empty() and a.health < 450, "nor Ines's three blasts (%d)" % a.health)


## The nearest thing on the way wins: a wall, a bell, a light wall, somebody in front.
func _order() -> void:
	await _open_way()
	await wall(at(4.0), fwd)
	var a := anka()
	var e := foe(at(9.0))
	run(3)
	aims[e.id] = chest(a)
	lift(a)
	tap(e, Command.FIRE)
	run(3)
	check(load_(a) == 0, "a wall before it stops the shot")
	fresh()
	a = anka()
	var moda := someone(0, at(-8.0), Heroes.find("moda"))
	e = foe(at(9.0))
	run(3)
	aims[e.id] = chest(a)
	var w := light(moda, at(4.0), fwd)
	var was := w.health
	lift(a)
	tap(e, Command.FIRE)
	run(3)
	check(load_(a) == 0 and w.health < was, "a friend's wall of light before it takes the shot")
	fresh()
	a = anka()
	var sun := someone(0, at(-8.0), SUNDAY)
	e = foe(at(9.0))
	run(3)
	aims[e.id] = chest(a)
	var b := bell_on(sun, at(0.0))
	was = b.health
	lift(a)
	tap(e, Command.FIRE)
	run(3)
	check(load_(a) == 0 and b.health < was, "under a bell the bell takes it (%d, %d of %d)" % [load_(a), b.health, was])
	fresh()
	a = anka()
	var mate := foe(at(4.0), "", 0)
	e = foe(at(9.0))
	run(3)
	aims[e.id] = chest(mate)
	lift(a)
	tap(e, Command.FIRE)
	run(3)
	check(load_(a) == 0 and mate.health == 180, "somebody in front of her is hit")


func _blast() -> void:
	await _open_way()
	var a := anka()
	var close := foe(at(3.0))
	var beside := foe(at(9.0, 2.2))
	var wide := foe(at(5.0, 4.5))
	var far := foe(at(13.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 160
	acted.clear()
	var was := close.global_position
	var was_b := beside.global_position
	keys[a.id] = 0
	var after := 0
	while said("scrap", a).is_empty() and after < 40:
		run(1)
		after += 1
	check(near(after, 10, 1), "it goes off 0.15 s after she lets go (%d)" % after)
	check(load_(a) == 0 or a.kit.memory[State.FUSE] == 1, "and with it all it held")
	check(near(200 - close.health, 79 * lerpf(1.0, 0.5, 2.0 / 11.0), 4), "79 near her, less with distance (%d at 3 m)" % (200 - close.health))
	check(near(200 - beside.health, 79 * lerpf(1.0, 0.5, 8.5 / 11.0), 4), "to half at 11 m (%d at 9 m)" % (200 - beside.health))
	check(wide.health == 200 and far.health == 200, "nobody outside 40 degrees or past 11 m")
	run(40)
	check(near(flat(close.global_position, was), 6.0, 0.4) and flat(beside.global_position, was_b) > 5.0, "pushed 6 m by a full one (%.1f)" % flat(close.global_position, was))
	check(a.kit.phase[Kit.ALT] == Phase.WAITING and near(a.kit.left[Kit.ALT], 540 - 42, 5), "9 s from the blast (%d left)" % a.kit.left[Kit.ALT])
	# half full, a wall behind them
	fresh()
	await wall(at(4.5), fwd)
	a = anka()
	close = foe(at(3.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 80
	let_go(a)
	run(30)
	check(near(200 - close.health, 47 * 0.91, 3), "80 in it: %d" % (200 - close.health))
	check(flat(close.global_position, YARD) < 4.5, "pushed as far as the wall")
	# behind a wall
	fresh()
	await wall(at(2.0), fwd)
	a = anka()
	close = foe(at(4.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 160
	let_go(a)
	check(close.health == 200, "not through a wall")
	# empty
	fresh()
	a = anka()
	close = foe(at(3.0))
	run(3)
	was = close.global_position
	lift(a)
	let_go(a)
	run(10)
	check(close.health == 200 and flat(close.global_position, was) < 0.05, "an empty one is a puff")
	check(near(a.kit.left[Kit.ALT], 270 - 15, 8), "and half the wait (%d left)" % a.kit.left[Kit.ALT])
	# protected, a thing
	fresh()
	a = anka()
	close = foe(at(3.0))
	close.safe_until = tick + 900
	var merj := someone(1, at(18.0, 8.0), Heroes.find("merjensy"))
	var lamp := lamp_at(merj, at(5.0, 1.0))
	run(3)
	was = close.global_position
	lift(a)
	a.kit.memory[State.LOAD] = 160
	let_go(a)
	run(20)
	check(close.health == 200 and flat(close.global_position, was) < 0.05, "nothing to somebody protected")
	check(lamp.health < 90, "a lamp in the cone is hurt (%d)" % lamp.health)


func _dropped() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(3.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 160
	acted.clear()
	a.kit.affect(Kit.SILENCE, 60)
	run(40)
	check(said("scrap", a).is_empty() and e.health == 200 and load_(a) == 0, "staggered: it falls to the ground, no blast")
	check(a.kit.phase[Kit.ALT] == Phase.WAITING, "and waits like any other")
	keys[a.id] = 0
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 160
	acted.clear()
	keys[a.id] = 0
	run(4)
	a.kit.affect(Kit.SILENCE, 60)
	run(20)
	check(said("scrap", a).is_empty() and load_(a) == 0, "also in the moment after letting go")
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	lift(a)
	a.kit.memory[State.LOAD] = 160
	acted.clear()
	kill(a, e)
	run(30)
	check(said("scrap", a).is_empty() and e.health == 200 and load_(a) == 0, "killed: no blast")


# ---- the charge

func _carry() -> void:
	await _open_way()
	var a := anka()
	run(3)
	var from := a.global_position
	acted.clear()
	keys[a.id] = Command.ABILITY_1
	run(17)
	check(flat(a.global_position, from) < 0.05, "0.3 s before she runs")
	keys[a.id] = 0
	run(60)
	check(near(flat(a.global_position, from), 11.0, 0.8), "11 m (%.1f)" % flat(a.global_position, from))
	check(a.kit.phase[Kit.ONE] == Phase.WAITING and near(a.kit.left[Kit.ONE], 660, 40), "11 s wait (%d)" % a.kit.left[Kit.ONE])
	# she cannot turn
	fresh()
	a = anka()
	run(3)
	tap(a, Command.ABILITY_1)
	run(24)
	aims[a.id] = a.eye() + side * 30.0
	run(50)
	check(absf((a.global_position - YARD).dot(side)) < 0.7, "she cannot turn")
	# somebody on the way
	fresh()
	a = anka()
	var e := foe(at(4.0))
	run(3)
	acted.clear()
	tap(a, Command.ABILITY_1)
	var apart := 0.0
	var beside := 0.0
	var together := 0
	for i in 80:
		run(1)
		if a.kit.phase[Kit.ONE] == Phase.ACTIVE and a.kit.memory[State.CARRIED]:
			var off := e.global_position - a.global_position
			apart = maxf(apart, off.dot(fwd))
			beside = maxf(beside, absf(off.dot(side)))
			together += 1
	check(e.health == 170 and said("grab", a).size() == 1, "30 for the first she meets")
	check(together > 20 and apart < 1.7 and beside < 0.3, "who stays in front of her (%d ticks, %.2f m ahead at most)" % [together, apart])
	check(flat(e.global_position, YARD) > 11.0 + 1.15 + 1.2, "and is shoved 2 m off at the end (%.1f m from where she began)" % flat(e.global_position, YARD))
	check(said("slam", a).is_empty() and a.kit.memory[State.CARRIED] == 0, "with nothing in the way no slam")
	# a little to the side: they come in front of her
	fresh()
	a = anka()
	e = foe(at(5.0, 0.8))
	run(3)
	tap(a, Command.ABILITY_1)
	run(70)
	check(e.health == 170 and flat(e.global_position, YARD) > 11.0, "0.8 m to the side is met too")
	fresh()
	a = anka()
	e = foe(at(5.0, 2.0))
	run(3)
	tap(a, Command.ABILITY_1)
	run(70)
	check(e.health == 200, "2 m to the side is not")
	fresh()
	a = anka()
	e = foe(at(5.0))
	e.safe_until = tick + 900
	run(3)
	tap(a, Command.ABILITY_1)
	run(70)
	check(e.health == 200 and flat(e.global_position, at(5.0)) < 0.1, "nobody protected is taken along")
	fresh()
	a = anka()
	var mate := foe(at(5.0), "", 0)
	run(3)
	tap(a, Command.ABILITY_1)
	run(70)
	check(flat(mate.global_position, at(5.0)) < 0.2, "nor a friend")


func _slam() -> void:
	await _open_way()
	await wall(at(8.0), fwd)
	var a := anka()
	var e := foe(at(4.0))
	run(3)
	acted.clear()
	charge(a)
	run(10)
	check(e.health == 110 and said("slam", a).size() == 1 and said("slam", a)[0].into == "wall", "a wall: 60 more (%d)" % (200 - e.health))
	check(flat(e.global_position, YARD) < 8.0 and flat(a.global_position, YARD) < 7.6, "she stops there, nobody goes through it (%.1f, %.1f)" % [flat(a.global_position, YARD), flat(e.global_position, YARD)])
	# somebody standing with their back to the wall
	fresh()
	await wall(at(8.0), fwd)
	a = anka()
	e = foe(at(7.4))
	run(3)
	acted.clear()
	charge(a)
	run(10)
	check(e.health == 110, "with their back to it already: the same (%d)" % (200 - e.health))
	# alone into a wall
	fresh()
	await wall(at(6.0), fwd)
	a = anka()
	run(3)
	acted.clear()
	charge(a)
	run(4)
	check(flat(a.global_position, YARD) < 5.7 and a.health == 450 and said("slam", a).size() == 1, "alone she just stops")
	# a wall with a kerb or a ledge before it
	for high: float in [0.25, 0.45, 0.7]:
		for deep: float in [0.5, 0.9]:
			fresh()
			await wall(at(8.0), fwd)
			await wall(at(8.0 - deep / 2.0), fwd, 4.0, high, deep)
			a = anka()
			e = foe(at(4.0))
			run(3)
			acted.clear()
			charge(a)
			run(10)
			check(e.health == 110 and said("slam", a).size() == 1, "a wall behind a kerb %.2f high, %.1f deep: 60 more (%d)" % [high, deep, 200 - e.health])
			fresh()
			await wall(at(6.0), fwd)
			await wall(at(6.0 - deep / 2.0), fwd, 4.0, high, deep)
			a = anka()
			run(3)
			acted.clear()
			charge(a)
			run(4)
			check(said("slam", a).size() == 1, "alone into it: she is heard hitting it (%.2f, %.1f)" % [high, deep])
	# into what was built
	fresh()
	a = anka()
	var moda := someone(1, at(18.0, 5.0), Heroes.find("moda"))
	e = foe(at(3.5))
	run(3)
	var w := light(moda, at(8.0), -fwd)
	var was := w.health
	acted.clear()
	charge(a)
	run(4)
	check(e.health == 110 and was - w.health == 120, "Moda's wall: 60 to them, 120 to it (%d, %d)" % [200 - e.health, was - w.health])
	fresh()
	a = anka()
	var sun := someone(1, at(18.0, 5.0), SUNDAY)
	run(3)
	var b := bell_on(sun, at(7.0))
	was = b.health
	charge(a)
	run(4)
	check(was - b.health == 120 and flat(a.global_position, YARD) < 7.0, "a bell stops her and loses 120 (%d)" % (was - b.health))
	fresh()
	a = anka()
	var merj := someone(1, at(18.0, 5.0), Heroes.find("merjensy"))
	run(3)
	var lamp := lamp_at(merj, at(6.0))
	charge(a)
	run(4)
	check(lamp.health <= 0, "a lamp in the way is broken")


func _aside() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(3.5))
	var f := foe(at(7.0, 0.9))
	var g := foe(at(7.0, -1.0))
	run(3)
	acted.clear()
	charge(a)
	run(20)
	check(e.health == 170 and f.health == 200 and g.health == 200, "only the first is hurt")
	check(said("aside", a).size() == 2, "the others are brushed aside (%d)" % said("aside", a).size())
	check(near((f.global_position - at(7.0, 0.9)).dot(side), 1.0, 0.3) and near((g.global_position - at(7.0, -1.0)).dot(side), -1.0, 0.3), "1 m, each to their own side")


## Dash, Reel and Dig get them out of it; so does everything that ends one of the two.
func _escape() -> void:
	await _open_way()
	for key: String in ["reva", "koshen"]:
		fresh()
		var a := anka()
		var e := foe(at(3.5), key)
		aims[e.id] = e.eye() + side * 20.0 if key == "reva" else at(3.5, 7.0)
		run(3)
		tap(a, Command.ABILITY_1)
		var had := false
		var free := -1
		for i in 110:
			run(1)
			if a.kit.memory[State.CARRIED]:
				had = true
				keys[e.id] = 0 if keys[e.id] else Command.ALT if key == "reva" else Command.ABILITY_2
			elif had and free < 0 and a.kit.phase[Kit.ONE] == Phase.ACTIVE:
				free = i
		check(had, "%s is taken along" % key)
		if key == "reva":
			check(free >= 0 and absf((e.global_position - YARD).dot(side)) > 2.0, "a Dash gets her out (%.1f m aside)" % absf((e.global_position - YARD).dot(side)))
		else:
			check(e.kit.phase[Kit.TWO] != Phase.READY, "and can still dig")
	fresh()
	var a := anka()
	var e := foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	check(a.kit.memory[State.CARRIED] > 0 and e.pulled(), "somebody is carried")
	kill(a, e)
	run(1)
	check(not e.pulled(), "she dies: they stand")
	fresh()
	a = anka()
	e = foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	Session._drop(a.id)
	run(1)
	check(not e.pulled(), "she leaves: they stand")
	fresh()
	a = anka()
	e = foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	Session.set_hero(a, 0)
	run(1)
	check(not e.pulled(), "she becomes somebody else: they stand")
	fresh()
	a = anka()
	e = foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	var x := a.global_position
	a.kit.affect(Kit.SILENCE, 60)
	run(2)
	check(not e.pulled() and a.kit.phase[Kit.ONE] != Phase.ACTIVE, "she is staggered: it ends")
	run(20)
	check(flat(a.global_position, x) < 1.6, "at once (%.1f m)" % flat(a.global_position, x))
	fresh()
	a = anka()
	e = foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	Session._drop(e.id)
	await get_tree().process_frame # only now are they really gone
	run(1)
	check(a.kit.memory[State.CARRIED] == 0 and a.kit.phase[Kit.ONE] == Phase.ACTIVE, "they leave: nobody is carried any more")
	run(50)
	check(a.kit.phase[Kit.ONE] == Phase.WAITING and said("charge_end", a).size() == 1, "and she runs on alone, to the end")
	fresh()
	a = anka()
	e = foe(at(3.5))
	run(3)
	tap(a, Command.ABILITY_1)
	run(30)
	kill(e, a)
	run(50)
	check(a.kit.memory[State.CARRIED] == 0 and a.kit.phase[Kit.ONE] == Phase.WAITING, "they die: the same")


## Never through a gate, never into a room or the other crew's base, and nobody is carried there.
func _shut() -> void:
	var tried := 0
	var wrong: Array = []
	var doors: Array = MapData.barriers().duplicate()
	doors.append_array(MapData.doors())
	for d: Dictionary in doors:
		var pose: Transform3D = d.pose
		var out: Vector3 = -pose.basis.z
		var start: Vector3 = _floor(pose.origin + out * 5.0)
		if start == Vector3.INF or MapData.kept(start):
			continue
		for crew in 2:
			fresh()
			var a := someone(crew, start, ANKA, start + Vector3(0, 1.72, 0) - out * 30.0)
			var e := someone(1 - crew, _floor(pose.origin + out * 2.0), 0)
			run(3)
			if flat(a.global_position, start) > 0.5 or MapData.kept(e.global_position):
				continue
			charge(a)
			run(30)
			tried += 1
			if MapData.kept(e.global_position):
				wrong.append(["carried in", d, crew, e.global_position])
			if MapData.room_of(crew, a.global_position) >= 0 or MapData.base_of(a.global_position) == 1 - crew:
				wrong.append(["she is in", d, crew, a.global_position])
	check(tried > 4 and wrong.is_empty(), "at %d doors nobody gets into a room by it %s" % [tried, wrong.slice(0, 3)])


func _floor(spot: Vector3) -> Vector3:
	var down := Ground.ray(get_world_3d().direct_space_state, spot + Vector3(0, 1.5, 0), spot - Vector3(0, 3, 0))
	return down.position if down else Vector3.INF


# ---- Restart

func _restart() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(3.0))
	var f := foe(at(5.4, 0.0))
	var g := foe(at(-7.5))
	var died: Array = []
	var by := func(v: int, k: int) -> void: died.append([v, k])
	Session.killed.connect(by) if Session.has_signal("killed") else null
	run(3)
	full(a)
	run(1)
	check(a.kit.shown() & State.SHOWN_READY != 0, "charged, everyone sees her chest burn")
	acted.clear()
	keys[a.id] = Command.ULTIMATE
	run(5)
	keys[a.id] = 0
	check(a.kit.charge == a.hero.charge and a.alive and said("restart").is_empty() and a.kit.refused_slot == Kit.ULTIMATE, "alive the key only clicks, nothing is lost")
	for used: int in [Kit.ALT, Kit.ONE]:
		a.kit.phase[used] = Phase.WAITING
		a.kit.left[used] = 600
	var life := a.life
	var place := a.global_position
	kill(a, e)
	check(not a.alive and a.kit.memory[State.LEFT] > 230 and a.kit.shown() & State.SHOWN_CAN != 0, "killed: she can")
	run(60)
	check(a.kit.memory[State.LEFT] in range(170, 182), "for 4 s (%d left after one)" % a.kit.memory[State.LEFT])
	tap(a, Command.ULTIMATE)
	check(a.kit.rises() and a.kit.shown() & State.SHOWN_RISING != 0 and said("restart", a).size() == 1, "pressed: her heart turns over")
	Session.server.damage(a, 500, e.id)
	run(100)
	check(not a.alive and a.kit.rises(), "nothing stops or hurts her meanwhile")
	var spent := func() -> bool: return a.kit.phase[Kit.ALT] == Phase.WAITING and a.kit.phase[Kit.ONE] == Phase.WAITING
	check(spent.call(), "her magnet and her charge still wait")
	var was_e := e.global_position
	run(22)
	check(a.kit.can_use(Kit.ALT) and a.kit.can_use(Kit.ONE), "up again, both are ready")
	check(a.alive and a.health == 240 and a.life != life, "2 s later she stands with 240, another life")
	check(flat(a.global_position, place) < 0.1 and a.grounded, "where she fell")
	check(near(200 - e.health, lerpf(50, 25, 2.5 / 6.0), 4) and near(200 - f.health, lerpf(50, 25, 5.0 / 6.0), 4), "a blast: %d at 3 m, %d at 5.4 m" % [200 - e.health, 200 - f.health])
	check(g.health == 200, "nobody past 6 m")
	run(40)
	check(near(flat(e.global_position, was_e), 4.0, 0.3), "pushed 4 m (%.1f)" % flat(e.global_position, was_e))
	check(a.kit.charge < 200 and a.kit.phase[Kit.ULTIMATE] == Phase.READY, "the charge is gone")
	run(400)
	check(a.alive and flat(a.global_position, place) < 0.2, "and the usual way back does not come after it")


func _never() -> void:
	await _open_way()
	# not charged
	var a := anka()
	var e := foe(at(3.0))
	run(3)
	kill(a, e)
	check(a.kit.memory[State.LEFT] == 0 and a.kit.shown() & State.SHOWN_CAN == 0, "not charged: dead like anybody")
	keys[a.id] = Command.ULTIMATE
	run(100)
	check(not a.alive and not a.kit.rises(), "whatever is pressed")
	run(290)
	check(a.alive, "and back the usual way")
	# not pressed
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	full(a)
	kill(a, e)
	run(241)
	check(a.kit.memory[State.LEFT] == 0, "4 s and it is over")
	keys[a.id] = Command.ULTIMATE
	run(30)
	check(not a.kit.rises(), "then the key does nothing")
	keys[a.id] = 0
	run(120)
	check(a.alive and a.kit.charge == a.hero.charge and a.health == 450, "she comes back the usual way and keeps the charge")
	# out of play
	fresh()
	a = anka()
	run(3)
	full(a)
	Session.server.charging = false
	kill(a)
	check(a.kit.memory[State.LEFT] == 0, "nor when the round is over")
	Session.server.charging = true


func _again() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(3.0))
	run(3)
	full(a)
	kill(a, e)
	tap(a, Command.ULTIMATE)
	run(125)
	check(a.alive, "up")
	kill(a, e)
	check(not a.alive and a.kit.memory[State.LEFT] == 0, "killed again right after: dead like anybody")
	run(370)
	check(a.alive and a.health == 450, "and back the usual way")
	# killed on the very tick she stands
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	full(a)
	kill(a, e)
	tap(a, Command.ULTIMATE)
	while not a.alive:
		run(1)
	Session.server.damage(a, 500, e.id)
	run(380)
	check(a.alive, "even on that tick")


func _over() -> void:
	await _open_way()
	# the round ends while she can, and while she rises
	for rising: bool in [false, true]:
		fresh()
		var a := anka()
		var e := foe(at(3.0))
		run(3)
		full(a)
		kill(a, e)
		if rising:
			tap(a, Command.ULTIMATE)
			run(30)
		Session.server.charging = false
		run(3)
		check(a.kit.memory[State.LEFT] == 0 and not a.kit.rises(), "the round is over %s: so is it" % ("while she rises" if rising else "before she pressed"))
		keys[a.id] = Command.ULTIMATE
		run(200)
		check(not a.alive or a.health == 450, "and she does not stand up by it")
		keys[a.id] = 0
		Session.server.charging = true
	# somebody else, or gone
	for rising: bool in [false, true]:
		fresh()
		var a := anka()
		var e := foe(at(3.0))
		run(3)
		full(a)
		kill(a, e)
		if rising:
			tap(a, Command.ULTIMATE)
			run(30)
		Session.set_hero(a, 0)
		keys[a.id] = Command.ULTIMATE
		run(200)
		check(not a.alive and e.health == 200, "another hero does not rise")
		keys[a.id] = 0
		run(400)
		check(a.alive, "but comes back")
		fresh()
		a = anka()
		run(3)
		full(a)
		kill(a)
		if rising:
			tap(a, Command.ULTIMATE)
			run(30)
		Session._drop(a.id)
		run(150)
		check(true, "leaving in it breaks nothing")


# ---- what the look reads

func _shown() -> void:
	await _open_way()
	var a := anka()
	var e := foe(at(6.0))
	run(3)
	var seen := State.Watch.new()
	var log := {}
	var ev: Array = []
	var each := func(n: int) -> void:
		for i in n:
			run(1)
			a.track.sample(tick)
			seen.follow(a, tick)
			log[seen.what + str(seen.phase)] = true
			if seen.caught:
				ev.append("caught")
			if seen.blast:
				ev.append("blast %.1f" % seen.force)
			if seen.dropped:
				ev.append("dropped")
	keys[a.id] = Command.FIRE
	each.call(10)
	keys[a.id] = 0
	check(seen.what == "hammer" and seen.phase == Phase.WINDUP and seen.wind > 0.2 and seen.side == 1.0, "a swing from the right, winding up")
	each.call(60)
	keys[a.id] = Command.ALT
	each.call(16)
	aims[e.id] = chest(a)
	keys[e.id] = Command.FIRE
	each.call(25)
	keys[e.id] = 0
	check(seen.what == "magnet" and seen.load > 0.1 and ev.has("caught"), "the magnet, how full (%.2f) and each catch" % seen.load)
	keys[a.id] = 0
	each.call(14)
	check(ev.any(func(s: String) -> bool: return s.begins_with("blast") and s != "blast 0.0") and seen.load == 0.0, "the blast, by how full it was (%s)" % [ev])
	e.place(at(4.0) + Vector3(0, 0.02, 0), 0)
	each.call(3)
	keys[a.id] = Command.ABILITY_1
	each.call(2)
	keys[a.id] = 0
	each.call(30)
	check(seen.what == "charge" and seen.way.dot(fwd) > 0.99 and seen.carried == e, "the charge, where to and with whom")
	each.call(60)
	full(a)
	each.call(1)
	check(seen.ready, "that she could get up again")
	kill(a, e)
	each.call(3)
	check(seen.down == State.Down.CAN, "down, and she can")
	keys[a.id] = Command.ULTIMATE
	each.call(2)
	keys[a.id] = 0
	each.call(20)
	check(seen.down == State.Down.RISING and seen.what == "restart" and seen.wind > 0.1, "that her heart turns")
	each.call(110)
	check(seen.down == State.Down.UP and seen.risen < 1.0, "and that she has just stood up")
	# somebody holding the magnet who is staggered
	ready_(a)
	keys[a.id] = Command.ALT
	each.call(20)
	ev.clear()
	a.kit.affect(Kit.SILENCE, 30)
	each.call(12)
	keys[a.id] = 0
	check(ev == ["dropped"], "broken off: it falls (%s)" % [ev])


## What others do to her and she to them.
func _others() -> void:
	await _open_way()
	# a held one is not carried
	var a := anka()
	var e := foe(at(4.0))
	run(3)
	e.kit.affect(Kit.HELD, 200)
	tap(a, Command.ABILITY_1)
	run(70)
	check(e.health == 170 and flat(e.global_position, at(4.0)) < 0.6, "somebody held fast is hurt and stays (%.1f m)" % flat(e.global_position, at(4.0)))
	# the hammer turns Reva's blade, which then loads it
	fresh()
	a = anka()
	var r := foe(at(8.0), "reva")
	run(3)
	aims[r.id] = chest(a)
	lift(a)
	tap(r, Command.FIRE)
	run(100)
	check(load_(a) > 0 or a.kit.memory[State.FUSE] >= 0, "the blade is weighed once")
	check(said("caught", a).size() == 1 and a.health == 450, "and turns round at the hammer")
	run(60)
	ready_(r)
	check(r.kit.can_use(Kit.WEAPON), "back in Reva's hand")
	# slowed and silenced while down
	fresh()
	a = anka()
	e = foe(at(3.0))
	run(3)
	full(a)
	kill(a, e)
	tap(a, Command.ULTIMATE)
	a.kit.affect(Kit.SILENCE, 90)
	run(125)
	check(a.alive, "a stagger does not stop her heart")


func _cards() -> void:
	await _open_way()
	var a := anka()
	give(a, {"quick_lift": 4, "deep_iron": 4, "long_hold": 4})
	run(2)
	check(State.holds(a.kit) == 208, "Deep Iron: 208")
	keys[a.id] = Command.ALT
	run(13)
	var up := 0
	while a.kit.phase[Kit.ALT] == Phase.ACTIVE:
		run(1)
		up += 1
	check(near(up, 240, 2), "Long Hold: 4 s (%d)" % up)
	keys[a.id] = 0
	fresh()
	a = anka()
	give(a, {"steady_walk": 4, "quick_charge": 4, "hard_wall": 4})
	run(2)
	lift(a)
	check(near(a.kit.pace(), 0.6 * 1.16, 0.001), "Steady Walk: 16%% faster behind it (%.2f)" % a.kit.pace())
	keys[a.id] = 0
	run(20)
	ready_(a)
	await wall(at(7.0), fwd)
	var e := foe(at(3.5))
	run(2)
	charge(a)
	run(2)
	check(200 - e.health == 30 + 76, "Hard Wall: 76 (%d)" % (200 - e.health))
	check(a.kit.mods.wait(a.hero.abilities[Kit.ONE]) == 660 - 96, "Quick Charge: 1.6 s sooner")
	fresh()
	a = anka()
	e = foe(at(3.0))
	give(a, {"second_wind": 4, "loud": 4})
	run(2)
	var plain := a.kit.charge
	a.kit.earn(100)
	check(a.kit.charge - plain == 140, "Live Wire: 40% more")
	full(a)
	kill(a, e)
	tap(a, Command.ULTIMATE)
	run(125)
	check(a.health == 300, "Second Wind: 300")


## The same commands on another copy give the same.
func _mirror() -> void:
	await _open_way()
	var a := anka()
	run(3)
	full(a)
	var start: Array = a.save()
	var commands: Array = []
	for i in 260:
		var c := Command.new()
		c.tick = tick + 1 + i
		c.view = c.tick - 1.0
		c.yaw = yaw_of(fwd) + sin(i * 0.05)
		c.pitch = 0.1
		c.buttons = Command.FIRE if i < 50 else Command.ALT if i in range(70, 130) else Command.ABILITY_1 if i in range(150, 155) else 0
		commands.append(c)
	var ends: Array = []
	for again in 2:
		a._tick = tick
		a.load_state(start)
		for c: Command in commands:
			a.step(c)
		ends.append([a.save(), a.kit.save()])
	check(ends[0][1] == ends[1][1] and (ends[0][0][0] as Vector3).distance_to(ends[1][0][0]) < 0.001, "played twice it ends the same")


# ---- the hill

func _ground() -> void:
	await get_tree().physics_frame
	var tried := 0
	var bad: Array = []
	var stands: Array = Array(MapData.terrain.stands())
	for i in 40:
		var spot: Vector3 = stands[i * stands.size() / 40]
		if MapData.kept(spot):
			continue
		for turn in 4:
			fresh()
			fwd = Vector3.FORWARD.rotated(Vector3.UP, turn * PI / 2.0 + i)
			side = fwd.cross(Vector3.UP)
			var a := anka(0, spot)
			var beyond := _floor(spot + fwd * 2.2)
			if beyond == Vector3.INF or absf(beyond.y - spot.y) > 0.8 or MapData.kept(beyond):
				continue
			var e := foe(beyond)
			run(12)
			if not a.alive or not e.alive or not a.grounded or not e.grounded:
				continue
			tap(a, Command.ABILITY_1)
			run(160)
			tried += 1
			for p: Player in [a, e]:
				if not p.alive or MapData.kept(p.global_position) or not p.grounded and MapData.terrain.floor_below(p.global_position + Vector3(0, 0.6, 0), 3.0) == -INF:
					bad.append([spot, turn, p.hero.key, p.global_position, p.alive, p.grounded, MapData.kept(p.global_position), MapData.terrain.floor_below(p.global_position + Vector3(0, 0.6, 0), 30.0), MapData.kept(spot)])
	check(tried > 20 and bad.is_empty(), "%d charges: everybody is still on the map %s" % [tried, "\n".join(bad.map(func(b: Array) -> String: return str(b)))])
	await _shut()
	# off the map
	fresh()
	fwd = Vector3.FORWARD
	var a := anka(0, stands[0])
	run(3)
	full(a)
	a.place(Vector3(a.global_position.x, MapData.low() - 2.0, a.global_position.z), 0)
	run(2)
	check(not a.alive and a.kit.memory[State.LEFT] == 0, "not when she fell off the map")
