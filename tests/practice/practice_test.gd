extends Node3D
## The practice yard, run as the game runs it: the real main scene, one player moved by this test, and the
## server ticked by hand.
##   tests/practice/practice.sh                  everything
##   tests/practice/practice.sh kits climb       some parts

const Main := preload("res://main/main.gd")
const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Yard := preload("res://map/yard/yard.gd")
const Practice := preload("res://main/practice.gd")
const Phase := Ability.Phase

const KITS := ["sunday", "ines", "koshen", "merjensy", "morra", "moda", "reva", "azza", "sella", "mender", "bali", "lejen"]

const PARTS := ["enter", "kits", "dummies", "friends", "switches", "heart", "climb", "out", "leave"]

var main: Main
var game: Game
var tick := 1000
var failed := 0
var passed := 0
var buttons := 0 # what the player holds
var aim := Vector3.INF # what they look at
var yaw := 0.0
var hits := 0 # damage numbers the player was told of
var down_at := 0


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	Session.local_brain = _brain
	main = Main.new()
	main.options = {"scripted": "1", "map": "hill", "practice": "1", "hero": "moda", "no-pick": "1"} # champ select: tests/main/champ_test.gd
	add_child(main)
	game = main.game
	for i in 6:
		await get_tree().physics_frame
	check(game.practice != null and MapData.key == MapData.YARD and Session.local != null and Session.local.hero.key == "moda", "--practice --hero=moda stands in the yard at once")
	main.ui.port = 38411
	var args := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	for part: String in PARTS:
		if args and part not in args:
			continue
		print("== ", part)
		await call("_" + part)
	print("%d passed, %d failed" % [passed, failed])
	Session.leave()
	get_tree().quit(1 if failed else 0)


func _brain(p: Player, c: Command) -> void:
	c.buttons = buttons
	if aim != Vector3.INF:
		c.aim_at(p.eye(), aim)
	else:
		c.yaw = yaw
		c.pitch = 0.0


## Ticks by hand from here on: the clock of the session would tick as the machine pleases.
func run(ticks: int) -> void:
	NetworkTime.stop()
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)
		if game.practice:
			game.practice.tick(tick)


func enter(hero := "sunday") -> void:
	main.ui.yard(hero)
	NetworkTime.stop()
	for i in 3:
		await get_tree().physics_frame
	run(2)


func me() -> Player:
	return Session.local


func _enter() -> void:
	await leave()
	check(game.practice == null and MapData.key == "hill" and me() == null, "left: the menu, the map as it was")
	main.ui._menu.practice_button.pressed.emit()
	await settle()
	check(game.practice != null and MapData.key == MapData.YARD and main.map.name == "Map", "the menu button: in the yard")
	check(Session.enet == null and Session.gate == null, "nothing listens")
	check(multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "no network peer")
	check(me() != null and me().hero.key == "moda", "as whoever was last tried out")
	check(game.practice.dummies.size() == 16, "16 dummies (%d)" % game.practice.dummies.size())
	check(Session.players.size() == 17 and game.bots == null and game.rules == null, "no bots of a match, no round")
	run(60)
	check(me().global_position.distance_to(Vector3(-27.5, 1.2, 0)) < 0.2, "on the deck (%v)" % me().global_position)
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.ui.hud.visible and not main.ui._map.visible and not main.ui._countdown.visible and main.ui.yard_panel.visible, "the HUD without minimap or clock")
	check(not main.ui._vote.visible and not main.ui._routes.visible and not main.ui._corner.visible and not main.ui._finish.visible, "no pick, vote or finish screen")


func settle() -> void:
	NetworkTime.stop()
	for i in 3:
		await get_tree().physics_frame
	run(2)


func leave() -> void:
	buttons = 0
	aim = Vector3.INF
	await game.flow.leave()
	await get_tree().physics_frame


func in_yard(hero: String) -> void:
	if not game.practice:
		main.ui.yard(hero)
		await settle()
	game.practice.reset_all()
	game.practice.set_hero(hero)
	buttons = 0
	aim = Vector3.INF
	run(2)


func stand(at: Vector3, facing: float) -> void:
	me().place(at + Vector3(0, 0.03, 0), facing)
	yaw = facing
	aim = Vector3.INF
	buttons = 0
	run(20)


