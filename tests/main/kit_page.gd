extends "res://tests/main/shots.gd"
## The page that says what a hero can do, and everything that opens it: checks and pictures in screens/kit/.
##   tests/motion/window.sh 80 <log> res://tests/main/kit_page.tscn -- --height=1080

const KitPage := preload("res://ui/kit_page.gd")
const Binds := preload("res://player/binds.gd")

var bad := 0


func check(yes: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if yes else "FAIL", what])
	bad += int(not yes)


func _tap(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		main.ui._input(e)
	await _wait(0.15)


func _run() -> void:
	folder = "res://screens/kit/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for i in Heroes.list().size():
		var info := Heroes.hero(i)
		var list := KitPage.rows(i)
		check(list.size() >= info.abilities.size(), "%s: every ability has its line" % info.title)
		for a: Dictionary in list:
			check(a.text.length() > 20 and not "{" in a.text and (a.key != "" or a.passive), "%s [%s] %s: %s" % [a.title, a.key, "%d s" % a.wait, a.text])
			check(KitPage._wrap(a.text, 25, 882).size() <= 2, "  in two lines at most")
	await _wait(1.0)
	main.ui.play(8839)
	await _wait(2.0)
	var me: Player = Session.local
	var page: Control = main.ui.kit_page
	var rules: RoundRules = main.game.rules
	rules.time_left = 60.0
	_rename(false)
	_mates_pick()
	main.ui.look_at_hero(0)
	await _wait(0.6)
	await _save("pick")
	check(main.ui._vote.visible and not page.visible, "the pick page first")
	await _tap("abilities")
	check(page.visible and page.index == 0 and page.mouse_filter == Control.MOUSE_FILTER_STOP, "the key opens it")
	for i in Heroes.list().size():
		main.ui.look_at_hero(i)
		await _wait(0.3)
		check(page.index == i, "it follows the hero you look at")
		await _save("page_" + Heroes.hero(i).key)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	page._gui_input(click)
	await _wait(0.2)
	check(not page.visible and main.ui._vote.visible, "a click closes it, and you are back with the heroes")
	await _tap("abilities")
	check(page.visible, "and again")
	await _tap("pause")
	check(not page.visible and not main.ui.paused, "and Esc closes it, not opening the menu")
	main.ui.lock_hero(4)
	main.ui.choose(1)
	await _wait(0.5)
	for i in 60: # the choosing, the screen with all ten, the vote
		if rules.phase == RoundRules.Phase.PLAY:
			break
		rules.time_left = minf(rules.time_left, 0.2)
		await _wait(0.5)
	await _wait(1.0)
	await _tap("abilities")
	check(page.visible and Heroes.hero(page.index).key == me.hero.key, "in the match: your own hero")
	check(page.mouse_filter == Control.MOUSE_FILTER_IGNORE and not main.ui._wants_pointer(), "the mouse stays yours")
	var from := me.global_position
	goal = Vector3(-4, MapData.POINT_H, 2)
	await _wait(1.2)
	check(me.global_position.distance_to(from) > 2.0, "and you can walk meanwhile")
	await _save("match")
	await _tap("abilities")
	check(not page.visible and not main.ui.hud.quiet, "again: gone, the HUD is back")
	await _wait(0.3)
	await _save("hud")
	main.ui.set_paused(true)
	await _wait(0.3)
	await _save("pause")
	for b: Button in main.ui._pause.get_children():
		if b.word == "abilities":
			b.pressed.emit()
	await _wait(0.3)
	check(page.visible and not main.ui.paused, "the pause menu opens it too")
	main.ui.set_paused(true)
	var leave: Button = main.ui._goodbyes[0]
	leave.pressed.emit()
	await _wait(0.3)
	check(leave.word == "sure?" and main.ui.paused and Session.local != null, "leave asks first")
	await _save("pause_sure")
	main.ui.set_paused(false)
	main.ui.set_paused(true)
	check(leave.word == "leave", "and has forgotten the question the next time")
	leave.pressed.emit()
	leave.pressed.emit()
	await _wait(0.6)
	check(Session.local == null, "a second press leaves")
	Session.leave()
	await _wait(0.3)
	check(not page.visible and not page.up, "leaving puts it away")
	print("%d wrong" % bad)
	get_tree().quit(bad)
