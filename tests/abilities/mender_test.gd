extends "res://tests/abilities/rules_test.gd"
## The new healer's rules on the real map, one server and no network, ticked by hand. Numbers and sentences are from
## kits/MENDER.md.
##   tests/abilities/mender.sh                  everything
##   tests/abilities/mender.sh quill            one part
##   tests/abilities/mender.sh ground --map=hill

const State := preload("res://abilities/mender_state.gd")
const Spit := preload("res://abilities/mender_spit.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const Leap := preload("res://abilities/mender_leap.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Gun := preload("res://player/gun.gd")
const Cards := preload("res://abilities/cards.gd")
const Items := preload("res://abilities/items.gd")
const Shop := preload("res://sim/shop_rules.gd")
const Page := preload("res://ui/kit_page.gd")
const Binds := preload("res://player/binds.gd")

var MENDER := Heroes.find("mender")
var fwd := Vector3.FORWARD
var side := Vector3.RIGHT
var walls: Array[Node] = []


func _ready() -> void:
	parts = ["numbers", "spit", "quill", "missed", "again", "both", "told", "leap", "over_air", "held", "fetch", "more", "alone", "walls", "stopped", "shown", "cards", "keys"]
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


func healer(crew := 0, from := YARD) -> Player:
	var p := someone(crew, from, MENDER, from + Vector3(0, 1.66, 0) + fwd * 30.0)
	p.place(from + Vector3(0, 0.02, 0), atan2(-fwd.x, -fwd.z))
	p.safe_until = 0
	return p


func other(crew: int, where_: Vector3, hero := "sunday") -> Player:
	return someone(crew, where_, Heroes.find(hero), where_ + Vector3(0, 1.6, 0) - fwd * 30.0)


func hurt(p: Player, by := 150) -> void:
	Session.server.damage(p, by)


func wall(centre: Vector3, wide := 4.0, high := 4.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Gun.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, 0.3)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = centre + Vector3(0, high / 2.0, 0)
	body.rotation.y = atan2(-fwd.x, -fwd.z)
	walls.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Looks so that what is thrown comes down on `to`.
func aim(p: Player, to: Vector3, a: RefCounted) -> void:
	var eye := p.eye()
	var flat := Vector2(to.x - eye.x, to.z - eye.z).length()
	var t: float = flat / a.speed
	for i in 4:
		t = Vector3(flat, to.y - eye.y + 0.5 * a.gravity * t * t, 0).length() / a.speed
	aims[p.id] = to + Vector3(0, 0.5 * a.gravity * t * t, 0)


func said(what: String) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what)


func throw(p: Player, to: Player) -> void:
	aim(p, to.global_position + Vector3(0, 1.1, 0), p.hero.abilities[Kit.ALT])
	tap(p, Command.ALT)


func _numbers() -> void:
	await _open_way()
	var h: RefCounted = Heroes.all()[MENDER]
	check(h.health == 200 and near(h.speed, Tuning.RUN_SPEED, 0.001), "200 health, normal speed")
	check(Spit.DAMAGE == 55 and Spit.EVERY == 60 and Spit.SPEED == 34.0 and Spit.GRAVITY == 14.0, "Spit: 55, one a second, 34 m/s, gravity 14")
	check(Quill.HEALS == 35.0 and Quill.LASTS == 6.0 and Quill.WAIT == 4.0 and Quill.MISSED == 0.5, "Quill: 35 a second for 6 s, 4 s wait, half when it misses")
	check(Leap.WAIT == 10.0 and Fetch.REACH == 22.0 and Fetch.RADIUS == 6.0 and Fetch.MORE == 0.25 and Fetch.LASTS == 6.0 and Fetch.DAMAGE == 30, "Leap 10 s; Fetch 22 m, 6 m, 25% for 6 s, 30 damage")
	check(h.abilities[Kit.ULTIMATE].cost == 150 * 60, "and 150 s of charge")


