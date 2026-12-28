extends "res://tests/abilities/rules_test.gd"
## Korda's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/KORDA.md. The network is tests/net/korda.py, what bots do with them korda_bots_test.
##   tests/abilities/korda.sh                  everything
##   tests/abilities/korda.sh thread           one part
##   tests/abilities/korda.sh ground --map=hill

const State := preload("res://abilities/korda_state.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const Flip := preload("res://abilities/korda_flip.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Playback := preload("res://abilities/korda_playback.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Reel := preload("res://abilities/korda_reel.gd")
const Things := preload("res://abilities/things.gd")
const Cards := preload("res://abilities/cards.gd")
const Items := preload("res://abilities/items.gd")
const Gun := preload("res://player/gun.gd")
const Binds := preload("res://player/binds.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Pod := preload("res://abilities/sella_pod.gd")
# compiled here because a headless game never loads them
const LookScript := preload("res://heroes/korda_look.gd")
const BodyScript := preload("res://heroes/korda_body.gd")
const ViewScript := preload("res://abilities/korda_view.gd")
const WorldScript := preload("res://abilities/korda_world.gd")
const BookScript := preload("res://vfx/book_korda.gd")

var KORDA := Heroes.find("korda")
var SUNDAY_ := Heroes.find("sunday")
var AZZA := Heroes.find("azza")
var MERJENSY := Heroes.find("merjensy")
var KOSHEN := Heroes.find("koshen")
var MODA := Heroes.find("moda")
var MORRA := Heroes.find("morra")
var REVA := Heroes.find("reva")
var SELLA := Heroes.find("sella")
var INES := Heroes.find("ines")
var fwd := Vector3.FORWARD # from the yard, a way with nothing in it for 24 m
var side := Vector3.RIGHT
var walls: Array[Node] = []
var home := YARD ## where at() counts from


func _ready() -> void:
	parts = ["numbers", "thread", "tie", "lash", "tape", "flip", "guard", "loop", "faster", "playback", "echo", "reel", "dome",
			"others", "mirror", "death", "cards"]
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


## Korda of `crew` at `from`, looking along `fwd`, on the far side if asked.
func korda(crew := 0, from := YARD, far := false) -> Player:
	var p := someone(crew, from, KORDA, from + Vector3(0, 1.62, 0) + fwd * 30.0)
	p.place(from + Vector3(0, 0.02, 0), yaw_of(fwd))
	p.safe_until = 0
	if far:
		p.kit.memory[State.SIDE] = 1
	return p


func foe(where_: Vector3, hero := 0, crew := 1) -> Player:
	return someone(crew, where_, hero, where_ + Vector3(0, 1.62, 0) - fwd * 30.0)


func aim(p: Player, point: Vector3) -> void:
	aims[p.id] = point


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


func said(what: String, of: Player = null) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what and (of == null or a.player == of.id))


## Runs until `what` has been said, at most `most` ticks. Returns how many it took, -1 if never.
func until(what: String, most := 600, of: Player = null) -> int:
	for i in most:
		if said(what, of):
			return i
		run(1)
	return most if said(what, of) else -1


## The thing of `p`'s in `slot` that stands or is coming.
func thing(p: Player, slot: int) -> Things.Thing:
	for t: Things.Thing in Session.things.all:
		if t.owner == p.slot and t.slot == slot and t.ability == p.hero.abilities[slot] and t.gone > tick:
			return t
	return null


func marks(on: Player, what: int) -> Things.Thing:
	return Marks.of(Session.things, what, on, tick)


func seen_by(crew: int, q: Player) -> bool:
	return Session.reveals.shows(crew, q.slot)


## Holds FIRE until `n` needles have left, then lets go and waits for them to get there.
func needles(k: Player, n: int) -> void:
	var had := said("needle", k).size()
	keys[k.id] |= Command.FIRE
	for i in 600:
		run(1)
		if said("needle", k).size() >= had + n:
			break
	keys[k.id] &= ~Command.FIRE
	run(25)


func lash(k: Player) -> void:
	k.kit.phase[Kit.WEAPON] = Phase.READY
	k.kit.left[Kit.WEAPON] = 0
	tap(k, Command.FIRE)
	run(40)


func flip(k: Player) -> void:
	k.kit.phase[Kit.ALT] = Phase.READY
	k.kit.left[Kit.ALT] = 0
	tap(k, Command.ALT)
	run(14)


## Throws the machine so that it comes down at `spot`. Returns it.
func throw_loop(k: Player, spot: Vector3) -> Things.Thing:
	aim(k, spot)
	run(2)
	keys[k.id] |= Command.ABILITY_1
	run(3)
	keys[k.id] &= ~Command.ABILITY_1
	run(2)
	return thing(k, Kit.ONE)


## Marks `q` with Playback from the far side. Returns the echo, null on a miss.
func playback(k: Player, q: Player) -> Things.Thing:
	aim(k, chest(q))
	k.kit.phase[Kit.TWO] = Phase.READY
	k.kit.left[Kit.TWO] = 0
	run(1)
	acted.clear()
	tap(k, Command.ABILITY_2)
	until("playback", 40, k)
	for i in 60:
		run(1)
		if said("mark", k) or said("miss", k):
			break
	run(14)
	return Playback.marked(Session.things, q, tick)


## Opens the last reel and runs to the end of its wind-up.
func open_reel(k: Player) -> Things.Thing:
	full(k)
	tap(k, Command.ULTIMATE)
	while k.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		run(1)
	run(2)
	return thing(k, Kit.ULTIMATE)


func give(p: Player, what: Dictionary) -> void:
	var points := PackedByteArray(NONE_)
	var list := Cards.list(p.hero.key)
	for i in list.size():
		points[i] = what.get(list[i].key, 0)
	p.kit.mods.own(p.kit.mods.items, points)


const NONE_ := [0, 0, 0, 0, 0, 0, 0, 0]


func own(p: Player, what: Dictionary) -> void:
	var items := Items.none()
	var n := 0
	for key: String in what:
		items[n] = Items.code(Items.find(key), what[key])
		n += 1
	p.kit.mods.own(items, p.kit.mods.cards)


# ---- the numbers

func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[KORDA]
	check(h.key == "korda" and h.index == KORDA and KORDA == 10, "eleventh in the hero list: no number may change")
	check(h.health == 200 and near(h.speed, Tuning.RUN_SPEED, 0.001), "200 health, normal speed")
	check(h.eye > 1.4 and h.body_height > 1.6 and h.body_radius >= 0.35, "an ordinary body (eyes at %.2f m, %.2f m high, %.2f m round)" % [h.eye, h.body_height, h.body_radius])
	check(h.gun == null, "no gun")
	check(Tape.DAMAGE == 13 and Tape.SPEED == 70.0 and Tape.REACH == 35.0 and Tape.SPREAD == 0.5 and Tape.EVERY == 10, "Thread: 13, 70 m/s, 35 m, 0.5 degrees, 6 a second")
	check(Tape.LASH_DAMAGE == 55 and Tape.LASH_SPEED == 45.0 and Tape.LASH_REACH == 18.0 and Tape.LASH_WINDUP == 7 and Tape.LASH_EVERY == 38, "Lash: 55, 45 m/s, 18 m, 0.12 s wind-up, every 0.63 s (0.75 in the rules: it lost inside 10 m)")
	check(State.TAPE == [30, 8] and State.REWIND_TICKS == 84, "30 and 8 on the tapes, 1.4 s to rewind")
	check(Marks.TIED == 90 and Marks.SLOW_TO == 85 and Marks.TEAR_DAMAGE == 20 and Marks.TEAR_LASTS == 120, "a tie 1.5 s and 15% slower, a tear 20 over 2 s")
	check(h.abilities[Kit.ALT].windup == 12 and h.abilities[Kit.ALT].wait == 360, "Flip: 0.2 s wind-up, 6 s wait")
	check(Flip.REACH == 4.0 and Flip.PUSH == 2.5 and Marks.GUARD_HEALTH == 40 and Marks.GUARD_LASTS == 240, "Flip: enemies within 4 m pushed 2.5 m; 40 extra health for 4 s")
	var loop: Loop = h.abilities[Kit.ONE]
	check(loop.windup == 18 and loop.wait == 960 and Loop.WINDING == 36 and Loop.PLAYS == 480, "Loop: 0.3 s, winds 0.6 s, plays 8 s, 16 s wait")
	check(Loop.HEALTH == 80 and Loop.REACH == 10.0 and Loop.RADIUS == 5.0 and Loop.FASTER == 0.3 and Marks.HOLD == 42, "80 health, thrown 10 m, 5 m circle, 30% faster, held 0.7 s")
	var pb: Playback = h.abilities[Kit.TWO]
	check(pb.windup == 18 and pb.wait == 600 and Playback.SPEED == 40.0 and Playback.REACH == 25.0, "Playback: 0.3 s, 40 m/s, 25 m, 10 s wait")
	check(Playback.LASTS == 240 and Playback.BACK == 180 and Playback.BUDGET == 100 and Playback.CARRIED == 0.6 and Playback.BESIDE == 0.3 and Playback.NEAR == 2.5,
			"marked 4 s, the echo where they stood 3 s before; 60% carried, 30% beside within 2.5 m, 100 at most")
	var reel: Reel = h.abilities[Kit.ULTIMATE]
	check(reel.windup == 90 and reel.active == 480 and reel.cost == 9000 and Reel.RADIUS == 12.0 and Reel.GREY == 60, "Last reel: 1.5 s, 12 m, 8 s, 150 s of charge, grey for 1 s")
	var binds: Dictionary = Binds.HEROES["korda"]
	check(binds[Kit.ONE] == binds[Kit.TWO], "Loop and Playback are on one key")
	check(Cards.list("korda").size() == 8 and Shop.BUILDS["korda"].all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "8 cards and a build of known items")


# ---- the first side

func _thread() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(15.0))
	var mate := foe(at(8.0, 2.0), 0, 0)
	run(5)
	aim(k, chest(e))
	acted.clear()
	keys[k.id] = Command.FIRE
	run(61)
	keys[k.id] = 0
	var shots := said("needle", k)
	check(shots.size() >= 6 and shots.size() <= 7, "6 a second (%d in a second)" % shots.size())
	check(shots.size() > 2 and shots[1].tick - shots[0].tick == 10, "one every 10 ticks")
	run(20)
	check(e.health == 200 - 13 * shots.size(), "13 each, at 15 m (%d for %d)" % [200 - e.health, shots.size()])
	check(k.kit.memory[State.SPENT] == shots.size(), "each off the tape of 30")
	# straight, 35 m
	fresh()
	k = korda()
	e = foe(at(23.0))
	run(3)
	aim(k, chest(e))
	acted.clear()
	tap(k, Command.FIRE)
	var far := said("needle", k)
	var went := 0
	while e.health == 200 and went < 60:
		run(1)
		went += 1
	check(near(went, 23.0 / 70.0 * 60.0, 5.0) and e.health == 187, "70 m a second: %d ticks to 23 m" % went)
	check(far.size() == 1 and far[0].direction.angle_to((chest(e) - far[0].from).normalized()) < deg_to_rad(0.6), "spread 0.5 degrees at most")
	# walls
	fresh()
	await wall(at(8.0), fwd)
	k = korda()
	e = foe(at(12.0))
	run(3)
	aim(k, chest(e))
	needles(k, 4)
	check(e.health == 200 and not marks(e, Marks.TIE), "a wall stops them")
	# friends
	fresh()
	k = korda()
	mate = foe(at(6.0), 0, 0)
	e = foe(at(12.0))
	run(3)
	aim(k, chest(e))
	needles(k, 3)
	check(mate.health == 200 and e.health == 200 - 39, "they pass a friend by")