func dummy_near(at: Vector3) -> Player:
	var best: Player
	for id: int in game.practice.dummies:
		var p: Player = Session.players[id]
		if not best or p.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = p
	return best


## Presses a slot for `held` ticks and runs `after` more. True if it began.
func press(slot: int, held: int, after: int) -> bool:
	var began := false
	var bit: int = Kit.BUTTONS[slot]
	for i in held + after:
		if i < held:
			buttons |= bit
		else:
			buttons &= ~bit
		run(1)
		for m: Array in me().kit.moments:
			began = began or m[0] == slot
		if watching:
			look()
	return began


## What an ability did besides damage, gathered while it runs.
var watching := false
var did := {}
var _things := 0
var _from := {}


func watch() -> void:
	did = {}
	watching = true
	_things = Session.things.all.size()
	_from = {}
	for p: Player in Session.players.values():
		_from[p.id] = p.global_position


func look() -> void:
	var p := me()
	if Session.things.all.size() > _things:
		did["thing"] = true
	if Session.things.all.size() < _things:
		did["popped"] = true
	if Session.things.all.any(func(t: RefCounted) -> bool: return t.health > 400):
		did["opened"] = true
	if p.kit.speed() > 1.05:
		did["faster"] = true
	if p.global_position.distance_to(_from[p.id]) > 2.0:
		did["moved"] = true
	if p.kit.unseen():
		did["unseen"] = true
	if p.kit.shield() > 0.0 or Session.things.extra_health(p, tick) > 0:
		did["shield"] = true
	for id: int in game.practice.dummies:
		var d: Player = Session.players[id]
		if game.practice.dummies[id].kind != "still":
			continue
		if d.global_position.distance_to(_from[id]) > 0.3:
			did["pushed"] = true
		if d.kit.status != PackedByteArray([0, 0, 0]):
			did["status"] = true
		if Session.reveals.shows(me().crew, d.slot) or not Session.reveals.said(me().crew, tick).is_empty():
			did["revealed"] = true


func _kits() -> void:
	for key: String in KITS:
		await in_yard(key)
		var hero: RefCounted = me().hero
		game.practice.set_no_waits(true)
		if hero.gun != null and not hero.used.has(Kit.WEAPON):
			game.practice.dealt = Practice.Burst.new()
			stand(Yard.PIT + Vector3(-8, 0, -0.8), -PI / 2)
			aim = dummy_near(Yard.PIT + Vector3(-0.8, 0, -0.8)).center()
			press(Kit.WEAPON, 90, 30)
			check(game.practice.dealt.total > 0.0, "%s: her gun hits (%d)" % [key, game.practice.dealt.total])
		var names := []
		var bad := []
		var dealt := 0.0
		for slot: int in hero.used:
			var a: Ability = hero.abilities[slot]
			if a.passive:
				continue
			if key != "morra": # her kite flies on
				Session.things.clear(-1, tick)
			game.practice.dealt = Practice.Burst.new()
			for id: int in game.practice.dummies:
				var d: Player = Session.players[id]
				d.kit.reset()
				Session.server.respawn(d)
			# the attack from arm's length, the rest from a throw away
			var close := slot == Kit.WEAPON and key in ["sunday", "koshen", "reva", "bali"]
			stand(Yard.PIT + Vector3(-2.6 if close else -5.8, 0, -0.8), -PI / 2)
			game.practice.fill_ultimate()
			aim = Yard.PIT + Vector3(-0.8, 1.0, -0.8)
			if key == "morra": # she needs her kite well up
				run(600)
			if key == "ines" and slot != Kit.WEAPON: # her cards hang where she missed: two beside the group
				for i in 2:
					aim = Yard.PIT + Vector3(-4.0, 0.3, -1.8 + 2.0 * i)
					press(Kit.WEAPON, 4, 60)
				aim = preload("res://abilities/ines_shots.gd").hanging(me(), tick)[-1].at
			if key == "sella" and slot == Kit.ALT: # her pods, ripening on the floor among them
				aim = Yard.PIT + Vector3(-4.0, 0, 3.0)
				press(Kit.WEAPON, 90, 90)
			if key == "mender" and slot == Kit.ALT: # it is for a friend
				var mate := dummy_near(Yard.FRIENDS[0])
				stand(mate.global_position + Vector3(-5, 0, 0), -PI / 2)
				aim = mate.center()
			if key == "koshen" and slot == Kit.TWO: # it looks at the ground
				aim = me().global_position + Vector3(8, 0, 0)
			if key == "merjensy" and slot == Kit.ONE: # it bursts a planted lamp
				press(Kit.TWO, 4, 60)
			if key == "azza" and a.get_script().resource_path.ends_with("frost.gd"): # it goes on the floor
				aim = Yard.PIT + Vector3(-0.8, 0, -0.8)
			watch()
			var began := false
			if slot == Kit.WEAPON:
				began = press(slot, 90, 60) or game.practice.dealt.total > 0.0
			elif key == "lejen" and slot != Kit.ALT: # neither does anything to anybody by itself: he shoots in it
				began = press(slot, 6, 60)
				press(Kit.WEAPON, 40, 200)
			else:
				began = press(slot, 6, 240)
			if key == "bali" and slot == Kit.ONE: # no vault without his spear: it comes home first
				run(180)
			dealt += game.practice.dealt.total
			var what: String = a.get_script().resource_path.get_file().get_basename()
			names.append("%s %d%s" % [what, game.practice.dealt.total, "".join(did.keys().map(func(k: String) -> String: return " " + k))])
			if not began or did.is_empty() and game.practice.dealt.total <= 0.0:
				bad.append(what)
			watching = false
		check(bad.is_empty() and (dealt > 0.0 or hero.gun != null), "%s: every ability goes off%s (%s)" % [key, "" if bad.is_empty() else ", NOT " + ", ".join(bad), ", ".join(names)])
		run(120)