func _spit() -> void:
	var p := healer()
	var foe := other(1, at(15))
	var near_by := other(1, at(15, 1.6))
	var mate := other(0, at(8))
	run(5)
	aim(p, foe.global_position + Vector3(0, 1.1, 0), p.hero.abilities[Kit.WEAPON])
	keys[p.id] = Command.FIRE
	var hits := []
	var before := foe.health
	for i in 150:
		run(1)
		if foe.health < before:
			hits.append([i, before - foe.health])
			before = foe.health
	check(hits.size() >= 2 and hits[0][1] == 55 and hits[1][0] - hits[0][0] == 60, "55 to the one it hits, one a second (%s)" % [hits])
	check(near_by.health == near_by.hero.health and mate.health == mate.hero.health, "nobody beside them, and it goes past a friend")
	check(hits and hits[0][0] in range(28, 42), "it takes its time over 15 m")
	aims[p.id] = foe.global_position + Vector3(0, 1.1, 0)
	acted.clear()
	keys[p.id] = 0
	run(70)
	for q: Player in [foe, near_by, mate]:
		Session._drop(q.id)
	aims[p.id] = at(40, 0, 1.68)
	tap(p, Command.FIRE)
	run(100)
	var end := said("mender_spit")
	check(end[-1].met == "wall" and flat(end[-1].at, p.global_position) < 24.0, "shot level it comes down before 24 m")


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _quill() -> void:
	var p := healer()
	var foe := other(1, at(6))
	var mate := other(0, at(14))
	hurt(mate, 300)
	hurt(p, 120)
	run(5)
	var was := mate.health
	var own := p.health
	throw(p, mate)
	run(40)
	check(foe.health == foe.hero.health and said("mender_quill").size() == 1 and said("mender_quill")[0].hit == [mate.id], "goes past an enemy into the friend")
	check(Quill.in_friends(p, tick).size() == 1 and Quill.in_friends(p, tick)[0].extra == mate.slot, "and everybody can see who has it")
	var from := mate.health
	hurt(mate, 1) # keeps their own healing off
	run(120)
	check(near(mate.health - from + 1, 70, 3), "35 a second (%d in 2 s)" % (mate.health - from + 1))
	check(was < from, "from the moment it is in")
	check(p.health > own, "he has some himself")
	hurt(mate, 1)
	run(240)
	check(Quill.in_friends(p, tick).is_empty(), "gone after 6 s")
	var left := p.kit.left[Kit.ALT]
	check(p.kit.phase[Kit.ALT] == Phase.READY, "and long ready again (%d)" % left)


func _missed() -> void:
	var p := healer()
	var mate := other(0, at(14))
	run(5)
	throw(p, mate)
	var hit := waits(p)
	run(60)
	aims[p.id] = at(14, 6.0, 1.0)
	tap(p, Command.ALT)
	var miss := waits(p)
	check(near(hit, 265, 4), "ready 4 s after one that sticks (%d)" % hit)
	check(near(miss, 145, 4), "2 s after one that does not (%d)" % miss)


func waits(p: Player) -> int:
	for i in 600:
		if p.kit.phase[Kit.ALT] == Phase.READY:
			return i
		run(1)
	return 600


func _again() -> void:
	var p := healer()
	var mate := other(0, at(10))
	var second := other(0, at(10, 4.0))
	run(5)
	throw(p, mate)
	waits(p)
	throw(p, second)
	run(30)
	check(Quill.in_friends(p, tick).size() == 2, "two friends can have one")
	waits(p)
	throw(p, second)
	run(30)
	var on := Quill.in_friends(p, tick)
	check(on.size() == 1 and on[0].extra == second.slot and on[0].gone - tick > 300, "a second in the same friend starts the time again")
	Session.server.damage(second, 5000)
	run(3)
	check(Quill.in_friends(p, tick).is_empty(), "dead: it is gone")


func _both() -> void:
	var p := healer()
	var q := healer(0, at(0, 2.0))
	var mate := other(0, at(12))
	hurt(mate, 300)
	run(5)
	throw(p, mate)
	throw(q, mate)
	run(40)
	hurt(mate, 1)
	var from := mate.health
	run(120)
	check(near(mate.health - from, 70, 3), "two of them do not add up (%d in 2 s)" % (mate.health - from))