func _tie() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(10.0))
	run(5)
	aim(k, chest(e))
	needles(k, 3)
	check(not marks(e, Marks.TIE) and said("tie").is_empty(), "three hits tie nothing")
	needles(k, 1)
	var t := marks(e, Marks.TIE)
	check(t != null and said("tie", k).size() == 1, "the fourth in a row ties a thread")
	if t:
		check(t.gone - t.lands == 90, "for 1.5 s")
		run(14)
		check(e.kit.status[Kit.SLOW] > 0 and e.kit.slow_to == 85, "15% slower (%d%%)" % e.kit.slow_to)
		check(seen_by(k.crew, e) and not seen_by(e.crew, e), "Korda's crew sees their outline, nobody else")
		# while tied, hits do not count
		acted.clear()
		needles(k, 4)
		check(said("tie").is_empty(), "hits on someone tied count towards nothing")
		run(120)
		check(not marks(e, Marks.TIE) and not seen_by(k.crew, e) and e.kit.status[Kit.SLOW] == 0, "it lets go after 1.5 s")
		needles(k, 3)
		check(said("tie").is_empty(), "and the count begins at nothing")
	# more than a second apart
	fresh()
	k = korda()
	e = foe(at(10.0))
	run(5)
	aim(k, chest(e))
	needles(k, 3)
	run(60)
	needles(k, 1)
	check(said("tie").is_empty() and not marks(e, Marks.TIE), "a second between two hits and the count is lost")
	needles(k, 3)
	check(said("tie").size() == 1, "three more in a row and it ties")
	# two different people
	fresh()
	k = korda()
	e = foe(at(10.0, -2.0))
	var f := foe(at(10.0, 2.0))
	run(5)
	aim(k, chest(e))
	needles(k, 2)
	aim(k, chest(f))
	needles(k, 2)
	aim(k, chest(e))
	needles(k, 1)
	check(said("tie").is_empty(), "the count is each enemy's own")
	# protected and a bell
	fresh()
	k = korda()
	e = foe(at(10.0))
	e.safe_until = tick + 600
	run(3)
	aim(k, chest(e))
	needles(k, 5)
	check(e.health == 200 and said("tie").is_empty(), "nothing on someone protected")
	# the card
	fresh()
	k = korda()
	e = foe(at(10.0))
	give(k, {"tight_knot": 4})
	run(5)
	aim(k, chest(e))
	needles(k, 4)
	t = marks(e, Marks.TIE)
	check(t != null and t.gone - t.lands == 114, "Tight Knot holds 0.4 s longer")


