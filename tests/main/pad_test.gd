extends Node
## A person with a pad: fake pad buttons and sticks through every page of the game and into a match, headless.
## The fake pads are numbers 5 and 6, so a real one that is plugged in is not mistaken for them.
## Walking, looking, the triggers, what is named on screen, rebinding, aim help, two pads, a pulled cable.

const MAIN := preload("res://main/main.tscn")
const Settings := preload("res://ui/settings.gd")
const Feel := preload("res://ui/feel.gd")
const Built := preload("res://heroes/list.gd")
const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Pad := preload("res://player/pad.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Gun := preload("res://player/gun.gd")
const UnderMouse := preload("res://tests/main/under_mouse.gd")

const WAYS := {Vector2i.UP: JOY_BUTTON_DPAD_UP, Vector2i.DOWN: JOY_BUTTON_DPAD_DOWN, Vector2i.LEFT: JOY_BUTTON_DPAD_LEFT,
		Vector2i.RIGHT: JOY_BUTTON_DPAD_RIGHT}

var main: Node3D
var ui: Node
var failed := 0
var passed := 0
var open := Vector3.ZERO ## Level ground with sky over it and room ahead to the north.


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	passed += int(ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func button(b: int, pressed: bool, device := 5) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = b as JoyButton
	e.pressed = pressed
	e.pressure = float(pressed)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func press(b: int, device := 5) -> void:
	button(b, true, device)
	await frames(2)
	button(b, false, device)
	await frames(4)


func axis(a: int, value: float, device := 5) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = a as JoyAxis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func pull(a: int) -> void:
	axis(a, 1.0)
	await frames(3)
	axis(a, 0.0)
	await frames(4)


func flick(way: Vector2i) -> void:
	var a := JOY_AXIS_LEFT_X if way.x else JOY_AXIS_LEFT_Y
	axis(a, way.x + way.y)
	await frames(2)
	axis(a, 0.0)
	await frames(3)


func mouse(by := Vector2(30, 0), events := 3) -> void:
	for i in events:
		var e := InputEventMouseMotion.new()
		e.relative = by
		e.screen_relative = by
		Input.use_accumulated_input = false
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func click() -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		if down:
			check(not Input.is_action_pressed("fire"), "a click of the touchpad does not shoot")


func named(c: Control) -> String:
	if c == null:
		return "nothing"
	for property: String in ["word", "text"]:
		var said: Variant = c.get(property)
		if said:
			return "%s '%s'" % [c.get_class(), said]
	return "%s at %s" % [c.get_class(), c.get_global_rect().position]


## The D-pad's way from what is picked to `to`, by the page's own stepping. Null: there is none.
func path(to: Control) -> Variant:
	var menu: Node = ui.pad_menu
	var start: Control = PadMenu.picked
	if not is_instance_valid(start):
		return null
	# looking through a list scrolls it: put back afterwards, the walk itself is what counts
	var lists := menu.page().find_children("*", "ScrollContainer", true, false) as Array
	var scrolls := lists.map(func(l: ScrollContainer) -> int: return l.scroll_vertical)
	var seen := {start: []}
	var queue: Array = [start]
	while queue and not to in seen:
		var at: Control = queue.pop_front()
		for way: Vector2i in WAYS:
			if at is Slider and way.x != 0:
				continue
			menu._pick(at)
			menu.step(way)
			var next: Control = PadMenu.picked
			if not next in seen:
				seen[next] = seen[at] + [way]
				queue.append(next)
	menu._pick(start)
	for i in lists.size():
		lists[i].scroll_vertical = scrolls[i]
	return seen.get(to)


## What the D-pad never comes to from here.
func unreached() -> Array:
	var menu: Node = ui.pad_menu
	var out := []
	for c: Control in menu.targets(menu.page()):
		if c != PadMenu.picked and path(c) == null:
			out.append(named(c))
	return out


func whole(what: String) -> void:
	var menu: Node = ui.pad_menu
	var there: int = menu.targets(menu.page()).size() if menu.page() else 0
	var lost := unreached()
	check(there > 0 and lost.is_empty(), "%s: all %d within reach %s" % [what, there, lost if lost else ""])
	if there:
		var covered: Array = await UnderMouse.hidden(get_tree(), menu.targets(menu.page()), menu)
		check(covered.is_empty(), "%s: and nothing lies over them for a mouse %s" % [what, covered if covered else ""])


## Walks there with the D-pad; on the route page, whose arrows vote, with the left stick.
func go(to: Control) -> void:
	for i in 80:
		if PadMenu.picked == to:
			return
		var ways: Variant = path(to)
		if not ways:
			break
		if ui.pad_menu.page() == ui._routes:
			await flick(ways[0])
		else:
			await press(WAYS[ways[0]])
	check(false, "walk to %s, stopped on %s" % [named(to), named(PadMenu.picked)])


func take(to: Control) -> void:
	await go(to)
	await press(JOY_BUTTON_A)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(110).timeout.connect(func() -> void:
		print("  FAIL  out of time")
		get_tree().quit(1))
	Engine.max_fps = 120
	UnderMouse.wide(get_tree())
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": "city", "name": "Tester", "no-pick": "1"} # champ select: tests/main/champ_test.gd
	add_child(main)
	main.game.shop.file = "user://pad_test_presets.json"
	main.game.shop.load_file()
	Meet.web = "" # a test never talks to the real meeting point
	ui = main.ui
	ui.settings.keep = true
	ui.settings.path = "user://pad_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.settings.path))
	ui.settings.reset("controls")
	ui.port = 8861
	await wait(0.5)
	check(get_viewport().get_visible_rect().size == Vector2(1920, 1080), "a screen of 16:9 (%s)" % get_viewport().get_visible_rect().size)
	await _prompts()
	await _menu()
	await _settings()
	await _heroes()
	await _lobby()
	await _vote()
	await _shop_and_pause()
	await _playing()
	await _aim_help()
	await _pads()
	await _finish()
	await _yard()
	print("pad: %s, %d ok, %d FAIL" % ["passed" if not failed else "failed", passed, failed])
	Session.leave()
	get_tree().quit(1 if failed else 0)


func _prompts() -> void:
	check(not Binds.on_pad and Binds.label("jump") == "SPACE" and PadMenu.picked == null, "keys are named, and nothing is framed")
	axis(JOY_AXIS_LEFT_X, 0.15)
	axis(JOY_AXIS_RIGHT_Y, -0.3)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.2)
	await frames()
	check(not Binds.on_pad, "a drifting stick is not a hand on the pad")
	for a: int in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		axis(a, 0.0)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(Binds.on_pad and Binds.label("jump") == "A" and Binds.label("fire") == "RT" and Binds.key("sunday", Kit.TWO) == "RB",
			"a button on the pad and its buttons are named")
	check(is_instance_valid(PadMenu.picked), "and something is picked (%s)" % named(PadMenu.picked))
	mouse()
	click()
	await frames()
	check(Binds.on_pad and not Input.is_action_pressed("fire"), "the touchpad under the thumbs moves the mouse and clicks: no keys named, no shot")
	await wait(0.8)
	mouse(Vector2(2, 0))
	await frames()
	check(Binds.on_pad, "a nudged mouse changes nothing")
	await wait(0.4) # the nudge is forgotten
	mouse(Vector2(400, 0), 1)
	await frames()
	check(Binds.on_pad, "nor one jump of the pointer, as when it is let go or warped")
	mouse()
	await frames()
	check(not Binds.on_pad and Binds.label("jump") == "SPACE" and PadMenu.picked == null, "a moved mouse takes it back, and the frame goes")
	await press(JOY_BUTTON_DPAD_DOWN)
	Binds.playstation = true
	check(Binds.label("jump") == "✕" and Binds.label("fire") == "R2" and Binds.pad_name(JOY_BUTTON_B) == "○", "PlayStation's names")
	check(Binds.label("scoreboard") == "CREATE" and Pad.is_older("PS4 Controller", {}) and not Pad.is_older("DualSense Wireless Controller", {"product_id": "3302"}),
			"a DualSense has Create where a DualShock has Share")
	Binds.playstation = false
	for signs: Array in [["playstation", "✕"], ["xbox", "A"], ["auto", "A"]]:
		ui.settings.pad_signs = signs[0]
		ui._apply("pad_signs")
		check(Binds.label("jump") == signs[1], "signs set to %s: jump is %s" % signs)
	check(Pad.is_playstation("Sony DualSense", {}) and Pad.is_playstation("PS4 Controller", {}) and Pad.is_playstation("?", {"vendor_id": "1356"}),
			"a PlayStation pad is known")
	check(not Pad.is_playstation("Steam Deck Controller", {"vendor_id": "10462"}) and not Pad.is_playstation("Xbox Series X Controller", {}),
			"the Deck and the others are not")


func _menu() -> void:
	var menu: Node = ui._menu
	check(PadMenu.picked in [menu.play_button, menu.solo_button], "the menu starts on Play (%s)" % named(PadMenu.picked))
	await whole("menu")
	await take(menu.games_button)
	await wait(0.8) # the page slides in
	var games: Node = ui._games
	check(games.up and PadMenu.picked == games.host_button, "Games opens on Host (%s)" % named(PadMenu.picked))
	await whole("games")
	await take(games.code)
	check(games.code.has_focus(), "A on the code takes the keys")
	await press(JOY_BUTTON_B)
	check(not games.code.has_focus() and games.up, "B gives them back, and the page stays")
	await press(JOY_BUTTON_B)
	await wait(0.8)
	check(not games.up and menu.is_home() and PadMenu.picked == menu.games_button, "and B again is back, on Games (%s)" % named(PadMenu.picked))
	await take(menu.solo_button)
	check(menu.solo_box.visible and PadMenu.picked == menu.tutorial_button, "Solo opens on Tutorial")
	await whole("solo")
	await UnderMouse.point(get_tree(), menu.solo_button) # the mouse over the other words has shut it
	await wait(0.6)
	ui.pad_menu._pick(menu.tutorial_button)
	await press(JOY_BUTTON_B)
	check(menu.solo_open and PadMenu.picked == menu.solo_button, "B goes back onto Solo (%s)" % named(PadMenu.picked))
	await press(JOY_BUTTON_B)
	await wait(0.6)
	check(not menu.solo_open and not menu.solo_box.visible and PadMenu.picked == (menu.games_button if menu.play_button.disabled else menu.play_button),
			"and B again shuts it, on Play, or the next word while the shared server is away (%s)" % named(PadMenu.picked))
	await take(menu.name_button)
	await frames(6)
	check(menu.name_box.visible and PadMenu.picked == menu.name_field, "the name box")
	await press(JOY_BUTTON_B)
	check(not menu.name_box.visible and menu.name_field.text == "Tester", "B closes it, the name as it was")


func _settings() -> void:
	var page: Node = ui.options
	var settings: Settings = ui.settings
	await take(ui._menu._settings)
	await wait(0.8)
	check(page.up and page.pad_view and page.section == "controls" and PadMenu.picked == page.tabs.controls,
			"Settings opens on the pad's controls")
	await whole("controls, pad")
	await go(page.fields.pad_look_x)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(settings.pad_look_x > 1.0, "right on a slider raises it (%.2f)" % settings.pad_look_x)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(is_equal_approx(settings.pad_look_x, 1.0), "and left lowers it")
	await take(page.keys["jump:0"])
	check(page.waiting(), "A on a row waits for a button")
	await press(JOY_BUTTON_X)
	await frames(4)
	check(settings.pad_binds.get("jump", [""])[0] == "J:2" and Binds.label("jump") == "X", "and takes it (%s)" % [settings.pad_binds])
	check(InputMap.action_get_events("jump").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X),
			"the game hears it")
	await take(page.keys["reload:0"])
	await pull(JOY_AXIS_TRIGGER_RIGHT)
	await frames(4)
	check(settings.pad_binds.get("reload", [""])[0] == "A:5:1", "a trigger can be bound (%s)" % [settings.pad_binds.get("reload")])
	await take(page.keys["ultimate:0"])
	await press(JOY_BUTTON_START)
	check(not page.waiting() and page.visible and not settings.pad_binds.has("ultimate"), "Menu keeps what was there")
	settings.save()
	var saved := Settings.new()
	saved.path = settings.path
	saved.load_file()
	check(saved.pad_binds == settings.pad_binds and saved.hero_binds.is_empty() and saved.binds == settings.binds, "saved and read back")
	await frames(6)
	await take(page.reset_button)
	await press(JOY_BUTTON_A)
	await frames(6)
	check(settings.pad_binds.is_empty() and Binds.label("jump") == "A", "Reset, twice pressed, gives the pad's own back")
	await take(page.fields.input)
	check(page.fields.input.get_popup().visible, "the input choice drops down")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_A)
	await frames(8)
	check(not page.pad_view and Binds.on_pad and page.keys.has("slot_1:0"), "and shows the keys")
	await whole("controls, keys")
	await take(page.keys["jump:0"])
	await press(JOY_BUTTON_B)
	await frames(4)
	check(not page.waiting() and page.visible and settings.binds.is_empty(), "B gets out of a key's row")
	await take(page.fields.input)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_B)
	await frames(4)
	check(not page.fields.input.get_popup().visible and page.visible, "B shuts a list, not the page")
	var seen := [page.section]
	for i in page.tabs.size() - 1:
		await press(JOY_BUTTON_RIGHT_SHOULDER)
		await frames(4)
		seen.append(page.section)
		await whole(page.section)
	check(seen.size() == page.tabs.size() and seen.all(func(s: String) -> bool: return seen.count(s) == 1), "the bumpers go round the sections %s" % [seen])
	page.show_section("interface")
	await frames(6)
	await take(page.fields.enemy)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(settings.enemy > 0, "a list sets its setting (%d)" % settings.enemy)
	page.show_section("controls")
	await press(JOY_BUTTON_B)
	await wait(0.8)
	check(not page.up and not page.visible and ui._menu.is_home(), "B is Back")


