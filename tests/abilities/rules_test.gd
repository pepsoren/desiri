extends Node3D
## Sunday's rules on the real map, one server and no network, ticked by hand. Each check states a number
## or a rule from HEROES.md or from the notes in heroes/ and abilities/.
##   tests/abilities/rules.sh            everything
##   tests/abilities/rules.sh swing      one part

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Ability := preload("res://abilities/ability.gd")
const MAP := preload("res://map/map.tscn")
const Phase := Ability.Phase

const YARD := Vector3(-62, 0, 0) # open floor between a base and the arcade
const SUNDAY := 1
const Link := preload("res://main/heroes_link.gd")

var parts := ["swing", "ring", "drop", "shots", "death", "toll", "charge", "place", "push", "cart", "point", "pick", "extra", "replay", "doors", "safe"]
var where := "city" ## The map, see MapData.MAPS. `--map=hill` for the tests that work on any.
var game: Game
var map: Node3D
var tick := 1000
var failed := 0
var passed := 0
var keys := {} # id -> buttons held
var aims := {} # id -> point looked at
var acted: Array = []
var judged: Array = []
var rng := RandomNumberGenerator.new()


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func near(a: float, b: float, by: float) -> bool:
	return absf(a - b) <= by


func _ready() -> void:
	rng.seed = 5
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 3
	game.bot_count = 0
	game.bot_heroes = false # these tests hand out heroes themselves
	game.map_wanted = where
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.use_map(where)
	map = game.map
	map.doors_open = true
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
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
	keys = {}
	aims = {}
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	Session.server._now = tick
	Session.server.acted.connect(func(i: Dictionary) -> void: acted.append(i))
	Session.server.judged.connect(func(i: Dictionary) -> void: judged.append(i))
	acted.clear()
	judged.clear()


func run(ticks: int, with_game := false) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		if with_game:
			game.tick(tick)


func seconds(s: float) -> void:
	run(roundi(s * 60))


func someone(crew: int, at: Vector3, hero := 0, look := Vector3.INF) -> Player:
	var p := Session.add_bot(_brain, crew)
	Session.set_hero(p, hero)
	p.place(at + Vector3(0, 0.02, 0), 0)
	p.safe_until = 0
	p.from_room = false
	keys[p.id] = 0
	aims[p.id] = look if look != Vector3.INF else at + Vector3(0, 1.62, -10)
	return p


func _brain(p: Player, c: Command) -> void:
	c.buttons = keys.get(p.id, 0)
	c.aim_at(p.eye(), aims.get(p.id, p.eye() + Vector3.FORWARD))


## Presses for one tick.
func tap(p: Player, button: int) -> void:
	keys[p.id] |= button
	run(1)
	keys[p.id] &= ~button
	run(1)


func drop(p: Player, at: Vector3) -> RefCounted:
	aims[p.id] = at
	tap(p, Command.ABILITY_2)
	return Session.things.of(p.slot, Kit.TWO, tick)


func full(p: Player) -> void:
	p.kit.charge = p.hero.charge


# ---- the clapper

func _swing() -> void:
	var s := someone(0, YARD, SUNDAY)
	var ahead := someone(1, YARD + Vector3(0, 0, -4.5))
	var side := someone(1, YARD + Vector3(0, 0, -3).rotated(Vector3.UP, deg_to_rad(30)))
	var wide := someone(1, YARD + Vector3(0, 0, -3).rotated(Vector3.UP, deg_to_rad(-60)))
	var far := someone(1, YARD + Vector3(0, 0, -5.2))
	var friend := someone(0, YARD + Vector3(0, 0, -2))
	run(5)
	keys[s.id] = Command.FIRE
	var landed: Array = []
	var before := 200
	for i in 120:
		run(1)
		if ahead.health < before:
			landed.append(i)
			before = ahead.health
	check(landed.size() >= 2 and landed[0] == 15 and landed[1] - landed[0] == 54, "the first blow lands 0.25 s in, then one every 0.9 s (ticks %s)" % [landed])
	check(ahead.health == 200 - 55 * landed.size(), "55 damage each")
	check(side.health == ahead.health, "30 degrees to the side is in the sweep, and it hits several at once")
	check(wide.health == 200, "60 degrees to the side is not")
	check(far.health == 200, "nor is somebody 5.2 m off")
	check(friend.health == 200, "nor a friend")
	fresh()
	s = someone(0, Vector3(-40, 0, -4.2), SUNDAY)
	var behind := someone(1, Vector3(-44, 0, -4.2)) # the arcade pillar and block edges
	var wall := someone(0, Vector3(-58, 0, -12), SUNDAY, Vector3(-50, 1.6, -12))
	var hidden := someone(1, Vector3(-55.2, 0, -15.1))
	aims[wall.id] = hidden.global_position + Vector3(0, 1, 0)
	aims[s.id] = behind.global_position + Vector3(0, 1, 0)
	keys[wall.id] = Command.FIRE
	seconds(1)
	check(hidden.health == 200, "a blow does not go through a wall")


# ---- the ring