# ---- the far side

func _lash() -> void:
	await _open_way()
	var k := korda(0, YARD, true)
	var e := foe(at(12.0))
	run(5)
	aim(k, chest(e))
	acted.clear()
	keys[k.id] = Command.FIRE
	var first := -1
	var lasted: Array = []
	for i in 120:
		run(1)
		if said("lash", k).size() > lasted.size():
			lasted.append(i)
	keys[k.id] = 0
	check(lasted.size() >= 2 and near(lasted[0], 7, 1), "it leaves after 0.12 s (%s)" % [lasted])
	check(lasted.size() >= 2 and lasted[1] - lasted[0] == 38, "one every 0.63 s")
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(17.0))
	run(3)
	aim(k, chest(e))
	lash(k)
	check(e.health == 200 - 55 - 0 or e.health <= 145, "55 at 17 m (%d)" % (200 - e.health))
	var after := 200 - e.health
	run(130)
	check(200 - e.health == 75, "and it tears for 20 more over 2 s (%d after %d)" % [200 - e.health, after])
	# past 18 m
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(19.5))
	run(3)
	aim(k, chest(e))
	lash(k)
	run(30)
	check(e.health == 200, "past 18 m they can do nothing")
	# another hit starts the tear again and never adds up
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(8.0))
	run(3)
	aim(k, chest(e))
	lash(k)
	run(20)
	lash(k)
	run(150)
	var total := 200 - e.health
	check(total >= 55 * 2 + 20 and total <= 55 * 2 + 20 + 10, "two hits tear for one tear, not two (%d)" % total)


func _tape() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(22.0))
	run(3)
	aim(k, chest(e) + side * 8.0)
	acted.clear()
	keys[k.id] = Command.FIRE
	run(300 + 20)
	var n := said("needle", k).size()
	check(n == 30, "30 on the tape (%d)" % n)
	check(k.kit.memory[State.REWIND] > 0 and k.hero.abilities[Kit.WEAPON].ammo(k)[0] == 0, "then it winds back")
	check(k.kit.shown() & State.SHOWN_WINDING != 0, "and everyone sees that it does")
	keys[k.id] = 0
	run(84)
	check(k.kit.memory[State.REWIND] == 0 and k.hero.abilities[Kit.WEAPON].ammo(k) == [30, 30], "1.4 s, and it is full")
	# the reload key
	needles(k, 5)
	tap(k, Command.RELOAD)
	check(k.kit.memory[State.REWIND] > 0, "the reload key winds back one that is not full")
	# the other side is full whatever this one holds
	flip(k)
	check(k.hero.abilities[Kit.WEAPON].ammo(k) == [8, 8] and k.kit.memory[State.REWIND] == 0, "turning over gives a full tape, 8 on the far side")
	acted.clear()
	aim(k, chest(e) + side * 8.0)
	keys[k.id] = Command.FIRE
	run(8 * 38 + 20)
	keys[k.id] = 0
	check(said("lash", k).size() == 8 and k.kit.memory[State.REWIND] > 0, "8 Lashes, then it winds back (%d)" % said("lash", k).size())
	flip(k)
	check(k.hero.abilities[Kit.WEAPON].ammo(k) == [30, 30], "and back: full again")
	give(k, {"quick_spool": 4})
	check(State.rewind_ticks(k.kit) == 67, "Quick Spool: 20%% faster (%d ticks)" % State.rewind_ticks(k.kit))


# ---- Flip

