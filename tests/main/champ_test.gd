extends Node
## Before a match: heroes and skins are chosen while nobody stands in the map, then everybody waits for everybody
## behind the loading screen, and only then are they behind the doors. And what a match is worth. Headless.

const MAIN := preload("res://main/main.tscn")
const Locker := preload("res://main/locker.gd")
const Skins := preload("res://main/skins.gd")
const Heroes := preload("res://main/heroes_link.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const P := RoundRules.Phase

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


func _ready() -> void:
	get_tree().create_timer(100).timeout.connect(func() -> void: get_tree().quit(1))
	_locker()
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "valla", "scripted": "1", "loading": "1", "name": "Tester"}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await get_tree().create_timer(0.3).timeout
	await _match()
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(int(failed > 0))


func _match() -> void:
	var ui: Node = main.ui
	var game: Node = main.game
	ui.play(8873, "127.0.0.1")
	await until(func() -> bool: return Session.local != null and not game.state.is_empty() and not ui.loading.up, 6.0)
	var me: Node = Session.local
	check(game.state.phase == P.PICK and not game.state.doors_open and ui._vote.visible, "a match begins with the choosing of heroes")
	check(not ui.loading.up, "and nothing is made ready before it")
	check(not ui._routes.visible and not ui._corner.visible, "no route yet")
	var ines := Heroes.find("ines")
	var sella := Heroes.find("sella")
	await _looks(ui, game, me, ines)
	ui.look_at_hero(ines)
	game.picks.dress("winter", "")
	check(game.picks.skin_of(me.id, "outfit") == "winter" and game.picks.skin_of(me.id, "weapon") == "", "an outfit without its weapon")
	game.picks.dress("", "winter")
	check(game.picks.skin_of(me.id, "outfit") == "" and game.picks.skin_of(me.id, "weapon") == "winter", "and a weapon without its outfit")
	game.picks.dress("rain", "")
	check(game.picks.skin_of(me.id, "outfit") == "", "nobody wears another hero's")
	game.picks.dress("winter", "winter")
	ui.look_at_hero(sella)
	check(game.picks.skin_of(me.id, "outfit") == "", "another hero starts without")
	ui.look_at_hero(ines)
	game.picks.dress("winter", "winter")
	check(game.picks.view.keys().all(func(id: int) -> bool: return game.roster[id].crew == me.crew), "only the own crew's choices are known")
	check(game.state.get("foes_locked", -1) >= 0, "and of the other crew how many have locked")
	var hero: int = me.hero.index
	await _controller(ui, game, me, ines)
	check(game.picks.locked(me.id) and me.hero.index == hero, "locked, and nothing is put on yet")
	game.picks.dress("winter", "")
	check(game.picks.skin_of(me.id, "weapon") == "", "skins can be changed after it")
	game.picks.dress("winter", "winter")
	await until(func() -> bool: return game.state.phase != P.PICK, 6.0)
	check(game.state.phase == P.GATHER, "once everybody has, it goes on")
	await until(func() -> bool: return ui.loading.up, 2.0)
	check(ui.loading.up and ui.loading.together, "to the screen with everybody on it")
	check(game.state.has("far") and game.state.far.size() == Session.players.size(), "which knows how far each of them is")
	check(game.picks.view.size() == Session.players.size() and game.picks.view.values().all(func(v: Array) -> bool: return v[0] >= 0 and v[1]), "and who plays whom")
	check(me.hero.key == "ines", "the hero is on")
	var since := Time.get_ticks_msec()
	await until(func() -> bool: return game.state.phase != P.GATHER, 10.0)
	check(game.state.phase == P.VOTE and (Time.get_ticks_msec() - since) > 2000, "it stays long enough to be read")
	await get_tree().process_frame
	await get_tree().process_frame
	check(not ui.loading.up and ui._routes.visible, "then the route is asked, behind the doors")
	check(game.picks.skin_of(me.id, "outfit") == "winter" and game.picks.skin_of(me.id, "weapon") == "winter", "the skins are still on")
	check(game.state.time_left > Tuning.VOTE_TIME - 2.0, "with the whole time for it")
	for i in 2: # a slow machine holds up the wait, and not for ever
		game.rules._start_match()
		await until(func() -> bool: return game.state.phase == P.PICK, 1.0)
		game.picks.ask(ines, true)
		game.rules.time_left = 0.1
		await until(func() -> bool: return game.state.phase == P.GATHER, 2.0)
		game.loading_here = true
		ui.loading.up = true
		ui.loading.stage = ui.loading.Stage.WAIT
		if i == 0:
			game.rules.time_left = Tuning.GATHER_TIME - Tuning.GATHER_LEAST
			await get_tree().create_timer(0.5).timeout
			check(game.rules.phase == P.GATHER, "one who is not ready is waited for")
			game.loaded()
		else:
			game.rules.time_left = 0.3
		await until(func() -> bool: return game.state.phase == P.VOTE, 2.0)
		check(game.state.phase == P.VOTE, "until they are" if i == 0 else "but not longer than that")
		game.loading_here = false
	game.rules.debug_skip_vote()
	await _late(ui, game, me)
	game.rules.scores[me.crew] = Tuning.SCORE_TO_WIN
	game.rules._end_round(me.crew, Tuning.POINTS_DELIVERED, "delivered")
	game.rules.time_left = 0.05
	await until(func() -> bool: return not game.earned.is_empty(), 3.0)
	check(game.earned.get("points", 0) >= Locker.PLAYED + Locker.WON and game.earned.get("levels", 0) == 1 and game.locker.crates == 1, "a match played to its end is a level, and a crate (%s)" % [game.earned])
	game.rules.time_left = 0.05
	await until(func() -> bool: return game.state.phase == P.PICK, 3.0)
	check(game.state.phase == P.PICK and not game.picks.locked(me.id), "and the next match begins with the choosing again")