func _heroes() -> void:
	var page: Node = ui.heroes_page
	await take(ui._menu.heroes_button)
	await wait(0.8)
	check(page.up and PadMenu.picked == page.tiles[page.hero], "Heroes opens on a hero")
	await whole("heroes")
	await take(page.tiles.ines)
	await frames(8)
	check(page.hero == "ines", "A picks another")
	await go(page.cards[0])
	await press(JOY_BUTTON_X)
	var had: int = page._points()[0]
	await press(JOY_BUTTON_A)
	var now: int = page._points()[0]
	await press(JOY_BUTTON_X)
	check(now != had and page._points()[0] != now, "A gives a card a point and X takes it (%d, %d, %d)" % [had, now, page._points()[0]])
	await press(JOY_BUTTON_B)
	await wait(0.8)
	check(not page.up and not page.visible and ui._menu.is_home(), "B goes back to the menu")


func _lobby() -> void:
	await take(ui._menu.games_button)
	await wait(0.8)
	await take(ui._games.host_button)
	await wait(1.0)
	var page: Node = ui._lobby
	check(page.up and PadMenu.picked == page.play_button, "Host: the lobby starts on Play (%s)" % named(PadMenu.picked))
	await whole("lobby")
	await press(JOY_BUTTON_B)
	check(page.up and PadMenu.picked == page.leave_button, "B goes to Leave, no further")
	await press(JOY_BUTTON_A)
	await wait(1.0)
	check(not page.up and ui._games.up and not main.game.lobby.on, "and A leaves, back to Games")
	await press(JOY_BUTTON_B)
	await wait(0.8)
	check(not ui._games.up and ui._menu.is_home(), "and B from there is the main page")