func _flip() -> void:
	await _open_way()
	var k := korda()
	var near_ := foe(at(3.0))
	var side_ := foe(at(0.0, 3.5))
	var far_ := foe(at(4.8))
	var mate := foe(at(0.0, -2.0), 0, 0)
	run(3)
	var was := [near_.global_position, side_.global_position, far_.global_position, mate.global_position]
	var me := k.global_position
	acted.clear()
	keys[k.id] |= Command.ALT
	run(1)
	keys[k.id] &= ~Command.ALT
	run(10)
	check(not State.far(k.kit), "0.2 s the reels stand still")
	run(3)
	check(State.far(k.kit) and k.kit.shown() & State.SHOWN_FAR != 0, "then the far side plays, and everyone sees it")
	run(20)
	check(near(near_.global_position.distance_to(k.global_position), 3.0 + 2.5, 0.3), "an enemy within 4 m is pushed back 2.5 m (%.1f m now)" % near_.global_position.distance_to(k.global_position))
	check(side_.global_position.distance_to(was[1]) > 2.0, "whichever side they are on")
	check(far_.global_position.distance_to(was[2]) < 0.2 and mate.global_position.distance_to(was[3]) < 0.2, "nobody past 4 m, no friend")
	check(k.global_position.distance_to(me) < 0.05 and near_.health == 200, "Korda is not moved and nobody hurt")
	check(k.kit.phase[Kit.ALT] == Phase.WAITING and near(k.kit.left[Kit.ALT], 360 - 20, 8), "6 s wait")
	# no push to the first side
	k.kit.phase[Kit.ALT] = Phase.READY
	near_.place(at(2.0) + Vector3(0, 0.02, 0), 0)
	var stands := near_.global_position
	flip(k)
	run(10)
	check(not State.far(k.kit) and near_.global_position.distance_to(stands) < 0.2, "back to the first shoves nobody")
	# walls and bells and protection
	fresh()
	await wall(at(1.5), fwd)
	k = korda()
	var behind := foe(at(2.5))
	var safe := foe(at(-2.0))
	safe.safe_until = tick + 900
	run(3)
	was = [behind.global_position, safe.global_position]
	flip(k)
	run(20)
	check(behind.global_position.distance_to(was[0]) < 0.2, "not through a wall")
	check(safe.global_position.distance_to(was[1]) < 0.2, "not somebody protected")
	fresh()
	k = korda()
	var sun := someone(1, at(12.0), SUNDAY_)
	var held := foe(at(3.0))
	run(3)
	bell_on(sun, held.global_position)
	run(30)
	was = [held.global_position]
	flip(k)
	run(20)
	check(held.global_position.distance_to(was[0]) < 0.2, "not somebody under a bell")
	# never through a wall behind them: as far as walls allow
	fresh()
	await wall(at(4.0), fwd)
	k = korda()
	var backed := foe(at(3.0))
	run(3)
	flip(k)
	run(20)
	check(backed.global_position.distance_to(k.global_position) < 4.0, "a push stops at a wall (%.1f m)" % backed.global_position.distance_to(k.global_position))
	# silenced, and while rewinding
	fresh()
	k = korda()
	run(3)
	k.kit.affect(Kit.SILENCE, 60)
	flip(k)
	check(not State.far(k.kit), "not while silenced")
	run(60)
	k.kit.memory[State.REWIND] = 40
	flip(k)
	check(State.far(k.kit), "while rewinding it works")


func _guard() -> void:
	await _open_way()
	var k := korda(0, YARD, true)
	var e := foe(at(8.0), 0, 1)
	run(3)
	k.kit.affect(Kit.SLOW, 300, 50)
	flip(k)
	check(not State.far(k.kit) and k.kit.status[Kit.SLOW] == 0, "to the first side every slow ends")
	var t := marks(k, Marks.GUARD)
	check(t != null and t.health == 40, "and 40 extra health")
	aim(e, chest(k))
	keys[e.id] = Command.FIRE
	run(10)
	keys[e.id] = 0
	run(10)
	check(k.health == 200 and t != null and t.health < 40, "it is lost first (%d left)" % (t.health if t else -1))
	run(240)
	check(not marks(k, Marks.GUARD), "4 s and it is gone")
	# not healed, never twice
	k.kit.phase[Kit.ALT] = Phase.READY
	flip(k)
	k.kit.phase[Kit.ALT] = Phase.READY
	flip(k)
	k.kit.phase[Kit.ALT] = Phase.READY
	flip(k)
	var all := Session.things.all.filter(func(x: Things.Thing) -> bool: return x.ability is Marks and Marks.kind(x) == Marks.GUARD and x.gone > tick)
	check(all.size() <= 1, "never two at once (%d)" % all.size())
	give(k, {"spare_tape": 4})
	k.kit.memory[State.SIDE] = 1
	flip(k)
	t = marks(k, Marks.GUARD)
	check(t != null and t.health == 56, "Spare Tape: 56")


# ---- the Loop

func _loop() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(20.0))
	run(3)
	var spot := at(8.0)
	var t := throw_loop(k, spot)
	check(t != null and flat(t.pos, spot) < 0.5, "it lands where it was aimed")
	if not t:
		return
	check(t.lands - tick <= 18 and t.health == 80, "0.3 s on the way, 80 health")
	while tick < t.lands + Loop.WINDING - 2:
		run(1)
	e.place(at(8.0, 2.0) + Vector3(0, 0.02, 0), 0)
	run(1)
	check(e.kit.status[Kit.HELD] == 0 and not marks(e, Marks.CATCH), "it winds for 0.6 s before it plays")
	run(16)
	check(e.kit.status[Kit.HELD] > 0, "then whoever is in the circle is held")
	var held: int = 0
	while e.kit.status[Kit.HELD] > 0:
		run(1)
		held += 1
	check(held <= 42 and held >= 28, "for 0.7 s")
	e.place(at(20.0) + Vector3(0, 0.02, 0), 0)
	run(30)
	e.place(at(8.0, 2.0) + Vector3(0, 0.02, 0), 0)
	run(20)
	check(e.kit.status[Kit.HELD] == 0, "the first time only")
	check(k.kit.phase[Kit.ONE] == Phase.ACTIVE, "its wait has not begun while it plays")
	while tick < t.gone:
		run(1)
	run(2)
	check(k.kit.phase[Kit.ONE] == Phase.WAITING and near(k.kit.left[Kit.ONE], 960, 8), "16 s from when it is gone (%d)" % k.kit.left[Kit.ONE])
	check(t.gone - t.lands == 36 + 480, "0.6 s winding and 8 s playing")
	# outside the circle, behind a wall, a friend
	fresh()
	await wall(at(8.0, 2.0), side, 6.0, 4.0, 0.3)
	k = korda()
	var out := foe(at(8.0, -5.6))
	var hid := foe(at(8.0, 3.0))
	var mate := foe(at(9.0), 0, 0)
	run(3)
	t = throw_loop(k, at(8.0))
	run(80)
	check(t != null and out.kit.status[Kit.HELD] == 0, "not 5.6 m off")
	check(hid.kit.status[Kit.HELD] == 0 and not marks(hid, Marks.CATCH), "not through a wall")
	check(mate.kit.status[Kit.HELD] == 0, "not a friend")
	# one at a time, stays on a flip
	k.kit.phase[Kit.ONE] = Phase.READY
	flip(k)
	check(thing(k, Kit.ONE) == null or t.gone > tick, "it stays when Korda turns over")
	# shot
	fresh()
	k = korda()
	e = foe(at(14.0))
	run(3)
	t = throw_loop(k, at(8.0))
	while tick < t.lands + 4:
		run(1)
	aim(e, t.pos + Vector3(0, 0.3, 0))
	keys[e.id] = Command.FIRE
	for i in 120:
		run(1)
		if t.health <= 0:
			break
	keys[e.id] = 0
	check(t.health <= 0, "it can be shot to pieces")
	run(20)
	check(k.kit.phase[Kit.ONE] == Phase.WAITING, "and then its wait runs")
	# not in a room or by a door: aim says
	var rooms := 0
	for s: Vector3 in [MapData.base_spawns(0)[0], MapData.base_spawns(1)[0]]:
		fresh()
		k = korda(0, s)
		run(3)
		aim(k, s + Vector3(2.0, 0, 0))
		run(2)
		if Loop.aim(k, (s + Vector3(2.0, 0.0, 0) - k.eye()).normalized(), tick) == Vector3.INF:
			rooms += 1
	check(rooms == 2, "never where people appear")
	# card
	fresh()
	k = korda()
	give(k, {"thick_case": 4, "long_play": 4})
	run(3)
	t = throw_loop(k, at(6.0))
	check(t != null and t.health == 120 and t.gone - t.lands == 36 + 480 + 96, "Thick Case 120 health, Long Play 1.6 s longer")