## What the two screens are told while one heals the other, see abilities/healing.gd.
func _told() -> void:
	await _open_way()
	var h := healer()
	var f := other(0, at(6.0))
	run(3)
	var ear := Ear.new()
	var healing := preload("res://abilities/healing.gd").new()
	for i in 240:
		ear.at += 1
		if i < 180:
			healing.offer(f, 35.0, h)
			healing.offer(h, 35.0, h)
		healing.settle(ear)
	var given: Array = ear.said.filter(func(w: Array) -> bool: return w[2][2] > 0)
	var sum: int = given.reduce(func(so_far: int, w: Array) -> int: return so_far + w[2][2], 0)
	check(ear.said[0] == [1, "healed", [h.id, f.id, 0], [f.id]], "the healed one is told at once that it begins (%s)" % [ear.said[0]])
	check(given.size() in range(6, 8) and sum == 105, "then both are, twice a second, and it adds up: %d in %d words for 3 s of 35" % [sum, given.size()])
	check(given.all(func(w: Array) -> bool: return w[3] == [h.id, f.id]), "only the two of them, and nothing for what he gives himself")
	ear.said.clear()
	ear.room = 0.0
	for i in 60:
		ear.at += 1
		healing.offer(f, 35.0, h)
		healing.settle(ear)
	check(ear.said.is_empty(), "a friend in full health is told nothing")


func _leap() -> void:
	var p := healer(0, at(2))
	aims[p.id] = at(40, 0, 1.7)
	run(5)
	var from := p.global_position
	tap(p, Command.ABILITY_1)
	var high := 0.0
	var landed := -1
	var bound := -1
	var ticks := 0
	for i in 150:
		run(1)
		high = maxf(high, p.global_position.y - from.y)
		if bound < 0 and p.kit.memory[State.FLAGS] & State.IN_JUMP:
			bound = i
			check(near(flat(p.global_position, from), 3.3, 0.5), "over in %d ticks, %.1f m" % [i, flat(p.global_position, from)])
		elif bound >= 0 and p.grounded:
			landed = i
			break
	check(bound in range(20, 30), "0.4 s")
	check(near(flat(p.global_position, from), 12.6, 0.8) and near(high, 1.65, 0.2), "%.1f m in all, %.2f m high" % [flat(p.global_position, from), high])
	check(landed > 0 and p.kit.memory[State.FLAGS] & State.IN_JUMP == 0 and p.velocity.length() < 13.0, "down again after %d ticks" % landed)
	check(said("bound").size() == 1, "told once")
	run(5)
	tap(p, Command.ABILITY_1)
	check(p.kit.phase[Kit.ONE] == Phase.WAITING, "then it has to wait")


func _over_air() -> void:
	var p := healer(0, at(2))
	aims[p.id] = at(40, 0, 1.7)
	run(5)
	p.place(at(2, 0, 3.0), p.yaw)
	run(2)
	tap(p, Command.ABILITY_1)
	run(60)
	check(said("bound").size() == 1, "from the air the jump comes when they reach the ground")
	fresh()
	p = healer(0, at(2))
	aims[p.id] = at(40, 0, 1.7)
	p.place(at(2, 0, 14.0), p.yaw)
	run(2)
	tap(p, Command.ABILITY_1)
	run(63)
	check(said("bound").is_empty() and not p.grounded, "not after more than a second of falling")
	run(120)
	check(p.grounded and said("bound").is_empty(), "and none later")


func _held() -> void:
	var p := healer(0, at(2))
	run(5)
	p.kit.affect(Kit.HELD, 60)
	tap(p, Command.ABILITY_1)
	check(p.kit.phase[Kit.ONE] == Phase.READY and p.global_position.distance_to(at(2)) < 0.2, "not while held")


func send(p: Player, to: Vector3) -> void:
	full(p)
	aims[p.id] = to
	keys[p.id] |= Command.ULTIMATE
	run(3)
	keys[p.id] &= ~Command.ULTIMATE
	run(1)


