extends Node
## Crates: the way in from the menu, the whole opening by mouse, keys and pad, closing it half way, several in a
## row, a match that begins meanwhile, none there, nothing left to win, wearing what was in it, and the bar at the
## end of a match. With a locker of its own, never the player's. Headless.

const MAIN := preload("res://main/main.tscn")
const Locker := preload("res://main/locker.gd")
const Skins := preload("res://main/skins.gd")
const Box := preload("res://ui/crate/box.gd")
const Binds := preload("res://player/binds.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const UnderMouse := preload("res://tests/main/under_mouse.gd")
const P := RoundRules.Phase
const FILE := "user://crate_test.json"
const PORT := 8874

var main: Node3D
var ui: Node
var page: Control
var locker: RefCounted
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


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		send(e)
		await frames(2)


func click(at := Vector2(800, 600)) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.relative = Vector2(5, 0)
	send(m)
	await frames(1)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		send(e)
	await frames(1)


func button(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 5
		e.button_index = b
		e.pressed = down
		e.pressure = float(down)
		send(e)
		await frames(2)


func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## What the file on the disk says.
func kept() -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else {}
	return read if read is Dictionary else {}


func fill(crates: int, won := []) -> void:
	locker.won = {}
	locker.worn = {}
	for p: Array in won:
		locker.won[Locker.name_of(p[0], p[1], p[2])] = true
	locker.crates = crates
	locker.save()
	await frames(3)


func there() -> bool:
	return await until(func() -> bool: return not page.prize.is_empty(), 6.0)


func at_end() -> bool:
	return await until(func() -> bool: return page.stage != null and page.stage.done and page._named > 0.4, 12.0)


func gone() -> bool:
	return await until(func() -> bool: return not page.visible and page.stage == null, 2.0)


func _ready() -> void:
	get_tree().create_timer(100).timeout.connect(func() -> void:
		print("  FAIL  out of time")
		get_tree().quit(1))
	UnderMouse.wide(get_tree())
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "valla", "scripted": "1", "name": "Tester", "no-pick": "1"}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	ui = main.ui
	page = ui.crate
	locker = main.game.locker
	check(locker.path == "", "a test does not touch the player's locker")
	locker.path = FILE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	await frames(5)
	await _menu()
	await _by_mouse()
	await _half_way()
	await _row_by_keys()
	await _by_pad()
	await _nothing_left()
	await _match_begins()
	await _after_a_match()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	print("crate: %s, %d ok, %d FAIL" % ["passed" if not failed else "failed", passed, failed])
	Session.leave()
	get_tree().quit(int(failed > 0))


func _menu() -> void:
	var b: Button = ui._menu.crate_button
	check(not b.visible, "no crate: nothing on the menu")
	page.open()
	check(not page.up, "and nothing opens")
	locker.on = false
	locker.crates = 2
	await frames()
	check(not b.visible, "without grapple neither")
	page.open()
	check(not page.up, "nor does it open")
	locker.on = true
	await frames()
	check(b.visible and not b.disabled and ui._menu._crates == [2, 1, true], "grapple answers later: two crates and the level are there")
	var held: Array = locker.coming()
	check(held == locker.coming() and locker.crates == 2 and locker.won.is_empty(), "what is in the next one is known before, and nobody's yet")


func _by_mouse() -> void:
	await fill(2)
	await click(middle(ui._menu.crate_button))
	check(page.up, "a click on it opens the page")
	check(await there(), "the crate stands there")
	check(page.hides_pointer(), "the bar is the pointer")
	check(locker.crates == 2 and locker.won.is_empty(), "nothing is taken by looking at it")
	check(await until(func() -> bool: return get_viewport().disable_3d, 1.0), "the world under it is not drawn")
	var prize: Array = page.prize
	await click(Vector2(700, 500))
	check(page.stage.box.blows == 1, "a click is a blow")
	check(locker.crates == 1 and locker.has(prize[0], prize[1], prize[2]), "the first one makes it theirs")
	check(kept().get("crates") == 1.0 and "/".join(prize) in kept().get("won", []), "and it is on the disk already")
	await click(Vector2(1000, 700))
	await click()
	check(page.stage.box.blows == 3 and locker.crates == 1, "two more, and no second crate goes")
	await click()
	check(page.stage.box.state == Box.State.HELD, "the fourth holds the bar in")
	check(await until(func() -> bool: return page.stage.box.state == Box.State.TARP, 4.0), "it bursts, something under a tarp")
	await click()
	check(page.stage.box.state == Box.State.SHOW, "a click pulls it off")
	await click()
	check(page.stage.hurried or page.stage.done, "another hurries it on")
	check(await at_end(), "the name comes up")
	check(not page.hides_pointer(), "and the pointer with it")
	await click(middle(page.wear_button))
	check(locker.wearing(prize[0], prize[1]) == prize[2] and page.wear_button.word == "worn", "Wear puts it on")
	check(kept().get("worn", {}).get(prize[0], {}).get(prize[1]) == prize[2], "and it is kept")
	check(page._next_word() == "Next", "another one waits")
	check(await until(func() -> bool: return page.stage._next != null, 3.0), "and is being built meanwhile")
	await click(middle(page.next_button))
	check(await there() and page.prize != prize and not page.taken, "Next is there at once, with something else")
	check(locker.crates == 1, "not taken yet")
	await key(KEY_ESCAPE)
	check(await gone() and not get_viewport().disable_3d, "Esc closes it, and nothing of it stays")
	check(locker.crates == 1, "a crate nobody struck is still there")


func _half_way() -> void:
	await fill(1)
	page.open()
	await there()
	var prize: Array = page.prize
	await click()
	await click()
	await key(KEY_ESCAPE)
	check(await gone(), "closed after two blows")
	check(locker.crates == 0 and "/".join(prize) in kept().get("won", []), "the prize is theirs all the same")
	check(not ui._menu.crate_button.visible, "and no crate is left")


func _row_by_keys() -> void:
	await fill(3)
	page.open()
	var seen := []
	for i in 3:
		await there()
		seen.append("/".join(page.prize))
		for n in 4:
			await key(KEY_SPACE)
		await until(func() -> bool: return page.stage.box.state == Box.State.TARP, 4.0)
		await key(KEY_SPACE)
		await key(KEY_SPACE)
		if not await at_end():
			break
		await frames(3)
		if i < 2:
			check(get_viewport().gui_get_focus_owner() == page.wear_button, "the keys are on Wear")
			await key(KEY_RIGHT)
			check(get_viewport().gui_get_focus_owner() == page.next_button, "right of it is Next")
			await key(KEY_ENTER)
	check(seen.size() == 3 and locker.won.size() == 3 and seen.all(func(s: String) -> bool: return seen.count(s) == 1 and s in kept().won), "three in a row, three different things %s" % [seen])
	check(locker.crates == 0 and page._next_word() == "Back", "then only the way back")
	await key(KEY_ENTER)
	check(locker.worn.size() == 1, "Enter wears the last")
	await key(KEY_ENTER)
	check(await gone(), "and then goes back")


func _by_pad() -> void:
	await fill(2)
	await button(JOY_BUTTON_LEFT_STICK)
	await until(func() -> bool: return Binds.on_pad, 1.0)
	check(Binds.on_pad, "a pad is in the hand")
	await frames(5)
	check(ui._menu.crate_button in ui.pad_menu.targets(ui._menu), "it can reach the crates")
	page.open()
	await there()
	check(ui.pad_menu.page() == page, "the page is the pad's")
	var hand: Vector2 = page.stage.hand
	var e := InputEventJoypadMotion.new()
	e.device = 5
	e.axis = JOY_AXIS_LEFT_X
	e.axis_value = -1.0
	send(e)
	await frames(12)
	check(page.stage.hand.x < hand.x, "the stick moves the bar")
	e = e.duplicate()
	e.axis_value = 0.0
	send(e)
	for n in 4:
		await button(JOY_BUTTON_A)
	check(page.stage.box.blows == 4 and locker.crates == 1, "A strikes")
	await until(func() -> bool: return page.stage.box.state == Box.State.TARP, 4.0)
	await button(JOY_BUTTON_A)
	check(await at_end(), "and pulls")
	await frames(5)
	check(PadMenu.picked == page.wear_button, "Wear is picked")
	await button(JOY_BUTTON_A)
	check(page._worn, "A wears it")
	await button(JOY_BUTTON_B)
	check(await gone(), "B closes")
	send(InputEventMouseMotion.new())
	await click(Vector2(1400, 300))
	await until(func() -> bool: return not Binds.on_pad, 1.0)


func _nothing_left() -> void:
	await fill(2, Skins.prizes())
	var b: Button = ui._menu.crate_button
	check(b.visible and b.disabled and ui._menu._crate_words() == "No new skins yet" and ui._menu._crates[0] == 2, "nothing left to win: they stay, and cannot be pressed")
	page.open()
	check(not page.up and locker.crates == 2, "nor opened")
	await fill(2, Skins.prizes().slice(1))
	page.open()
	await there()
	for n in 4:
		await click()
	await until(func() -> bool: return page.stage.box.state == Box.State.TARP, 4.0)
	await click()
	await at_end()
	check(locker.crates == 1 and page._next_word() == "Back", "the last thing there is: no Next, though a crate is left")
	page.next()
	await gone()


func _match_begins() -> void:
	await fill(2)
	page.open()
	await there()
	var prize: Array = page.prize
	await click()
	ui.play(PORT, "127.0.0.1")
	check(await until(func() -> bool: return Session.local != null, 8.0), "a match begins while it is open")
	check(await gone() and not get_viewport().disable_3d, "it is gone, and the world is drawn")
	check(locker.crates == 1 and "/".join(prize) in kept().won, "what was in it is theirs")
	page.open()
	await frames(3)
	check(not page.up, "and none opens in a match")


func _after_a_match() -> void:
	await until(func() -> bool: return not main.game.state.is_empty() and main.game.rules != null, 6.0)
	var bar: Control = ui._finish.level
	locker.crates = 0
	locker.won = {}
	locker.level = 1
	locker.points = 60
	check(main.game.earned.is_empty(), "nothing is earned yet")
	var rules: RoundRules = main.game.rules
	rules.scores = [4, 4]
	rules._end_round(Session.local.crew, 1, "captured")
	rules.time_left = 0.1
	check(await until(func() -> bool: return ui._finish.visible and bar.visible, 5.0), "after it the level's bar is there")
	check(main.game.earned.get("levels") == 1 and locker.level == 2, "the match brought a level")
	check(bar.level == 1 and absf(bar.share - 0.6) < 0.05 and not bar.button.visible, "it begins where it was, no crate yet (%d, %.2f)" % [bar.level, bar.share])
	check(await until(func() -> bool: return bar.landed == 1, 5.0) and bar.level == 2 and bar.button.visible and bar.waiting() == 1, "it fills, and a crate comes down")
	check(await until(func() -> bool: return is_equal_approx(bar.share, locker.points / float(locker.needed())), 4.0), "it stops where the locker is")
	await frames(30)
	await click(middle(bar.button))
	check(page.up, "it can be opened there")
	await there()
	await click()
	check(locker.crates == 0 and locker.won.size() == 1, "and is theirs")
	check(await until(func() -> bool: return ui._finish.covered, 2.0), "the page under it waits")
	await key(KEY_ESCAPE)
	check(await gone() and ui._finish.visible and not ui.paused, "back on the last page")
	locker.crates = 1
	await frames(3)
	page.open(true)
	await there()
	await click()
	rules.time_left = 0.05
	check(await until(func() -> bool: return main.game.state.phase != P.MATCH_END, 5.0), "the next match begins")
	check(await gone() and locker.crates == 0 and locker.won.size() == 2, "the page is gone, the prize is not")
	locker.on = false
	rules.scores = [4, 4]
	main.game.earned = {}
	rules._end_round(Session.local.crew, 1, "captured")
	rules.time_left = 0.1
	await until(func() -> bool: return ui._finish.visible, 5.0)
	await frames(10)
	check(ui._finish.visible and main.game.earned.is_empty() and not bar.visible, "without grapple no level and no bar")
	locker.on = true
