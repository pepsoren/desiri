extends Node
## A person at the keyboard: real key and mouse events through the whole game, headless.

const MAIN := preload("res://main/main.tscn")
const Settings := preload("res://ui/settings.gd")
const Look := preload("res://ui/look.gd")
const HeroesLink := preload("res://main/heroes_link.gd")

var main: Node3D
var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().process_frame


func middle_button() -> void:
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_MIDDLE
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


## The middle button marks the ground ahead, but not from the menu.
func _ping(me) -> void:
	var pings: Node = main.game.pings
	me.look.y = -0.5
	await wait(0.2)
	await middle_button()
	check(pings.live.has(me.id), "the middle button pings")
	pings.reset()
	await tap("pause")
	await middle_button()
	check(pings.live.is_empty(), "not from the menu")
	await tap("pause")
	await wait(0.2)


## A real mouse click on the middle of `on`.
func click(on: Control) -> void:
	var at: Vector2 = on.get_viewport().get_screen_transform() * (on.get_global_rect().get_center())
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func key(code: Key, unicode := 0) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = unicode
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(100).timeout.connect(func() -> void: get_tree().quit(1))
	Engine.max_fps = 120
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": "city", "name": "Tester"}
	add_child(main)
	main.ui.settings.keep = false
	Meet.web = "" # a test never talks to the real meeting point
	await wait(0.5)
	check(main.ui._menu.visible and not main.ui.hud.visible, "the menu comes first")
	await _menu_and_settings()
	await click(main.ui._menu.solo_button)
	check(main.ui._menu.solo_box.visible, "Solo opens its box")
	await click(main.ui._menu.bots_button)
	await wait(1.0)
	var me = Session.local
	check(me != null and Session.keyboard != null and main.game.state.phase == RoundRules.Phase.VOTE, "Bots starts a match at the vote (%s)" % main.ui._message.text)
	check(Session.players.size() == 10 and main.game.roster[me.id].name == "Vex", "nine bots and you, under the name typed")
	check(main.ui._vote.visible and not main.ui._routes.visible and not main.ui._menu.visible and main.ui._wants_pointer(), "the heroes come first, with a pointer to click them")
	await key(KEY_3, 51)
	await wait(0.2)
	check(not main.game.state.my_votes.has(me.id), "no way home before a hero")
	await _pick(me)
	await _way_home(me)

	await tap("pause")
	var tick: int = main.game.now
	await wait(1.0)
	check(main.ui._pause.visible and get_tree().paused and main.game.now == tick, "Esc alone with bots stops the match")
	await tap("pause")
	await wait(0.5)
	check(not get_tree().paused and main.game.now > tick and not main.ui._screen_up(), "Esc again carries on")

	main.game.rules.time_left = 0.1
	await wait(0.6)
	check(main.game.state.phase == RoundRules.Phase.PLAY and main.game.state.my_route == 1, "play starts on the route voted for")
	check(not main.ui._screen_up() and not main.ui._corner.visible and Session.keyboard.enabled and not main.ui._wants_pointer(), "the doors open, nothing is in the way")
	check(main.game.picks.view.size() == 10 and main.game.picks.hero_of(me.id) == 3, "both crews' heroes are known, yours is the one locked")
	await tap("pause")
	var buttons: Array = main.ui._pause.get_children()
	await click(buttons.filter(func(b: Node) -> bool: return b.get("word") == "settings")[0])
	check(main.ui.options.visible and main.ui.paused, "Settings from the pause menu is its own page")
	await key(KEY_ESCAPE)
	check(not main.ui.options.up and main.ui.paused, "Esc closes the page first")
	await click(buttons[0])
	check(not main.ui.paused and not get_tree().paused, "Resume")
	var from: Vector3 = me.global_position
	Input.action_press("move_left") # straight ahead of some spawns is the wall between the two exits
	await wait(0.8)
	Input.action_release("move_left")
	check(me.global_position.distance_to(from) > 3.0, "the move keys walk (%.1f m)" % me.global_position.distance_to(from))
	await _ping(me)
	if me.hero.gun:
		var ammo: int = me.ammo
		await tap("fire")
		await wait(0.3)
		check(me.ammo == ammo - 1, "a click fires one shot")
		await tap("reload")
		Input.action_press("reload")
		await wait(0.2)
		Input.action_release("reload")
		check(me.is_reloading(), "R reloads")
	else:
		Input.action_press("fire")
		await wait(0.1)
		check(me.kit.phase[0] != me.Kit.Phase.READY, "a click uses the weapon")
		Input.action_release("fire")
	Input.action_press("scoreboard")
	await wait(0.2)
	check(main.ui.hud.board, "Tab holds the scores up")
	Input.action_release("scoreboard")
	await wait(0.2)
	check(not main.ui.hud.board, "and letting go drops them")

	await tap("pause")
	main.ui.set_paused(false)
	Session.leave()
	await wait(0.3)
	check(main.ui._menu.visible and not main.ui.hud.visible and Session.players.is_empty(), "Leave goes back to the menu")
	check(main.game.pings.live.is_empty(), "and no ping is left over")
	main.ui.play(8834)
	await wait(0.8)
	check(Session.local != null and Session.players.size() == 10 and main.game.state.scores == [0, 0], "and hosting works a second time")
	Session.leave()
	await wait(0.3)
	main.ui.join("127.0.0.1", 8729) # nobody there, and no other test serves on it
	await wait(13.0)
	check(main.ui._menu.visible and main.ui._message.text == "No answer", "joining nobody says so (%s)" % main.ui._message.text)
	Session.leave()
	get_tree().quit(1 if failed else 0)