func _fetch() -> void:
	var p := healer()
	var foe := other(1, at(16))
	var edge := other(1, at(16, 5.5))
	var out := other(1, at(16, 7.5))
	var mate := other(0, at(14))
	run(5)
	full(p)
	aims[p.id] = at(16)
	keys[p.id] |= Command.ULTIMATE
	run(30)
	check(p.kit.phase[Kit.ULTIMATE] == Phase.READY, "held, it only shows where")
	keys[p.id] &= ~Command.ULTIMATE
	run(29)
	check(said("fetch").is_empty(), "0.5 s before it leaves")
	run(3)
	check(said("fetch").size() == 1 and near(flat(said("fetch")[0].at, at(16)), 0, 0.4), "it is sent to where he looked")
	var t: RefCounted = p.things.of(p.slot, Kit.ULTIMATE, tick)
	check(near(flat(Fetch.start(t), p.global_position), 0, 0.6), "from where he stands")
	var started := tick
	while said("burst").is_empty() and tick < started + 300:
		run(1)
	check(near(tick - started, 78, 4), "12 m at 13 m/s and a jump of 0.4 s (%d ticks)" % (tick - started))
	run(1)
	var hit: Array = said("burst")[0].hit
	check(hit.has(foe.id) and hit.has(edge.id) and not hit.has(out.id) and not hit.has(mate.id), "enemies within 6 m")
	check(foe.health == foe.hero.health - 30 and mate.health == mate.hero.health, "30 damage")
	run(50)
	check(p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE, "still on its way back")
	run(14)
	check(p.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE and p.kit.memory[State.TRIP] == 0, "back a second later")


func _more() -> void:
	var p := healer()
	var foe := other(1, at(14))
	var clean := other(1, at(14, 9.0))
	var mate := other(0, at(3))
	run(5)
	send(p, at(14))
	while said("burst").is_empty():
		run(1)
	run(2)
	var was := foe.health
	Session.server.damage(foe, 100, mate.id)
	check(was - foe.health == 125, "a friend's 100 is 125 (%d)" % (was - foe.health))
	was = clean.health
	Session.server.damage(clean, 100, mate.id)
	check(was - clean.health == 100, "not to somebody who was not there")
	run(6 * 60 - 10)
	was = foe.health
	Session.server.damage(foe, 20, mate.id)
	check(was - foe.health == 25, "for 6 s")
	run(12)
	was = foe.health
	Session.server.damage(foe, 20, mate.id)
	check(was - foe.health == 20, "and then no longer")


func _alone() -> void:
	var p := healer()
	var mate := other(0, at(10))
	hurt(mate, 300)
	run(5)
	throw(p, mate)
	waits(p)
	send(p, at(18))
	run(40)
	check(State.away(p.kit) and p.kit.shown() & State.AWAY, "away, and everybody knows")
	acted.clear()
	keys[p.id] = Command.FIRE | Command.ALT | Command.ABILITY_1
	run(20)
	check(said("mender_spit_out").is_empty() and said("mender_quill_out").is_empty() and said("leap").is_empty(), "no spit, no quill, no leap without it")
	keys[p.id] = 0
	check(Quill.in_friends(p, tick).size() == 1, "quills in friends go on")
	Session.server.damage(p, 5000)
	run(1)
	while said("burst").is_empty() and tick % 100000 != 0:
		run(1)
	check(said("burst").size() == 1, "sent is sent, even if he dies")


func _walls() -> void:
	var p := healer()
	var behind := other(1, at(16))
	run(5)
	aims[p.id] = at(12)
	await wall(at(14), 8.0)
	send(p, at(12))
	run(160)
	check(said("burst").size() == 1 and said("burst")[0].hit.is_empty() and behind.health == behind.hero.health, "a wall stops its quills")
	fresh()
	p = healer()
	await wall(at(8), 12.0)
	run(3)
	send(p, at(16))
	run(3)
	var there: Vector3 = p.kit.spot
	check(p.kit.phase[Kit.ULTIMATE] == Phase.READY or there.distance_to(at(8)) < 1.5, "and it is not sent behind one")


func _stopped() -> void:
	var p := healer()
	run(5)
	send(p, at(12))
	run(5)
	p.kit.affect(Kit.SILENCE, 30)
	check(p.kit.phase[Kit.ULTIMATE] != Phase.WINDUP and near(p.kit.charge, p.hero.charge / 2.0, 200), "stunned while he sends it: half is lost")
	run(3)
	check(p.kit.memory[State.TRIP] == 0 and not State.away(p.kit), "and it stays with him")
	run(60)
	check(said("fetch").is_empty(), "for good")


func _shown() -> void:
	var p := healer()
	aims[p.id] = at(40, 0, 1.7)
	run(5)
	check(p.kit.shown() == 0, "nothing to see")
	tap(p, Command.ABILITY_1)
	run(30)
	check(p.kit.shown() == State.JUMPED, "in the jump")