func _ring() -> void:
	var s := someone(0, YARD, SUNDAY)
	var out := someone(1, YARD + Vector3(0, 0, -9), 0, YARD + Vector3(0, 1.2, 0))
	run(3)
	tap(s, Command.ABILITY_1)
	keys[out.id] = Command.FIRE
	run(25)
	var hurt := 400 - s.health
	check(hurt > 0, "shots go through while it winds up (%d damage)" % hurt)
	run(6)
	Session.server.damage(s, 200)
	hurt = s.health
	var gave: float = s.kit.ring_gave # one was stopped already
	judged.clear()
	run(100)
	check(s.health - hurt + gave >= 60 and s.health - hurt + gave <= 80, "half of what it stops heals them (%d)" % (s.health - hurt))
	s.kit.earn(500.0)
	run(1)
	check(near(s.health - hurt + gave, 80, 1) and s.kit.ring_gave == 80.0, "80 at most (%d)" % s.kit.ring_gave)
	check(judged.size() >= 10 and judged.all(func(j: Dictionary) -> bool: return j.stopped == "ring" and near((j.to - s.global_position - Vector3(0, 1, 0)).length(), 5.0, 0.1)),
			"%d shots from outside stop at 5 m" % judged.size())
	# from inside
	keys[out.id] = 0
	fresh()
	s = someone(0, YARD, SUNDAY)
	var inside := someone(1, YARD + Vector3(0, 0, -4), 0, YARD + Vector3(0, 1.2, 0))
	var friend := someone(0, YARD + Vector3(0, 0, 2), 0, YARD + Vector3(1.5, 1.2, -9))
	var target := someone(1, YARD + Vector3(1.5, 0, -9))
	run(3)
	tap(s, Command.ABILITY_1)
	run(40)
	keys[inside.id] = Command.FIRE
	keys[friend.id] = Command.FIRE
	run(30)
	check(s.health < 400, "someone inside the ring can shoot Sunday")
	check(target.health < 200, "the crew can shoot out through it")
	keys[inside.id] = 0
	keys[friend.id] = 0
	run(73)
	check(s.kit.phase[Kit.ONE] == Phase.ACTIVE, "still up after 1.9 s")
	run(8)
	check(s.kit.phase[Kit.ONE] == Phase.WAITING, "it is over after 2 s (%s)" % [s.kit.phase])
	run(600)
	acted.clear()
	keys[s.id] = Command.ABILITY_1
	var waited := 0
	while acted.is_empty() and waited < 400:
		run(1)
		waited += 1
	check(near((waited - 30 + 600) / 60.0, 12.0, 0.1), "and comes again 12 s later, not sooner, with the key held (%.2f s)" % ((waited - 30 + 600) / 60.0))
	# swinging while it is up
	fresh()
	s = someone(0, YARD, SUNDAY)
	target = someone(1, YARD + Vector3(0, 0, -3))
	run(3)
	tap(s, Command.ABILITY_1)
	keys[s.id] = Command.FIRE
	run(20)
	check(target.health == 200, "no blow lands while the ring winds up")
	run(40)
	check(target.health < 200 and s.kit.shield() == 5.0, "but Sunday can swing while it is up")


# ---- the bell

func _drop() -> void:
	var s := someone(0, YARD, SUNDAY)
	var spot := YARD + Vector3(0, 0, -8)
	var victim := someone(1, spot + Vector3(0.2, 0, 0))
	var walker := someone(1, spot + Vector3(4, 0, 0))
	run(3)
	var t = drop(s, spot)
	check(t != null and t.pos.distance_to(spot) < 0.1, "it goes where it was aimed")
	check(t.lands - tick in [41, 42], "the marker shows for 0.7 s")
	run(30)
	check(not t.stands(tick), "and until then nothing stands there")
	run(14)
	check(t.stands(tick), "then it does")
	# nobody in, nobody out
	keys[victim.id] = Command.FORWARD | Command.JUMP
	keys[walker.id] = Command.FORWARD | Command.JUMP
	var most_out := 0.0
	var most_in := 9.0
	var top := 0.0
	for i in 230:
		aims[victim.id] = victim.eye() + Vector3(5, 0, 0).rotated(Vector3.UP, (i / 40) * 1.1)
		aims[walker.id] = spot + Vector3(0, 1.6, 0)
		run(1)
		if t.stands(tick):
			most_out = maxf(most_out, _flat(victim.global_position, spot))
			most_in = minf(most_in, _flat(walker.global_position, spot))
			top = maxf(top, victim.global_position.y)
	check(most_out < 0.66 and most_out > 0.5, "whoever is under it stays under it (%.2f m from the middle)" % most_out)
	check(top > 0.5 and top < 1.01, "and their head stays under its top")
	check(most_in > 1.49 and most_in < 1.6, "nobody walks in (%.2f m)" % most_in)
	check(not t.stands(tick + 12), "after 4 s it goes")
	keys[s.id] = Command.ABILITY_1
	acted.clear()
	run(2)
	seconds(0.5)
	keys[s.id] = 0
	var back: int = t.gone
	run(200)
	keys[s.id] = 0
	acted.clear()
	aims[s.id] = spot
	while acted.filter(func(a: Dictionary) -> bool: return a.ability == "drop").is_empty() and tick < back + 1000:
		tap(s, Command.ABILITY_2)
	check(near((tick - back) / 60.0, 14.0, 0.15), "and comes again 14 s after it is back (%.2f s)" % ((tick - back) / 60.0))
	# no ring while it is down
	run(50)
	acted.clear()
	keys[s.id] = Command.ABILITY_1
	run(60)
	check(s.kit.phase[Kit.ONE] == Phase.READY and s.kit.shield() == 0.0, "no Ring while the bell is down")
	run(240)
	check(s.kit.phase[Kit.ONE] != Phase.READY, "Ring again once it is back")


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Shots and blows against the bell.
func _shots() -> void:
	var spot := YARD + Vector3(0, 0, -8)
	var s := someone(0, YARD, SUNDAY)
	var victim := someone(1, spot)
	var friend := someone(0, spot + Vector3(9, 0, 0), 0, spot + Vector3(0, 1, 0))
	run(3)
	var t = drop(s, spot)
	run(43)
	keys[friend.id] = Command.FIRE
	keys[s.id] = Command.FIRE
	run(60)
	check(victim.health == 200, "shots from outside do not reach who is inside")
	check(t.health == 300, "and the crew that owns it cannot break it from outside")
	keys[friend.id] = 0
	keys[s.id] = 0
	aims[victim.id] = victim.eye() + Vector3(5, 0, 0)
	keys[victim.id] = Command.FIRE
	run(30)
	check(friend.health == 200 and t.health < 300 and t.health > 100, "shots from inside stay inside and hurt the bell (%d of 300)" % t.health)
	var broke := 0
	while t.health > 0 and broke < 200:
		run(1)
		broke += 1
	check(t.health == 0 and near(t.gone - tick, 12, 1), "whoever is inside can break it")
	run(13)
	check(not t.stands(tick) and s.kit.phase[Kit.TWO] == Phase.WAITING, "0.2 s later it is gone and Sunday is waiting for it")
	# an enemy from outside, a friend from inside, the clapper
	fresh()
	s = someone(0, YARD, SUNDAY)
	friend = someone(0, spot)
	var clear := Vector3.INF # a side with nothing in the way
	for off: Vector3 in [Vector3(9, 0, 0), Vector3(-9, 0, 0), Vector3(0, 0, -9), Vector3(6, 0, 0), Vector3(-6, 0, 0)]:
		if clear == Vector3.INF and not MapData.segment_blocked(spot + Vector3(0, 1.6, 0), spot + off * 1.1 + Vector3(0, 1.6, 0)):
			clear = spot + off
	check(clear != Vector3.INF, "(there is a clear line to it)")
	var enemy := someone(1, clear, 0, spot + Vector3(0, 1.5, 0))
	run(3)
	t = drop(s, spot)
	run(43)
	keys[enemy.id] = Command.FIRE
	run(40)
	check(friend.health == 200 and t.health < 300, "the other crew breaks it from outside, the friend in it stays whole")
	keys[enemy.id] = 0
	var had: int = t.health
	keys[friend.id] = Command.FIRE
	run(20)
	check(t.health < had, "a friend inside can break out too")
	fresh()
	s = someone(0, YARD, SUNDAY)
	victim = someone(1, spot)
	var other := someone(1, spot + Vector3(0, 0, -3), SUNDAY, spot + Vector3(0, 1, 0))
	run(3)
	t = drop(s, spot)
	run(43)
	keys[other.id] = Command.FIRE
	run(18)
	check(t.health == 300 - 55, "a clapper cracks it")
	# two people under one bell can fight
	fresh()
	s = someone(0, YARD, SUNDAY)
	victim = someone(1, spot + Vector3(0.45, 0, 0), 0, spot + Vector3(-0.45, 1, 0))
	friend = someone(0, spot + Vector3(-0.45, 0, 0))
	run(3)
	t = drop(s, spot)
	run(43)
	keys[victim.id] = Command.FIRE
	run(20)
	check(friend.health < 200, "an enemy caught with a friend can hurt them")


