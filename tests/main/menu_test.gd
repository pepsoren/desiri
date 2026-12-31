extends Node
## The new screens outside a match, headless, with stand-ins for Meet, Social and the lobby: the amber pill, the
## pages that slide, the code field, the friends' sidebar, one step back, a pad's focus and the quiet lobby.

const MAIN := preload("res://main/main.tscn")
const StandIn := preload("res://tests/main/stand_in/install.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Go := preload("res://ui/go.gd")
const UnderMouse := preload("res://tests/main/under_mouse.gd")
const OTHERS := [["Mika", 0, "bali"], ["Rune", 0, "sella"], ["Tobi", 1, "korda"]]

var main: Node3D
var ui: Node
var menu: Control
var games: Control
var lobby_page: Control
var friends: Control
var meet: Node
var social: Node
var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	passed += int(ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func frames(n := 3) -> void:
	for i in n:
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
	await get_tree().process_frame


## The mouse comes to the middle of `on`.
func hover(on: Control) -> void:
	var at: Vector2 = on.get_viewport().get_screen_transform() * (on.get_global_rect().get_center())
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await get_tree().process_frame


func press(b: int) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 5
		e.button_index = b as JoyButton
		e.pressed = pressed
		e.pressure = float(pressed)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)
	await frames(2)


func pressable(c: Control) -> bool:
	return c.is_visible_in_tree() and c.get_focus_mode_with_override() != Control.FOCUS_NONE


## The buttons of the sidebar that say `word`, top to bottom.
func says(word: String) -> Array:
	return friends._order.filter(func(c: Control) -> bool:
		return is_instance_valid(c) and (c is Go and c.word == word or c.get_meta("says", "") == word))


func _ready() -> void:
	get_tree().create_timer(150).timeout.connect(func() -> void:
		print("  FAIL  it did not get to the end")
		get_tree().quit(1))
	Engine.max_fps = 60
	UnderMouse.wide(get_tree())
	main = MAIN.instantiate()
	main.options = {"map": "city", "name": "Tester"}
	await get_tree().process_frame # the root takes no children while this one is coming in
	var stood := StandIn.into(get_tree().root, main)
	meet = stood[0]
	social = stood[1]
	add_child(main)
	ui = main.ui
	ui.settings.keep = false
	ui.settings.hero = "ines"
	menu = ui._menu
	games = ui._games
	lobby_page = ui._lobby
	friends = ui.friends
	meet.fill()
	social.fill()
	await wait(1.2)

	check(get_viewport().get_visible_rect().size == Vector2(1920, 1080), "a screen of 16:9 (%s)" % get_viewport().get_visible_rect().size)
	await _pill()
	await _pages()
	await _arrows()
	await _code()
	await _list()
	await _sidebar()
	await _pad()
	await _quiet()
	await _lobby()

	print("menu: %s, %d ok, %d FAIL" % ["passed" if failed == 0 else "FAILED", passed, failed])
	get_tree().quit(int(failed > 0))


func _pill() -> void:
	check(menu.word_on() == menu.play_button, "the pill rests on Play")
	check(not pressable(menu.tutorial_button) and not pressable(menu.bots_button), "what Solo holds cannot be reached while it is shut")
	await hover(menu.games_button)
	check(menu.word_on() == menu.games_button, "it goes to the word the mouse is on")
	await wait(0.1)
	check(menu._pill_top.moving(), "it glides there")
	var before: float = menu._pill_top.value
	await hover(menu.heroes_button)
	check(absf(menu._pill_top.value - before) < 60.0 and menu._pill_top.moving(), "turned mid-way it goes on from where it was")
	await wait(0.8)
	check(not menu._pill_top.moving() and menu._pill_top.value == menu._pill_top.goal and menu.word_on() == menu.heroes_button, "and arrives at the last word")
	check(menu.heroes_button.under > 0.9 and menu.play_button.under == 0.0 and menu.games_button.under == 0.0, "only the word under it is ink")
	await hover(menu.solo_button)
	await wait(0.8)
	check(menu.solo_open and pressable(menu.tutorial_button) and pressable(menu.practice_button) and pressable(menu.bots_button),
			"on Solo it holds Tutorial, Practice and Bots")
	await hover(menu.play_button)
	await wait(0.8)
	check(not menu.solo_open and not pressable(menu.practice_button), "and lets them go again")


func _pages() -> void:
	menu.games_button.pressed.emit()
	await wait(0.2)
	check(games.up and games.visible and not menu.is_home(), "Games comes out")
	check(games.slide.value > 0.0 and games.slide.value < 1.0 and games.position.x < 0.0, "sliding, not popping")
	check(meet.looking, "the list is asked for while it is up")
	check(not pressable(menu.play_button), "the main page cannot be pressed behind it")
	check(ui.backdrop() == "page", "the picture moves aside")
	var at: float = games.position.x
	games.back.pressed.emit()
	await frames(1)
	check(not games.up and games.visible and absf(games.position.x - at) < 200.0, "back before it arrives turns it round where it is")
	check(not pressable(games.host_button), "a page on its way out cannot be pressed")
	await wait(1.0)
	check(not games.visible and menu.is_home() and pressable(menu.play_button) and meet.looking, "and the main page is back, which says how many play")


## The back arrow of every page, clicked with the mouse where it is drawn.
func _arrows() -> void:
	menu.games_button.pressed.emit()
	await wait(0.9)
	await UnderMouse.click(get_tree(), games.back)
	check(not games.up, "a click on the arrow leaves Games")
	await wait(0.9)
	menu.heroes_button.pressed.emit()
	await wait(0.9)
	await UnderMouse.click(get_tree(), ui.heroes_page.back)
	check(not ui.heroes_page.up, "and Heroes")
	ui.heroes_page.close()
	await wait(0.9)
	for section: String in ["controls", "crosshair", "video", "sound", "credits", "interface", "match"]:
		ui.options.open(section)
		await wait(0.8)
		await UnderMouse.click(get_tree(), ui.options.back)
		check(not ui.options.up, "and Settings, from %s" % section)
		ui.options.close()
		await wait(0.8)
	check(menu.is_home(), "back on the main page")
	menu.open_name(true)
	await frames(4)
	var covered: Array = await UnderMouse.hidden(get_tree(), ui.pad_menu.targets(menu.name_box))
	check(covered.is_empty(), "nothing lies over the name box %s" % [covered if covered else ""])
	menu.open_name(false)
	friends.tab.pressed.emit()
	await wait(0.9)
	covered = await UnderMouse.hidden(get_tree(), ui.pad_menu.targets(friends.bar()))
	check(covered.is_empty(), "nor over the friends' list %s" % [covered if covered else ""])
	await UnderMouse.click(get_tree(), friends.shut)
	check(not friends.open_now, "and a click shuts that")
	await wait(0.9)


func _code() -> void:
	menu.games_button.pressed.emit()
	await wait(0.9)
	meet.calls.clear()
	games.code.grab_focus()
	for one: Array in [[KEY_A, "a"], [KEY_1, "1"], [KEY_B, "b"], [KEY_PERIOD, "."], [KEY_C, "c"]]:
		await key(one[0], str(one[1]).unicode_at(0))
	check(games.code.text == "ABC" and games.join_button.disabled, "letters become capitals, the rest is ignored (%s)" % games.code.text)
	await key(KEY_D, 100)
	await key(KEY_E, 101)
	check(games.code.text == "ABCD" and not games.join_button.disabled, "four fill it and JOIN can be pressed (%s)" % games.code.text)

	meet.takes = 0.4
	meet.answer = "Full"
	await key(KEY_ENTER)
	check(meet.calls == [["join", "ABCD"]], "Enter joins (%s)" % str(meet.calls))
	await frames(2)
	check(games.joining and games.join_button.word == "CANCEL" and not games.code.editable, "while joining it can be cancelled")
	await wait(0.8)
	check(not games.joining and games.note == "Full" and games.join_button.word == "JOIN", "why not, in a word (%s)" % games.note)

	meet.calls.clear()
	meet.takes = 1.0
	meet.answer = "No such game"
	games.join_button.pressed.emit()
	await wait(0.2)
	games.join_button.pressed.emit()
	await frames(2)
	check(meet.calls == [["join", "ABCD"], ["cancel"]] and not games.joining and games.note == "", "CANCEL gives it up")
	await wait(1.2)
	check(games.note == "" and games.up, "and what comes of it later is not said")

	meet.takes = 0.4
	games.join_button.pressed.emit()
	await wait(0.1)
	meet.stop_joining() # as when HOST or an invitation gets in between
	await wait(0.8)
	check(not games.joining and games.note == "", "a join stopped from elsewhere says nothing (%s)" % games.note)

	games.code.text = "AB"
	games.code.text_changed.emit("AB")
	games.code.text = "ABwxyz"
	games.code.text_changed.emit("ABwxyz")
	check(games.code.text == "WXYZ", "a code pasted over half of one is the one meant (%s)" % games.code.text)
	meet.calls.clear()
	meet.takes = 0.0
	meet.answer = ""
	games.code.text = "desiri1:KTMR"
	games.code.text_changed.emit(games.code.text)
	await frames(2)
	check(meet.calls == [["join", "desiri1:KTMR"]], "a whole invitation goes in as it is (%s)" % str(meet.calls))
	ui.cancel_join()
	await wait(0.3)

	games.code.text = ""
	games.code.text_changed.emit("")
	games.code.release_focus()
	await key(KEY_Q, 113)
	check(games.code.text == "Q" and games.code.has_focus(), "a letter typed anywhere on the page starts a code")
	await key(KEY_ESCAPE)
	check(games.up and not games.code.has_focus(), "Esc leaves the field first")
	await key(KEY_ESCAPE)
	await wait(0.9)
	check(not games.up and menu.is_home(), "and then the page")


func _list() -> void:
	menu.games_button.pressed.emit()
	await wait(0.9)
	check(games.shown().size() == 5, "five games, five rows")
	var city := MapData.MAPS.find("city") + 1
	games.map_filter.selected = city
	games.map_filter.item_selected.emit(city)
	await frames(2)
	check(games.shown().size() == 2 and games.shown().all(func(r: Button) -> bool: return r.game.map == "city"), "the dropdown picks a map")
	games.map_filter.selected = 0
	games.map_filter.item_selected.emit(0)
	await frames(2)
	meet.calls.clear()
	games.shown()[1].pressed.emit()
	await frames(3)
	check(meet.calls == [["join", "LNAA"]], "a row joins its game (%s)" % str(meet.calls))
	ui.cancel_join()
	meet.games = []
	meet.changed.emit()
	await frames(3)
	check(games.shown().is_empty() and pressable(games.host_button), "an empty list still hosts")
	meet.state = meet.State.AWAY
	meet.changed.emit()
	await frames(3)
	check(games.up and pressable(games.back), "offline there is a way back")
	meet.state = meet.State.THERE
	meet.fill()
	meet.calls.clear()
	games.host_button.pressed.emit()
	await frames(2)
	check(meet.calls == [["host", true, false]], "HOST hosts, on the list (%s)" % str(meet.calls))
	games.back.pressed.emit()
	await wait(0.9)


func _sidebar() -> void:
	check(friends.visible and friends._badge_count == 2, "signed in: the tab, and a bell that counts two")
	check(not pressable(friends.add_button), "what the list holds cannot be reached while it is in")
	social.calls.clear()
	friends.tab.pressed.emit()
	await wait(0.9)
	check(friends.open_now and social.calls == [["open", true]] and ui.backdrop() == "social", "the tab brings the list, the picture makes room")
	check(not pressable(friends.tab) and not pressable(friends.bell) and pressable(friends.add_button), "the list is what can be pressed")
	social.calls.clear()
	says("x")[1].pressed.emit()
	await frames(3)
	check(social.calls == [["answer", "n2", false]] and friends.open_now, "an invitation can be waved away (%s)" % str(social.calls))
	social.calls.clear()
	says("JOIN")[0].pressed.emit()
	await wait(0.9)
	check(social.calls == [["answer", "n1", true], ["open", false]] and not friends.open_now, "JOIN takes one and shuts the list (%s)" % str(social.calls))
	check(friends._badge.goal == 0.0, "and the bell has no number with nothing new")
	friends.tab.pressed.emit()
	await wait(0.9)
	social.calls.clear()
	var asks := says("INVITE")
	check(asks.size() == 4, "everyone who is here can be asked over, nobody who is away (%d)" % asks.size())
	asks[0].pressed.emit()
	await frames(3)
	var sent: Array = friends._list.find_children("*", "Button", true, false).filter(func(c: Button) -> bool:
		return c is Go and c.word == "SENT" and c.disabled and not c.get_parent().is_queued_for_deletion())
	check(social.calls.size() == 1 and social.calls[0][0] == "invite" and sent.size() == 1, "INVITE asks a friend, once (%s, %d)" % [str(social.calls), sent.size()])
	social.calls.clear()
	friends.add_button.pressed.emit()
	await frames(2)
	check(friends.add_field.visible and friends.add_field.has_focus(), "Add friend takes a name")
	friends.add_field.text = "Zoe"
	friends.add_field.text_submitted.emit("Zoe")
	await frames(2)
	check(social.calls == [["add", "Zoe"]], "and sends it (%s)" % str(social.calls))
	friends.open_add(true)
	await key(KEY_ESCAPE)
	check(friends.open_now and not friends.add_field.visible, "Esc closes the field first")
	await key(KEY_ESCAPE)
	await wait(0.8)
	check(not friends.open_now and pressable(friends.tab) and ui.backdrop() == "home", "then the list")

	social.plain()
	await frames(4)
	friends.bell.pressed.emit()
	await wait(0.8)
	check(friends.open_now, "the bell brings the list too")
	var stuck: Array = friends._order.filter(func(c: Control) -> bool:
		return is_instance_valid(c) and c.get_node_or_null(c.focus_neighbor_bottom) == friends.add_button)
	check(not friends.add_button.visible and stuck.is_empty(), "where friends cannot be added there is no Add friend, nor a way to it")
	friends.shut.pressed.emit()
	await wait(0.8)
	menu.heroes_button.pressed.emit()
	await wait(0.9)
	check(ui.heroes_page.up and not pressable(friends.tab) and not pressable(friends.bell), "under Heroes the tab makes way")
	await key(KEY_ESCAPE)
	await wait(0.9)
	check(not ui.heroes_page.up and pressable(friends.tab) and menu.is_home(), "and comes back")

	social.on = false
	social.changed.emit()
	await frames(4)
	check(not friends.visible and menu.name_button.is_visible_in_tree(), "without an account there is none of it, and the name is on the page")
	social.on = true
	social.fill()
	await frames(4)


func _pad() -> void:
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(PadMenu.picked == menu.word_on() and PadMenu.picked != null, "a pad moves the pill from word to word")
	for i in 8:
		if menu.word_on() == menu.solo_button:
			break
		await press(JOY_BUTTON_DPAD_UP if menu.pill_on() > 2 else JOY_BUTTON_DPAD_DOWN)
	check(menu.word_on() == menu.solo_button and menu.solo_open, "down to Solo, which opens")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(PadMenu.picked in [menu.tutorial_button, menu.practice_button, menu.bots_button], "right goes into it")
	await press(JOY_BUTTON_B)
	check(PadMenu.picked == menu.solo_button, "B comes out of it")
	await press(JOY_BUTTON_B)
	await wait(0.6)
	# offline Play cannot be pressed, so the pad goes on to the word under it
	check(not menu.solo_open and PadMenu.picked == (menu.games_button if menu.play_button.disabled else menu.play_button),
			"and B again shuts it, back to the top")

	friends.tab.pressed.emit()
	await wait(0.9)
	var kept := true
	for way: int in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
		await press(way)
		kept = kept and PadMenu.picked != null and friends.bar().is_ancestor_of(PadMenu.picked)
	check(kept, "in the list the pad stays in the list")
	await press(JOY_BUTTON_B)
	await wait(0.9)
	check(not friends.open_now and PadMenu.picked != null and pressable(PadMenu.picked), "B shuts it and something is still picked")

	menu.games_button.pressed.emit()
	await wait(0.9)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(PadMenu.picked != null and games.is_ancestor_of(PadMenu.picked), "on a page the pad stays on the page")
	await press(JOY_BUTTON_B)
	await wait(0.9)
	check(not games.up and menu.is_home() and pressable(PadMenu.picked), "B is one step back")


func _quiet() -> void:
	var game_lobby: Node = main.game.lobby
	meet.code = "KTMR"
	game_lobby.open(8793)
	game_lobby.set("quiet", true)
	game_lobby.fill("ines", OTHERS, 1)
	await wait(1.5)
	check(menu.visible and menu.is_home() and not lobby_page.up, "a quiet lobby is the main page")
	check(menu.named().has("You") and menu.named().has("Mika") and not menu.named().has("Tobi"), "your crew stands there, named (%s)" % str(menu.named()))
	check(main.game.my_hero == "ines", "you come as the hero you last played")
	check(menu.play_button.word == "play" and not menu.play_button.disabled, "the leader can press PLAY (%s %s %s)" % [menu.play_button.word, menu.play_button.disabled, menu.waits_for])
	menu.play_button.pressed.emit()
	await wait(1.0)
	check(game_lobby.gathered == 1 and lobby_page.up, "which gathers the crew on Your game")
	Session.leave()
	await wait(1.0)

	game_lobby._clear()
	game_lobby.open(8795) # something for leaving to close
	game_lobby.set("quiet", true)
	game_lobby.fill("ines", OTHERS, 2)
	await wait(1.5)
	check(menu.is_home() and menu.play_button.disabled and menu.play_button.word == "waiting" and menu.waits_for == "Mika",
			"a guest waits for who leads (%s, %s)" % [menu.play_button.word, menu.waits_for])
	check(menu.play_button.disabled and pressable(menu.solo_button), "and has the rest of the menu")
	social.on = false
	social.changed.emit()
	await frames(4)
	check(menu.leave_button.is_visible_in_tree(), "without an account Leave is on the page")
	social.on = true
	social.changed.emit()
	await frames(4)
	friends.tab.pressed.emit()
	await wait(0.9)
	check(says("Leave").size() == 1, "with one it is by the crew in the list")
	says("Leave")[0].pressed.emit()
	await wait(1.0)
	check(not game_lobby.on, "and leaves")
	friends.shut.pressed.emit()
	await wait(0.9)

	game_lobby._clear()
	game_lobby.open(8797)
	game_lobby.set("quiet", true)
	game_lobby.fill("ines", OTHERS, 1)
	await wait(0.8)
	menu.practice_button.pressed.emit()
	await wait(2.5)
	check(not game_lobby.on and main.game.practice != null, "Solo leaves the crew and starts")
	await main.game.flow.leave()
	await wait(3.0)
	check(menu.visible and menu.is_home(), "and the main page comes back")


func _lobby() -> void:
	var game_lobby: Node = main.game.lobby
	game_lobby._clear()
	game_lobby.set("quiet", false)
	game_lobby.open(8794)
	game_lobby.fill("ines", OTHERS, 1)
	await wait(1.2)
	check(lobby_page.up and not menu.is_home() and not meet.looking, "a lobby is Your game")
	check(lobby_page.play_button.visible and not lobby_page.maps.disabled and lobby_page.listing.visible, "with the leader's controls")
	lobby_page.rows[1].pressed.emit()
	await frames(3)
	check(lobby_page.person_menu.visible, "a doorway with somebody in it asks what to do")
	lobby_page.person_menu.id_pressed.emit(0)
	lobby_page.person_menu.hide()
	await frames(3)
	check(game_lobby.people[2].crew == 1, "Move across moves them")
	await key(KEY_ESCAPE)
	check(lobby_page.up and game_lobby.on and get_viewport().gui_get_focus_owner() == lobby_page.back, "Esc goes to the arrow, leaving takes a press")
	lobby_page.back.pressed.emit()
	await wait(1.2)
	check(not game_lobby.on and games.up and not lobby_page.up, "which leaves, back to Games")
	games.back.pressed.emit()
	await wait(0.9)

	game_lobby._clear()
	game_lobby.open(8796)
	game_lobby.fill("ines", OTHERS, 2)
	await wait(1.2)
	check(lobby_page.up and not lobby_page.play_button.visible, "a guest has no START")
	check(lobby_page.maps.disabled and lobby_page.bots.disabled and lobby_page.rows[1].disabled, "and cannot change the game or move people")
	lobby_page.back.pressed.emit()
	await wait(1.2)
	check(not game_lobby.on, "but can leave")