## Waits of Korda's crew run 30% faster inside the circle.
func _faster() -> void:
	await _open_way()
	var k := korda()
	var s := someone(0, at(8.0, 1.0), SUNDAY_)
	var out := someone(0, at(8.0, 8.0), SUNDAY_)
	var e := someone(1, at(9.0, -1.0), SUNDAY_)
	run(3)
	var t := throw_loop(k, at(8.0))
	while tick < t.lands + Loop.WINDING + 1:
		run(1)
	for p: Player in [s, out, e, k]:
		p.kit.phase[Kit.ONE] = Phase.WAITING
		p.kit.left[Kit.ONE] = 600
		p.kit.phase[Kit.TWO] = Phase.WAITING
		p.kit.left[Kit.TWO] = 600
		p.kit.phase[Kit.ALT] = Phase.WAITING
		p.kit.left[Kit.ALT] = 360
	k.place(at(8.0, -1.0) + Vector3(0, 0.02, 0), 0)
	run(100)
	check(near(600 - s.kit.left[Kit.TWO], 130, 3), "a mate inside: 100 ticks count as 130 (%d)" % (600 - s.kit.left[Kit.TWO]))
	check(near(600 - out.kit.left[Kit.TWO], 100, 2), "outside: as ever")
	check(near(600 - e.kit.left[Kit.TWO], 100, 2), "an enemy inside: as ever")
	check(near(600 - k.kit.left[Kit.TWO], 130, 3) and near(360 - k.kit.left[Kit.ALT], 130, 3), "Korda's own Playback and Flip too")
	check(near(600 - k.kit.left[Kit.ONE], 100, 2), "not Loop itself (%d)" % (600 - k.kit.left[Kit.ONE]))
	# never the ultimate
	s.kit.phase[Kit.ULTIMATE] = Phase.READY
	var had := s.kit.charge
	run(60)
	check(s.kit.charge - had <= 61, "the ultimate charges as ever")
	# joined with a card: the card cuts the wait, the loop counts faster on top
	give(s, {"quick_ring": 4})
	s.kit._enter(s.hero.abilities[Kit.ONE], Kit.ONE, Phase.WAITING)
	var full_ := s.kit.left[Kit.ONE]
	run(100)
	check(near(full_ - s.kit.left[Kit.ONE], 130, 3), "with a card the shorter wait runs faster too")


# ---- Playback

func _playback() -> void:
	await _open_way()
	var k := korda(0, YARD, true)
	var e := foe(at(12.0, 4.0))
	run(200)
	var was := e.global_position
	e.place(at(12.0) + Vector3(0, 0.02, 0), 0)
	run(100) # moved 100 ticks ago: 3 s ago they were still beside
	var t := playback(k, e)
	check(t != null, "the strip marks the first it touches")
	if not t:
		return
	check(flat(t.pos, was) < 0.3, "the echo stands where they stood 3 s before (%.1f m off)" % flat(t.pos, was))
	check(t.gone - t.lands == 240 and t.health == 100, "4 s, and 100 of damage in it")
	check(e.health == 200, "no damage from the strip")
	check(k.kit.phase[Kit.TWO] == Phase.WAITING and near(k.kit.left[Kit.TWO], 600, 40), "10 s wait")
	var shape: Dictionary = t.ability.thing_shape(t, tick)
	check(shape.height == e.hero.body_height and shape.radius == e.hero.body_radius, "their own body")
	while tick < t.gone:
		run(1)
	run(2)
	check(Playback.marked(Session.things, e, tick) == null, "gone after 4 s")
	# only 3 s: the oldest since they were in play
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(12.0))
	run(60)
	t = playback(k, e)
	check(t != null and flat(t.pos, e.global_position) < 0.3, "in play less than 3 s: the oldest place since then")
	# not in a room
	fresh()
	k = korda(0, YARD, true)
	e = foe(MapData.base_spawns(1)[0])
	run(200)
	e.place(at(12.0) + Vector3(0, 0.02, 0), 0)
	run(10)
	t = playback(k, e)
	check(t != null and not MapData.in_own_room(1, t.pos), "never where their own room would hide it: the oldest place since")
	# a miss
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(12.0))
	run(3)
	aim(k, at(12.0, 5.0, 1.0))
	acted.clear()
	tap(k, Command.ABILITY_2)
	until("miss", 90, k)
	check(said("miss", k).size() == 1 and k.kit.left[Kit.TWO] < 330, "a miss costs half the wait (%d ticks left)" % k.kit.left[Kit.TWO])
	# walls and reach
	fresh()
	await wall(at(6.0), fwd)
	k = korda(0, YARD, true)
	e = foe(at(12.0))
	run(3)
	check(playback(k, e) == null, "a wall stops the strip")
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(27.0))
	run(3)
	check(playback(k, e) == null, "reach 25 m")
	# the first side cannot
	fresh()
	k = korda()
	e = foe(at(12.0))
	run(3)
	aim(k, chest(e))
	acted.clear()
	tap(k, Command.ABILITY_2)
	run(60)
	check(said("playback").is_empty(), "only the far side has it")
	# protected, under
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(12.0))
	e.safe_until = tick + 900
	run(3)
	check(playback(k, e) == null, "nobody protected is marked")
	# card
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(12.0))
	give(k, {"long_echo": 4})
	run(3)
	t = playback(k, e)
	check(t != null and t.gone - t.lands == 300, "Long Echo: 1 s longer")