func _menu_and_settings() -> void:
	var ui = main.ui
	var menu = ui._menu
	ui.port = 8834
	ui.settings.keep = true
	ui.settings.path = "user://input_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.settings.path))
	await click(menu.name_button)
	check(menu.name_box.visible, "a click on the name opens it")
	menu.name_field.select_all()
	for letter in "Vex":
		await key(letter.to_upper().unicode_at(0), letter.unicode_at(0))
	await key(KEY_ENTER)
	check(menu.name_field.text == "Vex" and not menu.name_box.visible, "typing changes it (%s)" % menu.name_field.text)
	await click(menu.games_button)
	await wait(0.8) # the page slides in
	check(ui._games.up, "Games is its own page")
	await click(ui._games.back)
	await wait(0.8)
	check(not ui._games.up and not ui._games.visible and menu.is_home(), "and its arrow leads back")

	await click(menu._settings)
	await wait(0.8)
	var page = ui.options
	check(page.up, "Settings is its own page")
	var was: float = ui.settings.sensitivity
	await click(page.fields.sensitivity) # the middle of the slider
	check(ui.settings.sensitivity > was + 0.3, "a click on the slider sets it (%.2f)" % ui.settings.sensitivity)
	await click(page.numbers.sensitivity)
	page.numbers.sensitivity.select_all()
	for letter in "1.35":
		await key(KEY_PERIOD if letter == "." else (KEY_0 + letter.to_int()) as Key, letter.unicode_at(0))
	await key(KEY_ENTER)
	check(is_equal_approx(ui.settings.sensitivity, 1.35), "and the number can be typed (%.2f)" % ui.settings.sensitivity)
	await click(page.tabs.video)
	check(page.section == "video", "a section is a click away")
	await click(page.fields.view)
	await click(page.fields.window)
	check(page.fields.window.get_popup().visible, "the window mode opens as a dropdown")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(ui.settings.window != "windowed", "and picking one sets it (%s)" % ui.settings.window)
	await click(page.tabs.sound)
	await click(page.fields.volume)
	await click(page.tabs.interface)
	await click(page.fields.enemy)
	check(page.fields.enemy.get_popup().visible, "the enemy colour opens as a dropdown")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(ui.settings.enemy > 0, "and picking one sets it (%d)" % ui.settings.enemy)
	await click(page.back)
	await wait(0.8)
	check(not page.up and not page.visible and menu.is_home(), "Back to the menu")
	var saved := Settings.new()
	saved.path = ui.settings.path
	saved.load_file()
	check(is_equal_approx(saved.sensitivity, ui.settings.sensitivity) and is_equal_approx(saved.view, ui.settings.view) and is_equal_approx(saved.volume, ui.settings.volume) \
			and saved.window == ui.settings.window and saved.enemy == ui.settings.enemy and saved.enemy > 0, "settings are saved and read back")
	check(Look.foe == Look.FOES[saved.enemy][1], "the enemy colour is in use")


