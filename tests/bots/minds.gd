extends "res://tests/cart/cart_test.gd"
## What the bots know and how they fight, on the real map, ticked by hand.
##   tests/bots/minds.sh            everything
##   tests/bots/minds.sh aim        one part

const Level := preload("res://bots/level.gd")
const React := preload("res://bots/react.gd")

const INES := 2
const KOSHEN := 3
const Lamp := preload("res://abilities/merjensy_lamp.gd")


func _init() -> void:
	parts = ["level", "sight", "aim", "claws", "lines", "stands", "wait", "leave", "load", "lamps"]


func _level() -> void:
	check(Level.NAMES == ["easy", "normal", "hard"], "three levels: %s" % [Level.NAMES])
	game.bot_level = "hard"
	fresh()
	check(game.bots.crews[0].level.name == "hard" and game.bots.crews[1].level.name == "hard", "the host's setting reaches both crews")
	game.bot_level = "easy"
	check(game.bots.crews[1].level.name == "easy", "at once, in the middle of a match too")
	game.bot_level = "nonsense"
	check(game.bot_level == "normal", "a name that is none means normal")
	var e := Level.of("easy")
	var n := Level.of("normal")
	var h := Level.of("hard")
	check(e.reaction > n.reaction and n.reaction > h.reaction and h.reaction > 0.2, "slower to faster, never faster than a person")
	check(e.wander > n.wander and n.wander > h.wander and h.wander * h.steady > 0.3, "and never perfect")


## Nobody knows what no one could have seen or heard.
func _sight() -> void:
	fresh()
	var bot := _bot(0, YARD, YARD)
	var me: Player = bot[0]
	var mind: Brain = bot[1]
	var far := someone(1, Vector3(40, 0, 0))
	run(120)
	check(mind.ken.all.is_empty() and not mind._target, "somebody at the other end, walls between: not known of")
	far.place(YARD + Vector3(-9, 0, 0), 0) # behind its back
	far.safe_until = 0
	mind._yaw = -PI / 2 # looks toward +x
	mind._hand.reset(-PI / 2)
	mind._target = null
	mind.eyes = [YARD + Vector3(30, 0, 0)] as Array[Vector3]
	run(30)
	check(not mind._target, "standing still behind its back: not seen")
	Session.server.damage(me, 20, far.id)
	run(50)
	check(mind._target == far, "but turned to once it has been shot")
	far.place(Vector3(40, 0, 0), 0)
	run(240)
	check(not mind._target and mind.ken.foes(tick, 150).is_empty(), "gone, and forgotten where")


## How much of it hits, by level, on somebody who steps from side to side.
func _aim() -> void:
	var share := {}
	var first := {}
	for level: String in Level.NAMES:
		var hits := 0
		var shots := 0
		var waited := 0
		for k in 6:
			fresh()
			var bot := _bot(0, YARD, YARD)
			bot[1].rng.seed = k + 1
			bot[1].level = Level.of(level)
			var foe := someone(1, YARD + Vector3(0, 0, -14))
			foe.health = 200
			var began := tick
			var fired := -1
			var n := judged.size()
			for i in 360:
				foe.health = 200
				bot[0].health = bot[0].hero.health
				keys[foe.id] = Command.RIGHT if (i / 40) % 2 else Command.LEFT
				run(1)
				if fired < 0 and judged.size() > n:
					fired = tick - began
			waited += fired if fired >= 0 else 360
			for j: Dictionary in judged:
				shots += 1
				hits += int(j.victim != 0 if j.has("victim") else false)
		share[level] = float(hits) / maxi(1, shots)
		first[level] = waited / 6.0 / 60.0
		check(shots > 40, "%s: first shot after %.2f s, %d of %d hit (%.0f%%)" % [level, first[level], hits, shots, share[level] * 100])
	check(share.easy < share.normal and share.normal < share.hard and share.hard < 0.8 and share.easy > 0.08, "better by level, never perfect, never hopeless")
	check(first.easy > first.normal and first.normal > first.hard and first.hard > 0.2, "and quicker")


## The fault this began with: Koshen walked into the cart to get at somebody on the other side.
func _claws() -> void:
	fresh()
	put(0, 0.5)
	var c := pose()
	var bot := _bot(1, c * Vector3(0.2, 0, 3.6), c * Vector3(0, 0, -4.5))
	Session.set_hero(bot[0], KOSHEN)
	bot[0].place(c * Vector3(0.2, 0.05, 3.6), 0)
	bot[0].safe_until = 0
	var foe := someone(0, c * Vector3(0, 0, -4.0))
	bot[1]._target = foe
	var took := 0
	while took < 400 and bot[0].global_position.distance_to(foe.global_position) > 2.6:
		bot[1]._target = foe
		bot[1]._last_seen = tick
		run(1)
		took += 1
	check(took < 300, "Koshen gets round the cart to whoever is behind it, %.1f s" % (took / 60.0))