## The echo: shot by Korda's crew, the hurt carried over.
func _echo() -> void:
	await _open_way()
	var k := korda(0, YARD, true)
	var e := foe(at(14.0, 4.0))
	var mate := foe(at(8.0, -3.0), 0, 0)
	var beside := foe(at(30.0))
	var other := foe(at(30.0, 3.0))
	run(200)
	var was := e.global_position
	e.place(at(21.0, -4.0) + Vector3(0, 0.02, 0), 0)
	run(100)
	var t := playback(k, e)
	if not t:
		check(false, "there is an echo to shoot")
		return
	await wall(at(17.0, -4.0), fwd, 3.0, 4.0, 0.3) # now between Korda and the marked one
	beside.place(e.global_position + side * 1.8 + Vector3(0, 0.02, 0), 0)
	other.place(e.global_position + side * -3.2 + Vector3(0, 0.02, 0), 0)
	run(3)
	Session.server.damage(e, 0)
	acted.clear()
	Session.server.hurt_thing(t, 50, mate)
	var got := said("echo")
	check(e.health == 200 - 30, "60%% reaches them, wall or not (%d)" % (200 - e.health))
	check(beside.health == 200 - 15, "30%% reaches their crew within 2.5 m (%d)" % (200 - beside.health))
	check(other.health == 200 and k.health == 200 and mate.health == 200, "nobody further off, none of Korda's")
	check(got.size() == 1 and got[0].player == mate.id, "and it counts for whoever shot")
	for i in 6:
		Session.server.hurt_thing(t, 50, mate)
	check(e.health == 100 and t.health <= 0, "at most 100 in all, then the echo is gone (%d)" % (200 - e.health))
	run(2)
	check(Playback.marked(Session.things, e, tick) == null, "gone")
	# the crew of the marked one cannot shoot it
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(14.0, 4.0))
	var friend_ := foe(at(8.0, -1.0))
	run(3)
	t = playback(k, e)
	var hp_ := t.health if t else -1
	if t:
		Session.server.hurt_thing(t, 40, friend_)
		check(e.health == 200 and t.health == hp_, "their own crew's shots do nothing to it")
		check(t.ability.thing_foe(t) == k.crew, "only Korda's crew is its foe")
		# shot by a gun across the yard
		var ines := someone(0, at(0.0, 3.0), INES)
		run(3)
		aim(ines, t.pos + Vector3(0, 1.1, 0))
		var before := e.health
		keys[ines.id] = Command.FIRE
		run(20)
		keys[ines.id] = 0
		check(e.health < before, "a friend's rifle on the echo hurts the marked one (%d)" % (before - e.health))
	# protection, extra health, bell
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(14.0, 4.0))
	run(3)
	t = playback(k, e)
	if t:
		e.safe_until = tick + 100
		Session.server.hurt_thing(t, 50, k)
		check(e.health == 200 and t.health == 100, "nothing reaches someone protected")
		e.safe_until = 0
		e.place(at(14.0, -2.0) + Vector3(0, 0.02, 0), 0)
		run(2)
		var sun := someone(1, at(30.0), SUNDAY_)
		bell_on(sun, e.global_position)
		run(30)
		Session.server.hurt_thing(t, 50, k)
		check(e.health == 200, "nothing goes into a bell")
	# gone when either dies
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(14.0))
	run(3)
	t = playback(k, e)
	Session.server.damage(e, 1000)
	run(2)
	check(t != null and (t.gone <= tick or t.health <= 0), "gone when the marked one dies")
	fresh()
	k = korda(0, YARD, true)
	e = foe(at(14.0))
	run(3)
	t = playback(k, e)
	Session.server.damage(k, 1000)
	run(2)
	check(t != null and t.gone <= tick, "and when Korda dies")


# ---- Last reel

func _reel() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(6.0))
	var out := foe(at(20.0))
	run(3)
	full(k)
	acted.clear()
	tap(k, Command.ULTIMATE)
	run(30)
	check(k.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and not State.far(k.kit), "1.5 s wind-up")
	var me := k.global_position
	keys[k.id] = Command.FORWARD | Command.JUMP
	run(30)
	keys[k.id] = 0
	check(k.global_position.distance_to(me) < 0.05, "standing still")
	flip(k)
	check(not State.far(k.kit) and k.kit.phase[Kit.ALT] == Phase.READY, "no Flip during it")
	while k.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		run(1)
	run(2)
	var t := thing(k, Kit.ULTIMATE)
	check(t != null and t.gone - t.lands == 480 and t.pos.distance_to(k.global_position) < 0.1, "then a dome where they stood, 8 s")
	check(State.far(k.kit) and State.boosted(k.kit), "and they are on the far side")
	check(said("grey").size() == 1 and said("grey")[0].player == e.id, "the enemy inside sees grey, the one 20 m off does not")
	run(60)
	check(said("grey").size() == 1, "once each")
	out.place(at(5.0) + Vector3(0, 0.02, 0), 0)
	run(3)
	check(said("grey").size() == 2, "and whoever walks in, too")
	flip(k)
	check(State.far(k.kit), "no Flip while it stands")
	k.place(at(18.0) + Vector3(0, 0.02, 0), 0)
	run(3)
	check(not State.boosted(k.kit) and t.pos.distance_to(k.global_position) > 12.0, "it stays where it was")
	while tick < t.gone + 2:
		run(1)
	check(State.far(k.kit) and k.kit.phase[Kit.ALT] == Phase.READY, "after, still on the far side and Flip is ready")
	# interrupted
	fresh()
	k = korda()
	var sun := foe(at(4.0), SUNDAY_)
	run(3)
	full(sun)
	tap(sun, Command.ULTIMATE)
	run(20)
	full(k)
	tap(k, Command.ULTIMATE)
	run(100)
	check(thing(k, Kit.ULTIMATE) == null and near(k.kit.charge, k.hero.charge / 2, k.hero.charge * 0.05), "stopped in its wind-up: no dome, half the charge lost (%d of %d)" % [k.kit.charge, k.hero.charge])
	# ends with death
	fresh()
	k = korda()
	run(3)
	t = open_reel(k)
	Session.server.damage(k, 1000)
	run(3)
	check(t != null and t.gone <= tick, "it ends with Korda's death")