# ---- dying

func _death() -> void:
	var spot := YARD + Vector3(0, 0, -8)
	for case: Array in [[20, false], [36, true]]: # ticks into the throw, does it still land
		fresh()
		var s := someone(0, YARD, SUNDAY)
		run(3)
		var t = drop(s, spot)
		run(case[0] - 2)
		Session.server.damage(s, 999)
		var stood := false
		for i in 60:
			run(1)
			stood = stood or t.stands(tick)
		check(stood == case[1], "killed %.1f s into the throw: the bell %s" % [case[0] / 60.0, "still lands" if case[1] else "never lands"])
	fresh()
	var s := someone(0, YARD, SUNDAY)
	full(s)
	run(3)
	tap(s, Command.ULTIMATE)
	run(60)
	check(s.kit.phase[Kit.ULTIMATE] == Phase.WINDUP, "the Toll winds up")
	Session.server.damage(s, 999)
	acted.clear()
	run(60)
	check(acted.is_empty() and near(s.kit.charge, 4530, 40), "killed before the stroke: no Toll, and half the charge is lost")
	keys[s.id] = Command.ULTIMATE | Command.ABILITY_1 | Command.FIRE
	run(200)
	check(acted.is_empty() and not s.alive, "a dead Sunday can use nothing")
	keys[s.id] = 0
	run(100)
	check(s.alive and s.health == 400 and near(s.kit.charge, 4860, 45), "back with 400 health and what was left of the charge")
	tap(s, Command.ABILITY_1)
	run(40)
	check(s.kit.shield() > 0, "the ring is up")
	Session.server.damage(s, 999)
	check(s.kit.shield() == 0.0 and s.kit.phase[Kit.ONE] == Phase.WAITING, "and falls with Sunday")


# ---- the toll

func _toll() -> void:
	var here := YARD + Vector3(-6, 0, 0) # near the base's wall
	var s := someone(0, here, SUNDAY)
	var close := someone(1, here + Vector3(3, 0, 11))
	var behind := Vector3.INF
	for i in 225: # somewhere near with a wall in between and room to stand
		var w := here + Vector3(i % 15 * 2 - 14, 0, i / 15 * 2 - 14)
		var up := w + Vector3(0, 1.7, 0)
		if _flat(w, here) < 14 and MapData.segment_blocked(here + Vector3(0, 1.7, 0), up) and not MapData.segment_blocked(w + Vector3(0, 0.3, 0), up) \
				and not MapData.segment_blocked(up - Vector3(1, 0, 0), up + Vector3(1, 0, 0)) and not MapData.segment_blocked(up - Vector3(0, 0, 1), up + Vector3(0, 0, 1)):
			behind = w
	var walled := someone(1, behind)
	var far := someone(1, here + Vector3(0, 0, -15.6))
	var friend := someone(0, here + Vector3(2, 0, 2))
	var dummy := someone(0, here + Vector3(0, 0, 17), 0)
	run(3)
	check(behind != Vector3.INF and MapData.segment_blocked(s.eye(), walled.eye()), "(there is a wall between Sunday and one of them)")
	full(s)
	tap(s, Command.ULTIMATE)
	run(87)
	check(acted.is_empty(), "1.5 s of wind-up")
	run(3)
	check(acted.size() == 1 and s.kit.charge < 5, "then the stroke, and the charge is spent")
	check(close.kit.status[0] == 0, "the stagger is announced first")
	run(12)
	check(close.kit.status[0] > 80 and close.kit.status[1] > 80, "and 0.2 s later enemies in reach are slowed and silenced")
	check(walled.kit.status[0] > 80, "through walls (%.1f m)" % walled.global_position.distance_to(s.global_position))
	check(far.kit.status[0] == 0 and friend.kit.status[0] == 0 and s.kit.status[0] == 0, "not at 15.6 m, nor their own crew")
	aims[close.id] = close.eye() + Vector3(10, 0, 0) # the long way of the street
	keys[close.id] = Command.FORWARD
	run(25)
	check(near(Vector2(close.velocity.x, close.velocity.z).length(), 2.8, 0.05), "slowed by 60%%: %.2f m/s" % close.velocity.length())
	keys[close.id] = Command.FIRE
	var ammo := close.ammo
	run(20)
	check(close.ammo < ammo, "they can still shoot")
	keys[close.id] = Command.FORWARD
	run(60)
	check(near(Vector2(close.velocity.x, close.velocity.z).length(), 7.0, 0.05), "and after 1.5 s run again")
	dummy.kit.charge = 0

	# silenced
	fresh()
	s = someone(0, here, SUNDAY)
	var rival := someone(1, here + Vector3(0, 0, 8), SUNDAY)
	full(s)
	full(rival)
	run(3)
	tap(s, Command.ULTIMATE)
	run(30)
	tap(rival, Command.ULTIMATE)
	run(74)
	check(rival.kit.phase[Kit.ULTIMATE] == Phase.READY and near(rival.kit.charge, 4540, 50), "a stagger cuts off a wind-up; half the charge is lost")
	acted.clear()
	keys[rival.id] = Command.ABILITY_1 | Command.ULTIMATE
	run(80)
	check(rival.kit.phase[Kit.ONE] == Phase.READY and rival.kit.phase[Kit.ULTIMATE] == Phase.READY, "silenced: nothing starts")
	keys[rival.id] = Command.FIRE
	aims[rival.id] = s.center()
	run(20)
	keys[rival.id] = Command.ABILITY_1
	run(20)
	check(rival.kit.phase[Kit.ONE] == Phase.WINDUP, "and it works again after 1.5 s")

	# it cannot go on for ever
	fresh()
	var poor := someone(1, here)
	var slowed := 0
	var longest := 0
	var streak := 0
	for i in 900:
		if i % 60 == 0:
			poor.kit.affect(Kit.SLOW, 90, 40)
			poor.kit.affect(Kit.SILENCE, 90)
		run(1)
		streak = streak + 1 if poor.kit.status[0] > 0 else 0
		slowed += int(poor.kit.status[0] > 0)
		longest = maxi(longest, streak)
	check(longest <= 181 and slowed < 900 * 0.75, "a new stagger every second: never more than 3 s on end (%.1f s), %d%% of the time" % [longest / 60.0, slowed / 9])


