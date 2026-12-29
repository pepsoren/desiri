extends Node3D
## Merjensy's rules on the real map, one server and no network, ticked by hand. Each check states a number
## or a rule from HEROES.md, work/kits/BUILD.md or the notes in heroes/ and abilities/.
##   tests/abilities/merjensy.sh            everything
##   tests/abilities/merjensy.sh throw      one part

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Ability := preload("res://abilities/ability.gd")
const Things := preload("res://abilities/things.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const MAP := preload("res://map/map.tscn")
const Phase := Ability.Phase

const YARD := Vector3(-62, 0, 0) # open floor between a base and the arcade
const GUNNER := 0

var SUNDAY := 0
var M := 0 # Merjensy's index

var game: Game
var map: Node3D
var tick := 1000
var failed := 0
var passed := 0
var keys := {} # id -> buttons held
var aims := {} # id -> point looked at
var acted: Array = []
var judged: Array = []
var healed: Array = []


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func near(a: float, b: float, by: float) -> bool:
	return absf(a - b) <= by


func _ready() -> void:
	SUNDAY = Heroes.find("sunday")
	M = Heroes.find("merjensy")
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
	var parts := ["numbers", "beam", "throw", "rack", "break", "light", "heal", "feed", "reveal", "overload",
			"ultimate", "bell", "sunday", "charge", "mirror", "cart", "closed", "state"]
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

func fresh() -> void:
	for id: int in Session.players.keys():
		Session._drop(id)
	Session.things.all.clear()
	Session.reveals.clear()
	keys = {}
	aims = {}
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	Session.server._now = tick
	Session.server.acted.connect(func(i: Dictionary) -> void: acted.append(i))
	Session.server.judged.connect(func(i: Dictionary) -> void: judged.append(i))
	Session.server.healed.connect(func(i: Dictionary) -> void: healed.append(i))
	acted.clear()
	judged.clear()
	healed.clear()


func run(ticks: int, with_game := false) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		if with_game:
			game.tick(tick)


func someone(crew: int, at: Vector3, hero := GUNNER, look := Vector3.INF) -> Player:
	var p := Session.add_bot(_brain, crew)
	Session.set_hero(p, hero)
	p.place(at + Vector3(0, 0.02, 0), 0)
	p.safe_until = 0
	p.from_room = false
	keys[p.id] = 0
	aims[p.id] = look if look != Vector3.INF else at + Vector3(0, 1.62, -10)
	return p


func merjensy(crew: int, at: Vector3) -> Player:
	return someone(crew, at, M)


func _brain(p: Player, c: Command) -> void:
	c.buttons = keys.get(p.id, 0)
	c.aim_at(p.eye(), aims.get(p.id, p.eye() + Vector3.FORWARD))


## Presses for one tick.
func tap(p: Player, button: int) -> void:
	keys[p.id] |= button
	run(1)
	keys[p.id] &= ~button
	run(1)


func move(p: Player, to: Vector3) -> void:
	p.place(to + Vector3(0, 0.02, 0), 0)
	run(1)


func ability(p: Player, slot: int) -> RefCounted:
	return p.hero.abilities[slot]


func lamps(p: Player) -> Array:
	return ability(p, Kit.TWO).lamps(Session.things, p, tick)


## Every lamp of hers that is anywhere in the world, lit or not.
func things_of(p: Player) -> Array:
	return Session.things.all.filter(func(t: Things.Thing) -> bool: return t.owner == p.slot and t.slot == Kit.TWO and tick < t.gone and t.ability is Lamp)


## Throws a lamp at `spot` and waits for it to light and the key to be ready. Null if none was thrown.
func throw(m: Player, spot: Vector3) -> Things.Thing:
	aims[m.id] = spot
	var before := acted.size()
	again(m)
	tap(m, Command.ABILITY_2)
	run(34)
	again(m)
	for a: Dictionary in acted.slice(before):
		if a.ability == "lamp":
			for t: Things.Thing in Session.things.all:
				if t.id == a.thing and tick < t.gone:
					return t
	return null


## Her next throw need not wait.
func again(m: Player) -> void:
	if m.kit.phase[Kit.TWO] == Kit.Phase.WAITING:
		m.kit.phase[Kit.TWO] = Kit.Phase.READY
		m.kit.left[Kit.TWO] = 0


## A lit lamp standing exactly at `at`, however far off.
func plant(m: Player, at: Vector3) -> Things.Thing:
	var t := throw(m, m.global_position + Vector3(0, 0, -3))
	if not t:
		print("  (no throw for ", at, ": refused ", m.kit.refused, " rack ", rack(m), " phase ", m.kit.phase, " alive ", m.alive, " at ", m.global_position, " lamps ", things_of(m).size(), ")")
	t.pos = at
	return t


func hurt(p: Player, amount: int) -> void:
	Session.server.damage(p, amount)


func full(p: Player) -> void:
	p.kit.charge = p.hero.charge


func rack(m: Player) -> int:
	return Lamp.count(m.kit, Lamp.RACK)


func said(what: String) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what)


func shows(viewer: Player, target: Player) -> bool:
	return Session.reveals.shows(viewer.crew, target.slot)


## A bell of Sunday's standing at `at` for four seconds.
func bell(owner: Player, at: Vector3) -> Things.Thing:
	return Session.things.add(owner, Kit.TWO, at, tick, tick + 1, tick + 241, 300)