func _vote() -> void:
	await take(ui._menu.solo_button)
	await take(ui._menu.bots_button)
	await wait(1.5)
	var pick: Node = ui._vote
	var me = Session.local
	check(me != null and pick.visible and is_instance_valid(PadMenu.picked), "Bots: the heroes, one picked")
	await whole("heroes of a match")
	await take(pick.doors[3])
	await wait(0.2)
	check(main.game.picks.hero_of(me.id) == 3 and PadMenu.picked == pick.doors[3] and not main.game.picks.locked(me.id), "A looks at a hero")
	await go(pick.cards)
	await press(JOY_BUTTON_A)
	await wait(0.3)
	check(ui.shop.visible and ui.shop.tab == "cards", "the cards button is reached and opens their page")
	await press(JOY_BUTTON_B)
	await wait(0.3)
	check(not ui.shop.visible and pick.visible, "B comes back")
	await go(pick.lock)
	check(PadMenu.picked == pick.lock, "LOCK is reached")
	await go(pick.doors[3])
	await press(JOY_BUTTON_X)
	await wait(0.4)
	check(main.game.picks.locked(me.id) and ui._routes.visible and is_instance_valid(PadMenu.picked), "X locks from anywhere: then the way home")
	main.game.rules.time_left = 60.0
	await whole("routes")
	await press(JOY_BUTTON_DPAD_RIGHT)
	await wait(0.3)
	check(main.game.state.my_votes.get(me.id) == 2 and not ui._screen_up(), "D-pad right votes for the third way")
	main.game.rules.time_left = 60.0
	await press(JOY_BUTTON_DPAD_LEFT)
	await wait(0.2)
	check(main.game.state.my_votes.get(me.id) == 1, "D-pad left changes it from the base")
	await press(JOY_BUTTON_DPAD_UP)
	await wait(0.3)
	check(main.game.state.my_votes.get(me.id) == 0 and main.game.pings.live.is_empty(), "D-pad up is the first way during the vote, not a ping")
	await press(JOY_BUTTON_LEFT_STICK)
	await wait(0.3)
	check(ui.shop.visible and ui.shop.tab == "cards", "L3 brings the cards back")
	await whole("cards")
	await press(JOY_BUTTON_B)
	await wait(0.2)
	check(not ui._screen_up(), "B puts them away")
	main.game.rules.time_left = 60.0
	await press(JOY_BUTTON_DPAD_LEFT)
	await wait(0.2)