## The fault this began with: on top of the cart they pushed against its load for eight seconds, on the way to the other side.
func _load() -> void:
	var worst := 0
	for spot: Vector3 in [Vector3(0.07, 1.25, -2.4), Vector3(0, 1.25, 2.4), Vector3(-1.7, 1.25, 1.2), Vector3(0.6, 2.2, 0.5)]:
		for to: Vector3 in [Vector3(1.98, 0, 3.0), Vector3(-1.98, 0, -3.0), Vector3(3, 0, 0), Vector3(-3, 0, 0.5)]:
			fresh()
			put(0, 0.0) # as it stands on the point: the middle of it, under the load, is a place on their way
			var c := pose()
			var bot := _bot(0, c * spot, c * to)
			bot[0].place(c * spot, 0)
			bot[0].safe_until = 0
			var took := 0
			while took < 400 and (took < 10 or (c.affine_inverse() * bot[0].global_position).y > 0.4):
				run(1)
				took += 1
			worst = maxi(worst, took)
	check(worst < 100, "off the ledge and the load of the cart in %.1f s at most" % (worst / 60.0))


## Recall is called through somebody: they step off the line. How soon is a matter of luck, so five of them.
func _lines() -> void:
	var called := 0
	var off: Array[float] = []
	for k in 5:
		fresh()
		var ines := someone(1, YARD + Vector3(0, 0, 14), INES)
		var bot := _bot(0, YARD, YARD)
		bot[1].rng.seed = k + 1
		run(5)
		bot[1].level = Level.of("hard")
		React.Shots.add_mark(Session.server, ines, tick, YARD + Vector3(0, 1.3, -10))
		React.Shots.predict(ines, tick, YARD + Vector3(0, 1.3, -10))
		run(20)
		bot[0].place(YARD + Vector3(0, 0.05, 0), 0)
		bot[0].safe_until = 0
		aims[ines.id] = YARD + Vector3(10, 1, 14)
		keys[ines.id] = Command.ABILITY_1
		run(2)
		keys[ines.id] = 0
		called += int(ines.kit.phase[React.Kit.ONE] == React.Phase.WINDUP)
		run(33)
		off.append(snappedf(absf(bot[0].global_position.x - YARD.x), 0.1))
	off.sort()
	check(called == 5, "Recall is called")
	check(off[0] >= 0.5 and off[1] > 0.7, "and the bot on the line steps off it, m: %s" % [off])


## People come and go in the middle of a fight. Whoever is gone is gone from every mind, and nobody stumbles over it.
func _leave() -> void:
	fresh()
	game.rules.debug_skip_vote()
	var ids := []
	for i in 10:
		var p: Player = game.bots.add(i % 2)
		p.place(Vector3((-6.0 if i % 2 == 0 else 6.0), 0.4, -4 + i), 0)
		p.safe_until = 0
		ids.append(p.id)
	_with_bots(200)
	var known: int = game.bots.crews[0].ken.all.size() + game.bots.crews[1].ken.all.size()
	check(known >= 4, "in the fight they know of each other (%d)" % known)
	for id: int in ids.slice(0, 5):
		game.bots.remove(id)
		await get_tree().process_frame # now they are really gone
		_with_bots(20)
	for i in 3:
		game.bots.add(i % 2)
	_with_bots(300)
	var gone := 0
	for crew: RefCounted in game.bots.crews:
		for s in crew.ken.foes(tick, 9999):
			gone += int(not is_instance_valid(s.p) or not Session.players.has(s.p.id))
	check(Session.players.size() == 8, "five leave and three come: %d are there" % Session.players.size())
	check(gone == 0, "nobody is remembered who has gone (%d)" % gone)


## The bots and the rules, without the game that fills up the crews.
func _with_bots(ticks: int) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		game.bots.step(game.rules, tick)


## Every place to stand is one.
func _stands() -> void:
	var nav: Nav = game.bots.nav
	var wrong := 0
	var alone := 0
	for i in nav.stands.size():
		wrong += int(blocked(nav.stands[i] + Vector3(0, 0.25, 0))) # some are on a ramp
		var way := nav.path(Vector3(-62, 0, 0), nav.stands[i]) if i % 7 == 0 else PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
		alone += int(i % 7 == 0 and way.is_empty())
	check(nav.stands.size() > 900 and wrong < nav.stands.size() / 50, "%d places to stand, %d with no room for a body" % [nav.stands.size(), wrong])
	check(alone == 0, "a way to every one of them")