func fits(at: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.5
	body.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	query.transform.origin = at + Vector3(0, 0.95, 0)
	return not get_world_3d().direct_space_state.intersect_shape(query, 1)


## [lamp spot, person spot] on the ground with a wall between, `metres` apart.
func walled(metres: float) -> Array:
	for i in 4000:
		var a := Vector3(-60 + (i % 80) * 0.5, 0, -20 + (i / 80) * 0.8)
		for turn in 8:
			var b := a + Vector3(metres, 0, 0).rotated(Vector3.UP, turn * TAU / 8)
			if fits(a) and fits(b) and MapData.segment_blocked(a + Vector3(0, Lamp.EYE, 0), b + Vector3(0, Lamp.CHEST, 0)) \
					and Ground.ray(get_world_3d().direct_space_state, a + Vector3(0, 1, 0), a + Vector3(0, -1, 0)) \
					and Ground.ray(get_world_3d().direct_space_state, b + Vector3(0, 1, 0), b + Vector3(0, -1, 0)):
				return [a, b]
	return []


# ---- numbers

func _numbers() -> void:
	var m := merjensy(0, YARD)
	var h := m.hero
	check(h.key == "merjensy" and h.title == "MERJENSY" and h.health == 200 and m.health == 200, "Merjensy, 200 health")
	check(h.charge == 9000, "150 s of charge")
	var beam := ability(m, Kit.WEAPON)
	var overload := ability(m, Kit.ONE)
	var lamp := ability(m, Kit.TWO)
	var light := ability(m, Kit.ULTIMATE)
	check(beam.reach == 18.0 and beam.feed_reach == 30.0 and beam.damage == 8, "beam: 18 m, feeds within 30 m, 8 a hit")
	check(lamp.reach == 12.0 and lamp.health == 75 and lamp.rebuild == 360 and lamp.light == 4.0 and Lamp.COUNT == 3, "lamps: three, 12 m, 75 health, 6 s, 4 m")
	check(lamp.heal == 25.0 and lamp.fed_heal == 60.0 and lamp.big_heal == 45.0 and lamp.big_light == 6.0, "25 a second, 60 fed, 45 at 6 m under Every light")
	check(overload.windup == 48 and overload.wait == 600 and overload.reach == 30.0 and overload.aim_deg == 5.0 and overload.burst == 4.0 and overload.damage == 90, "Overload: 0.8 s, 10 s, 30 m, 5 degrees, 4 m, 90")
	check(light.windup == 90 and light.active == 480 and light.sight == 18.0 and light.cost == 9000, "Every light: 1.5 s, 8 s, 18 m")
	check(m.kit.shown() & 15 == 3, "everyone sees three lamps on her rack")


# ---- the beam

func _beam() -> void:
	var m := merjensy(0, YARD)
	var e := someone(1, YARD + Vector3(0, 0, -6))
	var friend := someone(0, YARD + Vector3(3, 0, -3))
	run(3)
	aims[m.id] = e.center()
	keys[m.id] = Command.FIRE
	var at: Array = []
	var was := 200
	for i in 61:
		run(1)
		if e.health < was:
			was = e.health
			at.append(i)
	check(at.size() == 11 and at[0] <= 1, "it starts at once: %d hits in the first second" % at.size())
	var steady := true
	for i in at.size() - 1:
		steady = steady and at[i + 1] - at[i] == 6
	check(steady and e.health == 200 - 8 * at.size(), "one every 0.1 s, 8 each, no spread, no reload (%d health)" % e.health)
	keys[m.id] = 0
	was = e.health
	run(20)
	check(e.health == was, "nothing once the button is up")
	aims[m.id] = friend.center()
	keys[m.id] = Command.FIRE
	run(30)
	check(friend.health == 200, "a friend is not hurt")
	keys[m.id] = 0
	# reach, measured to the body
	for case: Array in [[17.9, true], [18.1, false]]:
		fresh()
		m = merjensy(0, YARD + Vector3(0, 0, 9))
		e = someone(1, YARD + Vector3(0, 0, 9 - case[0]))
		run(3)
		check(not MapData.segment_blocked(m.eye(), e.center()), "(a clear line, %.1f m)" % case[0])
		aims[m.id] = e.global_position + Vector3(0, 1.62, 0)
		keys[m.id] = Command.FIRE
		run(20)
		check((e.health < 200) == case[1], "%.1f m to their middle: %s" % [case[0], "hit" if case[1] else "out of reach"])
		keys[m.id] = 0
	fresh()
	var spots := walled(5.0)
	m = merjensy(0, spots[0])
	e = someone(1, spots[1])
	run(3)
	aims[m.id] = e.center()
	keys[m.id] = Command.FIRE
	run(30)
	check(e.health == 200, "not through a wall")


# ---- throwing

func _throw() -> void:
	var m := merjensy(0, YARD)
	run(3)
	var spot := YARD + Vector3(0, 0, -9)
	aims[m.id] = spot
	tap(m, Command.ABILITY_2)
	var t: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	check(t != null and t.pos.distance_to(spot) < 0.15, "it lands where it was aimed (%s)" % [t.pos if t else "nothing"])
	check(t != null and t.lands - tick in [28, 29, 30] and not t.stands(tick), "half a second in the air")
	check(rack(m) == 2 and m.kit.shown() & 15 == 2, "the rack counts two at once")
	run(30)
	check(t.stands(tick) and lamps(m).size() == 1, "then it is lit")
	# as far as 12 m
	t = throw(m, YARD + Vector3(0, 0, -22))
	var flat := Vector2(t.pos.x - m.global_position.x, t.pos.z - m.global_position.z).length()
	check(flat <= 12.6 and flat > 11.0 and t.pos.y < 0.05, "aimed 22 m off it goes 12 m and drops to the floor (%.1f m)" % flat)
	# into the sky: still comes down
	aims[m.id] = m.eye() + Vector3(0, 10, -1)
	again(m)
	tap(m, Command.ABILITY_2)
	run(34)
	t = Session.things.of(m.slot, Kit.TWO, tick)
	check(t != null and Lamp.is_floor(t.pos.y), "thrown up in the air it comes down on the floor (y %.2f)" % (t.pos.y if t else -1.0))
	# 4 s between throws, with the key held, and as long before it moves one
	fresh()
	m = merjensy(0, YARD)
	run(3)
	aims[m.id] = YARD + Vector3(0, 0, -6)
	keys[m.id] = Command.ABILITY_2
	run(800)
	keys[m.id] = 0
	var times: Array = said("lamp").map(func(a: Dictionary) -> int: return a.tick)
	check(times.size() == 4 and range(3).all(func(i: int) -> bool: return times[i + 1] - times[i] in [240, 241]), "4 s between throws, also to move one %s" % [times])
	# off a wall, off a ramp, on the roof and on the point
	var space := get_world_3d().direct_space_state
	var eye := Vector3(-57.5, 1.62, 18) # nothing stands at the foot of the wall there
	var wall := Ground.ray(space, eye, Vector3(-57.5, 3.0, 30))
	var at := Lamp.landing(space, eye, (Vector3(-57.5, 3.0, 30) - eye).normalized(), 12.0)
	check(wall and wall.position.y > 1.5 and at != Vector3.INF and absf(at.y) < 0.05 and at.z < wall.position.z and at.z > wall.position.z - 0.8, "off a wall it drops to the floor below (wall at %s, lamp at %s)" % [wall.get("position"), at])
	eye = Vector3(-40, 1.62, 2)
	at = Lamp.landing(space, eye, (Vector3(-40, 1.4, 10.8) - eye).normalized(), 12.0)
	check(at != Vector3.INF and Lamp.is_floor(at.y) and at.z < 7.6, "off a ramp it slides to the floor below (%s)" % [at])
	eye = Vector3(-40, MapData.ROOFTOP_H + 1.62, 20)
	at = Lamp.landing(space, eye, Vector3(0.6, -0.45, 0).normalized(), 12.0)
	check(at != Vector3.INF and near(at.y, MapData.ROOFTOP_H, 0.05), "it stays on a rooftop (%s)" % [at])
	eye = Vector3(-12, 1.62, 0)
	at = Lamp.landing(space, eye, (Vector3(-3, MapData.POINT_H, 0) - eye).normalized(), 12.0)
	check(at != Vector3.INF and near(at.y, MapData.POINT_H, 0.05), "and on the point (%s)" % [at])
	# never on top of anything else
	var odd := []
	var found := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var points := MapData.waypoints()
	for i in 3000:
		var from: Vector3 = points[rng.randi_range(0, points.size() - 1)] + Vector3(0, 1.72, 0)
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-1.2, 0.5)).rotated(Vector3.UP, rng.randf() * TAU)
		var where := Lamp.landing(space, from, way, 12.0)
		if where == Vector3.INF:
			continue
		found += 1
		if not Lamp.is_floor(where.y) or Lamp.closed(where) or Vector2(where.x - from.x, where.z - from.z).length() > 12.7 \
				or not Ground.ray(space, where + Vector3(0, 0.2, 0), where + Vector3(0, -0.2, 0)):
			odd.append([from, where])
	check(found > 1800 and odd.is_empty(), "%d of 3000 throws land, all on a flat floor, in reach and never in a shut room %s" % [found, odd.slice(0, 3)])
	# dead or silenced, nothing
	fresh()
	m = merjensy(0, YARD)
	run(3)
	m.kit.affect(Kit.SILENCE, 90)
	throw(m, YARD + Vector3(0, 0, -6))
	check(things_of(m).is_empty() and rack(m) == 3, "a silenced Merjensy throws nothing")