func _shop_and_pause() -> void:
	var me = Session.local
	var shop: Node = ui.shop
	var purse = main.game.shop.rules.purses[me.id]
	main.game.rules.time_left = 60.0
	await press(JOY_BUTTON_DPAD_DOWN)
	await wait(0.3)
	check(shop.visible and PadMenu.picked == shop.next_button or shop.visible and is_instance_valid(PadMenu.picked), "D-pad down opens the shop (%s)" % named(PadMenu.picked))
	await whole("shop")
	purse.scrap = 1000.0
	await wait(0.6)
	var held := func() -> int: return Array(purse.items).filter(func(i: int) -> bool: return i != 0).size()
	await take(shop.tiles[2][0])
	await wait(0.3)
	check(held.call() == 1, "A buys (%d, %d left)" % [held.call(), purse.scrap])
	await press(JOY_BUTTON_X)
	await wait(0.3)
	check(held.call() == 0 and roundi(purse.scrap) == 1000, "X takes it back")
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(0.3)
	check(shop.tab == "cards", "a bumper turns to the cards")
	await whole("cards")
	await go(shop.cards[0])
	await press(JOY_BUTTON_X)
	await wait(0.3)
	var had: int = shop._points()[0]
	await press(JOY_BUTTON_A)
	await wait(0.3)
	var now: int = shop._points()[0]
	await press(JOY_BUTTON_X)
	await wait(0.3)
	check(now != had and shop._points()[0] != now, "A and X on a card move its points (%d, %d, %d)" % [had, now, shop._points()[0]])
	await press(JOY_BUTTON_B)
	await wait(0.3)
	check(not shop.visible and not ui.paused, "B closes the shop")

	await press(JOY_BUTTON_START)
	check(ui.paused and ui._pause.visible and is_instance_valid(PadMenu.picked) and PadMenu.picked.get("word") == "resume", "Menu pauses, on Resume")
	await whole("pause")
	ui.options.open("video")
	await wait(0.8)
	await whole("settings in a match")
	await UnderMouse.click(get_tree(), ui.options.back)
	check(not ui.options.up and ui.paused, "a click on their arrow goes back to the pause menu")
	await wait(0.8)
	await press(JOY_BUTTON_DPAD_DOWN) # the click was the mouse: the pad is taken up again
	var words := {}
	for b: Node in ui._pause.get_children():
		words[b.get("word")] = b
	await take(words.settings)
	await frames(6)
	check(ui.options.up and ui.options.pad_view, "Settings from there")
	await press(JOY_BUTTON_B)
	check(not ui.options.up and ui.paused, "B shuts the page first")
	await frames(4)
	await press(JOY_BUTTON_B)
	check(not ui.paused and not get_tree().paused, "and then carries on")
	await press(JOY_BUTTON_START)
	await press(JOY_BUTTON_START)
	check(not ui.paused, "Menu twice is there and back")
	await press(JOY_BUTTON_RIGHT_STICK)
	await wait(0.3)
	check(ui.kit_page.visible, "R3 shows the abilities")
	await press(JOY_BUTTON_B)
	await wait(0.3)
	check(not ui.kit_page.visible, "B puts them away")