## Beaten off, the ones who are left wait for the others instead of going in one by one.
func _wait() -> void:
	fresh()
	game.rules.debug_skip_vote()
	run(1, true)
	var crew: RefCounted = game.bots.crews[0]
	var mine: Array[Player] = []
	for i in 5:
		mine.append(game.bots.add(0))
	for p in mine:
		p.place(Vector3(-79, 0.05, -4 + p.slot), 0)
	mine[0].place(Vector3(-9, 0.05, 1), 0)
	var foes := [someone(1, Vector3(3, 0.4, 0)), someone(1, Vector3(4, 0.4, 3)), someone(1, Vector3(5, 0.4, -3))]
	for f: Player in foes:
		crew.ken.see(f, tick)
	crew._round = game.rules.round_number
	crew._since = tick - 1000
	crew._playing = true
	crew._mode = crew.GO
	crew.orders(game.rules.public_state(0), mine, tick)
	check(crew._mode == crew.GATHER and game.bots.brains[mine[0].id].crew_job == "gather", "one in the hall against three: back, to meet the others")
	for p in mine:
		p.place(crew._side(Vector3(crew.STREET.x, 0.05, crew._wing * -crew.STREET.z)), 0)
	crew.orders(game.rules.public_state(0), mine, tick + 60)
	check(crew._mode == crew.GO, "together again: in they go")
	var ways := {}
	for p in mine:
		ways[str(game.bots.brains[p.id].via)] = true
	check(ways.size() >= 2, "by %d different ways" % ways.size())


## Merjensy's lamps are for healing: at whoever is hurt, not at a place on the map; fed when it is bad; moved when needed.
func _lamps() -> void:
	var by := func(m: Player, q: Player) -> bool:
		var lamps: Lamp = m.hero.abilities[Lamp.Kit.TWO]
		return lamps.lamps(Session.things, m, tick).any(func(t: RefCounted) -> bool:
			return Lamp.reaches(get_world_3d().direct_space_state, Session.things, t.pos, lamps.light, q.global_position, tick))
	var out := func(m: Player) -> int: return Lamp.count(m.kit, Lamp.OUT)
	fresh()
	var bot := _healer(yard)
	var m: Player = bot[0]
	var well := someone(0, yard + Vector3(0, 0, 14))
	run(180)
	check(out.call(m) == 0, "alone with a friend far off who lacks nothing: she keeps her lamps")
	well.place(yard + Vector3(4, 0.05, 6), 0)
	Session.server.damage(well, 90)
	var from := tick
	while tick - from < 300 and not by.call(m, well):
		run(1)
	check(by.call(m, well), "a friend is hurt: a lamp shines on them after %.1f s" % ((tick - from) / 60.0))
	var was := well.health
	run(120)
	check(well.health > was + 30, "and they get well (%d to %d)" % [was, well.health])

	fresh()
	bot = _healer(yard)
	m = bot[0]
	var one := someone(0, yard + Vector3(-2.5, 0, 7))
	var two := someone(0, yard + Vector3(2.5, 0, 7))
	Session.server.damage(one, 80)
	Session.server.damage(two, 80)
	run(150)
	check(by.call(m, one) and by.call(m, two) and out.call(m) == 1, "two hurt friends five metres apart: one lamp for both (%d out)" % out.call(m))

	fresh()
	bot = _healer(yard)
	m = bot[0]
	one = someone(0, yard + Vector3(0, 0, 7))
	Session.server.damage(one, one.health - 40)
	var lit := 0
	var fed := 0
	for i in 230:
		run(1)
		for t: RefCounted in Session.things.all:
			if t.ability is Lamp and t.stands(tick) and one.health < 180:
				lit += 1
				fed += int(t.extra & Lamp.FED != 0)
	check(lit > 40 and fed > lit * 0.75, "somebody nearly down with nobody to shoot at: she feeds their lamp, %d%% of the time it is lit" % (100 * fed / maxi(1, lit)))

	fresh()
	bot = _healer(yard)
	m = bot[0]
	for i in 3: # all out, by places where nobody is any more
		var lamps: Lamp = m.hero.abilities[Lamp.Kit.TWO]
		m.kit.spot = yard + Vector3(-9 + i, 0, -9)
		Lamp._put(m.kit, i, Lamp.OUT, 1, i + 1)
		lamps.on_server(Session.server, m, Command.new(), Lamp.Moment.START, m.eye())
	run(5)
	one = someone(0, yard + Vector3(3, 0, 6))
	Session.server.damage(one, 90)
	run(200)
	check(out.call(m) == 3 and by.call(m, one), "all three out elsewhere: the oldest is brought to whoever is hurt now")


func _healer(at: Vector3) -> Array:
	var bot := _bot(0, at, at)
	Session.set_hero(bot[0], Heroes.find("merjensy"))
	bot[0].place(at + Vector3(0, 0.05, 0), 0)
	bot[0].safe_until = 0
	return bot