# ---- the rack

func _rack() -> void:
	var m := merjensy(0, YARD)
	run(3)
	var a := throw(m, YARD + Vector3(-4, 0, -7))
	var b := throw(m, YARD + Vector3(0, 0, -8))
	var c := throw(m, YARD + Vector3(4, 0, -7))
	check(a and b and c and rack(m) == 0 and lamps(m).size() == 3 and m.kit.shown() & 15 == 0, "all three out, an empty rack")
	var spot := YARD + Vector3(0, 0, 6)
	var d := throw(m, spot)
	check(d != null and d.pos.distance_to(spot) < 0.15 and said("lamp")[-1].moved, "with an empty rack E still throws")
	check(a.gone <= tick and b.gone > tick and c.gone > tick and lamps(m).size() == 3, "it was the oldest that moved, and there are still three")
	var e := throw(m, YARD + Vector3(3, 0, 6))
	check(e and b.gone <= tick and c.gone > tick, "then the next oldest")
	# walking over one's own
	var t: Things.Thing = lamps(m)[0]
	var friend := someone(0, t.pos + Vector3(0, 0, 3))
	aims[friend.id] = t.pos + Vector3(0, 1.62, -4)
	keys[friend.id] = Command.FORWARD
	run(40)
	keys[friend.id] = 0
	check(t.gone > tick and rack(m) == 0, "a friend walking over it changes nothing")
	m.place(t.pos + Vector3(0, 0.02, 2.5), 0)
	aims[m.id] = t.pos + Vector3(0, 1.62, -6)
	keys[m.id] = Command.FORWARD
	var picked := -1
	for i in 60:
		run(1)
		if rack(m) == 1:
			picked = i
			break
	var far := Vector2(m.global_position.x - t.pos.x, m.global_position.z - t.pos.z).length()
	keys[m.id] = 0
	run(3)
	check(picked > 0 and far < 0.75 and t.gone <= tick, "walking over her own picks it up at once (%.2f m off)" % far)
	check(rack(m) == 1 and lamps(m).size() == 2, "it is on the rack, ready, not rebuilding")
	# standing on one is not walking over it
	var u := throw(m, m.global_position + Vector3(0, 0, -5))
	u.pos = m.global_position
	run(20)
	check(u.gone > tick, "standing where one comes down does not take it")


# ---- breaking

func _break() -> void:
	var m := merjensy(0, YARD + Vector3(-6, 0, 4))
	var e := someone(1, YARD + Vector3(0, 0, 0))
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	aims[e.id] = t.pos + Vector3(0, 0.35, 0)
	keys[e.id] = Command.FIRE
	var shots := 0
	var was := t.health
	for i in 80:
		run(1)
		if t.health < was:
			shots += 1
			was = t.health
		if t.health == 0:
			break
	keys[e.id] = 0
	check(shots == 4 and t.health == 0, "75 health: four shots of 20 break it (%d)" % shots)
	check(judged.any(func(j: Dictionary) -> bool: return j.stopped == "thing"), "the server says the shot ended at it")
	run(14)
	check(things_of(m).is_empty() and rack(m) == 2 and Lamp.count(m.kit, Lamp.REBUILD) == 1, "it is gone and one is being rebuilt")
	run(342)
	check(rack(m) == 2, "still not after 5.9 s")
	run(8)
	check(rack(m) == 3 and Lamp.count(m.kit, Lamp.REBUILD) == 0, "back on the rack 6 s after it broke")
	# a lamp is in nobody's way, and her own crew cannot shoot it
	fresh()
	m = merjensy(0, YARD)
	var friend := someone(0, YARD + Vector3(3, 0, 4))
	run(3)
	t = throw(m, YARD + Vector3(0, 0, -5))
	aims[friend.id] = t.pos + Vector3(0, 0.35, 0)
	keys[friend.id] = Command.FIRE
	run(40)
	keys[friend.id] = 0
	check(t.health == 75, "her crew cannot break it")
	aims[friend.id] = t.pos + Vector3(0, 1.62, -8)
	friend.place(t.pos + Vector3(0, 0.02, 4), 0)
	keys[friend.id] = Command.FORWARD
	run(70)
	keys[friend.id] = 0
	check(friend.global_position.z < t.pos.z - 2.0 and near(friend.global_position.x, t.pos.x, 0.05), "people walk straight through where it stands")
	# she dies
	fresh()
	m = merjensy(0, YARD)
	run(3)
	throw(m, YARD + Vector3(-3, 0, -6))
	throw(m, YARD + Vector3(3, 0, -6))
	check(things_of(m).size() == 2, "(two out)")
	hurt(m, 999)
	run(3)
	check(things_of(m).is_empty() and rack(m) == 3, "all her lamps go out when she dies, and she has all three again")