## In the dome the Lash is faster, never winds back, ties, and hits the tied and marked harder.
func _dome() -> void:
	await _open_way()
	var k := korda()
	var e := foe(at(9.0))
	run(3)
	open_reel(k)
	aim(k, chest(e))
	acted.clear()
	keys[k.id] = Command.FIRE
	var lasted: Array = []
	for i in 80:
		run(1)
		if said("lash", k).size() > lasted.size():
			lasted.append(i)
	keys[k.id] = 0
	check(lasted.size() >= 2 and near(lasted[1] - lasted[0], 29, 1), "a Lash every 0.48 s, 30%% more often (%s)" % [lasted])
	check(k.hero.abilities[Kit.WEAPON].ammo(k) == [8, 8] and k.kit.memory[State.SPENT] == 0, "no tape used")
	check(marks(e, Marks.TIE) != null or said("tie", k).size() > 0, "every Lash that hits ties a thread")
	fresh()
	k = korda()
	e = foe(at(9.0))
	run(3)
	open_reel(k)
	aim(k, chest(e))
	lash(k)
	var one := 200 - e.health
	run(30)
	var had := e.health
	lash(k)
	var two := had - e.health
	check(one >= 55 and one <= 60 and two >= 66 and two <= 76, "20%% more on someone tied (%d then %d)" % [one, two])
	# Playback is there all the while, and its mark counts too
	fresh()
	k = korda()
	e = foe(at(9.0))
	run(200)
	open_reel(k)
	var echo := playback(k, e)
	check(echo != null, "Playback can be thrown in the dome")
	if echo:
		e.place(at(9.0, 3.0) + Vector3(0, 0.02, 0), 0) # out from behind their echo
		run(5)
		var before := e.health
		aim(k, chest(e))
		lash(k)
		check(before - e.health >= 66, "20%% more on someone marked (%d)" % (before - e.health))
	# outside it, the far side with nothing more
	k.place(at(-9.0, 13.0) + Vector3(0, 0.02, 0), 0)
	run(5)
	check(not State.boosted(k.kit), "outside the dome, plain")
	check(k.kit.memory[State.SPENT] == 0 and State.tape(k.kit) == 8, "with the far side's tape")


# ---- the others meet them

func _others() -> void:
	await _open_way()
	# Moda's shield stops needles and Lash
	var k := korda()
	var mo := foe(at(10.0), MODA)
	run(3)
	var wall_t := Session.things.add(mo, Kit.ONE, at(8.0), tick - 20, tick, tick + 900, 500)
	wall_t.extra = Wall.yaw_byte(yaw_of(-fwd))
	run(1)
	aim(k, chest(mo))
	needles(k, 5)
	check(mo.health == mo.hero.health and wall_t.health < 500, "Moda's shield stops needles")
	# Sunday's ring stops them
	fresh()
	k = korda()
	var sun := foe(at(10.0), SUNDAY_)
	run(3)
	tap(sun, Command.ABILITY_1)
	run(30)
	aim(k, chest(sun))
	needles(k, 3)
	check(sun.health == sun.hero.health, "and Sunday's ring")
	# Koshen under: no hold, no mark, no echo damage
	fresh()
	k = korda()
	var ko := foe(at(8.0), KOSHEN)
	run(3)
	ko.kit.under = 400
	var t := throw_loop(k, at(8.0))
	run(70)
	check(t != null and not marks(ko, Marks.CATCH), "nobody under the floor is caught")
	ko.kit.under = 0
	run(5)
	check(marks(ko, Marks.CATCH) != null, "when they come up in it, they are")
	# Reva unseen: a tie shows them, as a lamp would
	fresh()
	k = korda()
	var r := foe(at(10.0), REVA)
	run(3)
	full(r)
	tap(r, Command.ULTIMATE)
	run(60)
	aim(k, chest(r))
	needles(k, 4)
	run(14)
	check(r.kit.unseen() and seen_by(k.crew, r), "a thread on unseen Reva shows them to Korda's crew")
	# nobody unseen is shown by an echo
	fresh()
	k = korda(0, YARD, true)
	r = foe(at(10.0), REVA)
	run(200)
	full(r)
	tap(r, Command.ULTIMATE)
	r.place(at(10.0, 4.0) + Vector3(0, 0.02, 0), 0)
	run(90)
	t = playback(k, r)
	check(t == null or flat(t.pos, at(10.0, 4.0)) > 1.0, "the echo never stands where Reva was unseen")
	# Merjensy's lamps stand between a needle and its end
	fresh()
	k = korda()
	var me := foe(at(20.0), MERJENSY)
	run(3)
	aim(me, at(10.0))
	tap(me, Command.ABILITY_2)
	run(50)
	var lamp: Things.Thing = Session.things.of(me.slot, Kit.TWO, tick)
	if lamp:
		var had := lamp.health
		aim(k, lamp.ability.thing_shape(lamp, tick).centre)
		needles(k, 2)
		check(had - lamp.health >= 13, "needles hurt Merjensy's lamps")
	# Morra's kite
	fresh()
	k = korda()
	var mr := foe(at(14.0), MORRA)
	run(20)
	var kite: Things.Thing = null
	for x: Things.Thing in Session.things.all:
		if x.owner == mr.slot and x.ability.thing_target and x.health > 0:
			kite = x
	if kite:
		var had := kite.health
		aim(k, kite.ability.thing_shape(kite, tick).centre)
		needles(k, 2)
		check(had > kite.health, "and Morra's kite")
	# Azza's fire on the Loop
	fresh()
	k = korda()
	var az := foe(at(16.0), AZZA)
	run(3)
	t = throw_loop(k, at(8.0))
	run(30)
	aim(az, t.pos + Vector3(0, 0.3, 0))
	tap(az, Command.FIRE)
	run(60)
	check(t.health < 80, "Azza's fireball hurts the machine (%d)" % t.health)
	# Sella's pods: the marked one's crew's do nothing to an echo, a friend of Korda's hurts it
	for crew: int in [1, 0]:
		fresh()
		k = korda(0, YARD, true)
		var e := foe(at(12.0, 4.0))
		var se := someone(crew, at(3.0, -3.0), SELLA)
		run(200)
		e.place(at(12.0, -3.0) + Vector3(0, 0.02, 0), 0)
		run(20)
		t = playback(k, e)
		if not t:
			check(false, "an echo for the pods")
			continue
		var pods: RefCounted = se.hero.abilities[Kit.WEAPON]
		Session.server._now = tick
		var pod: Things.Thing = pods.add_pod(Session.server, se, t.pos + Vector3(0, 0.02, 0) + side * 1.0, Vector3.UP)
		pod.born -= Pod.GROW
		pod.lands -= Pod.GROW
		var had := t.health
		var hp_ := e.health
		tap(se, Command.ALT)
		run(40)
		if crew == 1:
			check(t.health == had and e.health == hp_, "an enemy's pod leaves the echo alone")
		else:
			check(t.health < had and e.health < hp_, "a friend's pod hurts it, and the marked one (%d)" % (hp_ - e.health))