func _charge() -> void:
	var s := someone(0, YARD, SUNDAY)
	var enemy := someone(1, YARD + Vector3(0, 0, -3))
	run(600)
	check(near(s.kit.charge, 600, 2) and s.hero.charge == 9000, "150 s of play fill it")
	Session.server.damage(enemy, 100, s.id)
	check(near(s.kit.charge, 750, 3), "100 damage is worth 2.5 s")
	Session.server.damage(enemy, 900, s.id)
	check(near(s.kit.charge, 900, 3), "damage nobody had left to lose is worth nothing")
	Session.server.charging = false
	run(60)
	check(near(s.kit.charge, 900, 3), "outside of play it stands still")
	keys[s.id] = Command.ULTIMATE
	run(30)
	check(s.kit.phase[Kit.ULTIMATE] == Phase.READY, "and does nothing before it is full")
	# through a death, then into the next round, the way a match goes
	keys[s.id] = 0
	game.rules.debug_skip_vote()
	run(1, true)
	var other := someone(1, YARD + Vector3(0, 0, 30), SUNDAY)
	full(s)
	full(other)
	Session.server.damage(s, 999)
	run(330, true)
	check(s.alive and s.kit.charge == 9000, "it is kept through a death in the round")
	game.rules.time_left = 0.01
	run(5, true)
	check(game.rules.phase == game.rules.Phase.RESULT and s.kit.charge == 9000, "(the round is over)")
	game.rules.time_left = 0.01
	run(5, true)
	check(game.rules.phase == game.rules.Phase.VOTE and s.kit.charge == 0 and other.kit.charge == 0, "a new round starts with it empty, for everyone")
	keys[s.id] = Command.ULTIMATE
	run(120, true)
	check(s.kit.charge == 0 and s.kit.phase[Kit.ULTIMATE] == Phase.READY, "and it stays empty through the vote")
	game.rules.time_left = 0.01
	run(61, true)
	check(game.rules.phase == game.rules.Phase.PLAY and near(s.kit.charge, 60, 2), "then builds from nothing")


# ---- where a bell can go

func _place() -> void:
	var space := get_world_3d().direct_space_state
	var radius := 1.1
	var points := MapData.waypoints()
	var found := 0
	var bad := []
	var probe := CylinderShape3D.new()
	probe.radius = radius
	probe.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = 1
	for i in 3000:
		var from: Vector3 = points[rng.randi_range(0, points.size() - 1)] + Vector3(0, 1.72, 0)
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-1.2, 0.5)).rotated(Vector3.UP, rng.randf() * TAU)
		var at := Ground.find(space, from, way, 12.0, radius, 2.8)
		if at == Vector3.INF:
			continue
		found += 1
		query.transform.origin = at + Vector3(0, 1.0 + 0.85, 0)
		if space.intersect_shape(query, 1):
			bad.append(["in a wall", at])
		if _flat(at, from) > 13.2:
			bad.append(["too far", at, _flat(at, from)])
		if Ground.closed(at):
			bad.append(["shut", at])
		if _in_the_way(at, radius):
			bad.append(["at a tunnel door", at])
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3(0, -0.3, 0), 1)):
			bad.append(["in the air", at])
	check(found > 1200 and bad.is_empty(), "%d places found from 3000 aims, all in reach, on the floor and clear of walls %s" % [found, bad.slice(0, 3)])
	# thrown at every tunnel door, and from inside every room
	bad.clear()
	found = 0
	for b in MapData.barriers():
		var out: Vector3 = MapData.room_doors(b.home_crew, b.room)[b.door].out
		var spots := MapData.tunnel_spots(b.home_crew, b.room)
		for i in 250:
			var from: Vector3 = [out, spots[i % 5], (b.box as AABB).get_center() - Vector3(0, 1.3, 0)][i % 3]
			var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-1.2, 0.3)).rotated(Vector3.UP, rng.randf() * TAU)
			var at := Ground.find(space, from + Vector3(0, 1.72, 0), way, 12.0, radius, 2.8)
			if at == Vector3.INF:
				continue
			found += 1
			if _in_the_way(at, radius) or i % 3 == 1:
				bad.append([i % 3, from, at])
	check(found > 200 and bad.is_empty(), "no bell lands in a tunnel room, comes out of one, or leaves too little room at its doors (%d thrown) %s" % [found, bad.slice(0, 3)])
	var shut := 0
	var tried := 0
	for d in MapData.doors():
		for off in [Vector3(-2.5, 0, 0), Vector3(2.5, 0, 0)]:
			var at: Vector3 = (d.box as AABB).get_center()
			at.y = 0.0
			tried += 1
			shut += int(Ground.closed(at))
	for crew in 2:
		var exits := []
		for room in 2:
			for d in MapData.room_doors(crew, room):
				exits.append(d.out)
		check(exits.size() >= 4, "(the tunnels are found)")
		for at: Vector3 in exits:
			tried += 1
			shut += int(Ground.closed(at))
		for at in MapData.base_spawns(crew):
			tried += 1
			shut += int(Ground.closed(at))
	check(shut == tried, "never at a base door, a tunnel or a place where people appear (%d of %d)" % [shut, tried])
	var s := someone(0, Vector3(-72.4, 0, -3.4), SUNDAY, Vector3(-75.5, 0, -6)) # round the screen before it
	run(3)
	tap(s, Command.ABILITY_2)
	check(Session.things.all.is_empty() and s.kit.phase[Kit.TWO] == Phase.READY, "aimed at a base door nothing is thrown and nothing is lost")


