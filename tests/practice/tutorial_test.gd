extends Node3D
## The tutorial, run as the game runs it: the real main scene, its one player moved by this test with what a
## keyboard would send, and the server ticked by hand.
##   tests/practice/practice.sh tutorial

const Main := preload("res://main/main.gd")
const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Yard := preload("res://map/yard/yard.gd")
const Tutorial := preload("res://main/tutorial.gd")
const Settings := preload("res://ui/settings.gd")

const PARTS := ["through", "idle", "halfway"]

var main: Main
var game: Game
var tick := 1000
var failed := 0
var passed := 0
var buttons := 0
var aim := Vector3.INF
var yaw := 0.0
var saved := ""


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	Session.local_brain = _brain
	saved = OS.get_cache_dir().path_join("desiri_tutorial_%d.cfg" % OS.get_process_id())
	main = Main.new()
	main.options = {"scripted": "1", "map": "hill", "tutorial": "1", "no-pick": "1"} # champ select: tests/main/champ_test.gd
	add_child(main)
	game = main.game
	for i in 6:
		await get_tree().physics_frame
	NetworkTime.stop()
	check(tut() != null and MapData.key == MapData.YARD and me() != null and me().hero.key == "azza" and tut().step_name() == "walk",
			"--tutorial stands in the yard at once, as Azza, at the first step")
	main.ui.port = 38413
	check(main.ui._menu.tutorial_hot, "never done here: TUTORIAL is the word to press")
	var args := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	for part: String in PARTS:
		if args and part not in args:
			continue
		print("== ", part)
		await call("_" + part)
	print("%d passed, %d failed" % [passed, failed])
	DirAccess.remove_absolute(saved)
	Session.leave()
	get_tree().quit(1 if failed else 0)


func _brain(p: Player, c: Command) -> void:
	c.buttons = buttons
	if aim != Vector3.INF:
		c.aim_at(p.eye(), aim)
	else:
		c.yaw = yaw
		c.pitch = 0.0


func run(ticks: int) -> void:
	NetworkTime.stop()
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)
		if game.practice:
			game.practice.tick(tick)


func me() -> Player:
	return Session.local


func tut() -> Tutorial:
	return game.practice as Tutorial


func settle() -> void:
	NetworkTime.stop()
	for i in 3:
		await get_tree().physics_frame
	run(2)


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame
	NetworkTime.stop()


func leave() -> void:
	buttons = 0
	aim = Vector3.INF
	await game.flow.leave()
	await get_tree().physics_frame


func start() -> void:
	if game.practice:
		await leave()
	main.ui.tutorial()
	await settle()


## Walks to `spot`, turned that way, until there, the step changes or time is up.
func walk(spot: Vector3, near := 0.8, ticks := 900) -> void:
	var step := tut().step
	aim = Vector3.INF
	for i in ticks:
		var to := spot - me().global_position
		if Vector2(to.x, to.z).length() < near or tut().step != step:
			break
		yaw = atan2(-to.x, -to.z)
		buttons = Command.FORWARD
		run(1)
	buttons = 0


## Runs with nothing held until the step after `step` begins. True if it did.
func next(step: String, ticks := 600) -> bool:
	for i in ticks:
		if tut().step_name() != step:
			return true
		run(1)
	return tut().step_name() != step


func target(i := 0) -> Player:
	var alive: Array = tut().targets.filter(func(id: int) -> bool: return Session.players[id].alive)
	return Session.players[alive[i]] if alive.size() > i else null