# ---- two of them

func _mirror() -> void:
	await _open_way()
	var k := korda()
	var o := korda(1, at(9.0))
	run(3)
	aim(k, chest(o))
	aim(o, chest(k))
	needles(k, 4)
	run(14)
	check(marks(o, Marks.TIE) != null and seen_by(0, o) and not seen_by(1, o), "Korda ties Korda")
	var a := throw_loop(k, at(4.0, 3.0))
	var b := throw_loop(o, at(5.0, -3.0))
	check(a != null and b != null and a != b, "both crews have a Loop out at once")
	run(80)
	flip(k)
	flip(o)
	check(State.far(k.kit) and State.far(o.kit), "both turned over")
	var t := playback(k, o)
	var u := playback(o, k)
	check(t != null and u != null and t.ability.thing_foe(t) == 0 and u.ability.thing_foe(u) == 1, "both echo each other, each crew shoots its own")
	full(k)
	full(o)
	var x := open_reel(k)
	var y := open_reel(o)
	check(x != null and y != null, "and two domes at once")


# ---- death

func _death() -> void:
	await _open_way()
	var k := korda(0, YARD, true)
	var e := foe(at(12.0))
	run(3)
	Session.server.damage(k, 1000)
	run(2)
	check(not State.far(k.kit), "every life begins on the first side")
	Session.server.respawn(k)
	run(3)
	check(not State.far(k.kit) and k.hero.abilities[Kit.WEAPON].ammo(k) == [30, 30], "with a full tape")
	# what they left goes on or ends
	fresh()
	k = korda()
	e = foe(at(8.0))
	run(3)
	aim(k, chest(e))
	needles(k, 4)
	Session.server.damage(k, 1000)
	run(2)
	check(marks(e, Marks.TIE) != null, "a tie stays when Korda dies")
	var t := marks(e, Marks.TIE)
	Session.server.damage(e, 1000)
	run(3)
	check(t.gone <= tick, "and goes with the tied one")


# ---- cards and items

func _cards() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[KORDA]
	var k := korda()
	run(3)
	give(k, {"quick_flip": 4})
	check(k.kit.mods.wait(h.abilities[Kit.ALT]) == 288, "Quick Flip: 1.2 s off")
	give(k, {"quick_playback": 4})
	check(k.kit.mods.wait(h.abilities[Kit.TWO]) == 516, "Quick Playback: 1.4 s off")
	var sum := 0
	for n: int in Cards.READY_MADE["korda"]:
		sum += n
	check(Cards.legal("korda", Cards.ready_made("korda")) and sum == 12, "a ready-made set of 12 points")
	# attack speed from oil shortens both sides' attacks
	give(k, {})
	own(k, {"oil": 3})
	var e := foe(at(30.0))
	run(3)
	aim(k, chest(e) + side * 8.0)
	acted.clear()
	keys[k.id] = Command.FIRE
	run(300)
	keys[k.id] = 0
	var shots := said("needle", k)
	check(shots.size() == 30 and shots[29].tick - shots[0].tick < 290, "Oil: needles come faster")


func _ground() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var places := 0
	for spot: Vector3 in MapData.terrain.stands():
		if places >= 4:
			break
		if MapData.kept(spot):
			continue
		var way := Vector3.ZERO
		for i in 8:
			var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
			var to := Ground.ray(space, spot + w * 8.0 + Vector3(0, 4, 0), spot + w * 8.0 + Vector3(0, -4, 0))
			if to and to.normal.y > 0.8 and not MapData.kept(to.position) and Ground.ray(space, spot + Vector3(0, 1.0, 0), to.position + Vector3(0, 1.0, 0)).is_empty():
				way = w
				break
		if way == Vector3.ZERO or spot.distance_to(home) < 20.0:
			continue
		places += 1
		fresh()
		home = spot
		fwd = way
		side = way.cross(Vector3.UP)
		var mark := Ground.ray(space, at(6.0, 0.0, 4.0), at(6.0, 0.0, -4.0))
		var k := korda(0, spot)
		var e := foe(Ground.ray(space, at(8.0, 0.0, 4.0), at(8.0, 0.0, -4.0)).position)
		run(20)
		var t := throw_loop(k, mark.position)
		check(t != null, "on the hill at %s the machine lands" % spot.round())
		run(80)
		check(t != null and (e.kit.status[Kit.HELD] > 0 or marks(e, Marks.CATCH) != null), "and whoever is 2 m from it is caught")
	check(places >= 3, "(%d places)" % places)


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