func _playing() -> void:
	var me = Session.local
	ui.settings.aim_toggle = false
	ui._apply("aim_toggle")
	main.game.rules.time_left = 0.1
	await wait(1.0)
	check(main.game.state.phase == RoundRules.Phase.PLAY and not ui._screen_up() and Session.keyboard.enabled and ui.pad_menu.page() == null, "in play")
	Session.set_hero(me, Built.find("sunday"))
	open = _open_ground(me)
	check(open != Vector3.ZERO, "open ground to try things on (%s)" % open)
	await _home(me)

	me.look.y = -0.5
	await wait(0.2)
	await press(JOY_BUTTON_DPAD_UP)
	check(main.game.pings.live.has(me.id), "D-pad up pings in play")
	me.look.y = 0.0

	var from: Vector3 = me.global_position
	axis(JOY_AXIS_LEFT_Y, -0.15)
	await wait(0.3)
	check(Pad.walk == Vector2.ZERO and me.global_position.distance_to(from) < 0.2, "drift does not walk")
	axis(JOY_AXIS_LEFT_X, 0.6)
	axis(JOY_AXIS_LEFT_Y, -0.6)
	await frames()
	check(Pad.walk == Vector2(1, -1), "the stick walks in eight ways (%s)" % Pad.walk)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await wait(0.7)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	check(me.global_position.distance_to(from) > 2.0, "and walks (%.1f m)" % me.global_position.distance_to(from))

	await _home(me)
	var was: Vector2 = me.look
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await wait(0.3)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	await frames()
	check(wrapf(me.look.x - was.x, -PI, PI) < -0.3, "the right stick looks right (%.2f)" % wrapf(me.look.x - was.x, -PI, PI))
	ui.settings.invert_x = true
	ui.settings.invert_y = true
	ui._apply("invert_x")
	was = me.look
	axis(JOY_AXIS_RIGHT_X, 1.0)
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	await wait(0.2)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await frames()
	check(wrapf(me.look.x - was.x, -PI, PI) > 0.2 and me.look.y < was.y, "and the other way round when inverted")
	ui.settings.invert_x = false
	ui.settings.invert_y = false
	ui._apply("invert_x")

	var pad: Node = ui.pad
	var turned := func(hz: int, tilt: Vector2) -> Vector2:
		var sum := Vector2.ZERO
		pad.turning(Vector2.ZERO, 0.0)
		for i in hz:
			sum += pad.turning(tilt, 1.0 / hz)
		return sum
	for tilt: Vector2 in [Vector2(1, 0), Vector2(0.5, -0.4)]:
		var slow: Vector2 = turned.call(30, tilt)
		var quick: Vector2 = turned.call(144, tilt)
		check(slow.distance_to(quick) < 0.02 * quick.length(), "a second at %s turns the same at 30 and 144 frames (%s, %s)" % [tilt, slow, quick])
	check(pad.turning(Vector2(0.1, 0.05), 0.1) == Vector2.ZERO, "the right stick's dead zone")
	check(pad.turning(Vector2(0.5, 0), 0.1).x < pad.turning(Vector2(1, 0), 0.1).x * 0.45, "small tilts are fine aim")
	ui.settings.pad_look_x = 2.0
	var double: float = pad.turning(Vector2(0.5, 0), 0.1).x
	ui.settings.pad_look_x = 1.0
	check(is_equal_approx(double, 2.0 * pad.turning(Vector2(0.5, 0), 0.1).x), "sensitivity sideways")

	await _home(me)
	var ground: float = me.global_position.y
	button(JOY_BUTTON_A, true)
	await wait(0.2)
	button(JOY_BUTTON_A, false)
	check(me.global_position.y > ground + 0.3, "A jumps (%.2f m)" % (me.global_position.y - ground))

	await _home(me)
	me.look = Vector2(0.3, -0.1)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.36)
	await frames(2)
	var shot: Array = Session.keyboard._shot
	check(Input.is_action_pressed("fire"), "a trigger past a third is pressed")
	check(not shot.is_empty() and shot[0].is_equal_approx(Vector2(0.3, -0.1)), "and keeps the picture of that moment")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.27)
	await frames(2)
	check(Input.is_action_pressed("fire"), "eased a little, still pressed")
	await wait(0.1)
	check(me.kit.phase[Kit.WEAPON] != Kit.Phase.READY, "and the weapon is used")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.1)
	await frames(2)
	check(not Input.is_action_pressed("fire"), "let go")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)

	await wait(1.0)
	await _home(me)
	me.look = Vector2(0, -0.5) # at the ground a few metres ahead, where a bell has room
	button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await wait(0.3)
	check(me.kit.phase[Kit.TWO] == Kit.Phase.READY and me.kit.held >> Kit.TWO & 1, "RB held only aims Sunday's bell")
	button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.2)
	check(me.kit.phase[Kit.TWO] != Kit.Phase.READY, "and letting go drops it")

	Session.set_hero(me, Built.find("azza"))
	await wait(0.3)
	await _home(me)
	me.look = Vector2(0, -0.3)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(0.3)
	check(me.kit.phase[Kit.ALT] == Kit.Phase.READY and me.kit.held >> Kit.ALT & 1, "LT held only aims Azza's frost")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(0.2)
	check(me.kit.phase[Kit.ALT] != Kit.Phase.READY, "and letting go throws it")