func press(event: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = event
		e.pressed = down
		main.ui._input(e)
	await frames()


func done(step: String, what: String) -> void:
	var t := tick
	var ok := next(step)
	check(ok, "%s: %s (%.1f s)" % [step, what, (tick - t) / 60.0])
	if not ok:
		print("        at ", me().global_position, ", still ", tut().step_name())


# ---- all of it, by input

func _through() -> void:
	await start()
	main.ui.settings.path = saved
	main.ui.settings.keep = true
	main.ui.settings.tutorial_done = false
	var began := tick
	var goals := tut().goals()
	run(20)
	check(Session.cart.is_here() and not tut().shows_match, "the cart stands in the middle from the start, no score yet")
	check(goals.size() == 1 and goals[0].distance_to(Tutorial.WALK_TO) < 0.1, "a mark where to walk")

	walk(Tutorial.WALK_TO, 0.6)
	done("walk", "walked to the ring")

	walk(Vector3(-23.3, 0, 13), 0.8)
	walk(Vector3(-23.0, 0, 21), 0.5)
	aim = Vector3.INF
	yaw = -PI / 2
	for i in 600:
		var x := me().global_position.x
		var jump := x > Yard.RUN[0].y - 0.5 and x < Yard.RUN[0].y + 0.2 and me().grounded
		buttons = Command.FORWARD | (Command.JUMP if jump else 0)
		run(1)
		if tut().step_name() != "jump" or tut().due >= 0:
			break
	buttons = 0
	done("jump", "over the first gap")

	walk(Vector3(-7, 0, 17.8))
	walk(Vector3(10, 0, 18.4))
	walk(Vector3(16.5, 0, 19), 0.4)
	yaw = -PI / 2
	for i in 600:
		buttons = Command.FORWARD | (Command.JUMP if i % 40 < 30 else 0)
		run(1)
		if tut().step_name() != "wall" or tut().due >= 0:
			break
	buttons = 0
	done("wall", "up the wall with the wall jump")

	walk(Vector3(16.5, 0, 19), 1.0)
	walk(Vector3(14.5, 0, 15), 0.8)
	check(tut().targets.size() == 3, "three targets")
	for i in 900:
		var t := target()
		if not t or tut().step_name() != "shoot":
			break
		aim = t.center()
		buttons = Command.FIRE if i % 60 < 50 else 0
		run(1)
	buttons = 0
	done("shoot", "all three shot down")

	walk(Vector3(16, 0, 1), 1.0)
	var held := 0
	for i in 1200:
		var runner := target()
		if not runner or tut().step_name() != "frost" or tut().due >= 0:
			break
		var spot := Vector3(Tutorial.RUNNER[0], 0.05, 0.0)
		aim = spot
		if me().kit.phase[Kit.ALT] == Ability.Phase.READY or held > 0:
			held += 1
			buttons = Kit.BUTTONS[Kit.ALT] if held < 20 or absf(runner.global_position.z) > 3.0 and held < 400 else 0
			if not buttons:
				held = 0
				run(2)
		run(1)
	buttons = 0
	done("frost", "the runner slowed")

	walk(Vector3(20, 0, 6), 0.8)
	check(me().health <= 90, "hurt first, so there is something to take (%d)" % me().health)
	var had := me().health
	for i in 900:
		var t := target()
		if not t or tut().step_name() != "drain" or tut().due >= 0:
			break
		aim = t.center()
		buttons = Kit.BUTTONS[Kit.ONE] if i % 40 < 4 else 0
		run(1)
	buttons = 0
	run(90)
	check(me().health > had, "its light came home (%d to %d)" % [had, me().health])
	done("drain", "drained")

	walk(Vector3(9, 0, 3), 1.0)
	check(tut().targets.size() == 4 and me().kit.charge >= me().kit.mods.charge_full(me().hero), "four in a group, the ultimate full")
	aim = Yard.PIT + Vector3(0, 0.8, 0)
	run(2)
	buttons = Kit.BUTTONS[Kit.ULTIMATE]
	run(4)
	buttons = 0
	done("ult", "Blackfire among them")

	run(3)
	check(tut().cart_out and tut().shows_match and Session.cart.is_here(), "the cart is out, the score and its mark with it")
	walk(Vector3(2.5, 0, 2.5), 0.8)
	for i in 900:
		if tut().rules.holder == 0:
			break
		run(1)
	run(2)
	check(tut().rules.holder == 0 and tut().rules.scores[0] == 1 and game.state.scores[0] == 1, "captured: 1")
	done("capture", "taken by standing by it")

	for i in 1800:
		if tut().rules.phase == RoundRules.Phase.RESULT or tut().step_name() != "haul":
			break
		var to: Vector3 = tut().rules.cart_pos + Vector3(0, 0, 2.6) - me().global_position
		aim = Vector3.INF
		yaw = atan2(-to.x, -to.z)
		buttons = Command.FORWARD if Vector2(to.x, to.z).length() > 0.7 else 0
		run(1)
	buttons = 0
	run(2)
	check(tut().rules.scores[0] == 2 and game.state.scores[0] == 2 and tut().rules.cart_pos.distance_to(Tutorial.HOME) < 0.3, "home: 2 (cart at %v)" % tut().rules.cart_pos)
	done("haul", "hauled home")

	check(tut().targets.size() == 1 and target().hero.key == "sunday" and target().crew != me().crew and tut().rules.holder == 0, "one of theirs comes for it")
	var from := target().global_position
	run(150)
	check(target().global_position.distance_to(from) > 3.0 and target().global_position.distance_to(from) < 6.5, "slowly (%.1f m in 2.5 s)" % target().global_position.distance_to(from))
	for i in 1500:
		var t := target()
		if not t or tut().step_name() != "thief":
			break
		aim = t.center()
		buttons = Command.FIRE if i % 60 < 50 else 0
		run(1)
	buttons = 0
	done("thief", "stopped")

	check(tut().allows_shop, "the shop may be used")
	run(3)
	await frames()
	await press("shop")
	check(main.ui.shop.visible, "the shop key opens it")
	await press("slot_1")
	await press("slot_1")
	run(2)
	var mine: Array = game.shop.of(me().id)
	check(mine and mine[1] != PackedByteArray([0, 0, 0, 0]), "something bought with the number keys")
	done("shop", "one thing bought")

	await frames(4)
	check(tut().step_name() == "end" and main.ui.tutorial_page.ended() and main.ui.tutorial_page.play_button.is_visible_in_tree() and main.ui.tutorial_page.practice_button.is_visible_in_tree(), "That's it: play or practice")
	check(not main.ui.shop.visible and game.rules == null, "the shop is put away")
	var file := Settings.new()
	file.path = saved
	file.load_file()
	check(file.tutorial_done, "the settings file remembers it")
	check(not main.ui._menu.tutorial_hot, "and the menu no longer pushes it")
	main.ui.settings.keep = false
	print("        the whole of it: %.0f s of play, by a script that knows the way" % ((tick - began) / 60.0))
	main.ui.tutorial_page.practice_button.pressed.emit()
	for i in 8:
		await get_tree().physics_frame
	NetworkTime.stop()
	check(game.practice != null and not tut() and MapData.key == MapData.YARD and me() != null, "practice: in the yard, free")
	run(5)
	_loop_back("practice after it")


func _loop_back(when: String) -> void:
	var yard: Yard = MapData.terrain
	check(MapData.route_length(0) > 50.0 and yard.base_radius == 0.0, "%s: the cart has its loop again" % when)


# ---- nothing done at all

func _idle() -> void:
	await start()
	run(Tutorial.STUCK + 60)
	check(tut().step_name() == "walk" and tut().stuck() and tut().words() == Tutorial.WORDS.walk[1], "idle: still the first step, said more plainly")
	for i in range(1, Tutorial.STEPS.size() - 1):
		var name: String = Tutorial.STEPS[i]
		main.ui.set_paused(true)
		await frames()
		check(main.ui._skip.is_visible_in_tree(), "Esc has skip step (before %s)" % name) if i == 1 else null
		main.ui._skip.pressed.emit()
		NetworkTime.stop()
		check(tut().step_name() == name and not get_tree().paused, "skip: on to %s" % name)
		run(20 * 60)
		check(tut().step_name() == name, "%s: waits for them, 20 s without doing anything" % name)
	tut().skip()
	await frames()
	check(tut().step_name() == "end", "skipped to the end")
	tut().skip()
	run(120)
	check(tut().step_name() == "end" and Session.players.size() == 1, "the end stays, nothing left standing")
	await leave()
	check(game.practice == null and MapData.key == "hill" and game.rules == null, "leave")


# ---- left in the middle, then a match

func _halfway() -> void:
	for at: String in ["haul", "shop"]:
		await start()
		while tut().step_name() != at:
			tut().skip()
		run(120)
		var stale: Node = game.practice
		await leave()
		check(game.practice == null and (not is_instance_valid(stale) or stale.is_queued_for_deletion()), "left at %s: the tutorial is gone" % at)
		check(MapData.key == "hill" and Session.players.is_empty() and game.state.is_empty() and game.rules == null
				and Session.spawn_point == game._spawn and Session.things.all.is_empty() and not Session.cart.is_here(), "nothing of it is left")
		check(MapData.ground(MapData.YARD).base_radius == 0.0 and MapData.ground(MapData.YARD).route_length(0) > 50.0, "the yard is as practice wants it")
		game.bot_count = 10
		main.ui.practice() # the "bots" button
		await settle()
		run(120)
		await frames()
		check(game.rules != null and Session.players.size() == 10 and Session.enet != null and Session.server.respawn_ticks == 360, "a bots match after it: rules, ten players, 6 s down")
		check(game.state.phase == RoundRules.Phase.VOTE and game.state.scores == [0, 0] and main.ui.hud.visible and main.ui._map.visible
				and not main.ui.tutorial_page.visible and not main.ui.yard_panel.visible, "its vote, its score and its HUD")
		await leave()