func _dummies() -> void:
	await in_yard("sunday")
	var p := dummy_near(Vector3(-9.5, 0, -20))
	var home: Vector3 = game.practice.dummies[p.id].home
	var server: RefCounted = Session.server
	check(p.health == 200 and p.hero.health == 200, "a full hero's health")
	var before := hits
	me().hit_landed.connect(func(_v: int, _d: int) -> void: hits += 1, CONNECT_ONE_SHOT)
	server.damage(p, 50, 1)
	check(p.health == 150 and hits > before, "takes damage and the number shows")
	run(170)
	check(p.health >= 150 and p.health < 200, "not whole before 3 s (%d)" % p.health)
	run(20)
	check(p.health == 200, "whole 3 s after the last hit (%d)" % p.health)
	server.damage(p, 500, 1)
	check(not p.alive, "dies")
	run(100)
	check(not p.alive, "not back before 2 s")
	run(30)
	check(p.alive and p.health == 200 and p.global_position.distance_to(home) < 0.3, "back after 2 s, in its place (%v)" % p.global_position)
	check(not p.protected, "and not protected")
	p.fling(Vector3(6, 6, 3))
	server.damage(p, 10, 1)
	run(60)
	check(p.global_position.distance_to(home) > 1.5, "a push moves it (%.1f m)" % p.global_position.distance_to(home))
	run(180)
	check(p.global_position.distance_to(home) < 0.3, "and it goes back to its place (%.2f m off)" % p.global_position.distance_to(home))
	p.kit.affect(Kit.SLOW, 60, 50)
	check(p.kit.status[Kit.SLOW] > 0 and p.kit.speed() < 1.0, "takes a slow")
	# those that walk
	var movers := {}
	for id: int in game.practice.dummies:
		var d: RefCounted = game.practice.dummies[id]
		if d.kind in ["walk", "run", "jump"]:
			movers[d.kind] = Session.players[id]
	var far := {"walk": 0.0, "run": 0.0, "jump": 0.0}
	var high := 0.0
	var was := {}
	for k: String in movers:
		was[k] = movers[k].global_position
	var zs := {"walk": Vector2(99, -99), "run": Vector2(99, -99), "jump": Vector2(99, -99)}
	for i in 600:
		run(1)
		for k: String in movers:
			var at: Vector3 = movers[k].global_position
			far[k] += Vector2(at.x - was[k].x, at.z - was[k].z).length()
			was[k] = at
			zs[k] = Vector2(minf(zs[k].x, at.z), maxf(zs[k].y, at.z))
		high = maxf(high, movers.jump.global_position.y)
	check(far.walk / 10.0 > 2.3 and far.walk / 10.0 < 3.0, "the slow one walks at %.1f m/s" % (far.walk / 10.0))
	check(far.run / 10.0 > 6.3 and far.run / 10.0 < 7.2, "the fast one runs at %.1f m/s" % (far.run / 10.0))
	check(high > 1.0, "the third jumps (%.1f m)" % high)
	check(zs.walk.y - zs.walk.x > 9.0 and zs.run.y - zs.run.x > 9.0 and zs.jump.y - zs.jump.x > 9.0, "to and fro over ten metres")
	# the lane is the metres it says
	var off := 0.0
	var line := Vector3(Yard.LINE.x, 0, Yard.LINE.z)
	for l in Yard.LANE:
		var at := Vector3(Yard.LINE.x + sqrt(l.x * l.x - l.y * l.y), 0, Yard.LINE.z + l.y)
		var there := dummy_near(at)
		off = maxf(off, absf(there.global_position.distance_to(line) - l.x))
	check(off < 0.1, "dummies at 5, 10, 15, 20, 30 and 40 m (%.2f m off at most)" % off)
	# each can be hit from the line
	var blind := []
	stand(line, -PI / 2)
	for l in Yard.LANE:
		var there := dummy_near(Vector3(Yard.LINE.x + sqrt(l.x * l.x - l.y * l.y), 0, Yard.LINE.z + l.y))
		var shot: Dictionary = Session.server.trace(me(), Command.new(), me().eye(), (there.center() - me().eye()).normalized(), 60.0)
		if shot.victim != there:
			blind.append(l.x)
	check(blind.is_empty(), "none stands in front of another (%s)" % str(blind))