func _frames(n := 4) -> void:
	for i in n:
		await get_tree().process_frame


## What the page shows of clothes: their own, one not won, one won, and nothing at all without grapple.
func _looks(ui: Node, game: Node, me: Node, ines: int) -> void:
	var page: Node = ui._vote
	var locker: RefCounted = game.locker
	ui.look_at_hero(ines)
	await _frames()
	check(page.shown_skin("ines", "outfit") == "" and game.picks.skin_of(me.id, "outfit") == "" and page.thumbs.outfit.size() == 2, "their own look first, the other beside it")
	page.choose_skin("outfit", "winter")
	await _frames()
	check(page.shown_skin("ines", "outfit") == "winter" and game.picks.skin_of(me.id, "outfit") == "" and locker.wearing("ines", "outfit") == "",
			"one not won can be looked at and is not worn")
	locker.won[Locker.name_of("ines", "outfit", "winter")] = true
	page.choose_skin("outfit", "winter")
	await _frames()
	check(game.picks.skin_of(me.id, "outfit") == "winter" and locker.wearing("ines", "outfit") == "winter", "a won one is worn, and kept")
	ui.look_at_hero(Heroes.find("sella"))
	await _frames()
	ui.look_at_hero(ines)
	await _frames()
	check(game.picks.skin_of(me.id, "outfit") == "winter", "and put on again with the next look at them")
	locker.on = false
	await _frames()
	check(page.thumbs.is_empty() and game.picks.skin_of(me.id, "outfit") == "", "without grapple there is nothing to choose")
	locker.on = true
	locker.won.clear()
	locker.worn.clear()
	await _frames()
	check(page.thumbs.outfit.size() == 2 and game.picks.skin_of(me.id, "outfit") == "", "and with it again")


func _press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 5
		e.button_index = button
		e.pressed = down
		e.pressure = float(down)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(3)


func _controller(ui: Node, game: Node, me: Node, ines: int) -> void:
	var page: Node = ui._vote
	await _press(JOY_BUTTON_DPAD_RIGHT) # the pad is in the hand from here
	await _press(JOY_BUTTON_DPAD_RIGHT)
	var on: Control = PadMenu.picked
	await _press(JOY_BUTTON_A)
	check(on in page.doors.values() and page.doors.find_key(on) == game.picks.hero_of(me.id) and not game.picks.locked(me.id),
			"a controller walks the heroes and looks with A")
	ui.look_at_hero(ines)
	game.picks.dress("winter", "winter")
	await _press(JOY_BUTTON_X)
	check(game.picks.locked(me.id) and game.picks.hero_of(me.id) == ines, "and locks with X")


## Somebody still without a hero when the others are out.
func _late(ui: Node, game: Node, me: Node) -> void:
	await until(func() -> bool: return game.state.phase == P.PLAY, 3.0)
	game.picks.rules.picks[me.id].merge({"locked": false, "until": game.now + 20 * 60}, true)
	game.picks.rules.revision += 1
	await until(func() -> bool: return ui._vote.visible, 3.0)
	check(ui._vote.visible and ui._vote.late and game.picks.late_left() > 10.0, "a late comer chooses over the match, on a clock of their own")
	await _frames()
	ui._vote.lock.pressed.emit()
	await until(func() -> bool: return not ui._vote.visible, 3.0)
	check(not ui._vote.visible and game.picks.locked(me.id), "and LOCK ends it")


func _locker() -> void:
	var box := Locker.new()
	box.path = "user://locker-test.json"
	box.on = false
	check(box.earn(500) == 0 and box.level == 1 and box.crates == 0 and not box.wear("ines", "outfit", "winter"), "without grapple nothing is earned or worn")
	box.on = true
	check(not box.wear("ines", "outfit", "winter"), "a skin has to be won first")
	check(box.open().is_empty(), "no crate, nothing to open")
	var all := Skins.prizes().size()
	var got := {}
	check(box.earn(100) == 1 and box.level == 2 and box.points == 0, "the first match is a level")
	check(box.earn(150) == 0 and box.earn(50) == 1, "the next costs two")
	for i in 100:
		box.earn(400)
	var had: int = box.crates
	while box.can_open():
		var one := box.open()
		check(not got.has(str(one)), "%s, not had before" % [one])
		got[str(one)] = true
	check(got.size() == all and box.crates == had - all, "with everything won the other crates wait")
	check(box.wear("ines", "weapon", "winter") and box.wearing("ines", "weapon") == "winter" and box.wearing("ines", "outfit") == "", "worn part by part")
	box.save()
	var again := Locker.new()
	again.path = box.path
	again.load_file()
	check(again.won == box.won and again.level == box.level and again.crates == box.crates and again.points == box.points and again.wearing("ines", "weapon") == "winter", "it is all there the next time")
	FileAccess.open(box.path, FileAccess.WRITE).store_string("{\"level\": \"x\", \"won\": [3], \"worn\": {\"ines\": 4}, \"crates\": -5}")
	again.load_file()
	check(again.level == 1 and again.won.is_empty() and again.crates == 0, "a broken file is read as far as it makes sense")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(box.path))