# ---- the light

func _light() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD)
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	for case: Array in [[3.8, true], [4.2, false]]:
		friend.place(t.pos + Vector3(case[0], 0.02, 0), 0)
		hurt(friend, 60)
		var had := friend.health
		run(60)
		check((friend.health > had) == case[1], "%.1f m from the lamp: %s" % [case[0], "healed" if case[1] else "not"])
		run(1)
	# above and below
	check(Lamp.reaches(get_world_3d().direct_space_state, Session.things, t.pos, 4.0, t.pos + Vector3(1, 2.0, 0), tick), "a jumping friend is still in it")
	check(not Lamp.reaches(get_world_3d().direct_space_state, Session.things, t.pos, 4.0, t.pos + Vector3(1, 3.0, 0), tick), "one a floor up is not")
	# a wall between lamp and chest
	var spots := walled(3.0)
	check(spots.size() == 2, "(a wall with room on both sides)")
	t.pos = spots[0]
	friend.place(spots[1] + Vector3(0, 0.02, 0), 0)
	hurt(friend, 50)
	var was := friend.health
	var e := someone(1, spots[1])
	run(60)
	check(friend.health == was and not shows(m, e), "behind a wall, 3 m off: no healing and no outline")
	t.pos = spots[1]
	run(30)
	check(friend.health > was and shows(m, e), "on the same side: both")


# ---- healing

func _heal() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD)
	run(3)
	var t := plant(m, YARD + Vector3(1, 0, 0))
	hurt(friend, 150)
	var had := friend.health
	healed.clear()
	run(120)
	check(friend.health - had in [50, 51], "25 a second (%d in 2 s)" % (friend.health - had))
	check(healed.size() == 120 and healed[0].healer == m.id and healed[0].target == friend.id, "every tick, decided by the server")
	# two lamps on one person: only the strongest counts
	plant(m, YARD + Vector3(-1, 0, 0))
	hurt(friend, 80)
	had = friend.health
	run(120)
	check(friend.health - had == 50, "two lamps still give 25 a second (%d in 2 s)" % (friend.health - had))
	# herself: half
	m.place(t.pos + Vector3(0, 0.02, 1.5), 0)
	hurt(m, 150)
	had = m.health
	run(120)
	check(m.health - had == 25, "she heals half: 12.5 a second (%d in 2 s)" % (m.health - had))
	# no more than full
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	friend = someone(0, YARD)
	run(3)
	plant(m, YARD + Vector3(1, 0, 0))
	hurt(friend, 5)
	run(60)
	check(friend.health == 200, "nobody goes over full")
	# the other crew is not healed
	var e := someone(1, YARD + Vector3(2, 0, 0))
	hurt(e, 50)
	run(60)
	check(e.health == 150, "nor is the other crew healed at all")


# ---- feeding

func _feed() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD + Vector3(1.5, 0, -6))
	var e := someone(1, YARD + Vector3(0, 0, -9)) # behind the lamp
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	hurt(friend, 150)
	run(2)
	var had := friend.health
	keys[m.id] = Command.FIRE
	run(2)
	had = friend.health
	run(60)
	check(friend.health - had == 60, "held on the lamp it gives 60 a second (%d)" % (friend.health - had))
	check(t.extra & Lamp.FED != 0, "and everyone can see the lamp is fed")
	check(e.health == 200 and t.health == 75, "no damage meanwhile, to them or the lamp")
	keys[m.id] = 0
	run(8)
	had = friend.health
	run(60)
	check(friend.health - had == 25 and t.extra & Lamp.FED == 0, "back to 25 as soon as she lets go")
	# one lamp at a time
	var other := plant(m, YARD + Vector3(-8, 0, -6))
	var second := someone(0, YARD + Vector3(-8, 0, -4.5))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	hurt(friend, 100)
	hurt(second, 150)
	keys[m.id] = Command.FIRE
	run(2)
	had = friend.health
	var had2 := second.health
	run(60)
	check(friend.health - had == 60 and second.health - had2 == 25 and other.extra & Lamp.FED == 0, "only the lamp it is on (%d and %d)" % [friend.health - had, second.health - had2])
	keys[m.id] = 0
	# an enemy in front of the lamp takes the beam
	e.place(YARD + Vector3(0, 0.02, 1.0), 0)
	run(8)
	keys[m.id] = Command.FIRE
	run(30)
	check(e.health < 200 and t.extra & Lamp.FED == 0, "somebody standing in the way is hit instead")
	# 30 m and in sight
	for case: Array in [[29.0, true], [31.0, false]]:
		fresh()
		m = merjensy(0, YARD + Vector3(0, 0, 11))
		run(3)
		t = plant(m, YARD + Vector3(0, 0, 11 - case[0]))
		check(not MapData.segment_blocked(m.eye(), t.pos + Vector3(0, 0.35, 0)), "(clear line, %.0f m)" % case[0])
		aims[m.id] = t.pos + Vector3(0, 0.35, 0)
		keys[m.id] = Command.FIRE
		run(20)
		check((t.extra & Lamp.FED != 0) == case[1], "%.0f m: %s" % [case[0], "fed" if case[1] else "too far"])
		keys[m.id] = 0
	fresh()
	var spots := walled(5.0)
	m = merjensy(0, spots[0])
	run(3)
	t = plant(m, spots[1])
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	keys[m.id] = Command.FIRE
	run(20)
	check(t.extra & Lamp.FED == 0, "not through a wall")


# ---- outlines