func _open_ground(me: Node) -> Vector3:
	var space: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
	var hit := func(from: Vector3, to: Vector3) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Gun.WORLD_LAYER | MapData.ALL_BARRIERS))
	for x in range(-44, 45, 4):
		for z in range(-32, 45, 4):
			var floors: Array[float] = []
			for ahead in [0, -3, -6, -10]:
				var under: Dictionary = hit.call(Vector3(x, 30, z + ahead), Vector3(x, -10, z + ahead))
				if under and under.normal.y > 0.99 and not hit.call(under.position + Vector3(2, 0.3, 0), under.position + Vector3(-2, 0.3, 0)):
					floors.append(under.position.y)
			if floors.size() == 4 and floors.max() - floors.min() < 0.05 and floors[0] < 4.0 \
					and not hit.call(Vector3(x, floors[0] + 1.6, z), Vector3(x, floors[0] + 1.6, z - 12)):
				return Vector3(x, floors[0] + 0.1, z)
	return Vector3.ZERO


## Back to the open spot, facing north.
func _home(me: Node) -> void:
	main.game.rules.time_left = 200.0
	me.place(open, 0.0)
	me.look = Vector2.ZERO
	await wait(0.25)


func _aim_help() -> void:
	var me = Session.local
	await _home(me)
	var foe: Node = null
	for p: Node in Session.players.values():
		if p.crew != me.crew and foe == null:
			foe = p
	# the others stay at home, and the one stays put
	var hold := func(ahead: Node) -> void:
		for i in 20:
			await get_tree().physics_frame
			for p: Node in Session.players.values():
				if p == ahead:
					p.place(open + Vector3(0, 0, -10), 0.0)
				elif p != me:
					p.place(MapData.base_spawns(p.crew)[p.slot % 5], p.yaw)
			me.place(open, 0.0)
		await get_tree().process_frame
	await hold.call(foe)
	me.look = Vector2(0, -0.06)
	var on: float = ui.pad.slowing(me)
	check(is_equal_approx(on, Pad.SLOW), "on an enemy the stick is slower (%.2f)" % on)
	check(me.look == Vector2(0, -0.06), "and the view is not pulled")
	me.look = Vector2(PI / 2, 0)
	check(ui.pad.slowing(me) == 1.0, "looking elsewhere it is not")
	me.look = Vector2(0, -0.06)
	ui.settings.pad_aim_help = false
	check(ui.pad.slowing(me) == 1.0, "nor with aim help off")
	ui.settings.pad_aim_help = true
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(5, 5, 0.4)
	wall.add_child(box)
	wall.collision_layer = Gun.WORLD_LAYER
	main.add_child(wall)
	wall.global_position = open + Vector3(0, 2, -5)
	await hold.call(foe)
	me.look = Vector2(0, -0.06)
	check(ui.pad.slowing(me) == 1.0, "nor through a wall")
	wall.free()
	await hold.call(foe)
	me.look = Vector2(0, -0.06)
	foe.view.visible = false
	check(ui.pad.slowing(me) == 1.0, "nor on somebody who is not shown")
	foe.view.visible = true
	var under: int = foe.kit.under
	foe.kit.under = 30
	check(ui.pad.slowing(me) == 1.0, "nor on somebody under the ground")
	foe.kit.under = under
	var mate: Node = null
	for p: Node in Session.players.values():
		if p != me and p.crew == me.crew and mate == null:
			mate = p
	await hold.call(mate)
	me.look = Vector2(0, -0.06)
	check(ui.pad.slowing(me) == 1.0, "nor on your own crew")