func _ground() -> void:
	var spots := []
	for crew in 2:
		for s: Vector3 in MapData.base_spawns(crew):
			spots.append(s)
	var landed := 0
	var tried := 0
	for s: Vector3 in spots:
		for i in 4:
			fresh()
			map.doors_open = true
			var p := someone(0, s, MENDER, s + Vector3(0, 1.7, 0) + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 4.0) * 30.0)
			p.crew = 0 if s.x < 0.0 else 1
			run(5)
			tap(p, Command.ABILITY_1)
			run(150)
			tried += 1
			landed += int(p.alive and p.grounded)
	check(landed == tried, "on slopes he comes down on his feet (%d of %d)" % [landed, tried])


## `p` owns these points and nothing else.
func cards(p: Player, points: Dictionary) -> void:
	var mine := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var list := Cards.list("mender")
	for i in list.size():
		mine[i] = points.get(list[i].key, 0)
	p.kit.mods.own(Items.none(), mine)


## Ticks from pressing until a gob meets somebody `metres` off, aimed `across` metres beside their middle; -1 if it misses.
func gob(metres: float, across: float, points: Dictionary) -> int:
	fresh()
	var p := healer()
	cards(p, points)
	var foe := other(1, at(metres))
	run(5)
	aim(p, foe.global_position + side * across + Vector3(0, 1.1, 0), p.hero.abilities[Kit.WEAPON])
	keys[p.id] = Command.FIRE
	for i in 120:
		run(1)
		if foe.health < foe.hero.health:
			return i
	return -1


func _cards() -> void:
	var h: RefCounted = Heroes.all()[MENDER]
	check(Cards.list("mender").size() == 8 and Cards.legal("mender", Cards.ready_made("mender")), "eight cards and a set that may be played")
	var most := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for i in 3:
		most[i] = 4
	check(Cards.legal("mender", most), "three at four each")
	check(Shop.BUILDS.has("mender") and Shop.BUILDS["mender"].all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0), "a build of known items")
	var rules := Shop.new()
	rules.add(1, 0, true)
	rules.give(1, 100000.0)
	var bought: Array = Shop.BUILDS["mender"].filter(func(w: String) -> bool: return rules.buy(1, Items.find("plate" if w == "armour" else w)))
	check(bought.size() == Shop.BUILDS["mender"].size(), "every step of it can be bought (%d)" % bought.size())
	check(Binds.HEROES["mender"].size() == 3, "keys of his own")
	var rows := Page.rows(Link.find("mender"))
	check(rows.size() == 4 and rows.all(func(r: Dictionary) -> bool: return r.text != "" and not "{" in r.text and r.title in ["Spit", "Quill", "Leap", "Fetch"]),
			"four lines on his page, every number filled in")
	for r: Dictionary in rows:
		print("        %-6s %-4s %.0f s  %s" % [r.title, r.key, r.wait, r.text])
		check(ResourceLoader.exists("res://ui/icons/%s.png" % r.icon), "icon %s" % r.icon)
	for c: Dictionary in Cards.list("mender"):
		check(ResourceLoader.exists("res://ui/icons/%s.png" % c.icon), "card %s: %s" % [c.key, Cards.says(c, 4)])
	var info := Link.hero(Link.find("mender"))
	check(info.role == "support" and info.art != "" and ResourceLoader.exists("res://ui/art/icon-mender.webp"), "a support with a picture")

	await _open_way()
	var plain := gob(24.0, 0.0, {})
	var fast := gob(24.0, 0.0, {"quick_gob": 4})
	check(plain > 0 and fast > 0 and fast <= plain - 3, "Fast Spit: 24 m in %d ticks, not %d" % [fast, plain])
	var wide: float = Heroes.all()[Heroes.find("sunday")].body_radius + Spit.RADIUS + 0.04
	check(gob(10.0, wide, {}) < 0 and gob(10.0, wide, {"fat_gob": 4}) >= 0, "Fat Spit: meets what a plain one passes by 4 cm")

	fresh()
	var p := healer()
	cards(p, {"deep_quill": 4, "thick_sap": 4, "quick_quill": 4})
	var mate := other(0, at(14))
	hurt(mate, 250)
	run(5)
	throw(p, mate)
	run(30)
	var on := Quill.in_friends(p, tick)
	check(on.size() == 1 and on[0].gone - on[0].born == 432, "Deep Quill: in for 7.2 s")
	hurt(mate, 1)
	var from := mate.health
	run(120)
	check(near(mate.health - from, 78, 3), "Thick Sap: 39 a second (%d in 2 s)" % (mate.health - from))
	waits(p)
	throw(p, mate)
	var hit := waits(p)
	run(60)
	aims[p.id] = at(14, 6.0, 1.0)
	tap(p, Command.ALT)
	var miss := waits(p)
	check(near(hit, 205, 5) and near(miss, 115, 5), "Quick Quill: ready after %d ticks, %d after a miss" % [hit, miss])
	var fat := healer(0, at(0, 2.0))
	cards(fat, {"fat_gob": 4, "quick_gob": 4})
	var quill: RefCounted = fat.hero.abilities[Kit.ALT]
	check(quill.speed_of(fat) == 48.0 and quill.wider(fat) == 0.0, "the spit's cards leave quills as they are")

	fresh()
	p = healer(0, at(2))
	aims[p.id] = at(40, 0, 1.7)
	run(5)
	var far := []
	for points: Dictionary in [{}, {"strong_legs": 4, "quick_leap": 4}]:
		p.place(at(2, 0, 0.02), p.yaw)
		p.kit.reset()
		cards(p, points)
		run(10)
		tap(p, Command.ABILITY_1)
		if points:
			check(p.kit.mods.wait(p.hero.abilities[Kit.ONE]) == 504, "Quick Leap: 8.4 s")
		run(150)
		far.append(flat(p.global_position, at(2)))
	check(far[1] > far[0] + 0.8, "Strong Legs: %.1f m, not %.1f" % [far[1], far[0]])

	fresh()
	p = healer()
	cards(p, {"barbed": 4})
	var foe := other(1, at(14))
	run(5)
	send(p, at(14))
	while said("burst").is_empty():
		run(1)
	run(6 * 60 + 40)
	var was := foe.health
	Session.server.damage(foe, 20, p.id)
	check(was - foe.health == 25, "Barbed: still in after 6.7 s")
	run(30)
	was = foe.health
	Session.server.damage(foe, 20, p.id)
	check(was - foe.health == 20, "and out after 7")