func _reveal() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD + Vector3(-1, 0, -6))
	var third := someone(0, YARD + Vector3(9, 0, 9))
	var e := someone(1, YARD + Vector3(1, 0, -6))
	var out := someone(1, YARD + Vector3(9, 0, -6))
	var mate := someone(1, YARD + Vector3(12, 0, 9))
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	run(2)
	check(shows(m, e) and Session.reveals.shows(friend.crew, e.slot), "an enemy in the light is outlined to her crew")
	check(not shows(m, out), "one outside it is not")
	check(not shows(m, friend) and not Session.reveals.shows(1, friend.slot), "nobody's friends are outlined")
	var R = Session.reveals
	var mine: PackedByteArray = R.packet(third.crew, third.slot, tick)
	var seen: PackedByteArray = R.packet(e.crew, e.slot, tick)
	var other: PackedByteArray = R.packet(mate.crew, mate.slot, tick)
	check(mine[0] == 1 and mine[1] == R.OUTLINE and mine[2] == e.slot, "her whole crew is sent who, and only that %s" % [mine])
	check(seen[0] == 1 and seen[1] == R.SEEN and seen[2] == R.OUTLINE, "the one seen is told that they are, and nothing else %s" % [seen])
	check(other[0] == 0, "their crew mates are sent nothing")
	var at := e.global_position
	e.place(YARD + Vector3(9, 0.02, 0), 0)
	run(1)
	var still := 0
	while shows(m, e) and still < 90:
		run(1)
		still += 1
	check(near(still / 60.0, 0.5, 0.05), "after leaving it lasts 0.5 s more (%.2f s)" % (still / 60.0))
	e.place(at, 0)
	run(2)
	hurt(e, 999)
	run(40)
	check(not shows(m, e) and R.packet(0, third.slot, tick)[0] == 0, "and after a death or a while, nothing is sent")
	t.health = 0
	out.place(t.pos + Vector3(1, 0.02, 0), 0)
	run(3)
	check(not shows(m, out), "a broken lamp shows nobody")


# ---- Overload

func _overload() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD + Vector3(0, 0, -4))
	var close := someone(1, YARD + Vector3(3.5, 0, -6))
	var far := someone(1, YARD + Vector3(-4.6, 0, -6))
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	acted.clear()
	tap(m, Command.ABILITY_1)
	check(m.kit.phase[Kit.ONE] == Phase.WINDUP and t.extra & Lamp.FLICKER != 0, "Q: the lamp flickers, for all to see")
	check(t.ability.thing_danger(t) == 4.0, "(and says how far off is safe)")
	run(44)
	check(close.health == 200 and said("burst").is_empty(), "0.8 s of warning")
	run(3)
	check(said("burst").size() == 1 and not said("burst")[0].defused, "then it bursts")
	check(close.health == 110, "90 damage at 3.5 m")
	check(far.health == 200, "nothing at 4.6 m")
	check(friend.health == 200 and m.health == 200, "nothing to her own crew or herself")
	run(16)
	check(things_of(m).is_empty() and Lamp.count(m.kit, Lamp.REBUILD) == 1, "the lamp is lost")
	var waited := 0
	while m.kit.phase[Kit.ONE] != Phase.READY and waited < 900:
		run(1)
		waited += 1
	check(near((waited + 19) / 60.0, 10.0, 0.1), "10 s wait (%.2f s)" % ((waited + 19) / 60.0))
	# the lamp nearest the crosshair, within 5 degrees
	for case: Array in [[4.0, true], [6.0, false]]:
		fresh()
		m = merjensy(0, YARD)
		run(3)
		t = plant(m, YARD + Vector3(0, 0, -10))
		var to: Vector3 = t.pos + Vector3(0, 0.35, 0) - m.eye()
		aims[m.id] = m.eye() + to.rotated(Vector3.UP, deg_to_rad(case[0]))
		tap(m, Command.ABILITY_1)
		check((m.kit.phase[Kit.ONE] == Phase.WINDUP) == case[1], "%.0f degrees off: %s" % [case[0], "taken" if case[1] else "nothing, and nothing lost"])
	check(m.kit.phase[Kit.ONE] == Phase.READY, "(Q is still ready)")
	fresh()
	m = merjensy(0, YARD)
	run(3)
	var left := plant(m, YARD + Vector3(-0.5, 0, -10))
	var right := plant(m, YARD + Vector3(0.5, 0, -10))
	aims[m.id] = right.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	check(right.extra & Lamp.FLICKER != 0 and left.extra & Lamp.FLICKER == 0, "of two, the one nearest the crosshair")
	# 30 m and in sight
	for case: Array in [[29.0, true], [31.0, false]]:
		fresh()
		m = merjensy(0, YARD + Vector3(0, 0, 11))
		run(3)
		t = plant(m, YARD + Vector3(0, 0, 11 - case[0]))
		aims[m.id] = t.pos + Vector3(0, 0.35, 0)
		tap(m, Command.ABILITY_1)
		check((m.kit.phase[Kit.ONE] == Phase.WINDUP) == case[1], "%.0f m: %s" % [case[0], "taken" if case[1] else "too far"])
	fresh()
	var spots := walled(5.0)
	m = merjensy(0, spots[0])
	run(3)
	t = plant(m, spots[1])
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	check(m.kit.phase[Kit.ONE] == Phase.READY, "a lamp behind a wall cannot be chosen")
	# a clear line from the lamp to the target
	fresh()
	spots = walled(3.0)
	m = merjensy(0, spots[0] + Vector3(0, 0, 0))
	run(3)
	t = plant(m, spots[0])
	var hidden := someone(1, spots[1])
	m.place(t.pos + Vector3(0, 0.02, 0), 0)
	aims[m.id] = t.pos + Vector3(0.01, 0.35, 0)
	tap(m, Command.ABILITY_1)
	run(52)
	check(said("burst").size() == 1 and hidden.health == 200, "a wall between lamp and enemy saves them")
	# defused
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	var shooter := someone(1, YARD + Vector3(-3.5, 0, 1), GUNNER)
	var victim := someone(1, YARD + Vector3(0, 0, -8))
	run(3)
	t = plant(m, YARD + Vector3(0, 0, -6))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	aims[shooter.id] = t.pos + Vector3(0, 0.35, 0)
	acted.clear()
	tap(m, Command.ABILITY_1)
	keys[shooter.id] = Command.FIRE
	run(60)
	check(t.health == 0 and said("burst").size() == 1 and said("burst")[0].defused and victim.health == 200, "shot to pieces while it flickers: no burst")
	check(m.kit.phase[Kit.ONE] == Phase.WAITING, "and Q waits as if it had gone off")
	# what else it hurts: their things, not ours
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	var theirs := merjensy(1, YARD + Vector3(-7, 0, 9))
	run(3)
	t = plant(m, YARD + Vector3(0, 0, -6))
	var ours := plant(m, YARD + Vector3(2, 0, -6))
	var foe := plant(theirs, YARD + Vector3(-2, 0, -6))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	run(52)
	check(foe.health == 0 and ours.health == 75, "an enemy lamp in the burst breaks, her other lamp does not")
	# Toll
	fresh()
	m = merjensy(0, YARD)
	var s := someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	var near_one := someone(1, YARD + Vector3(1, 0, -6))
	run(3)
	t = plant(m, YARD + Vector3(0, 0, -6))
	full(s)
	tap(s, Command.ULTIMATE)
	run(70)
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	run(30)
	check(m.kit.phase[Kit.ONE] == Phase.WAITING and t.health == 75 and near_one.health == 200, "Toll stops an Overload that is winding up")
	run(30)
	check(t.extra & Lamp.FLICKER == 0, "the lamp stops flickering")
	waited = 0
	while m.kit.phase[Kit.ONE] != Phase.READY and waited < 900:
		run(1)
		waited += 1
	check(waited > 450, "and Q then waits its normal time")