func _friends() -> void:
	await in_yard("merjensy")
	var friends: Array[Player] = []
	for id: int in game.practice.dummies:
		if game.practice.dummies[id].kind == "friend":
			friends.append(Session.players[id])
	check(friends.size() == 2 and friends[0].crew == me().crew, "two friends")
	run(60 * 6)
	var low := friends[0].health
	check(low < 140 and low > 60, "they lose health by themselves (%d after 6 s)" % low)
	run(60 * 20)
	check(friends[0].health == 60 and friends[1].health == 60 and friends[0].alive, "and stop at 30%% (%d, %d)" % [friends[0].health, friends[1].health])
	stand(friends[0].global_position + Vector3(-5, 0, 0), -PI / 2)
	aim = friends[0].global_position + Vector3(-1.5, 0, 0)
	press(Kit.TWO, 4, 360)
	check(friends[0].health > 90 and game.practice.healed.total > 30.0, "her lamp heals one (%d, %d shown)" % [friends[0].health, game.practice.healed.total])
	check(game.practice.healed.per_second() > 5.0, "and how much a second (%.0f)" % game.practice.healed.per_second())
	await in_yard("morra")
	run(60 * 26)
	var had := friends[0].health
	stand(friends[0].global_position + Vector3(-2, 0, 0), -PI / 2)
	run(600)
	check(had < 80 and friends[0].health > had + 15 and game.practice.healed.total > 60.0, "morra: the shade of her kite heals one (%d to %d, %d healed)" % [had, friends[0].health, game.practice.healed.total])
	await in_yard("mender")
	run(60 * 26)
	had = friends[0].health
	stand(friends[0].global_position + Vector3(-5, 0, 0), -PI / 2)
	aim = friends[0].center()
	press(Kit.ALT, 4, 300)
	check(had < 80 and friends[0].health > had + 60 and game.practice.healed.total > 60.0, "jubal: a quill heals one (%d to %d, %d healed)" % [had, friends[0].health, game.practice.healed.total])