func _pads() -> void:
	var me = Session.local
	await _home(me)
	var pad: Node = ui.pad
	await press(JOY_BUTTON_Y)
	check(pad.device == 5, "the first pad is the one")
	button(JOY_BUTTON_START, true, 6)
	button(JOY_BUTTON_START, false, 6)
	await frames(4)
	check(pad.device == 5 and not ui.paused, "a second one saying the same is not heard")
	await wait(0.3)
	await press(JOY_BUTTON_START, 6)
	check(pad.device == 6 and ui.paused, "until the first lies still")
	ui.set_paused(false)
	await wait(0.3)
	await press(JOY_BUTTON_Y)
	check(pad.device == 5, "and back")

	axis(JOY_AXIS_LEFT_Y, -1.0)
	button(JOY_BUTTON_A, true)
	await frames()
	pad._on_connection(5, false)
	await frames(4)
	check(ui.paused and ui._pause.visible and not Binds.on_pad, "pulled out in a match: the pause menu, and keys are named")
	check(Pad.walk == Vector2.ZERO and not Input.is_action_pressed("jump"), "and nothing stays held")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(Binds.on_pad and pad.device == 5, "plugged in again it is there")
	await press(JOY_BUTTON_B)
	check(not ui.paused, "and carries on")
	ui.settings.pad_vibration = false
	ui._apply("pad_vibration")
	check(not Feel.vibration, "vibration off is off for all")
	ui.settings.pad_vibration = true
	ui._apply("pad_vibration")