func _pick(me) -> void:
	var pick = main.ui._vote
	var picks = main.game.picks
	await click(pick.doors[1])
	check(picks.hero_of(me.id) == 1 and not picks.locked(me.id), "a click on a door looks at that hero")
	await click(pick.doors[3])
	check(picks.hero_of(me.id) == 3, "another click looks at another")
	await click(pick.role_button)
	check(pick.roles.visible, "the roles drop down")
	pick.roles.index_pressed.emit(4) # support
	pick.roles.hide()
	await wait(0.2)
	check(pick.doors.keys() == [3, 4, 11], "and filter the doors (%s)" % [pick.doors.keys()])
	pick.roles.index_pressed.emit(0)
	await wait(0.2)
	check(pick.doors.size() == HeroesLink.list().size(), "all roles again")
	await click(pick.lock)
	await wait(0.2)
	check(picks.locked(me.id) and picks.hero_of(me.id) == 3, "LOCK takes it")


func _way_home(me) -> void:
	var ui = main.ui
	var picks = main.game.picks
	check(ui._routes.visible and not ui._vote.visible and ui._wants_pointer(), "then the way home, on its own")
	await click(ui._vote_buttons[1])
	await wait(0.3)
	check(main.game.state.my_votes.get(me.id) == 1, "a click on a way votes for it")
	check(not ui._screen_up() and ui._corner.visible and Session.keyboard.enabled and not ui._wants_pointer(), "and the screen is gone: you have the base")
	check(main.game.rules.time_left <= Tuning.FIRST_READY_TIME, "everyone has chosen: a shorter wait (%.1f)" % main.game.rules.time_left)
	main.game.rules.time_left = 60.0 # the rest of this takes its time
	await key(KEY_3, 51)
	await wait(0.3)
	check(main.game.state.my_votes.get(me.id) == 2 and not ui._screen_up(), "key 3 changes it from the base")
	await key(KEY_2, 50)
	await wait(0.2)
	await key(KEY_H, 104)
	await wait(0.2)
	check(ui._vote.visible and ui._vote.has_route and ui._wants_pointer() and not Session.keyboard.enabled, "H brings the heroes back")
	check(ui._vote.loadout, "as the loadout: your hero is taken for the match")
	await click(ui._vote.doors[0])
	check(picks.hero_of(me.id) == 3 and ui._vote.looking == 3 and picks.locked(me.id), "another door does nothing")
	await click(ui._vote.lock)
	await wait(0.3)
	check(picks.hero_of(me.id) == 3 and not ui._screen_up(), "BACK closes it")
	await key(KEY_H, 104)
	await wait(0.2)
	await click(ui._vote.route_tab)
	await wait(0.2)
	check(ui._routes.visible and not ui._vote.visible, "the route tab leads to the map")
	await click(ui._routes.hero_button)
	await wait(0.2)
	check(ui._vote.visible, "and your picture back to the loadout")
	await click(ui._vote.lock)
	await wait(0.3)
	check(not ui._screen_up(), "and back again")
	await key(KEY_H, 104)
	await wait(0.2)
	await tap("pause")
	check(not ui._screen_up() and not ui.paused, "Esc puts a reopened screen away before anything")
