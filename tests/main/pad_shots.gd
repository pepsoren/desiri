extends "res://tests/main/pad_test.gd"
## Pictures of the pages as a pad sees them: the frame, the pad's names, both makers' signs. Walks there with the
## test's own fake pad. Saved to work/night/pad/. Needs a window:
##   bash tests/motion/window.sh 120 <log> --resolution 1600x900 res://tests/main/pad_shots.tscn

var folder := ""


func _save(shot: String) -> void:
	await wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder + shot + ".png")
	print("saved ", shot, " on ", named(PadMenu.picked))


## Xbox's names or PlayStation's, as if the other maker's pad had been picked up.
func _maker(playstation: bool) -> void:
	ui.settings.pad_signs = "playstation" if playstation or "--ps" in OS.get_cmdline_user_args() else "xbox"
	ui.pad.name_again()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(110).timeout.connect(func() -> void: get_tree().quit(1))
	folder = ProjectSettings.globalize_path("res://").path_join("../../night/pad/").simplify_path() + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": "city", "name": "You"}
	add_child(main)
	ui = main.ui
	ui.settings.keep = false
	ui.settings.reset("controls")
	if "--ps" in OS.get_cmdline_user_args(): # every page with PlayStation's signs, in a folder of their own
		folder += "ps/"
		DirAccess.make_dir_recursive_absolute(folder)
	_maker(false)
	ui.capture_mouse = false
	ui.settings.vsync = "off" # a window on a hidden workspace would otherwise hardly draw
	ui.settings.fps_cap = 60
	ui._apply("vsync")
	ui.port = 8862
	await wait(2.0)
	await press(JOY_BUTTON_DPAD_DOWN)
	await _save("menu")
	await take(ui._menu.games_button)
	await wait(0.8)
	await _save("menu_games")
	await press(JOY_BUTTON_B)
	await take(ui._menu._settings)
	await go(ui.options.fields.pad_aim_help)
	await _save("settings_pad")
	await go(ui.options.keys["jump:0"])
	await _save("settings_buttons")
	await go(ui.options.keys["ability_1:0"])
	_maker(true) # the rows are built anew: the frame finds its place again
	await _save("settings_buttons_ps")
	_maker(false)
	await press(JOY_BUTTON_B)
	await take(ui._menu.heroes_button)
	await wait(1.0)
	await go(ui.heroes_page.cards[1])
	await _save("heroes")
	await press(JOY_BUTTON_B)

	await take(ui._menu.solo_button)
	await take(ui._menu.bots_button)
	await wait(4.0)
	await go(ui._vote.doors[0])
	await _save("pick")
	await press(JOY_BUTTON_A)
	await wait(0.4)
	await press(JOY_BUTTON_A)
	await wait(0.8)
	main.game.rules.time_left = 60.0
	await _save("routes")
	_maker(true)
	await _save("routes_ps")
	_maker(false)
	await press(JOY_BUTTON_DPAD_UP)
	await wait(0.5)
	await _save("base")
	await press(JOY_BUTTON_DPAD_DOWN)
	await wait(0.4)
	await go(ui.shop.tiles[1][0])
	await _save("shop")
	_maker(true)
	await _save("shop_ps")
	_maker(false)
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(0.4)
	await go(ui.shop.cards[1])
	await _save("cards")
	await press(JOY_BUTTON_B)
	main.game.rules.time_left = 0.1
	await wait(1.5)
	await _save("hud")
	_maker(true)
	await _save("hud_ps")
	_maker(false)
	await press(JOY_BUTTON_START)
	await _save("pause")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_RIGHT_STICK)
	await wait(0.5)
	await _save("abilities")
	await press(JOY_BUTTON_B)
	var rules: RoundRules = main.game.rules
	rules.scores = [4, 4]
	rules._end_round(Session.local.crew, 1, "captured")
	rules.time_left = 0.1
	await wait(4.0)
	await _save("end")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_A)
	await wait(1.0)
	await take(ui._menu.solo_button)
	await take(ui._menu.tutorial_button)
	await wait(4.0)
	await _save("tutorial")
	await press(JOY_BUTTON_START)
	var words := {}
	for b: Node in ui._pause.get_children():
		words[b.get("word")] = b
	await take(words.leave)
	await wait(1.0)
	await take(ui._menu.solo_button)
	await take(ui._menu.practice_button)
	await wait(3.0)
	await press(JOY_BUTTON_LEFT_STICK)
	await _save("practice_panel")
	Session.leave()
	get_tree().quit(1 if failed else 0)