func _switches() -> void:
	await in_yard("sunday")
	var at := Yard.SHOOTER + Vector3(-12, 0, 3)
	stand(at, -PI / 2)
	run(300)
	var full: int = me().hero.health
	check(me().health == full, "nothing shoots while that is off")
	game.practice.set_shooting(true)
	run(600)
	var lost := full - me().health
	check(lost >= 30 and lost <= 110, "switched on it shoots, softly (%d in 10 s)" % lost)
	stand(Vector3(Yard.COVER[0] - 0.7, 0, 7.5), -PI / 2)
	run(300) # whole again behind the sacks
	var had := me().health
	run(300)
	check(me().health >= had, "not through the sacks (%d to %d)" % [had, me().health])
	game.practice.set_shooting(false)
	stand(at, -PI / 2)
	Session.server.damage(me(), 1000, 0)
	run(130)
	check(me().alive and me().health == full and me().global_position.distance_to(Vector3(-27.5, 1.2, 0)) < 0.3, "dead, one is back on the deck after 2 s")

	aim = Vector3.INF
	stand(Yard.PIT + Vector3(-6, 0, 0), -PI / 2)
	press(Kit.ONE, 4, 200) # the ring stands for two seconds before the wait begins
	check(me().kit.phase[Kit.ONE] == Phase.WAITING, "waits as in a match (%d ticks left)" % me().kit.left[Kit.ONE])
	game.practice.set_no_waits(true)
	run(2)
	check(me().kit.phase[Kit.ONE] == Phase.READY and press(Kit.ONE, 4, 200) and me().kit.phase[Kit.ONE] == Phase.READY, "no waits: ready again at once")
	game.practice.set_no_waits(false)
	press(Kit.ONE, 4, 200)
	check(me().kit.phase[Kit.ONE] == Phase.WAITING, "off again: waits")
	check(me().kit.charge < me().hero.charge, "the ultimate builds up as in a match")
	game.practice.fill_ultimate()
	check(me().kit.can_use(Kit.ULTIMATE), "ultimate ready")

	var cart: RefCounted = Session.cart
	var from: Vector3 = cart.at(tick).origin
	run(120)
	check(cart.is_here() and cart.at(tick).origin.distance_to(from) < 0.01, "the cart stands")
	game.practice.set_cart(true)
	run(60 * 10)
	var gone: float = cart.at(tick).origin.distance_to(from)
	check(gone > 4.0 and gone < 12.0, "switched on it goes, slowly (%.1f m in 10 s)" % gone)
	stand(cart.at(tick).origin + Vector3(0, 2.3, 0), 0)
	run(30)
	var rides: Vector3 = me().global_position - cart.at(tick).origin
	run(240)
	var still: Vector3 = me().global_position - cart.at(tick).origin
	check(me().grounded and me().global_position.y > 1.0 and still.length() - rides.length() < 0.6, "one can ride it (%.1f m from its middle, then %.1f)" % [rides.length(), still.length()])
	stand(Vector3(-20, 0, 0), 0)
	# a whole lap: it comes round with no jump
	var worst := 0.0
	var was: Vector3 = cart.at(tick).origin
	for i in 60 * 105:
		run(1)
		var now: Vector3 = cart.at(tick).origin
		worst = maxf(worst, now.distance_to(was))
		was = now
	check(worst < 0.05, "round its loop without a jump (%.3f m a tick at most)" % worst)
	game.practice.set_cart(false)
	run(30)
	game.practice.set_hero("moda")
	check(me().hero.key == "moda" and me().global_position.distance_to(Vector3(-20, 0, 0)) < 0.3, "another hero, in the same place")
	game.practice.set_no_waits(true)
	game.practice.set_shooting(true)
	game.practice.set_cart(true)
	me().kit.charge = 100
	game.practice.reset_all()
	run(5)
	check(not game.practice.no_waits and not game.practice.dummies_shoot and not game.practice.cart_moves and me().kit.charge < 20 and Session.things.all.is_empty()
			and me().global_position.distance_to(Vector3(-27.5, 1.2, 0)) < 0.3 and cart.at(tick + 60).origin.distance_to(from) < 0.2, "reset: as it was on the way in")


## Anka's ultimate can be tried though nothing here kills: its key drops her, and once more brings her back.
func _heart() -> void:
	await in_yard("anka")
	stand(Vector3(-27, 0, 0), 0.0)
	me().kit.charge = 0
	press(Kit.ULTIMATE, 2, 10)
	check(me().alive, "Anka, not charged: E does nothing")
	game.practice.fill_ultimate()
	press(Kit.ULTIMATE, 2, 200)
	var at: Vector3 = me().global_position
	check(not me().alive, "charged: E drops her, and she still lies there after 3.3 s, longer than anybody else in here")
	press(Kit.ULTIMATE, 2, 130)
	check(me().alive and me().health == 240 + me().kit.mods.card("second_wind") and me().global_position.distance_to(at) < 0.1, "E again: up where she fell with 240 and her card (%s, %d)" % [me().alive, me().health])
	game.practice.fill_ultimate()
	press(Kit.ULTIMATE, 2, 300)
	check(me().alive and me().health == me().max_health(), "not pressed: back on the deck as anybody")


