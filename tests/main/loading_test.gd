extends Node
## The loading screen: up from the button to the world, away again when it fails or is given up, the first clock
## waiting for it, and everything it warms buildable. Headless.

const MAIN := preload("res://main/main.tscn")
const Picks := preload("res://sim/pick_rules.gd")
const Player := preload("res://player/player.gd")

var main: Node3D
var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	passed += int(ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return what.call()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(80).timeout.connect(func() -> void: get_tree().quit(1))
	_late_pick()
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "scripted": "1", "loading": "1", "name": "Tester"}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await wait(0.3)
	var ui: Node = main.ui
	var loading: Node = ui.loading
	check(not loading.up and not loading.quick, "not up on the menu")

	print("== getting in")
	ui.play(8871, "127.0.0.1")
	check(loading.up, "up as soon as the button is pressed")
	check(await until(func() -> bool: return not loading.up, 5.0), "and away once the world is there")
	check(Session.local != null and not main.game.state.is_empty(), "with a player in it")
	await wait(0.2)
	check(not loading.up, "and it stays away")

	print("== the first clock")
	main.game.loading_here = true
	var before: float = main.game.rules.time_left
	await wait(0.6)
	check(absf(main.game.rules.time_left - before) < 0.05, "waits while this machine loads")
	main.game.loaded()
	await wait(0.6)
	check(main.game.rules.time_left < before - 0.3, "and runs once it says it is done")
	main.game._held = main.game.LOAD_PATIENCE
	main.game.loading_here = true
	before = main.game.rules.time_left
	await wait(0.6)
	check(main.game.rules.time_left < before - 0.3, "but not for ever")
	main.game.loading_here = false
	Session.leave()
	await wait(0.2)

	print("== it fails")
	ui.join("127.0.0.1", 8872) # nobody is there
	check(loading.up, "up while connecting")
	check(await until(func() -> bool: return not loading.up, 20.0), "nobody answers: it goes away")
	check(Session.client == null and ui._menu.visible and ui._message.text != "", "back on the menu, told why: %s" % ui._message.text)

	ui.join("127.0.0.1", 8872)
	await wait(0.3)
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await wait(0.3)
	check(not loading.up and Session.client == null and ui._menu.visible, "Escape gives it up")

	ui.join("127.0.0.1", 8872)
	await wait(0.2)
	Session._close("Lost the server")
	await wait(0.2)
	check(not loading.up and ui._message.text == "Lost the server", "a lost connection is said on the menu")

	ui.join("127.0.0.1", 8872)
	loading._since = loading.NO_WORLD
	await wait(0.2)
	check(not loading.up and Session.client == null and ui._message.text == "No answer", "a world that never comes is given up")

	print("== what it warms")
	ui.play(8871, "127.0.0.1")
	await until(func() -> bool: return not loading.up, 5.0)
	loading._plan()
	var steps: int = loading._steps.size()
	check(steps > 20, "%d steps planned" % steps)
	while loading._steps:
		(loading._steps.pop_front() as Callable).call()
		await get_tree().process_frame
	loading._clear()
	await get_tree().process_frame
	check(loading._ahead == null and loading._eye == null, "all of it built, and cleared away again")
	Session.leave()
	await wait(0.2)

	print("== a lobby")
	ui.join("127.0.0.1", 8872)
	main.game.lobby.on = true # what the host's first list does
	await wait(0.2)
	check(not loading.up, "no loading screen over a lobby")
	main.game.lobby.on = false
	await wait(0.2)
	check(loading.up, "and it comes back when the match begins")
	Session.leave()
	await wait(0.2)

	print("== practice")
	ui.yard("sunday")
	check(loading.up, "the yard has it too")
	check(await until(func() -> bool: return not loading.up and Session.local != null, 5.0), "and it goes away there")
	Session.leave()
	await wait(0.2)

	print("loading: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


## A late comer's time to choose does not run while their machine loads.
func _late_pick() -> void:
	print("== a slow late comer")
	var rules := Picks.new(5, 100, 1)
	rules.add(7, 0, false, 1000, 500)
	rules.step(1000 + 300)
	check(not rules.picks[7].locked, "not locked while loading")
	rules.ready(7, 1300)
	check(rules.picks[7].until == 1400, "the whole time from when they are there")
	rules.add(8, 0, false, 1000, 500)
	rules.ready(8, 1550)
	check(rules.picks[8].until == 1600, "never longer than it was going to be")
	rules.step(1600)
	check(rules.picks[8].locked, "and it still ends")