# ---- Every light

func _ultimate() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var friend := someone(0, YARD)
	run(3)
	var t := plant(m, YARD + Vector3(5, 0, 0))
	hurt(friend, 150)
	var had := friend.health
	run(30)
	check(friend.health == had, "(5 m from a lamp: not healed)")
	full(m)
	acted.clear()
	tap(m, Command.ULTIMATE)
	run(60)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and friend.health == had, "1.5 s of wind-up")
	run(35)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE and m.kit.charge < 20 and m.kit.shown() & 16 != 0, "then it is on, and everyone can tell")
	check(t.extra & Lamp.BIG != 0, "(the lamps say so)")
	had = friend.health
	run(60)
	check(friend.health - had == 45, "lamps reach 6 m and give 45 a second (%d)" % (friend.health - had))
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	keys[m.id] = Command.FIRE
	run(3)
	hurt(friend, 5) # so that natural healing does not come into it
	had = friend.health
	run(60)
	check(friend.health - had == 60, "feeding still raises one to 60 (%d)" % (friend.health - had))
	keys[m.id] = 0
	var on := 0
	while m.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE and on < 900:
		run(1)
		on += 1
	check(near((on + 2 + 60 + 63) / 60.0, 8.0, 0.1), "for 8 s (%.2f s)" % ((on + 2 + 60 + 63) / 60.0))
	run(2)
	check(t.extra & Lamp.BIG == 0, "then lamps are as they were")
	# seen through walls near lamps and near her
	fresh()
	var spots := walled(5.0)
	m = merjensy(0, spots[0])
	var by_her := someone(1, spots[1])
	run(3)
	full(m)
	tap(m, Command.ULTIMATE)
	run(60)
	check(not shows(m, by_her), "(not yet, during the wind-up)")
	run(35)
	check(shows(m, by_her) and MapData.segment_blocked(m.eye(), by_her.center()), "enemies near her show through a wall")
	for case: Array in [[17.5, true], [18.5, false]]:
		fresh()
		m = merjensy(0, YARD + Vector3(0, 0, -20))
		var e := someone(1, YARD + Vector3(0, 0, 11))
		run(3)
		var lamp := plant(m, e.global_position + Vector3(0, 0, -case[0]))
		full(m)
		tap(m, Command.ULTIMATE)
		run(95)
		check(lamp and shows(m, e) == case[1], "%.1f m from a lamp: %s" % [case[0], "shown" if case[1] else "not"])
	for case: Array in [[17.5, true], [18.5, false]]:
		fresh()
		m = merjensy(0, YARD + Vector3(0, 0, -11))
		var e := someone(1, YARD + Vector3(0, 0, -11 + case[0]))
		run(3)
		full(m)
		tap(m, Command.ULTIMATE)
		run(95)
		check(shows(m, e) == case[1], "%.1f m from her: %s" % [case[0], "shown" if case[1] else "not"])
	# the lamps can still be shot, and her death ends it
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	var shooter := someone(1, YARD + Vector3(-3.5, 0, 1))
	run(3)
	t = plant(m, YARD + Vector3(0, 0, -6))
	full(m)
	tap(m, Command.ULTIMATE)
	run(95)
	aims[shooter.id] = t.pos + Vector3(0, 0.35, 0)
	keys[shooter.id] = Command.FIRE
	run(60)
	keys[shooter.id] = 0
	check(t.health == 0, "each lamp can still be shot")
	hurt(m, 999)
	run(3)
	check(m.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE and m.kit.shown() & 16 == 0 and said("light_over").size() == 0, "her death ends it")
	run(40)
	check(not shows(m, shooter), "and nobody is shown any more")
	# interrupted: half the charge
	fresh()
	m = merjensy(0, YARD)
	var s := someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	run(3)
	full(s)
	tap(s, Command.ULTIMATE)
	run(70)
	full(m)
	tap(m, Command.ULTIMATE)
	run(30)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.READY and near(m.kit.charge, 4515, 30), "a Toll during the wind-up: half the charge (%d)" % m.kit.charge)
	fresh()
	m = merjensy(0, YARD)
	run(3)
	full(m)
	tap(m, Command.ULTIMATE)
	run(30)
	hurt(m, 999)
	run(1)
	check(near(m.kit.charge, 4500, 30), "so does dying during it (%d)" % m.kit.charge)


# ---- the bell