func _finish() -> void:
	var me = Session.local
	var rules: RoundRules = main.game.rules
	rules.scores = [4, 4]
	rules._end_round(me.crew, 1, "captured")
	rules.time_left = 0.1
	await wait(2.0)
	var page: Node = ui._finish
	check(page.visible and PadMenu.picked in [page.again, page.leave], "the last page, a button picked (%s)" % named(PadMenu.picked))
	await whole("after the game")
	var stats: bool = page.stats
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(page.stats != stats, "a bumper turns it")
	await whole("after the game, turned")
	await press(JOY_BUTTON_B)
	check(page.visible and PadMenu.picked == page.leave, "B goes to Leave")
	await press(JOY_BUTTON_A)
	await wait(0.8)
	check(ui._menu.visible and Session.local == null, "and A leaves")


func _yard() -> void:
	await take(ui._menu.solo_button)
	await take(ui._menu.practice_button)
	await wait(1.2)
	check(main.game.practice != null and Session.local != null, "Solo, practice")
	await press(JOY_BUTTON_LEFT_STICK)
	await wait(0.3)
	check(ui.yard_panel.open and PadMenu.picked == ui.yard_panel.hero_list, "L3 opens the panel")
	await whole("practice panel")
	await press(JOY_BUTTON_B)
	await wait(0.2)
	check(not ui.yard_panel.open, "B closes it")
	await press(JOY_BUTTON_START)
	var leave: Control = ui._goodbyes[0]
	await take(leave)
	await wait(0.8)
	check(ui._menu.visible, "Leave, from the pause menu")

	await take(ui._menu.solo_button)
	await take(ui._menu.tutorial_button)
	await wait(1.2)
	for i in 30:
		if ui.tutorial_page.ended() or main.game.practice == null:
			break
		main.game.practice.skip()
		await wait(0.15)
	await wait(0.6)
	check(ui.tutorial_page.ended() and PadMenu.picked == ui.tutorial_page.play_button, "the tutorial's last screen starts on Play (%s)" % named(PadMenu.picked))
	await whole("tutorial's end")
	await take(ui.tutorial_page.practice_button)
	await wait(1.5)
	check(main.game.practice != null and not ui.tutorial_page.visible, "and Practice goes there")