## What his keys show on screen.
func keys_shown(p: Player) -> Dictionary:
	var out := {}
	for a: Dictionary in Link.abilities(p):
		out[a.title] = a
	return out


func _keys() -> void:
	await _open_way()
	var p := healer()
	var mate := other(0, at(14))
	run(5)
	var k := keys_shown(p)
	check(k.keys() == ["Spit", "Quill", "Leap", "Fetch"] and k.Spit.state == "ready" and k.Quill.state == "ready" and k.Leap.state == "ready", "in order, ready")
	aims[p.id] = at(14, 6.0, 1.0)
	tap(p, Command.ALT)
	for i in 120:
		run(1)
		if p.kit.phase[Kit.ALT] == Phase.WAITING and not p.kit.memory[State.FLAGS] & State.MISSED and said("mender_quill").size() == 1:
			break
	run(2)
	k = keys_shown(p)
	check(k.Quill.state == "wait" and k.Quill.left < 2.0 and k.Quill.left > 0.9 and near(k.Quill.fill, 1.0 - k.Quill.left / 4.0, 0.02),
			"after a miss it shows what is left: %.1f s, filled %.2f of 4 s" % [k.Quill.left, k.Quill.fill])
	waits(p)
	send(p, at(18))
	run(40)
	k = keys_shown(p)
	check(k.Spit.state == "blocked" and k.Quill.state == "blocked" and k.Leap.state == "blocked" and k.Fetch.state == "use",
			"while the creature is away the other three look unavailable (%s %s %s %s)" % [k.Spit.state, k.Quill.state, k.Leap.state, k.Fetch.state])
	run(200)
	k = keys_shown(p)
	check(k.Spit.state == "ready" and k.Quill.state == "ready" and k.Leap.state == "ready", "and come back with it")


## A server that only listens.
class Ear extends RefCounted:
	signal healed(info: Dictionary)
	var at := 0
	var room := 1000.0 # health the friend can still take
	var said := [] # [tick, kind, data, to]
	func now() -> int:
		return at
	func heal(_p: Node, amount: float) -> float:
		var got := minf(room, amount)
		room -= got
		return got
	func tell(kind: String, data: Array, to: Array = []) -> void:
		said.append([at, kind, data, to])