func _bell() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var s := someone(1, YARD + Vector3(8, 0, 9), SUNDAY)
	var friend := someone(0, YARD + Vector3(2.5, 0, -6))
	var e := someone(1, YARD + Vector3(-2.5, 0, -6))
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	run(2)
	check(shows(m, e), "(lit)")
	var b := bell(s, t.pos)
	run(2)
	hurt(friend, 100)
	var had := friend.health
	run(40)
	check(lamps(m).is_empty() and friend.health == had, "a bell on a lamp puts it out: no healing")
	check(not shows(m, e), "and no outline")
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	check(m.kit.phase[Kit.ONE] == Phase.READY, "it cannot be overloaded from outside")
	keys[m.id] = Command.FIRE
	run(10)
	check(t.extra & Lamp.FED == 0, "nor fed")
	keys[m.id] = 0
	check(t.health == 75 and t.gone > tick, "the lamp itself is unharmed")
	run(200)
	check(not b.stands(tick) and lamps(m).size() == 1 and friend.health > had, "and lights again when the bell goes")
	# nothing goes into a bell from a lamp outside it, or out
	bell(s, friend.global_position)
	run(2)
	hurt(friend, 10) # so that natural healing does not start
	had = friend.health
	run(40)
	check(friend.health == had, "no healing into a bell from outside")
	Session.things.clear(s.slot, tick)
	run(2)
	# a bell coming down during the wind-up stops the burst
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	acted.clear()
	tap(m, Command.ABILITY_1)
	bell(s, t.pos)
	run(52)
	check(said("burst").size() == 1 and said("burst")[0].defused and t.health == 75, "a bell landing on a flickering lamp stops the burst")
	# burst does not reach into a bell
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	s = someone(1, YARD + Vector3(8, 0, 9), SUNDAY)
	e = someone(1, YARD + Vector3(2.6, 0, -6))
	run(3)
	t = plant(m, YARD + Vector3(0, 0, -6))
	bell(s, e.global_position)
	run(2)
	aims[m.id] = t.pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	run(52)
	check(e.health == 200, "a burst does not reach somebody under a bell")
	# the beam neither
	aims[m.id] = e.center()
	keys[m.id] = Command.FIRE
	run(20)
	check(e.health == 200, "nor does the beam")


# ---- Sunday

func _sunday() -> void:
	var m := merjensy(0, YARD + Vector3(0, 0, 9))
	var s := someone(1, YARD + Vector3(0, 0, -3), SUNDAY)
	run(3)
	var t := plant(m, YARD + Vector3(0, 0, -6))
	aims[s.id] = t.pos + Vector3(0, 0.35, 0)
	keys[s.id] = Command.FIRE
	var blows := 0
	var was := t.health
	for i in 150:
		run(1)
		if t.health < was:
			blows += 1
			was = t.health
	keys[s.id] = 0
	check(t.health == 0 and blows == 2, "Sunday's clapper breaks a lamp in two blows (%d)" % blows)
	check(said("swing").any(func(a: Dictionary) -> bool: return int(a.get("things", 0)) > 0), "(and the server said the swing caught it)")
	# Ring stops her beam, but shelters no lamp
	fresh()
	m = merjensy(0, YARD + Vector3(0, 0, 9))
	s = someone(1, YARD + Vector3(0, 0, -5), SUNDAY)
	var shooter := someone(0, YARD + Vector3(1.5, 0, 8))
	var theirs := merjensy(1, YARD + Vector3(-7, 0, -9))
	run(3)
	var foe := plant(theirs, YARD + Vector3(1.5, 0, -5))
	tap(s, Command.ABILITY_1)
	run(40)
	aims[m.id] = s.center()
	var charge := s.kit.charge
	keys[m.id] = Command.FIRE
	run(30)
	keys[m.id] = 0
	check(s.health == 400 and s.kit.charge - charge > 30, "the Ring stops her beam from outside, and Sunday earns from it")
	aims[shooter.id] = foe.pos + Vector3(0, 0.35, 0)
	keys[shooter.id] = Command.FIRE
	run(40)
	keys[shooter.id] = 0
	check(foe.health < 75, "but a lamp inside the Ring can still be shot (%d of 75, Ring %.0f m)" % [foe.health, s.kit.shield()])
	# silenced by Toll
	fresh()
	m = merjensy(0, YARD)
	s = someone(1, YARD + Vector3(0, 0, 8), SUNDAY)
	run(3)
	full(s)
	tap(s, Command.ULTIMATE)
	run(110)
	throw(m, YARD + Vector3(0, 0, -6))
	check(things_of(m).is_empty(), "after a Toll nothing new is thrown while silenced")


# ---- charge

func _charge() -> void:
	var m := merjensy(0, YARD)
	var e := someone(1, YARD + Vector3(0, 0, -3))
	var friend := someone(0, YARD + Vector3(3, 0, 0))
	run(60)
	var from := m.kit.charge
	check(near(from, 60, 2), "it builds with time")
	Session.server.damage(e, 40, m.id)
	run(1)
	check(near(m.kit.charge - from, 61, 1), "40 damage is 1 s (%d)" % (m.kit.charge - from - 1))
	var t := plant(m, YARD + Vector3(3, 0, -1))
	hurt(friend, 60)
	from = m.kit.charge
	run(180) # 60 healed
	check(near(m.kit.charge - from, 180 + 90, 3), "40 healed is 1 s too (%d for 60 healed)" % (m.kit.charge - from - 180))
	t.pos = m.global_position + Vector3(1, 0, 0)
	friend.place(YARD + Vector3(12, 0.02, 0), 0)
	hurt(m, 60)
	from = m.kit.charge
	run(120)
	check(m.health > 140 and near(m.kit.charge - from, 120, 2), "healing herself earns nothing")
	for i in 20:
		var dummy := someone(1, YARD + Vector3(-8, 0, 0))
		Session.server.damage(dummy, 199, m.id)
		Session._drop(dummy.id)
	check(m.kit.bonus == 1800, "at most 30 s of one charge comes from damage and healing (%d ticks)" % m.kit.bonus)
	from = m.kit.charge
	Session.server.damage(e, 40, m.id)
	run(1)
	check(near(m.kit.charge - from, 1, 1), "past that only time counts")
	hurt(m, 999)
	run(400)
	check(m.alive and m.kit.charge >= from + 380, "dying keeps the charge")
	full(m)
	tap(m, Command.ULTIMATE)
	run(100)
	check(m.kit.bonus == 0, "and the next charge starts its 30 s again")
	# damage to lamps is damage
	fresh()
	m = merjensy(0, YARD)
	var theirs := merjensy(1, YARD + Vector3(-9, 0, 9))
	run(3)
	var foe := plant(theirs, YARD + Vector3(0, 0, -6))
	aims[m.id] = foe.pos + Vector3(0, 0.35, 0)
	from = m.kit.charge
	keys[m.id] = Command.FIRE
	run(12)
	keys[m.id] = 0
	check(foe.health < 75 and m.kit.charge - from - 12 >= 13, "her beam breaks enemy lamps and earns from it")


# ---- both crews