func _climb() -> void:
	await in_yard("sunday")
	var z := (Yard.CLIMB_Z.x + Yard.CLIMB_Z.y) / 2.0
	for i in range(1, 4):
		var floor_y := Yard.STEP_UP * (i - 1)
		var edge: float = Yard.CLIMB_X[i]
		# a plain jump: pressed clear of the wall, then on toward it
		stand(Vector3(edge - 1.6, floor_y, z), -PI / 2)
		var top := 0.0
		for k in 60:
			buttons = Command.FORWARD | (Command.JUMP if k == 0 else 0)
			run(1)
			top = maxf(top, me().global_position.y)
		check(me().global_position.y < floor_y + 0.5, "ledge %d: a plain jump does not reach it (%.2f m, ends at %.2f)" % [i, top - floor_y, me().global_position.y - floor_y])
		stand(Vector3(edge - 0.6, floor_y, z), -PI / 2)
		for k in 60:
			buttons = Command.FORWARD | (Command.JUMP if k == 0 else 0)
			run(1)
		check(absf(me().global_position.y - (floor_y + Yard.STEP_UP)) < 0.1, "ledge %d: a jump into its wall does (%.2f m up)" % [i, me().global_position.y - floor_y])
	# all three in one go, holding jump
	stand(Vector3(16, 0, z), -PI / 2)
	for k in 60 * 8:
		buttons = Command.FORWARD | Command.JUMP
		run(1)
		if me().global_position.y > Yard.STEP_UP * 3 - 0.1 and me().grounded:
			break
	check(me().global_position.y > Yard.STEP_UP * 3 - 0.1, "the climb from the floor to the top (%.2f m)" % me().global_position.y)
	# the run over the gaps, jumping at each edge
	stand(Vector3(-23, 0, 21), -PI / 2)
	var over := 0
	var held := false
	for k in 60 * 8:
		var x := me().global_position.x
		var jump := false
		for edge: float in [Yard.RUN[0].y, Yard.RUN[1].y, Yard.RUN[2].y, Yard.RUN[3].y]:
			jump = jump or x > edge - 0.5 and x < edge + 0.2 and me().grounded
		buttons = Command.FORWARD | (Command.JUMP if jump else 0)
		run(1)
		if x > Yard.LEDGE[0] and me().global_position.y > Yard.LEDGE[2] - 0.2:
			over = 1
			break
	check(over == 1, "the run: three gaps and the ledge, at %.1f m up" % me().global_position.y)


func inside(what: String, worst: Array) -> void:
	var p := me().global_position
	if absf(p.x) > Yard.HALF.x or absf(p.z) > Yard.HALF.y or p.y < -0.2:
		worst.append([what, p])


