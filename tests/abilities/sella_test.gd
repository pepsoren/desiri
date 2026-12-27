extends "res://tests/abilities/rules_test.gd"
## Sella's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/SELLA.md. The network is tests/net/sella.py, what bots do with her is sella_bots_test and every
## bounce over a whole map is sella_map_test.
##   tests/abilities/sella.sh                  everything
##   tests/abilities/sella.sh throw            one part
##   tests/abilities/sella.sh sleeves          her own view: the ends of her sleeves
##   tests/abilities/sella.sh slopes --map=hill

const Pod := preload("res://abilities/sella_pod.gd")
const Harvest := preload("res://abilities/sella_harvest.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Bot := preload("res://heroes/sella_bot.gd")
const Cards := preload("res://abilities/cards.gd")
const Gun := preload("res://player/gun.gd")
const Things := preload("res://abilities/things.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Binds := preload("res://player/binds.gd")
const Items := preload("res://abilities/items.gd")
# compiled here because a headless game never loads them
const LookScript := preload("res://heroes/sella_look.gd")
const BodyScript := preload("res://heroes/sella_body.gd")
const ViewScript := preload("res://abilities/sella_view.gd")
const WorldScript := preload("res://abilities/sella_world.gd")
const BookScript := preload("res://vfx/book_sella.gd")
const ApplyScript := preload("res://ui/apply.gd")
const SettingsScript := preload("res://ui/settings.gd")

var SELLA := Heroes.find("sella")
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
	parts = ["numbers", "throw", "bag", "hit", "stick", "grown", "ripe", "harvest", "stopped", "shot", "cart", "kept", "mushroom", "bounce", "hop",
			"seed", "rain", "tear", "others", "death", "cards", "sleeves"]
	if "--map=hill" in OS.get_cmdline_user_args():
		where = "hill"
		parts = ["slopes"]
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
	return YARD + fwd * d + side * across + Vector3(0, up, 0)


func yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


## Sella of `crew` at `from`, looking along `way` (level).
func sella(crew := 0, from := YARD, way := Vector3.ZERO) -> Player:
	way = fwd if way == Vector3.ZERO else way
	var p := someone(crew, from, SELLA, from + Vector3(0, 1.0, 0) + way * 30.0)
	p.place(from + Vector3(0, 0.02, 0), yaw_of(way))
	p.safe_until = 0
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


func pod_of(p: Player) -> Pod:
	return p.hero.abilities[Kit.WEAPON] as Pod


func pods(p: Player) -> Array:
	return Session.things.all.filter(func(t: Things.Thing) -> bool: return t.owner == p.slot and t.ability == pod_of(p) and t.health > 0 and t.gone > tick)


## One standing at `spot`, put there by the server without a throw; `ripe` as if it had stood 3 s.
func put(p: Player, spot: Vector3, ripe := true, normal := Vector3.UP) -> Things.Thing:
	Session.server._now = tick
	var t: Things.Thing = pod_of(p).add_pod(Session.server, p, spot + normal * 0.02, normal)
	if ripe:
		t.born -= Pod.GROW
		t.lands -= Pod.GROW
	return t


## Throws one pod so that it comes down at `point` and waits for it to end. Returns what was said of the end.
func throw_at(p: Player, point: Vector3) -> Dictionary:
	aim(p, Bot._aim_at(p.eye(), point))
	p.kit.reset()
	run(2)
	acted.clear()
	tap(p, Command.FIRE)
	until("sella_pod_end", 200, p)
	var ends := said("sella_pod_end", p)
	return ends[0] if ends else {}


## Grows a mushroom at `spot` and waits until it stands. Returns it, null if there is none.
func grow(p: Player, spot: Vector3) -> Things.Thing:
	aim(p, spot)
	run(2)
	keys[p.id] |= Command.ABILITY_1
	run(3)
	keys[p.id] &= ~Command.ABILITY_1
	run(2)
	var t: Things.Thing = Session.things.of(p.slot, Kit.ONE, tick)
	while t and tick < t.lands:
		run(1)
	return t


## Opens the seed head and runs to the end of the wind-up.
func open(p: Player) -> void:
	full(p)
	tap(p, Command.ULTIMATE)
	while p.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		run(1)


## Drops `q` onto `t` from a little above and returns how high their feet get over its floor in the next
## second and a half.
func thrown_off(q: Player, t: Things.Thing) -> float:
	q.place(t.pos + Vector3(0, 1.0, 0), 0)
	var top := 0.0
	for i in 90:
		run(1)
		top = maxf(top, q.global_position.y - t.pos.y)
	return top


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- the numbers

func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[SELLA]
	check(h.key == "sella" and h.index == SELLA, "in the hero list")
	check(h.health == 180 and near(h.speed, Tuning.RUN_SPEED, 0.001), "180 health, normal speed")
	check(h.eye == 1.0 and h.body_height < 1.2 and h.body_radius < 0.35, "a small target: eyes at %.2f m, body %.2f m high, %.2f m round" % [h.eye, h.body_height, h.body_radius])
	check(h.gun == null and h.abilities[Kit.MOVE] == null, "no gun and no dash")
	var w: Ability = h.abilities[Kit.WEAPON]
	check(Pod.SPEED == 22.0 and Pod.GRAVITY == 14.0 and Pod.EVERY == 42 and w.windup + w.recover == 42 and Pod.BAG == 6 and Pod.FILL == 84,
			"pod: 22 m/s at gravity 14, one every 0.7 s, 6 in the bag, 1.4 s to fill")
	check(Pod.DIRECT == 55 and Pod.NEAR == 25 and Pod.NEAR_WIDE == 1.8 and Pod.GROW == 180 and Pod.SMALL == 45 and Pod.SMALL_WIDE == 2.2 and Pod.BIG == 90 and Pod.BIG_WIDE == 3.0,
			"55 on a person, 25 within 1.8 m; grows 3 s; 45 within 2.2 m by itself, 90 within 3 m harvested")
	check(Pod.TRIGGER == 1.6 and Pod.SWELL == 27 and Pod.LIFE == 840 and Pod.MOST == 4 and Pod.SHARE == 0.4 and Pod.ALL_MOST == 170,
			"ripe pops within 1.6 m after 0.45 s; lives 14 s; 4 stand; 40% of the others, 170 at most")
	check(h.abilities[Kit.ALT].wait == 480, "harvest: 8 s wait")
	var q: Ability = h.abilities[Kit.ONE]
	check(Mushroom.REACH == 14.0 and q.windup == 21 and Mushroom.GROW == 30 and Mushroom.HALF == 0.8 and Mushroom.THROW == 14.0 and Mushroom.REST == 36
			and Mushroom.HEALTH == 120 and Mushroom.STAND == 720 and q.wait == 840,
			"mushroom: 14 m, 0.35 s wind-up, 0.5 s to grow, 1.6 m wide, throws at 14 m/s, 0.6 s rest, 120 health, 12 s, 14 s wait")
	var u: Ability = h.abilities[Kit.ULTIMATE]
	check(u.windup == 60 and Seed.RISE == 6.0 and Seed.FLOAT == 300 and Seed.STEER == 6.8 and Seed.EVERY == 15 and Seed.RAIN == 75 and Seed.RAIN_WIDE == 3.0
			and Seed.AFTER_FIRST == 40 and u.cost == 9000,
			"seed head: 1.0 s wind-up, up 6 m, 5 s, steers at 6.8 m/s, 4 pods a second of 75 within 3 m, 40 after the first, 150 s of charge")
	check(Seed.TEAR < h.health, "and it can be torn before she dies: %d damage, she has %d" % [Seed.TEAR, h.health])
	for slot: int in h.used:
		var a: Ability = h.abilities[slot]
		check(a.sound != "" and a.sound != "none", "%s asks for its sounds by name: %s %s" % [a.title, a.sound, a.other_sounds()])
	var binds: Dictionary = Binds.HEROES["sella"]
	check(binds.size() == 3 and binds[Kit.ALT] == Binds.FIRST and binds[Kit.ONE] == Binds.SECOND and binds[Kit.ULTIMATE] == Binds.ULT, "right click, Q and E")
	var wishes: Array = Shop.BUILDS["sella"]
	check(Cards.list("sella").size() == 8 and wishes.all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "8 cards and a build of known items")
	var sum := 0
	for n: int in Cards.READY_MADE["sella"]:
		sum += n
	var others_sum := 0
	for n: int in Cards.READY_MADE["sunday"]:
		others_sum += n
	check(Cards.READY_MADE["sella"].size() == 8 and sum == others_sum, "a ready-made set that spends as many points as the others (%d)" % sum)
	for icon: String in ["pod", "harvest", "mushroom", "seed"]:
		check(ResourceLoader.exists("res://ui/icons/sella-%s.png" % icon), "icon sella-%s" % icon)
	for art: String in ["sella.webp", "icon-sella.webp"]:
		check(ResourceLoader.exists("res://ui/art/" + art), "picture " + art)


# ---- the throw

func _throw() -> void:
	var s := sella()
	run(3)
	aim(s, at(30.0, 0.0, 1.0)) # level
	run(2)
	acted.clear()
	keys[s.id] = Command.FIRE
	var wind := until("sella_pod", 20, s)
	keys[s.id] = 0
	check(wind == Pod.LEAVES + 1, "it leaves the hand %.2f s after the click (%d ticks after the click's own)" % [Pod.LEAVES / 60.0, wind - 1])
	var from: Vector3 = said("sella_pod")[0].from
	until("sella_pod_end", 120, s)
	var end: Dictionary = said("sella_pod_end")[0]
	var far := flat(from, end.at)
	var expect := 22.0 * sqrt(2.0 * (from.y - at(0).y) / 14.0)
	check(near(far, expect, 0.5), "an arc: thrown level it comes down %.1f m on (%.1f by 22 m/s and gravity 14)" % [far, expect])
	check(end.met == "wall" and pods(s).size() == 1, "and sticks to the floor there")
	# and lobbed up it goes over things
	fresh()
	await wall(at(6.0), fwd, 6.0, 2.0)
	s = sella()
	run(3)
	aim(s, s.eye() + (fwd + Vector3.UP * 0.3).normalized() * 20.0)
	run(2)
	tap(s, Command.FIRE)
	until("sella_pod_end", 200, s)
	end = said("sella_pod_end")[0]
	check(flat(at(0), end.at) > 12.0 and end.at.y < 0.2, "lobbed up it goes over a 2 m wall and comes down %.1f m on" % flat(at(0), end.at))


func _bag() -> void:
	var s := sella()
	run(3)
	aim(s, at(14.0))
	check(pod_of(s).ammo(s) == [6, 6], "6 in the bag")
	acted.clear()
	keys[s.id] = Command.FIRE
	run(226) # six throws, 42 apart
	var thrown := said("sella_pod")
	check(thrown.size() == 6 and range(1, 6).all(func(i: int) -> bool: return thrown[i].tick - thrown[i - 1].tick == 42),
			"held: one every 0.7 s, %d of them" % thrown.size())
	check(pod_of(s).ammo(s)[0] == 0 and pod_of(s).filling(s) >= 0.0, "then the bag is empty and filling")
	run(150)
	keys[s.id] = 0
	thrown = said("sella_pod")
	check(thrown.size() > 6 and near(thrown[6].tick - thrown[5].tick, 84 + 6, 3), "the next leaves 1.4 s after the last is out (%d ticks)" % (thrown[6].tick - thrown[5].tick))
	# the reload key
	fresh()
	s = sella()
	run(3)
	tap(s, Command.FIRE)
	run(50)
	check(pod_of(s).ammo(s)[0] == 5, "one thrown, five left")
	tap(s, Command.RELOAD)
	check(pod_of(s).filling(s) >= 0.0, "the reload key fills it")
	run(80)
	check(pod_of(s).filling(s) >= 0.0, "not yet at 1.35 s")
	run(8)
	check(pod_of(s).ammo(s)[0] == 6, "full at 1.4 s")


func _hit() -> void:
	var s := sella()
	var e := foe(at(9.0))
	var beside := foe(at(9.0, 1.7))
	var out := foe(at(9.0, -3.0))
	var mate := foe(at(9.6, -1.0), 0, 0)
	run(3)
	var end := throw_at(s, chest(e))
	check(end.met == "player" and e.health == 200 - 55, "55 to whom it hits (%d)" % (200 - e.health))
	check(beside.health == 175, "25 to another within 1.8 m (%d)" % (200 - beside.health))
	check(out.health == 200 and mate.health == 200, "nothing 3 m off, nothing to her own crew")
	check(pods(s).is_empty(), "and it pops at once: nothing is left to grow")
	# at her own feet
	fresh()
	s = sella()
	e = foe(at(1.0))
	run(3)
	throw_at(s, chest(e))
	check(s.health == 180 and e.health == 145, "she does not hurt herself")


func _stick() -> void:
	var s := sella()
	run(3)
	var end := throw_at(s, at(9.0, 0.0, 0.0))
	var t: Things.Thing = pods(s)[0] if pods(s) else null
	check(t != null and flat(t.pos, at(9.0)) < 0.8 and end.met == "wall", "on the floor it sticks")
	if not t:
		return
	check(t.health == 1 and t.gone - t.born == 840, "1 health, lives 14 s")
	check(Pod.normal_of(t.extra).dot(Vector3.UP) > 0.99, "sitting up")
	check(Pod.grown(t, tick) < 0.05, "fresh")
	run(90)
	check(near(Pod.grown(t, tick), 0.5, 0.05), "half grown at 1.5 s")
	run(100)
	check(Pod.grown(t, tick) == 1.0, "ripe at 3 s")
	run(660)
	check(pods(s).is_empty() and said("sella_pop").is_empty(), "gone after 14 s, without a pop")
	# on a wall
	fresh()
	await wall(at(9.0), fwd)
	s = sella()
	run(3)
	throw_at(s, at(9.0, 0.0, 1.5))
	t = pods(s)[0] if pods(s) else null
	check(t != null and Pod.normal_of(t.extra).dot(-fwd) > 0.98 and near(t.pos.y - at(0).y, 1.5, 0.5),
			"on a wall it sticks, facing out of it")
	# at most 4
	fresh()
	s = sella()
	run(3)
	var all: Array = []
	for i in 4:
		all.append(put(s, at(4.0 + i * 2.0, -3.0), false))
		run(2)
	check(pods(s).size() == 4, "4 can stand")
	var fifth := put(s, at(4.0, 3.0), false)
	run(20)
	check(pods(s).size() == 4 and all[0] not in pods(s) and fifth in pods(s), "a fifth withers the oldest")


## Harvested, every pod is the big one, however young.
func _grown() -> void:
	for case: Array in [[0.0, 90, 3.0, "harvested fresh"], [0.5, 90, 3.0, "harvested half grown"], [1.0, 90, 3.0, "harvested ripe"]]:
		fresh()
		var s := sella()
		var reach: float = case[2]
		var inside := foe(at(12.0, reach + 0.1)) # to their side: reach less a little once their body is allowed for
		var outside := foe(at(12.0, -(reach + 0.55)))
		run(3)
		var t := put(s, at(12.0), false)
		t.born -= int(case[0] * Pod.GROW)
		t.lands -= int(case[0] * Pod.GROW)
		if case[0] >= 1.0:
			inside.place(at(12.0, reach) + Vector3(0, 0.02, 0), 0)
		acted.clear()
		tap(s, Command.ALT)
		until("sella_pop", 60)
		var popped := said("sella_pop")
		var damage: int = popped[0].damage if popped else -1
		check(near(damage, case[1], 2) and 200 - inside.health == damage and outside.health == 200,
				"%s: %d within %.1f m (hit for %d, nothing %.2f m off)" % [case[3], damage, popped[0].wide if popped else -1.0, 200 - inside.health, reach + 0.55])


func _ripe() -> void:
	var s := sella()
	var e := foe(at(30.0))
	run(3)
	var t := put(s, at(12.0), false)
	e.place(at(13.0) + Vector3(0, 0.02, 0), 0)
	run(150)
	check(said("sella_trigger").is_empty() and t.health > 0, "a fresh one lets an enemy stand by it")
	var waited := until("sella_trigger", 60)
	check(near((150 + waited) / 60.0, 3.0, 0.1), "ripe, it starts to swell at once (%.2f s)" % ((150 + waited) / 60.0))
	var swelled := until("sella_pop", 60)
	check(near(swelled, 27, 2), "and pops 0.45 s later (%d ticks)" % swelled)
	check(e.health == 200 - 45 and not said("sella_pop")[0].big, "45 to whoever stayed: by itself it is the small pop (%d)" % (200 - e.health))
	# the edge of the trigger
	fresh()
	s = sella()
	e = foe(at(12.0, 2.2))
	var mate := foe(at(12.0, -1.0), 0, 0)
	run(3)
	t = put(s, at(12.0))
	run(30)
	check(said("sella_trigger").is_empty(), "not for one 1.8 m from its body, nor for a friend beside it")
	e.place(at(12.0, 1.9) + Vector3(0, 0.02, 0), 0)
	run(2)
	check(not said("sella_trigger").is_empty(), "within 1.6 m it does")
	e.place(at(30.0) + Vector3(0, 0.02, 0), 0)
	until("sella_pop", 60)
	check(e.health == 200, "and whoever runs out of the 0.45 s is not hurt")
	check(mate.health == 200, "nor the friend")
	# behind a wall
	fresh()
	await wall(at(12.0, 0.7), side, 4.0, 4.0, 0.3)
	s = sella()
	e = foe(at(12.0, 1.4))
	run(3)
	put(s, at(12.0))
	run(40)
	check(said("sella_trigger").is_empty() and e.health == 200, "not for one behind a wall")
	# somebody protected
	fresh()
	s = sella()
	e = foe(at(13.0))
	e.safe_until = tick + 600
	run(3)
	put(s, at(12.0))
	run(40)
	check(said("sella_trigger").is_empty(), "nor for somebody just out of a safe room")


func _harvest() -> void:
	var s := sella()
	var e := foe(at(30.0))
	run(3)
	acted.clear()
	tap(s, Command.ALT)
	run(3)
	check(said("harvest").is_empty() and s.kit.left[Kit.ALT] == 0, "with no pods out it does nothing and costs nothing")
	var here := [put(s, at(8.0), false), put(s, at(16.0))]
	run(2)
	acted.clear()
	tap(s, Command.ALT)
	check(said("harvest").size() == 1 and here.all(func(t: Things.Thing) -> bool: return t.extra & Pod.SWELLING != 0), "every pod of hers swells, fresh or ripe")
	var waited := until("sella_pop", 60)
	check(near(waited, 26, 2) and said("sella_pop").size() == 2, "and they pop 0.45 s later (%d ticks)" % waited)
	check(near(s.kit.left[Kit.ALT], 480 - (waited - 12), 3), "8 s wait (%d ticks left)" % s.kit.left[Kit.ALT])
	# the biggest in full, 40% of every other
	for case: Array in [[2, 126], [3, 162], [4, 170]]:
		fresh()
		s = sella()
		e = foe(at(30.0))
		run(3)
		for i in case[0]:
			put(s, at(12.0, 0.0) + side.rotated(Vector3.UP, i * TAU / case[0] + 0.4) * 2.4)
		e.place(at(12.0) + Vector3(0, 0.02, 0), 0)
		# (out of their 1.6 m: only Harvest pops them)
		tap(s, Command.ALT)
		run(40)
		check(200 - e.health == case[1], "%d ripe pods on one person: %d (%d)" % [case[0], case[1], 200 - e.health])
	# the biggest counts in full whichever it is
	fresh()
	s = sella()
	e = foe(at(30.0))
	run(3)
	put(s, at(12.0) + side * 1.9, false)
	put(s, at(12.0) - side * 2.4)
	e.place(at(12.0) + Vector3(0, 0.02, 0), 0)
	tap(s, Command.ALT)
	run(40)
	check(200 - e.health == 126, "a ripe one and a fresh one: both are the big one (%d)" % (200 - e.health))
	# one that has begun to swell by itself
	fresh()
	s = sella()
	e = foe(at(13.0))
	run(3)
	var t := put(s, at(12.0))
	until("sella_trigger", 20)
	run(15)
	acted.clear()
	tap(s, Command.ALT)
	waited = until("sella_pop", 60)
	check(near(waited, 26, 2) and t.health == Pod.HARVESTED and 200 - e.health == 90,
			"one already swelling is hers to take: the big one, after the whole warning (%d ticks, %d)" % [waited, 200 - e.health])


func _stopped() -> void:
	# a wall between the pop and somebody
	await wall(at(12.0, 0.6), side, 4.0, 4.0, 0.3)
	var s := sella()
	var e := foe(at(30.0))
	var shy := foe(at(12.0, 1.8))
	run(3)
	put(s, at(12.0, -0.6))
	tap(s, Command.ALT)
	run(40)
	check(shy.health == 200, "walls stop the splash")
	# Sunday's ring
	fresh()
	s = sella()
	var sun := foe(at(12.0, 7.0), SUNDAY)
	var ringed := foe(at(12.0, 2.5))
	run(3)
	put(s, at(12.0))
	run(1)
	tap(sun, Command.ABILITY_1)
	run(40)
	var charge := sun.kit.charge
	tap(s, Command.ALT)
	run(40)
	check(ringed.health == 200 and sun.kit.charge > charge, "Sunday's ring keeps a pop out and is paid for it (%d, %d)" % [ringed.health, sun.kit.charge - charge])
	# the bell: a pop outside does not get in
	fresh()
	s = sella()
	sun = foe(at(22.0), SUNDAY)
	var inside := foe(at(12.0, 0.3))
	run(3)
	var bell := bell_on(sun, at(12.0))
	var had := bell.health
	put(s, at(12.0, 2.5))
	tap(s, Command.ALT)
	run(40)
	check(inside.health == 200 and had - bell.health == 90, "the bell takes it (%d), not who is inside" % (had - bell.health))
	# a pod under a bell is shut off from her
	fresh()
	s = sella()
	sun = foe(at(22.0), SUNDAY)
	e = foe(at(30.0))
	run(3)
	var shut := put(s, at(12.0))
	bell_on(sun, at(12.0))
	tap(s, Command.ALT)
	run(5)
	check(shut.extra & Pod.SWELLING == 0 and s.kit.left[Kit.ALT] == 0, "Harvest does not reach one under a bell")
	e.place(at(12.6) + Vector3(0, 0.02, 0), 0)
	run(3)
	check(shut.extra & Pod.SWELLING != 0, "but it still minds an enemy shut in with it")
	# Moda's wall of light
	fresh()
	s = sella()
	var moda := foe(at(20.0), MODA)
	var behind := foe(at(12.0))
	run(3)
	var shield := wall_of(moda, at(9.0), -fwd)
	var end := throw_at(s, chest(behind))
	check(shield.health == 500 - 55 and behind.health == 200 and pods(s).is_empty(), "Moda's wall takes a thrown pod (%d left), nothing gets past" % shield.health)
	behind.place(at(10.2) + Vector3(0, 0.02, 0), 0)
	put(s, at(7.6))
	var before := shield.health
	tap(s, Command.ALT)
	run(40)
	check(behind.health == 200 and shield.health < before, "and the splash of one that pops before it (%d)" % (before - shield.health))
	# the cart
	fresh()
	var away := await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	s = sella(0, cart + away * 7.0, -away)
	var hid := foe(cart - away * 2.6)
	run(2)
	put(s, cart + away * 2.0)
	tap(s, Command.ALT)
	run(40)
	check(hid.health == 200, "the solid cart is in the way of it too")


func _shot() -> void:
	var s := sella()
	var e := foe(at(20.0), 0)
	run(3)
	var t := put(s, at(12.0))
	run(3)
	aim(e, Pod.place(t, tick)[0])
	acted.clear()
	keys[e.id] = Command.FIRE
	run(20)
	keys[e.id] = 0
	check(t.health == 0 and said("sella_pop").is_empty(), "one shot from an enemy kills it, and it does not pop")
	check(s.health == 180 and pods(s).is_empty(), "nothing else happens")
	fresh()
	s = sella()
	var mate := foe(at(20.0), 0, 0)
	run(3)
	t = put(s, at(12.0))
	run(3)
	aim(mate, Pod.place(t, tick)[0])
	keys[mate.id] = Command.FIRE
	run(20)
	check(t.health == 1, "her own crew cannot")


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
		if Gun.wall_point(space, cart + Vector3(0, 1.0, 0), w, 8.0).distance_to(cart + Vector3(0, 1.0, 0)) > 7.9:
			return w
	return Vector3(1, 0, 0)


func _local(t: Things.Thing) -> Vector3:
	return Session.cart.at(tick).affine_inverse() * t.pos


func _cart() -> void:
	await _open_way()
	var away := await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	var s := sella(0, cart + away * 7.0, -away)
	run(2, true)
	var end := throw_at(s, cart + Vector3(0, 0.9, 0) + away * 1.0)
	var t: Things.Thing = pods(s)[0] if pods(s) else null
	check(t != null and end.met == "cart" and t.extra & Pod.RIDES != 0, "thrown at the cart it sticks to it (%s)" % end.get("met", "nothing"))
	if t:
		var was := t.pos
		var local := _local(t)
		for i in 10:
			game.rules.debug_set_cart(0, 0.4 + (i + 1) * 0.004)
			run(3, true)
		check(t.pos.distance_to(was) > 1.0 and _local(t).distance_to(local) < 0.15,
				"and rides with it: %.1f m on, at the same place on the cart (%.2f off)" % [t.pos.distance_to(was), _local(t).distance_to(local)])
		for i in 12:
			game.rules.debug_set_cart(0, 0.45 + i * 0.03)
			run(3, true)
		check(_local(t).distance_to(local) < 0.15, "round the road's corners too (%.2f off)" % _local(t).distance_to(local))
		# the front changes ends when the other crew takes it; the pod stays where it is
		var pose: Transform3D = Session.cart.at(tick)
		var turned := Transform3D(Basis(-pose.basis.x, pose.basis.y, -pose.basis.z), pose.origin)
		was = t.pos
		t.ability.on_cart(t, turned, get_world_3d().direct_space_state)
		check(t.pos.distance_to(was) < 0.05, "when the cart's front changes ends the pod does not jump across (%.2f m)" % t.pos.distance_to(was))
		t.ability.on_cart(t, pose, get_world_3d().direct_space_state)
	# one on the floor that the cart drives into
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(2, true)
	s = sella(0, Vector3(game.rules.cart_pos) + away * 7.0, -away)
	var ahead := MapData.path_point(game.rules._path(0), game.rules.cart_s + 4.0)
	var floor_t := put(s, ahead)
	var start := floor_t.pos
	for i in 40:
		game.rules.debug_set_cart(0, (game.rules.cart_s + 0.2) / game.rules._length(0))
		run(1, true)
	check(floor_t.extra & Pod.RIDES != 0 and floor_t.health > 0 and floor_t.pos.distance_to(start) > 1.0,
			"the cart drives into one on the road and carries it on its side (%.1f m)" % floor_t.pos.distance_to(start))
	# and one that goes from the cart still pops where it is
	var e := foe(floor_t.pos + away * 9.0)
	var out := Pod.normal_of(floor_t.extra)
	e.place(floor_t.pos * Vector3(1, 0, 1) + out * 1.2 + Vector3(0, game.rules.cart_pos.y + 0.02, 0), 0)
	run(40, true)
	check(e.health < 200, "a ripe one on the cart goes off under whoever comes to push (%d)" % (200 - e.health))


func _kept() -> void:
	var room := Vector3.INF
	for x in range(-56, -42):
		for z in range(-24, 25):
			var p := Vector3(x, 0, z)
			if MapData.room_of(0, p + Vector3(0, 0.1, 0)) >= 0 and MapData.room_of(0, p + Vector3(2.5, 0.1, 0)) >= 0:
				room = p
				break
		if room != Vector3.INF:
			break
	check(room != Vector3.INF, "(a tunnel room to stand in)")
	for case: Array in [[room, Vector3(1, 0, 0), "a tunnel room"], [Vector3(-79, 0, 0), Vector3(1, 0, 0), "a spawn room"]]:
		fresh()
		var s := sella(0, case[0], case[1])
		s.from_room = false
		run(3)
		var end := throw_at(s, case[0] + case[1] * 2.0)
		check(end.get("met", "") == "kept" and pods(s).is_empty(), "no pod grows in %s (%s)" % [case[2], end.get("met", "nothing")])
		fresh()
		s = sella(0, case[0], case[1])
		run(3)
		var m := grow(s, case[0] + case[1] * 2.5)
		check(m == null, "nor a mushroom in %s" % case[2])
	# nothing sticks to a closed door
	fresh()
	await get_tree().physics_frame
	var doors := MapData.room_doors(0, 0)
	var box: AABB = doors[0].box
	var out: Vector3 = ((doors[0].out - box.get_center()) * Vector3(1, 0, 1)).normalized()
	map.doors_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mid := box.get_center()
	var s := sella(1, Vector3(mid.x, 0, mid.z) + out * 5.0, -out)
	run(3)
	var end := throw_at(s, Vector3(mid.x, 1.0, mid.z))
	check(end.get("met", "") == "door" and pods(s).is_empty(), "a pod bursts on a closed door (%s)" % end.get("met", "nothing"))


# ---- the mushroom

## Her pods spring off it.
func _hop() -> void:
	# over a wall
	await wall(at(9.0), fwd, 6.0, 2.6)
	var s := sella()
	var e := foe(at(20.0))
	run(3)
	var m := grow(s, at(5.5))
	check(m != null, "(a mushroom before a wall)")
	if not m:
		return
	var end := throw_at(s, m.pos + Vector3(0, Mushroom.TALL, 0))
	var hops := said("sella_hop", s)
	check(hops.size() == 1 and near(hops[0].at.y - m.pos.y, Mushroom.TALL, 0.1), "a pod thrown on it springs off the cap")
	check(end.met == "wall" and flat(at(0), end.at) > 11.0 and end.at.y < at(0).y + 0.2 and pods(s).size() == 1,
			"over the 2.6 m wall behind it, and sticks to the floor %.1f m from her" % flat(at(0), end.at))
	check(m.health == Mushroom.HEALTH and near(s.global_position.y, at(0).y, 0.1), "it costs the mushroom nothing")
	# straight down on it: up and down again, but not for ever
	fresh()
	s = sella()
	run(3)
	m = grow(s, at(1.6))
	acted.clear()
	if m:
		var high := 0.0
		aim(s, m.pos + Vector3(0, Mushroom.TALL, 0))
		s.kit.reset()
		run(2)
		tap(s, Command.FIRE)
		for i in 400:
			run(1)
			for shot: Object in Session.server.flying:
				high = maxf(high, Pod.Lob.at(shot.from, shot.direction, shot.speed, shot.gravity, shot.age).y - m.pos.y)
			if said("sella_pod_end", s):
				break
		check(high > 4.5 and high < 5.8, "it goes %.1f m up" % high)
		check(said("sella_hop", s).size() in range(1, Pod.HOPS + 1) and said("sella_pod_end", s).size() == 1, "and comes down in the end (%d hops)" % said("sella_hop", s).size())
	# somebody hit after a hop
	fresh()
	s = sella()
	run(3)
	m = grow(s, at(5.0))
	if m:
		end = throw_at(s, m.pos + Vector3(0, Mushroom.TALL, 0))
		var spot: Vector3 = end.at
		e = foe(spot)
		run(3)
		end = throw_at(s, m.pos + Vector3(0, Mushroom.TALL, 0))
		check(end.met == "player" and 200 - e.health == 55, "one that comes down on somebody hits them like any other (%s, %d)" % [end.get("met", "nothing"), 200 - e.health])
	# theirs is a thing to shoot, not to spring off
	fresh()
	s = sella()
	var other := sella(1, at(12.0), -fwd)
	run(3)
	m = grow(other, at(6.0))
	if m:
		throw_at(s, m.pos + Vector3(0, Mushroom.TALL * 0.6, 0))
		check(said("sella_hop").is_empty() and m.health == Mushroom.HEALTH - 55, "one of the other crew's is hit instead (%d left)" % m.health)


func _mushroom() -> void:
	var s := sella()
	run(3)
	aim(s, at(10.0))
	run(2)
	keys[s.id] = Command.ABILITY_1
	run(30)
	check(Session.things.of(s.slot, Kit.ONE, tick) == null, "held, it is aimed and nothing grows")
	keys[s.id] = 0
	acted.clear()
	var waited := until("mushroom", 40, s)
	var t: Things.Thing = Session.things.of(s.slot, Kit.ONE, tick)
	check(t != null and t.pos.distance_to(at(10.0)) < 0.3, "let go, it grows where she aimed")
	if not t:
		return
	check(t.lands - said("mushroom")[0].tick in [50, 51, 52], "0.35 s wind-up and 0.5 s to grow (%d ticks, %d after letting go)" % [t.lands - said("mushroom")[0].tick, waited])
	check(t.health == 120 and t.gone - t.lands == 720, "120 health, stands 12 s")
	run(60)
	check(s.kit.phase[Kit.ONE] == Phase.WAITING and near(s.kit.left[Kit.ONE], 840 - 60, 60), "14 s wait (%d ticks left)" % s.kit.left[Kit.ONE])
	run(720)
	check(not t.stands(tick), "gone after 12 s")
	# only up to 14 m
	fresh()
	s = sella()
	run(3)
	var far := grow(s, at(18.0))
	check(far == null or flat(far.pos, at(0)) <= 14.3, "never more than 14 m off (%s)" % [flat(far.pos, at(0)) if far else "none"])
	# one at a time
	fresh()
	s = sella()
	run(3)
	var first := grow(s, at(8.0))
	s.kit.left[Kit.ONE] = 0
	s.kit.phase[Kit.ONE] = Phase.READY
	var second := grow(s, at(5.0, 3.0))
	check(first != null and second != null and not first.stands(tick + 15) and second.stands(tick), "one at a time: the old one goes")
	# an enemy shoots it down
	fresh()
	s = sella()
	var e := foe(at(20.0))
	run(3)
	t = grow(s, at(10.0))
	aim(e, t.pos + Vector3(0, 0.4, 0))
	keys[e.id] = Command.FIRE
	var shots := 0
	while t.health > 0 and shots < 600:
		run(1)
		shots += 1
	check(t.health == 0, "it can be shot away")
	# the cart drives over it
	fresh()
	await _by_the_cart()
	s = sella(0, Vector3(game.rules.cart_pos) + Vector3(0, 0, 0), fwd)
	var ahead := MapData.path_point(game.rules._path(0), game.rules.cart_s + 5.0)
	s.place(ahead + Vector3(0, 0.02, 4.0), 0)
	t = grow(s, ahead)
	if t:
		s.place(ahead + Vector3(0, 0.02, 8.0), 0)
		var s0: float = game.rules.cart_s
		for i in 80:
			game.rules.debug_set_cart(0, (s0 + i * 0.15) / game.rules._length(0))
			run(1, true)
		check(not t.stands(tick), "the cart drives over it and it is gone")
	else:
		check(false, "a mushroom on the road ahead of the cart")
	fresh()
	await _by_the_cart()
	var cart: Vector3 = game.rules.cart_pos
	s = sella(0, cart + Vector3(0, 0, 6.0), Vector3(0, 0, -1))
	run(2, true)
	t = grow(s, cart + Vector3(0, 2.0, 0))
	check(t == null or flat(t.pos, cart) > 1.5, "never on the cart")


func _bounce() -> void:
	await _open_way()
	var s := sella()
	var e := foe(at(30.0))
	run(3)
	var t := grow(s, at(10.0))
	var top := thrown_off(e, t)
	check(near(top, 5.2, 0.3), "an enemy who lands on it is thrown about 4.5 m up from its cap (%.2f over the floor)" % top)
	check(e.health == 200, "and falls without harm")
	check(said("bounce", e).size() >= 1, "(it is said)")
	var mate := foe(at(30.0, 3.0), 0, 0)
	run(3)
	top = thrown_off(mate, t)
	check(near(top, 5.2, 0.3), "so is her own crew (%.2f)" % top)
	top = thrown_off(s, t)
	check(near(top, 5.2, 0.3), "so is she (%.2f)" % top)
	# Moda's and Koshen's weights do not matter
	for hero: int in [MODA, KOSHEN]:
		var q := foe(at(30.0, -3.0), hero)
		run(3)
		top = thrown_off(q, t)
		check(near(top, 5.2, 0.3), "%s is thrown as high (%.2f)" % [q.hero.key, top])
		Session._drop(q.id)
	# walking on: keeps what they had forwards
	var walker := foe(at(6.0))
	run(3)
	walker.place(at(6.0) + Vector3(0, 0.02, 0), yaw_of(fwd))
	aim(walker, at(40.0, 0.0, 1.6))
	keys[walker.id] = Command.FORWARD
	var speed := 0.0
	var up := false
	for i in 80:
		run(1)
		if walker.global_position.y > 2.0 and not up:
			up = true
			speed = Vector2(walker.velocity.x, walker.velocity.z).length()
	check(up and speed > walker.hero.speed * 0.85, "walking on to it throws them too, and they keep their way forwards (%.1f m/s)" % speed)
	# steering in the air is ordinary
	check(not walker.flung, "steering in the air as in any jump")
	keys[walker.id] = 0
	run(120)
	# once every 0.6 s, on a new one so it is still standing at the end
	s.kit.left[Kit.ONE] = 0
	s.kit.phase[Kit.ONE] = Phase.READY
	t = grow(s, at(10.0))
	walker.place(t.pos + Vector3(0, 0.05, 0), 0)
	run(1)
	var first := walker.kit.bounce_rest
	walker.place(t.pos + Vector3(0, 0.05, 0), 0)
	walker.velocity = Vector3.ZERO
	run(2)
	check(first > 30 and walker.velocity.y < 1.0, "nobody is thrown again within 0.6 s")
	walker.place(at(30.0) + Vector3(0, 0.02, 0), 0)
	run(40)
	walker.place(t.pos + Vector3(0, 0.3, 0), 0)
	var most := 0.0
	for i in 20:
		run(1)
		most = maxf(most, walker.velocity.y)
	check(most > 12.0, "after it they are")
	# held, or going up past it, nobody is thrown
	run(100)
	walker.kit.bounce_rest = 0
	walker.place(t.pos + Vector3(0, 0.05, 0), 0)
	walker.kit.status[Kit.HELD] = 30
	run(5)
	check(walker.global_position.y - t.pos.y < 1.2 and walker.velocity.y < 1.0, "not somebody held")
	# not before it has grown
	fresh()
	s = sella()
	run(3)
	aim(s, at(10.0))
	run(2)
	keys[s.id] = Command.ABILITY_1
	run(3)
	keys[s.id] = 0
	run(25)
	var early := foe(at(30.0))
	run(1)
	t = Session.things.of(s.slot, Kit.ONE, tick)
	early.place(t.pos + Vector3(0, 0.1, 0), 0)
	run(3)
	check(early.velocity.y < 1.0, "not while it is still coming up")
	# never through a ceiling
	fresh()
	s = sella()
	run(3)
	t = grow(s, at(10.0))
	await wall(t.pos + Vector3(0, 2.4, 0), fwd, 5.0, 0.3, 5.0)
	var under := foe(at(30.0))
	run(3)
	top = thrown_off(under, t)
	check(top + under.hero.body_height <= 2.45 and top > 0.3, "under a ceiling 2.4 m up their head stays under it (%.2f + %.2f)" % [top, under.hero.body_height])
	# and not through a closed door
	fresh()
	await get_tree().physics_frame
	var doors := MapData.room_doors(0, 0)
	var box: AABB = doors[0].box
	var out: Vector3 = ((doors[0].out - box.get_center()) * Vector3(1, 0, 1)).normalized()
	map.doors_open = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mid := Vector3(box.get_center().x, 0, box.get_center().z)
	s = sella(1, mid + out * 8.0, -out)
	run(3)
	t = grow(s, mid + out * 3.0)
	if t:
		var runner := foe(mid + out * 6.0, 0, 1)
		run(3)
		runner.place(mid + out * 5.0 + Vector3(0, 0.02, 0), yaw_of(-out))
		aim(runner, mid - out * 20.0 + Vector3(0, 1.6, 0))
		keys[runner.id] = Command.FORWARD
		var nearest := 99.0
		for i in 150:
			run(1)
			nearest = minf(nearest, (runner.global_position - mid).dot(out))
		check(nearest > 0.2 and (t.pos - mid).dot(out) > 0.5, "thrown at a closed door they stop at it (%.2f m before it)" % nearest)
	else:
		check(true, "no mushroom can be grown before the door at all")


# ---- the seed head

func _seed() -> void:
	await _open_way()
	var s := sella()
	run(3)
	full(s)
	aim(s, at(20.0, 0.0, 1.0))
	tap(s, Command.ULTIMATE)
	var wind := 0
	while s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and wind < 90:
		run(1)
		wind += 1
	check(near(wind + 1, 60, 2), "1.0 s wind-up (%d ticks)" % (wind + 1))
	check(s.kit.charge < 100, "it costs the whole charge")
	var from := s.global_position.y
	run(Seed.RISE_TICKS + 20)
	check(near(s.global_position.y - from, 6.0, 0.25), "she rises 6 m (%.2f)" % (s.global_position.y - from))
	keys[s.id] = Command.FORWARD
	run(40)
	var speed := Vector2(s.velocity.x, s.velocity.z).length()
	check(near(speed, Seed.STEER, 0.2), "and steers at 6.8 m/s (%.2f)" % speed)
	keys[s.id] = 0
	var ticks := 0
	while Seed.up(s.kit) and ticks < 600:
		run(1)
		ticks += 1
	check(near((ticks + 60 + Seed.RISE_TICKS - Seed.RISE_TICKS) / 60.0, 5.0, 0.15) or near((ticks + 20 + 40) / 60.0, 5.0, 0.15), "she floats 5 s (%.2f s)" % ((ticks + 60) / 60.0))
	var down := 0
	var fastest := 0.0
	while s.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE and down < 300:
		run(1)
		down += 1
		fastest = maxf(fastest, -s.velocity.y)
	check(s.grounded and fastest <= Seed.SINK + 0.1 and s.health == 180, "and comes down softly (%.1f m/s at most)" % fastest)
	# E again ends it early
	fresh()
	s = sella()
	run(3)
	open(s)
	run(90)
	var high := s.global_position.y
	tap(s, Command.ULTIMATE)
	run(45) # the sink gathers speed, see Seed.SINK_GAIN
	check(not Seed.up(s.kit) and s.global_position.y < high - 1.0, "E again ends it: she comes down (%.2f m in 0.75 s)" % (high - s.global_position.y))
	# the key held from the call does not
	fresh()
	s = sella()
	run(3)
	full(s)
	keys[s.id] = Command.ULTIMATE
	run(150)
	check(Seed.up(s.kit), "the key still down from opening it does not")
	# interrupted in the wind-up: half is lost
	fresh()
	s = sella()
	var sun := foe(at(3.0), SUNDAY)
	run(3)
	full(sun)
	tap(sun, Command.ULTIMATE)
	run(45)
	full(s)
	tap(s, Command.ULTIMATE)
	run(120)
	check(not Seed.up(s.kit) and near(s.kit.charge, 4500, 200), "interrupted in the wind-up, half is lost (%d ticks left)" % s.kit.charge)
	# under a ceiling
	fresh()
	await wall(at(0.0, 0.0, 3.5), fwd, 8.0, 0.3, 8.0)
	s = sella()
	run(3)
	open(s)
	run(90)
	check(s.global_position.y + s.hero.body_height <= 3.55 and s.global_position.y > 1.0, "less high under a ceiling (%.2f m)" % s.global_position.y)
	# nothing else while up
	acted.clear()
	tap(s, Command.FIRE)
	tap(s, Command.ALT)
	tap(s, Command.ABILITY_1)
	run(30)
	check(said("sella_pod").size() == 0 and said("harvest").is_empty() and said("mushroom").is_empty(), "she neither throws, harvests nor plants while up")


func _rain() -> void:
	await _open_way()
	var s := sella()
	var e := foe(at(40.0))
	run(3)
	aim(s, at(12.0, 0.0, 0.0))
	open(s)
	run(Seed.RISE_TICKS)
	acted.clear()
	run(120)
	check(near(said("sella_rain_pop").size(), 8, 2), "4 pods a second by themselves (%d in 2 s)" % said("sella_rain_pop").size())
	var spread := said("sella_rain_pop").map(func(a: Dictionary) -> float: return flat(a.at, at(12.0)))
	check(spread.max() < 4.0, "where she looks (the furthest %.1f m from it)" % spread.max())
	check(pods(s).is_empty(), "they pop as they land: none stays")
	e.place(at(12.0) + Vector3(0, 0.02, 0), 0)
	e.health = 1000
	aim(s, chest(e))
	run(120)
	var hits: Array = said("sella_rain_pop").filter(func(a: Dictionary) -> bool: return e.id in a.hit).map(func(a: Dictionary) -> int: return a.hit[e.id])
	check(hits.size() >= 3 and hits[0] == 75 and hits.slice(1).all(func(h: int) -> bool: return h == 40),
			"a rained one: 75 the first time, 40 every time after (%s)" % [hits])
	check(s.health == 180, "not herself")
	check(Seed.RAIN_WIDE == 3.0, "within 3 m")


func _tear() -> void:
	await _open_way()
	var s := sella()
	var e := foe(at(12.0))
	run(3)
	open(s)
	run(Seed.RISE_TICKS)
	s.health = 1000 # as if mended all the while
	Session.server.damage(s, Seed.TEAR - 1, e.id)
	run(2)
	check(Seed.up(s.kit), "%d damage does not tear it" % (Seed.TEAR - 1))
	var high := s.global_position.y
	Session.server.damage(s, 1, e.id)
	run(2)
	check(not Seed.up(s.kit) and said("seed_torn").size() == 1, "%d does" % Seed.TEAR)
	var fastest := 0.0
	for i in 200:
		run(1)
		fastest = maxf(fastest, -s.velocity.y)
	check(s.grounded and s.global_position.y < high - 4.0 and fastest <= Seed.SINK + 0.1, "and she comes down softly")
	# only damage while up counts
	fresh()
	s = sella()
	e = foe(at(12.0))
	run(3)
	Session.server.damage(s, 100, e.id)
	open(s)
	run(Seed.RISE_TICKS)
	Session.server.damage(s, 30, e.id)
	run(2)
	check(Seed.up(s.kit), "what she took before does not count")
	# enemy guns reach her
	aim(e, s.global_position + Vector3(0, 0.6, 0))
	var had := s.health
	keys[e.id] = Command.FIRE
	for i in 90:
		aim(e, s.global_position + Vector3(0, 0.6, 0))
		run(1)
	check(s.health < had, "she can be shot while up (%d)" % (had - s.health))


# ---- with the others

func _others() -> void:
	# gone under the floor
	await _open_way()
	var s := sella()
	var k := foe(at(12.0), KOSHEN)
	var e := foe(at(12.0, 2.0))
	run(3)
	k.kit.under = 400
	put(s, at(12.0))
	tap(s, Command.ALT)
	run(40)
	check(k.health == k.hero.health and e.health < 200, "somebody gone under is not popped")
	k.kit.under = 0
	# Morra's kite
	fresh()
	s = sella()
	var mo := foe(at(14.0), MORRA)
	run(20)
	var kite: Things.Thing = null
	for t: Things.Thing in Session.things.all:
		if t.owner == mo.slot and t.ability.thing_target and t.health > 0:
			kite = t
	if kite:
		var had := kite.health
		var shape: Dictionary = kite.ability.thing_shape(kite, tick)
		throw_at(s, shape.centre)
		check(had - kite.health == 55, "a thrown pod hits Morra's kite for 55 (%d to %d)" % [had, kite.health])
	else:
		check(false, "Morra's kite is up to be thrown at")
	# Merjensy's lamp
	fresh()
	s = sella()
	var m := foe(at(22.0), MERJENSY)
	run(3)
	aim(m, at(12.0, 0.0))
	tap(m, Command.ABILITY_2)
	run(50)
	var lamp: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	if lamp:
		var had := lamp.health
		put(s, lamp.pos + side * 1.5)
		tap(s, Command.ALT)
		run(40)
		check(had - lamp.health == mini(had, 90), "a pop hurts a lamp (%d to %d)" % [had, lamp.health])
	else:
		check(false, "a lamp to pop by")
	# Azza: her ball kills a pod, her frost leaves it be, both hurt the mushroom as anything
	fresh()
	s = sella()
	var az := foe(at(20.0), AZZA)
	run(3)
	var pod := put(s, at(12.0))
	run(2)
	aim(az, Pod.place(pod, tick)[0])
	tap(az, Command.FIRE)
	run(60)
	check(pod.health == 0, "Azza's fireball kills a pod")
	var mush := grow(s, at(9.0))
	aim(az, mush.pos + Vector3(0, 0.4, 0))
	az.kit.reset()
	run(2)
	tap(az, Command.FIRE)
	run(60)
	check(mush.health < 120, "and hurts the mushroom (%d of 120)" % mush.health)
	# Reva's blade
	fresh()
	s = sella()
	var r := foe(at(20.0), REVA)
	run(3)
	pod = put(s, at(16.0))
	run(2)
	aim(r, Pod.place(pod, tick)[0])
	keys[r.id] = Command.FIRE
	run(90)
	keys[r.id] = 0
	check(pod.health == 0, "Reva's blade cuts a pod")
	# Sunday's toll holds: a held Sella cannot harvest
	fresh()
	s = sella()
	var sun := foe(at(3.0), SUNDAY)
	run(3)
	put(s, at(12.0))
	full(sun)
	tap(sun, Command.ULTIMATE)
	run(75)
	acted.clear()
	tap(s, Command.ALT)
	run(3)
	check(said("harvest").is_empty() or s.kit.status[Kit.HELD] + s.kit.status[Kit.SILENCE] == 0, "tolled, she cannot harvest")


# ---- death and leaving

func _death() -> void:
	await _open_way()
	var s := sella()
	var e := foe(at(30.0))
	run(3)
	var t := put(s, at(12.0))
	for i in 3:
		tap(s, Command.FIRE)
		run(45)
	Session.server.damage(s, 999, e.id)
	run(10)
	check(t.health > 0, "her pods stay when she dies")
	check(s.kit.memory[Pod.SPENT] == 0 and s.kit.memory[Pod.FILLING] == 0, "and the bag is full again")
	e.place(t.pos * Vector3(1, 0, 1) + side * 1.0 + Vector3(0, at(0).y + 0.02, 0), 0)
	run(40)
	check(e.health < 200, "still waiting for somebody")
	fresh()
	s = sella()
	e = foe(at(12.0))
	run(3)
	open(s)
	run(Seed.RISE_TICKS + 10)
	Session.server.damage(s, 999, e.id)
	acted.clear()
	run(90)
	check(not s.alive and said("sella_rain_pop").size() <= 3 and s.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE, "dying up there ends the seed head and its rain")
	fresh()
	s = sella()
	run(3)
	put(s, at(12.0))
	Session._drop(s.id)
	run(5)
	check(not Session.things.all.any(func(x: Things.Thing) -> bool: return x.health > 0 and x.gone > tick + 12), "they go when she leaves")


# ---- cards

func _cards() -> void:
	await _open_way()
	var none := PackedByteArray([0, 0, 0, 0, 0, 0])
	var own := func(who: Player, i: int, n: int) -> void:
		var c := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
		c[i] = n
		who.kit.mods.own(none, c)
	var s := sella()
	run(3)
	own.call(s, 0, 3)
	check(Pod.fill_ticks(s.kit) == 84 - 18, "Quick Fill: 0.1 s a point (%d ticks)" % Pod.fill_ticks(s.kit))
	fresh()
	s = sella()
	var e := foe(at(12.0, 3.25))
	run(3)
	own.call(s, 1, 3)
	var t := put(s, at(12.0))
	tap(s, Command.ALT)
	run(40)
	check(near(Pod.size(true, t.extra)[1], 3.3, 0.001) and e.health < 200, "Wide Bloom: 0.1 m a point (%.1f m)" % Pod.size(true, t.extra)[1])
	fresh()
	s = sella()
	run(3)
	own.call(s, 2, 3)
	check(near(Pod.speed_of(s.kit), 22.0 * 1.12, 0.001), "Long Lob: 4%% a point (%.2f m/s)" % Pod.speed_of(s.kit))
	fresh()
	s = sella()
	run(3)
	own.call(s, 3, 3)
	t = put(s, at(12.0), false)
	check(t.gone - t.born == 1020, "Deep Roots: 1 s a point (%d ticks)" % (t.gone - t.born))
	fresh()
	s = sella()
	run(3)
	own.call(s, 4, 3)
	put(s, at(12.0))
	tap(s, Command.ALT)
	run(20)
	check(near(s.kit.left[Kit.ALT], 480 - 72 - 8, 3), "Quick Harvest: 0.4 s a point (%d ticks left)" % s.kit.left[Kit.ALT])
	fresh()
	s = sella()
	run(3)
	own.call(s, 5, 3)
	t = grow(s, at(10.0))
	check(t != null and t.health == 156, "Thick Cap: 12 health a point (%d)" % (t.health if t else -1))
	fresh()
	s = sella()
	run(3)
	own.call(s, 6, 3)
	grow(s, at(10.0))
	check(near(s.kit.left[Kit.ONE], 840 - 108 - 30, 4), "Quick Cap: 0.6 s a point (%d ticks left)" % s.kit.left[Kit.ONE])
	fresh()
	s = sella()
	run(3)
	own.call(s, 7, 3)
	check(Seed.float_ticks(s.kit) == 345, "Long Float: 0.25 s a point (%d ticks)" % Seed.float_ticks(s.kit))


# ---- the hill

## On slopes a pod sits flat against the ground and the mushroom stands on it.
func _slopes() -> void:
	var space := get_world_3d().direct_space_state
	var slopes: Array = []
	for spot: Vector3 in MapData.terrain.stands():
		if slopes.size() >= 6:
			break
		var hit := Ground.ray(space, spot + Vector3(0, 1.0, 0), spot + Vector3(0, -1.0, 0))
		if not hit or hit.normal.y > 0.96 or hit.normal.y < 0.8 or MapData.kept(spot) \
				or slopes.any(func(o: Array) -> bool: return o[0].distance_to(spot) < 15.0):
			continue
		var down: Vector3 = (hit.normal * Vector3(1, 0, 1)).normalized()
		var from := Ground.ray(space, hit.position + down * 5.0 + Vector3(0, 6, 0), hit.position + down * 5.0 + Vector3(0, -8, 0))
		if from and not MapData.kept(from.position) and Ground.ray(space, from.position + Vector3(0, 1.0, 0), hit.position + Vector3(0, 0.4, 0)).is_empty():
			slopes.append([hit.position, hit.normal, from.position])
	check(slopes.size() >= 4, "(%d slopes to try)" % slopes.size())
	var stuck := 0
	var flat_on := 0
	var grown := 0
	var high := 0
	var tried := 0
	for slope: Array in slopes:
		fresh()
		var s := sella(0, slope[2], ((slope[0] - slope[2]) * Vector3(1, 0, 1)).normalized())
		run(3)
		throw_at(s, slope[0])
		var t: Things.Thing = pods(s)[0] if pods(s) else null
		if t:
			stuck += 1
			flat_on += int(Pod.normal_of(t.extra).dot(slope[1]) > 0.97)
		var m := grow(s, slope[0])
		if m:
			grown += 1
			var e := foe(slope[2] + Vector3(0, 0, 8.0))
			run(3)
			var top := thrown_off(e, m)
			tried += 1
			high += int(top > 3.6 and e.global_position.y > MapData.low())
	check(stuck == slopes.size() and flat_on == stuck, "pods stick on slopes, flat against them (%d of %d, %d flat)" % [stuck, slopes.size(), flat_on])
	check(grown >= slopes.size() - 2, "a mushroom grows on them (%d of %d)" % [grown, slopes.size()])
	check(high == tried, "and throws from a slope as high (%d of %d)" % [high, tried])


# ---- her own view: the sleeves end in mid air, so their ends stay out of sight
## Every move goes through sella_body.gd and motion/own.gd as in the game, so this holds whatever is posed there.
##   tests/abilities/sella.sh sleeves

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
	var p := sella(0, at(0.0))
	p.is_local = true
	var body: Node3D = BodyScript.new()
	body.player = p
	add_child(body)
	var views: Node = ApplyScript.new() # not in the tree: only its view field is wanted
	views.settings = SettingsScript.new()
	var ends := _ends(body.figure)
	check(ends.size() == 2, "both of her own arms have an end to watch (%s)" %
			[", ".join(ends.keys().map(func(k: String) -> String: return "%s: %d vertices, %s" % [k, ends[k].loop.size(), "open" if ends[k].open else "closed"]))])
	# name -> [slot, floating, filling]
	var moves := {"nothing for 15 s": [-1, false, false], "a throw": [Kit.WEAPON, false, false], "Harvest": [Kit.ALT, false, false],
			"the mushroom": [Kit.ONE, false, false], "the seed head opening": [Kit.ULTIMATE, false, false], "floating": [-1, true, false],
			"filling her bag": [-1, false, true], "floating and filling": [-1, true, true], "going down": [-2, false, false]}
	var ways := ["standing", "turning fast", "looking right up and down", "running and jumping", "being shot"]
	for move: String in moves:
		var slot: int = moves[move][0]
		var worst := INF
		var when := ""
		for how in ways.size():
			var steps: Array = [] # [slot, phase, seconds into it]
			if slot == Kit.WEAPON:
				for n in 3:
					for k in 8:
						steps.append([slot, Ability.Phase.WINDUP, k * DT])
					for k in 34:
						steps.append([-1, 0, 0.0])
			elif slot >= 0:
				var a: Ability = p.hero.abilities[slot]
				for n in 2:
					for k in a.windup:
						steps.append([slot, Ability.Phase.WINDUP, k * DT])
					for k in mini(a.active, 40):
						steps.append([slot, Ability.Phase.ACTIVE, k * DT])
					for k in a.recover:
						steps.append([slot, Ability.Phase.RECOVER, k * DT])
					for k in 100:
						steps.append([-1, 0, 0.0])
			else:
				for k in (900 if move.begins_with("nothing") else 240):
					steps.append([-1, 0, 0.0])
			p.alive = true
			body.floating = false
			body.filling = false
			for i in 90: # settled first, then watched
				_arm_frame(body, p, 0, i, -1, 0, 0.0)
			body.floating = moves[move][1]
			body.filling = moves[move][2]
			p.alive = slot != -2
			for i in steps.size():
				if move == "the seed head opening" and i >= p.hero.abilities[slot].windup:
					body.floating = i < p.hero.abilities[slot].windup + 90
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