## A bell coming down anywhere, on anyone, never pushes them into something, and nobody is left stuck.
func _push() -> void:
	var s := someone(0, YARD, SUNDAY)
	var people: Array[Player] = []
	for i in 6:
		people.append(someone(i % 2, YARD))
	var body := CapsuleShape3D.new()
	body.radius = 0.37
	body.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	var points := MapData.waypoints()
	var trials := 0
	var in_wall := []
	var jumped := 0.0
	var crossed := 0
	var stuck := []
	var straddled := 0
	var free_way := {}
	while trials < 160:
		var from: Vector3 = points[rng.randi_range(0, points.size() - 1)] + Vector3(0, 1.72, 0)
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-0.9, 0.0)).rotated(Vector3.UP, rng.randf() * TAU)
		var at := Ground.find(space, from, way, 12.0, 1.1, 2.8)
		if at == Vector3.INF:
			continue
		trials += 1
		Session.things.all.clear()
		var used: Array[Player] = []
		for p in people:
			# anywhere around it, most of them on its edge, but only where a person fits
			for attempt in 12:
				var off := Vector3(rng.randf_range(0.2, 2.2), 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + off + Vector3(0, 1.2, 0), at + off + Vector3(0, -2, 0), 1))
				if not hit:
					continue
				query.transform.origin = hit.position + Vector3(0, 0.93, 0)
				if space.intersect_shape(query, 1):
					continue
				p.place(hit.position + Vector3(0, 0.03, 0), 0)
				used.append(p)
				break
			keys[p.id] = Command.FORWARD
			aims[p.id] = p.eye() + Vector3(5, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
		run(2)
		for p in used:
			keys[p.id] = 0
		var t = Session.things.add(s, Kit.TWO, at, tick, tick + 1, tick + 241, 300)
		var sides := {}
		var was := {}
		for i in 80:
			for p in used:
				was[p.id] = p.global_position
				if i == 0:
					var d := _flat(p.global_position, t.pos)
					straddled += int(d > 0.66 and d < 1.49)
				elif i > 20 and i % 15 == 0:
					keys[p.id] = Command.FORWARD
					aims[p.id] = p.eye() + Vector3(5, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
			run(1)
			for p in used:
				var under := Shape.inside(p.global_position, t.pos, 1.1, 2.8)
				if not sides.has(p.id):
					sides[p.id] = under
				elif sides[p.id] != under:
					crossed += 1
					sides[p.id] = under
				jumped = maxf(jumped, _flat(was[p.id], p.global_position))
				query.transform.origin = p.global_position + Vector3(0, 0.93, 0)
				if space.intersect_shape(query, 1):
					in_wall.append([p.global_position, t.pos])
		# and once it is gone everybody can leave
		t.gone = tick
		for p in used:
			var best := 0.0
			var here := p.global_position
			for turn in 8:
				keys[p.id] = Command.FORWARD
				aims[p.id] = p.eye() + Vector3(5, 0, 0).rotated(Vector3.UP, turn * TAU / 8)
			free_way[p.id] = here
		for turn in 8:
			for p in used:
				aims[p.id] = p.eye() + Vector3(5, 0, 0).rotated(Vector3.UP, turn * TAU / 8)
			run(12)
			for p in used:
				if p.global_position.distance_to(free_way[p.id]) > 0.8:
					free_way.erase(p.id)
					free_way[p.id] = Vector3.INF
		for p in used:
			if free_way[p.id] != Vector3.INF:
				stuck.append([p.global_position, t.pos])
	check(straddled > 60, "(%d people were on its edge when it came down)" % straddled)
	check(in_wall.is_empty(), "nobody was ever pushed into a wall or the floor %s" % [in_wall.slice(0, 3)])
	check(jumped < 0.2, "nobody was moved more than a running step in a tick (%.2f m)" % jumped)
	check(crossed == 0, "nobody changed sides (%d)" % crossed)
	check(stuck.is_empty(), "and everybody could walk away after %s" % [stuck.slice(0, 3)])


# ---- the cart and the point

func _cart() -> void:
	game.rules.debug_set_cart(0, 0.4)
	var holder := someone(0, game.rules.cart_pos + Vector3(0, 0, 3))
	var s := someone(1, game.rules.cart_pos + Vector3(-12, 0, 3), SUNDAY)
	run(3, true)
	var path := MapData.route_path(0, game.rules.routes[0])
	var ahead := MapData.path_point(path, game.rules.cart_s + 5.5)
	s.place(ahead + Vector3(0, 0.05, 0), 0)
	var t = Session.things.add(s, Kit.TWO, ahead, tick, tick + 1, tick + 241, 300)
	s.place(YARD, 0)
	var from := game.rules.cart_s
	var held := 0
	var cracked := -1
	for i in 240:
		holder.place(game.rules.cart_pos + Vector3(0, 0.05, 2.6), 0)
		var was := game.rules.cart_s
		run(1, true)
		held += int(game.rules.cart_s <= was)
		if cracked < 0 and t.gone - tick <= 12:
			cracked = i
	check(cracked > 10 and cracked < 200, "a cart that rolls into a bell cracks it (after %d ticks)" % cracked)
	check(held <= 1 and game.rules.cart_s > from + 4, "and is never held up by it (%.1f m on)" % (game.rules.cart_s - from))
	# aimed at the cart itself
	var on = Session.things.add(s, Kit.TWO, game.rules.cart_pos, tick, tick + 1, tick + 241, 300)
	run(2, true)
	check(on.gone - tick <= 12, "a bell that comes down on the cart cracks at once")
	var beside = Session.things.add(s, Kit.TWO, game.rules.cart_pos + (game.rules.public_state(0).cart_xform as Transform3D).basis.x * 4.0, tick, tick + 1, tick + 241, 300)
	keys[holder.id] = 0
	holder.place(YARD, 0)
	run(20, true)
	check(beside.gone - tick > 200, "one that stands clear of it does not")


func _point() -> void:
	game.rules.debug_skip_vote()
	run(1, true) # the vote's own events would send everyone home
	var s := someone(0, Vector3(-9, 0, 9), SUNDAY)
	var mine := someone(0, Vector3(-5, 0.4, 5))
	var enemy := someone(1, Vector3(5, 0.4, -5))
	run(30, true)
	check(game.rules.capture == 0.0, "both crews on the point: nothing moves")
	check(mine.global_position.distance_to(Vector3(-5, 0.4, 5)) < 1.0 and enemy.global_position.distance_to(Vector3(5, 0.4, -5)) < 1.0, "(and both are really on it)")
	Session.things.add(s, Kit.TWO, enemy.global_position, tick, tick + 1, tick + 241, 300)
	run(60, true)
	check(game.rules.capture_crew == 0 and near(game.rules.capture * 27, 1.0, 0.1), "with the enemy under a bell the point counts for the others (crew %d, %.2f s)" % [game.rules.capture_crew, game.rules.capture * 27])
	check(near(Session.things.over(enemy.global_position, tick).health, 300, 0), "(and the bell stands)")
	Session.things.clear(-1, tick)
	run(1, true)
	enemy.place(Vector3(20, 0, 0), 0)
	var before := game.rules.capture
	Session.things.add(s, Kit.TWO, mine.global_position, tick, tick + 1, tick + 241, 300)
	run(60, true)
	check(game.rules.capture < before, "a sheltered friend captures nothing either (%.3f, was %.3f)" % [game.rules.capture, before])
	# stealing
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(1, true)
	var cart := game.rules.cart_pos
	s = someone(1, cart + Vector3(3, 0, 3), SUNDAY)
	var guard := someone(0, cart + Vector3(0, 0, -4))
	run(10, true)
	check(game.rules.steal == 0.0, "a guard at the cart stops a steal")
	Session.things.add(s, Kit.TWO, guard.global_position, tick, tick + 1, tick + 241, 300)
	run(60, true)
	check(near(game.rules.steal * 5.0, 1.0, 0.1), "a guard under a bell does not (%.2f s)" % (game.rules.steal * 5.0))
	game.rules._start_vote()
	run(2, true)
	check(Session.things.walls(tick).is_empty(), "a new round clears every bell")


# ---- who plays what

func _pick() -> void:
	game.bot_heroes = true
	game.bot_count = 10
	run(3, true)
	var count := func(crew: int) -> int: return Session.players.values().filter(func(p: Player) -> bool: return p.crew == crew and p.hero.index == SUNDAY).size()
	# two people in place of bots, during the vote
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
	var sunday := Link.find("sunday")
	var ask := func(who: int, hero: int) -> bool: return game.picks.rules.request(people[who].id, hero, true, tick)
	check(ask.call(0, sunday), "a person can take Sunday in the vote")
	check(not ask.call(1, sunday), "a second person on the crew cannot")
	check(not ask.call(1, 99) and not ask.call(1, -1), "nonsense is refused")
	run(2, true)
	var veil: RefCounted = Session.server.veil
	check(people[0].hero.index == SUNDAY, "a locked hero is worn at once, for the crew in the base to see")
	check(veil.on and veil.hides(1, people[0]) and veil.hero_of(people[0]) != SUNDAY, "and the other crew is not told while the doors are shut")
	game.rules.debug_skip_vote()
	run(3, true)
	check(people[0].hero.index == SUNDAY and people[0].health == 400, "play starts and they are Sunday")
	check(not veil.on, "the doors open and nothing is hidden")
	var distinct := func(crew: int) -> bool:
		var worn := Session.players.values().filter(func(p: Player) -> bool: return p.crew == crew).map(func(p: Player) -> int: return p.hero.index)
		return worn.all(func(h: int) -> bool: return worn.count(h) == 1)
	check(count.call(0) == 1 and distinct.call(0) and distinct.call(1), "each hero once a crew: one Sunday, and five different on both")
	check(people[1].hero.index > 0 and people[1].hero.index != SUNDAY, "whoever chose nobody is given one of the others")
	check(not ask.call(1, Link.find("ines")), "nothing changes once the round is on")
	game.bot_heroes = false


## A hero nobody has heard of works without a change anywhere else.
func _extra() -> void:
	var h := preload("res://heroes/hero.gd").new()
	h.key = "test"
	h.health = 120
	h.gun = preload("res://player/gun.gd").Spec.new()
	h.gun.damage = 70
	h.gun.fire_ticks = 40
	h.gun.mag = 4
	var dash := Ability.new()
	dash.windup = 6
	dash.wait = 60
	h.abilities[Kit.ALT] = dash
	h.ready(Heroes.all().size())
	Heroes.all().append(h)
	var p := someone(0, YARD, h.index, YARD + Vector3(0, 1.2, -6))
	var enemy := someone(1, YARD + Vector3(0, 0, -6))
	run(3)
	keys[p.id] = Command.FIRE | Command.ALT
	run(41)
	check(p.health == 120 and enemy.health == 60 and p.ammo == 2, "their own health, gun and magazine")
	check(p.kit.phase[Kit.ALT] == Phase.WAITING, "and an ability on the right mouse button")
	var blob := p.kit.save()
	var copy := Kit.new()
	copy.set_hero(h)
	copy.load_state(blob)
	check(copy.save() == blob and copy.phase == p.kit.phase and copy.left == p.kit.left, "their state packs and unpacks")
	Session._drop(p.id)
	Heroes.all().pop_back()


# ---- going back in time

## Records a jump, then goes back to each tick of it and runs the rest again, as a client does when the
## server knows better. It has to end the same from everywhere.
func _replay() -> void:
	for on_bell: bool in [false, true]:
		fresh()
		var s := someone(0, YARD, SUNDAY)
		var owner := someone(1, YARD + Vector3(9, 0, 9), SUNDAY)
		run(5)
		if on_bell:
			Session.things.add(owner, Kit.TWO, YARD + Vector3(0, 0, -3.5), tick, tick + 1, tick + 400, 300)
		# in the air just over the floor, like somebody who has just come in
		s.place(YARD + Vector3(0, 6, 0), 0)
		s.step(Command.new())
		s.global_position = YARD + Vector3(0, 3.5 if on_bell else 0.05, -3.5 if on_bell else 0.0)
		s.velocity = Vector3.ZERO
		var states := []
		var commands := []
		for i in 110:
			var c := Command.new()
			c.tick = tick + i
			c.yaw = 0.3
			c.buttons = 0 if on_bell and i < 40 else Command.FORWARD
			if i in [20, 21, 75]:
				c.buttons |= Command.JUMP
			states.append(s.save())
			commands.append(c)
			s.step(c)
		var end := s.save()
		var worst := 0.0
		var same := 0
		for from in states.size():
			s.load_state(states[from])
			for i in range(from, commands.size()):
				s.step(commands[i])
			worst = maxf(worst, (end[0] as Vector3).distance_to(s.global_position))
			same += int(s.save()[8] == end[8])
		check((states[0][0] as Vector3).distance_to(end[0]) > 3, "(a run with jumps%s)" % (", off the top of a bell" if on_bell else ""))
		check(worst < 0.003 and same == states.size(), "run again from any moment of it, it ends in the same place (%.1f cm off at worst)" % (worst * 100))


# ---- the crews' tunnel rooms

## In a tunnel room, or so close to a tunnel door that nobody could get by.
func _in_the_way(at: Vector3, radius: float) -> bool:
	if MapData.room_of(0, at) >= 0 or MapData.room_of(1, at) >= 0:
		return true
	for b in MapData.barriers():
		var box: AABB = b.box
		var near_by := Vector3(clampf(at.x, box.position.x, box.end.x), 0, clampf(at.z, box.position.z, box.end.z))
		if absf(at.y - box.position.y) < 1.0 and _flat(at, near_by) < radius + 2 * Tuning.PLAYER_RADIUS:
			return true
	return false


## Walks someone straight for `ticks` and says the most they were moved in one.
func _stroll(p: Player, to: Vector3, ticks: int, more := 0) -> float:
	aims[p.id] = Vector3(to.x, p.eye().y, to.z)
	keys[p.id] = Command.FORWARD | more
	var most := 0.0
	for i in ticks:
		var was := p.global_position
		run(1)
		most = maxf(most, _flat(was, p.global_position))
		if _flat(p.global_position, to) < 0.3:
			break
	keys[p.id] = 0
	return most


func _doors() -> void:
	var got := {} # what -> how many of the 12 doors
	var most := 0.0
	var count := func(what: String, yes: bool) -> void: got[what] = got.get(what, 0) + int(yes)
	for b in MapData.barriers():
		var owner_crew: int = 1 - b.home_crew
		var middle: Vector3 = (b.box as AABB).get_center()
		var out: Vector3 = MapData.room_doors(b.home_crew, b.room)[b.door].out
		middle.y = out.y
		var way := (out - middle).normalized()
		way = Vector3(signf(way.x), 0, 0) if absf(way.x) > absf(way.z) else Vector3(0, 0, signf(way.z))
		var inside := middle - way * 0.85
		var outside := middle + way * 1.6
		for open: bool in [false, true]:
			fresh()
			Session.rooms.reset(open)
			var word := "open" if open else "shut"
			var mine := someone(owner_crew, outside)
			var foe := someone(b.home_crew, outside + way * 1.2)
			run(3)
			_stroll(mine, inside, 40)
			_stroll(mine, inside, 40, Command.JUMP)
			count.call(word + ": owner in", MapData.in_own_room(owner_crew, mine.global_position))
			mine.place(outside + way * 2.5, 0)
			_stroll(foe, inside, 60, Command.JUMP)
			count.call(word + ": enemy in", MapData.room_of(b.home_crew, foe.global_position) >= 0)
			foe.place(YARD, 0)
			# from inside, and from every place in the doorway
			for back: float in [0.85, 0.4, 0.2, 0.05, 0.0, -0.1, -0.2, -0.3]:
				mine.place(middle - way * back + Vector3(0, 0.02, 0), 0)
				run(2)
				most = maxf(most, _stroll(mine, outside, 60))
				count.call(word + ": out again", _flat(mine.global_position, outside) < 0.4)
			_stroll(mine, inside, 60)
			count.call(word + ": and back in", MapData.in_own_room(owner_crew, mine.global_position))
			# what the room does for them
			mine.place(inside + Vector3(0, 0.02, 0), 0)
			run(2)
			var was := mine.health
			Session.server.damage(mine, 60, foe.id)
			count.call(word + ": safe inside", mine.health == was)
			if not open:
				run(300)
				count.call("shut: heals inside", mine.health > was - 60)
				mine.place(outside, 0)
				run(60)
				count.call("shut: heals outside", mine.health > was - 60)
	check(got["shut: owner in"] == 0 and got["shut: and back in"] == 0 and got["shut: enemy in"] == 0, "while the tunnels are shut nobody gets in by any of the 12 doors %s" % [got])
	check(got["shut: out again"] == 12 * 8 and got["open: out again"] == 12 * 8, "whoever is inside or in the doorway always gets out")
	check(most < 0.13, "without being shoved (%.2f m in a tick at most)" % most)
	check(got["shut: safe inside"] == 0 and got["shut: heals inside"] == 0 and got["shut: heals outside"] == 12, "shut, a room neither protects nor heals")
	check(got["open: owner in"] == 12 and got["open: and back in"] == 12 and got["open: enemy in"] == 0 and got["open: safe inside"] == 12, "open, its own crew walks in and is safe, the other cannot")

	# the game opens and shuts them
	fresh()
	game.rules.debug_skip_vote()
	run(1, true)
	var tunneller := someone(1, YARD)
	run(20, true)
	check(not Session.rooms.open(1, tick) and MapData.room_of(0, game._spawn(tunneller).origin) < 0, "a round starts with them shut")
	game.rules.debug_set_cart(0, 0.8)
	run(1, true)
	check(game.rules.tunnels_open(1) and not Session.rooms.open(1, tick) and Session.rooms.open(1, tick + 12), "the cart opens them, told 0.2 s ahead")
	run(13, true)
	check(Session.rooms.open(1, tick) and not Session.rooms.open(0, tick) and MapData.room_of(0, game._spawn(tunneller).origin) >= 0, "for one crew, which comes back there")
	game.rules.debug_set_cart(0, 0.1)
	run(14, true)
	check(not Session.rooms.open(1, tick), "and they shut again")

	# the same again from any moment, with the doors shutting on the way in and in the doorway
	for shuts: int in [6, 12, 16, 20, 26, 40]:
		fresh()
		var d: Dictionary = MapData.room_doors(0, 0)[1]
		var p := someone(1, d.out)
		run(5)
		Session.rooms.reset(true)
		Session.rooms.want(1, false, tick + shuts - 12)
		var states := []
		var commands := []
		for i in 90:
			var c := Command.new()
			c.tick = tick + i
			c.yaw = 0.0 if i % 60 < 30 else PI
			c.buttons = Command.FORWARD
			states.append(p.save())
			commands.append(c)
			p.step(c)
		var end := p.save()
		var same := 0
		for from in states.size():
			p.load_state(states[from])
			for i in range(from, commands.size()):
				p.step(commands[i])
			same += int((end[0] as Vector3).distance_to(p.global_position) < 0.003 and p.save()[9] == end[9])
		check(same == states.size(), "shutting %d ticks into a walk in and out: run again from any moment it ends the same (%d of %d)" % [shuts, same, states.size()])


## Nothing of Sunday's harms someone who has just come back or is in their own open room, or goes through a tunnel door.
func _safe() -> void:
	# in the open: one protected, one not
	var s := someone(0, YARD, SUNDAY)
	var safe := someone(1, YARD + Vector3(-1, 0, -3))
	var bare := someone(1, YARD + Vector3(1, 0, -3))
	safe.safe_until = tick + 1000
	run(3)
	tap(s, Command.FIRE)
	run(20)
	check(safe.health == 200 and bare.health == 145 and acted[0].hit == [bare.id], "a swing passes someone protected and hits the one beside them")
	tap(s, Command.ABILITY_1)
	run(45)
	check(s.kit.shield() > 0.0 and safe.health == 200 and safe.kit.status == PackedByteArray([0, 0, 0]), "the Ring does nothing to them")
	run(200)
	full(s)
	tap(s, Command.ULTIMATE)
	run(108)
	check(safe.kit.status == PackedByteArray([0, 0, 0]) and bare.kit.status[0] > 0 and bare.kit.status[1] > 0, "Toll slows and silences the other, not them")
	for p: Player in [safe, bare]:
		run(120)
		var t = Session.things.add(s, Kit.TWO, p.global_position, tick, tick + 1, tick + 200, 300)
		run(5)
		_stroll(p, YARD + Vector3(0, 0, -12), 60)
		check(Shape.inside(p.global_position, t.pos, 1.1, 2.8) == (p == bare), "a bell %s" % ("holds the other" if p == bare else "that comes down on them does not hold them"))
	safe.safe_until = tick + 1000
	keys[safe.id] = Command.FIRE
	run(2)
	keys[safe.id] = 0
	check(safe.safe_until == 0, "attacking ends it")

	# through every door, both ways, and from within the doorway
	var hits := 0
	var control := 0
	var dents := 0
	for b in MapData.barriers():
		var middle: Vector3 = (b.box as AABB).get_center()
		var out: Vector3 = MapData.room_doors(b.home_crew, b.room)[b.door].out
		middle.y = out.y
		var way := out - middle
		way = Vector3(signf(way.x), 0, 0) if absf(way.x) > absf(way.z) else Vector3(0, 0, signf(way.z))
		for from_in: bool in [false, true]:
			for back: float in [0.8, 0.0]:
				fresh()
				Session.rooms.reset(false) # so that only the door is in the way
				var here := middle - way * back
				var there := middle + way * 1.5
				if not from_in and back == 0.0:
					continue
				var hitter := someone(1 - b.home_crew if from_in else b.home_crew, here if from_in else there, SUNDAY)
				var other := someone(b.home_crew if from_in else 1 - b.home_crew, there if from_in else here)
				aims[hitter.id] = other.global_position + Vector3(0, 1.3, 0)
				run(2)
				tap(hitter, Command.FIRE)
				run(20)
				hits += int(other.health < 200)
				# and at a bell on the other side
				var bell = Session.things.add(other, Kit.TWO, there + way * 1.4, tick, tick + 1, tick + 200, 300)
				bell.ability = Heroes.all()[SUNDAY].abilities[Kit.TWO]
				if from_in:
					run(40)
					tap(hitter, Command.FIRE)
					run(20)
					dents += int(bell.health < 300)
		# the same blow with no door between
		fresh()
		var hitter := someone(0, YARD, SUNDAY, YARD + Vector3(0, 1.3, -2.3))
		var other := someone(1, YARD + Vector3(0, 0, -2.3))
		run(2)
		tap(hitter, Command.FIRE)
		run(20)
		control += int(other.health < 200)
	check(hits == 0 and control == 12, "no swing goes through a tunnel door, from outside, inside or the doorway (%d of 36; %d of 12 with no door)" % [hits, control])
	check(dents == 0, "nor hurts a bell on the other side (%d)" % dents)
	fresh()
	var ringer := someone(0, YARD, SUNDAY, YARD + Vector3(0, 1.3, -3))
	var target = Session.things.add(someone(1, YARD + Vector3(9, 0, 9), SUNDAY), Kit.TWO, YARD + Vector3(0, 0, -3), tick, tick + 1, tick + 200, 300)
	run(3)
	tap(ringer, Command.FIRE)
	run(20)
	check(target.health == 245, "(which the same blow does with nothing between)")

	# Toll goes through walls, but not into an open room
	for open: bool in [true, false]:
		fresh()
		Session.rooms.reset(open)
		var spot := MapData.tunnel_spots(0, 0)[0]
		s = someone(0, MapData.room_doors(0, 0)[0].out, SUNDAY)
		var guest := someone(1, spot)
		full(s)
		run(3)
		tap(s, Command.ULTIMATE)
		run(108)
		check(s.global_position.distance_to(spot) < 14 and (guest.kit.status[0] == 0) == open, "Toll %s" % ("spares whoever is in their own open room" if open else "reaches them in one that is shut"))