func _out() -> void:
	await in_yard("sunday")
	var worst := []
	var spots := []
	for x in [-29.0, -22.0, -14.0, -5.0, 2.0, 12.0, 24.0, 29.0]:
		spots.append([Vector3(x, 0, -21), 0.0])
		spots.append([Vector3(x, 0, 16.0 if x > 18.0 else 17.0 if x > -18.0 else 17.5), PI])
	for z in [-21.0, -12.0, -4.0, 4.0, 12.0, 21.5]:
		spots.append([Vector3(-28.5, 1.2 if absf(z) <= 4.5 else 0.0, z), PI / 2])
		spots.append([Vector3(28.5, 5.25 if z > 17.5 and z < 20.5 else 0.0, z), -PI / 2])
	for x in [-27.0, -12.0, 14.0]: # the south wall behind the run and the climb
		spots.append([Vector3(x, 0, 21.8), PI])
	spots.append([Vector3(-16, 1.6, 21), PI])
	spots.append([Vector3(6.5, 2.8, 21), PI])
	spots.append([Vector3(28, 5.25, 19), -PI / 2])
	for s: Array in spots:
		for turn: float in [-0.5, 0.0, 0.5]:
			me().place(s[0] + Vector3(0, 0.03, 0), s[1] + turn)
			yaw = s[1] + turn
			for k in 100:
				buttons = Command.FORWARD | Command.JUMP
				run(1)
				inside("walk and jump", worst)
	check(worst.is_empty(), "no way out walking and jumping along the walls (%s)" % str(worst.slice(0, 4)))
	for key: String in KITS:
		await in_yard(key)
		game.practice.set_no_waits(true)
		worst = []
		for s: Array in [[Vector3(-28.5, 0, -21), 0.8], [Vector3(28.5, 0, -21), -0.8], [Vector3(27.5, 5.25, 19), -PI / 2], [Vector3(-28.5, 1.2, 0), PI / 2], [Vector3(0, 0, -21), 0.0]]:
			for slot: int in me().hero.used:
				if me().hero.abilities[slot].passive or slot == Kit.WEAPON:
					continue
				me().place(s[0] + Vector3(0, 0.03, 0), s[1])
				yaw = s[1]
				aim = Vector3.INF
				game.practice.fill_ultimate()
				for k in 150:
					buttons = Command.FORWARD | (Command.JUMP if k % 40 < 30 else 0) | (Kit.BUTTONS[slot] if k % 50 < 6 else 0)
					run(1)
					inside("%s slot %d" % [key, slot], worst)
		# and thrown at the wall and over it
		for way: Vector3 in [Vector3(-40, 25, 0), Vector3(0, 60, -40)]:
			me().place(Vector3(-26, 1.3, -18), PI / 2)
			me().fling(way)
			buttons = 0
			for k in 240:
				run(1)
				inside("thrown", worst)
		check(worst.is_empty(), "%s: no way out with anything of theirs (%s)" % [key, str(worst.slice(0, 3))])


func _leave() -> void:
	for round_of: int in 2:
		await in_yard("reva")
		game.practice.set_no_waits(true)
		game.practice.set_cart(true)
		run(60)
		var stale: Node = game.practice
		await leave()
		check(game.practice == null and not is_instance_valid(stale) or stale.is_queued_for_deletion(), "round %d: practice is gone" % (round_of + 1))
		check(MapData.key == "hill" and Session.players.is_empty() and Session.room == Session.MAX_PLAYERS and game.state.is_empty()
				and Session.spawn_point == game._spawn and Session.things.all.is_empty() and not Session.cart.is_here(), "nothing of it is left")
		game.bot_count = 10
		main.ui.practice() # the "bots" button
		await settle()
		run(120)
		check(game.rules != null and Session.players.size() == 10 and Session.enet != null and Session.server.respawn_ticks == 360, "a bots match: rules, ten players, 6 s down")
		check(MapData.key == "hill" and not Session.players.values().any(func(p: Player) -> bool: return p.hero.title == "DUMMY" or game.roster[p.id].name == ""), "on the hill, with bots and no dummy")
		await get_tree().process_frame
		await get_tree().process_frame
		check(main.ui.hud.visible and main.ui._map.visible and not main.ui.yard_panel.visible and not main.ui.yard_panel.open, "its HUD with the minimap, none of the yard's")
		# the switches do nothing here
		Session.set_hero(me(), Heroes.find("sunday"))
		var other := Practice.new()
		other.game = game
		game.add_child(other)
		var kit: RefCounted = me().kit
		kit.charge = 0
		var had := Session.players.size()
		other.set_no_waits(true)
		other.set_shooting(true)
		other.set_cart(true)
		other.set_hero("moda")
		other.fill_ultimate()
		other.reset_all()
		other.tick(tick)
		check(not other.here() and not other.no_waits and not other.dummies_shoot and not other.cart_moves and me().hero.key == "sunday" and kit.charge == 0 and Session.players.size() == had,
				"the panel's switches do nothing in a match")
		var waits := false
		press(Kit.ONE, 4, 0)
		for i in 120:
			run(1)
			waits = waits or kit.phase[Kit.ONE] == Phase.WAITING
		check(waits or game.rules.phase == RoundRules.Phase.VOTE, "waits as ever")
		other.queue_free()
		await leave()
		check(game.practice == null and MapData.key == "hill" and Session.players.is_empty(), "and out again")