func _mirror() -> void:
	var a := merjensy(0, YARD + Vector3(0, 0, 9))
	var b := merjensy(1, YARD + Vector3(0, 0, -11))
	var af := someone(0, YARD + Vector3(-1, 0, -1))
	var bf := someone(1, YARD + Vector3(1, 0, -1))
	run(3)
	var ta := plant(a, YARD + Vector3(-1.5, 0, -1))
	var tb := plant(b, YARD + Vector3(1.5, 0, -1))
	hurt(af, 100)
	hurt(bf, 100)
	var ha := af.health
	var hb := bf.health
	run(60)
	check(af.health - ha in [25, 26] and bf.health - hb in [25, 26], "two lamps 3 m apart: each crew healed by its own only (%d, %d)" % [af.health - ha, bf.health - hb])
	check(shows(a, bf) and shows(b, af) and not shows(a, af) and not shows(b, bf), "each sees only the other crew")
	check(Session.reveals.packet(0, af.slot, tick)[0] == 2, "somebody in both lights is told they are seen, and sees the other")
	aims[a.id] = tb.pos + Vector3(0, 0.35, 0)
	keys[a.id] = Command.FIRE
	run(70)
	keys[a.id] = 0
	check(tb.health == 0 and ta.health == 75, "one can break the other's lamp, not her own")
	run(2)
	check(Lamp.count(b.kit, Lamp.REBUILD) == 1 and Lamp.count(a.kit, Lamp.REBUILD) == 0, "only the owner rebuilds")


# ---- the cart

func _cart() -> void:
	game.rules.debug_set_cart(0, 0.4)
	run(1, true)
	var cart: Vector3 = game.rules.cart_pos
	var m := merjensy(0, cart + Vector3(-7, 0, 0))
	run(3, true)
	aims[m.id] = cart
	tap(m, Command.ABILITY_2)
	run(40, true)
	var t: Things.Thing = Session.things.of(m.slot, Kit.TWO, tick)
	var at: Vector3 = Session.cart.at(tick).affine_inverse() * t.pos
	check(absf(at.x) >= Tuning.CART_SIZE.x / 2 or absf(at.z) >= Tuning.CART_SIZE.z / 2, "thrown at the cart it ends beside it (%s from its middle)" % [at])
	check(Vector2(t.pos.x - cart.x, t.pos.z - cart.z).length() < 4.5 and absf(t.pos.y) < 0.05, "on the ground next to it (%s)" % [t.pos])
	# rolled over: pushed aside, never carried
	var holder := someone(0, cart + Vector3(0, 0, 3))
	var path := MapData.route_path(0, game.rules.routes[0])
	var ahead := MapData.path_point(path, game.rules.cart_s + 5.0)
	t.pos = ahead
	var from: float = game.rules.cart_s
	var under := 0
	for i in int(4.5 * Tuning.HAUL_TIME):
		holder.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
		run(1, true)
		var rel: Vector3 = Session.cart.at(tick).affine_inverse() * t.pos
		under += int(absf(rel.x) < Tuning.CART_SIZE.x / 2 and absf(rel.z) < Tuning.CART_SIZE.z / 2 and rel.y > -1.0 and rel.y < 1.6)
	check(game.rules.cart_s > from + 4 and under == 0, "a cart rolling over a lamp pushes it aside; it never rides (%d ticks under)" % under)
	check(t.gone > tick and t.health == 75, "and it stays whole")


# ---- where nothing may go

func _closed() -> void:
	var shut := 0
	var tried := 0
	for crew in 2:
		for room in 2:
			for p: Vector3 in MapData.tunnel_spots(crew, room):
				tried += 1
				shut += int(Lamp.closed(p))
		for p: Vector3 in MapData.base_spawns(crew):
			tried += 1
			shut += int(Lamp.closed(p))
	check(shut == tried, "tunnel rooms and spawn rooms are shut (%d of %d)" % [shut, tried])
	var space := get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var inside := []
	var thrown := 0
	for b in MapData.barriers():
		var out: Vector3 = MapData.room_doors(b.home_crew, b.room)[b.door].out
		for i in 200:
			var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-1.0, 0.3)).rotated(Vector3.UP, rng.randf() * TAU)
			var at := Lamp.landing(space, out + Vector3(0, 1.72, 0), way, 12.0)
			if at == Vector3.INF:
				continue
			thrown += 1
			if Lamp.closed(at):
				inside.append(at)
	check(thrown > 300 and inside.is_empty(), "none of %d throws from a tunnel door ends inside a room %s" % [thrown, inside.slice(0, 3)])
	var m := merjensy(0, Vector3(-70, 0, -6))
	run(3)
	var spawn: Vector3 = MapData.base_spawns(0)[0]
	var t := throw(m, spawn)
	check(t == null or absf(t.pos.x) <= Lamp.BASE_X, "nothing gets into a spawn room (%s)" % [t.pos if t else "refused"])


# ---- predicted state

func _state() -> void:
	var m := merjensy(0, YARD)
	run(3)
	throw(m, YARD + Vector3(0, 0, -6))
	throw(m, YARD + Vector3(3, 0, -6))
	full(m)
	Session.server.damage(someone(1, YARD + Vector3(9, 0, 9)), 100, m.id)
	aims[m.id] = lamps(m)[0].pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	var b := m.kit.save()
	var other := Kit.new()
	other.set_hero(m.hero)
	other.load_state(b)
	check(other.memory == m.kit.memory and other.bonus == m.kit.bonus and other.charge == m.kit.charge and other.phase == m.kit.phase and other.left == m.kit.left,
			"saved and loaded again, the kit is the same (%d bytes)" % b.size())
	check(b.size() <= 40, "and small")
	# a command run twice from the same state ends the same
	run(60)
	var save := m.save()
	var commands := []
	for i in 300:
		var c := Command.new()
		c.tick = tick + i
		c.buttons = Command.ABILITY_2 if i in [3, 250] else Command.FORWARD if i > 270 else 0
		c.aim_at(m.eye(), YARD + Vector3(-4, 0, -7))
		commands.append(c)
	for c: Command in commands:
		m.step(c)
	var end := m.save()
	m.load_state(save)
	for c: Command in commands:
		m.step(c)
	check(m.save()[8] == end[8] and (m.save()[0] as Vector3).distance_to(end[0]) < 0.003, "run again from the same state, lamps and rack come out the same")
