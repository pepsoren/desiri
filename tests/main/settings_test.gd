extends Node
## The settings: kept between runs, safe from a bad file, the keys and the crosshair, and that every option
## does what it says, in a real match on a machine without a screen.

const MAIN := preload("res://main/main.tscn")
const Settings := preload("res://ui/settings.gd")
const Binds := preload("res://player/binds.gd")
const Crosshair := preload("res://ui/crosshair.gd")
const Feel := preload("res://ui/feel.gd")
const Apply := preload("res://ui/apply.gd")
const Built := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Look := preload("res://ui/look.gd")
const Vfx := preload("res://vfx/vfx.gd")

const PATH := "user://settings_test.cfg"

var main: Node3D
var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func made() -> Settings:
	var s := Settings.new()
	s.path = PATH
	return s


func write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func press(written: String, pressed: bool) -> void:
	var e := Binds.event(written)
	e.pressed = pressed
	if e is InputEventMouseButton:
		e.position = Vector2(get_viewport().get_visible_rect().size / 2.0)
		e.global_position = e.position
		e.button_mask = (1 << (e.button_index - 1)) if pressed and e.button_index <= 3 else 0
	else:
		e.keycode = e.physical_keycode
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(written: String) -> void:
	press(written, true)
	await ticks(2)
	press(written, false)
	await ticks(2)


func move_mouse(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by * 7.0 # what the window's scale would make of it: must not be used
	e.screen_relative = by
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(100).timeout.connect(func() -> void: get_tree().quit(1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	_files()
	_keys()
	_codes()
	await _game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".broken"))
	print("settings: %s" % ("all passed" if not failed else "%d failed" % failed))
	get_tree().quit(1 if failed else 0)


# ---- the file

func _files() -> void:
	var a := made()
	a.load_file()
	check(a.sensitivity == 1.0 and a.window == "windowed" and a.view == 110.0 and a.vsync == "on" and not a.show_fps, "no file: the defaults")
	var changed := {"name": "Vex", "address": "10.0.0.2", "sensitivity": 2.35, "aim_sensitivity": 0.5, "invert_y": true, "invert_x": true,
			"aim_toggle": true, "raw_mouse": false, "cross_per_hero": true, "hit_volume": 0.25, "preset": "custom", "window": "fullscreen",
			"screen": 1, "render_scale": 0.65, "upscaler": "fsr2", "fps_cap": 144, "vsync": "adaptive", "shadows": "off", "effects": "low",
			"aa": "taa", "view": 87.0, "brightness": 1.2, "show_fps": true, "volume": 0.3, "effects_volume": 0.4, "interface_volume": 0.5, "announcer_volume": 0.6, "voices_volume": 0.65, "music_volume": 0.45, "captions": true, "ears": "speakers",
			"device": "Some speakers", "mute_unfocused": false, "hud_size": 1.2, "minimap_size": 0.8, "enemy": 2, "colours": "tritanopia",
			"damage_numbers": false, "health_bars": false, "shake": 0.2, "reduce_flashes": true, "bots": "hard", "map": "city", "tutorial_done": true, "hero": "bali", "tracks_heard": "one,two",
			"pad_look_x": 1.5, "pad_look_y": 0.6, "pad_deadzone": 0.22, "pad_aim_help": false, "pad_vibration": false, "pad_signs": "playstation"}
	for key: String in changed:
		a.set(key, changed[key])
	a.set_key("jump", 1, "M:4")
	a.set_key("ability_1", 0, "K:84", "sunday")
	a.set_key("jump", 1, "J:1", "", true)
	a.set_key("ability_1", 0, "A:5:1", "sunday", true)
	a.set_crosshair("ines", "shape", "circle")
	a.set_crosshair("ines", "color", "ffb02e")
	a.save()
	var b := made()
	b.load_file()
	var wrong := changed.keys().filter(func(k: String) -> bool: return b.get(k) != changed[k] and not (b.get(k) is float and is_equal_approx(b.get(k), changed[k])))
	check(wrong.is_empty(), "every option is saved and read back (%s)" % [wrong])
	check(b.keys_of("jump") == ["K:32", "M:4"] and b.keys_of("ability_1", "sunday") == ["K:84", ""] and b.keys_of("ability_1", "ines") == ["M:2", ""], "keys, for all and for one hero")
	check(b.keys_of("jump", "", true) == ["J:0", "J:1"] and b.keys_of("ability_1", "sunday", true) == ["A:5:1", ""] and b.keys_of("ability_1", "ines", true) == ["A:4:1", ""], "pad buttons the same way")
	check(b.crosshair_of("ines").shape == "circle" and b.crosshair_of("ines").color == "ffb02e" and b.crosshair_of("morra").shape == "crossdot", "crosshairs per hero")
	var covered := changed.keys() + ["binds", "hero_binds", "pad_binds", "pad_hero_binds", "crosshair", "hero_crosshairs"]
	var missing := []
	for section: String in Settings.SECTIONS:
		missing.append_array(Settings.SECTIONS[section].filter(func(k: String) -> bool: return not k in covered))
	check(missing.is_empty(), "the test covers every option (%s)" % [missing])

	for section: String in Settings.SECTIONS:
		b.reset(section)
	var usual := made()
	var kept: Array = Settings.SECTIONS.values().reduce(func(all: Array, s: Array) -> Array: return all + s, []).filter(func(k: String) -> bool: return b.get(k) != usual.get(k))
	check(kept.is_empty(), "resetting every section gives the defaults (%s)" % [kept])
	var c := made()
	c.load_file()
	c.reset("video")
	check(c.window == "windowed" and c.view == 110.0 and c.sensitivity == 2.35 and c.volume == 0.3, "resetting one section leaves the others")

	write("[video]\nwindow=\"sideways\"\nview=500\nrender_scale=\"big\"\nfps_cap=-4\nshow_fps=7\nshadows=3\nbrightness=nan\n"
			+ "[controls]\nsensitivity=1.5\nbinds={\"jump\": [\"M:99\", \"K:74\"], \"no_such\": [\"K:1\"], \"reload\": 5, \"pause\": [\"K:80\", \"K:81\"]}\nhero_binds=[1, 2]\n"
			+ "[crosshair]\ncrosshair={\"shape\": \"star\", \"length\": 1000, \"color\": \"zzzzzz\", \"gap\": \"a\", \"dot\": 8}\nhero_crosshairs={\"nobody\": {}}\n"
			+ "[player]\nname=\"   \"\n[interface]\nenemy=9\n")
	var d := made()
	d.load_file()
	check(d.window == "windowed" and d.view == 110.0 and d.render_scale == 1.0 and d.fps_cap == 0 and not d.show_fps and d.shadows == "high" and d.brightness == 1.0,
			"wrong values are fitted or left at the default")
	check(d.sensitivity == 1.5 and d.enemy == 3 and d.name == "Player", "right ones beside them are kept")
	check(d.keys_of("jump") == ["", "K:74"] and d.keys_of("reload") == ["K:82", ""] and d.keys_of("pause") == ["K:%d" % KEY_ESCAPE, "K:81"], "bad keys are dropped, Esc stays the menu")
	check(d.crosshair.shape == "crossdot" and d.crosshair.length == 40.0 and d.crosshair.color == "ffffff" and d.crosshair.gap == 9.0 and d.crosshair.dot == 8.0
			and d.hero_crosshairs.is_empty(), "a damaged crosshair is mended")

	write("[controls]\npad_look_x=99\npad_look_y=\"fast\"\npad_deadzone=nan\npad_aim_help=3\npad_vibration=\"no\"\n"
			+ "pad_binds={\"jump\": [\"J:999\", \"A:5:1\"], \"reload\": [\"K:74\", \"A:3:1\"], \"fire\": [\"A:4:-1\", \"J:x\"], \"pause\": [\"J:1\", \"J:2\"], \"no_such\": [\"J:1\"]}\n"
			+ "pad_hero_binds=7\n")
	var p := made()
	p.load_file()
	check(p.pad_look_x == 3.0 and p.pad_look_y == 1.0 and p.pad_deadzone == 0.15 and p.pad_aim_help and p.pad_vibration and p.pad_hero_binds.is_empty(),
			"wrong pad values are fitted or left at the default")
	check(p.keys_of("jump", "", true) == ["", "A:5:1"] and p.keys_of("reload", "", true) == ["", ""] and p.keys_of("fire", "", true) == ["", ""]
			and p.keys_of("pause", "", true) == ["J:6", "J:2"] and p.keys_of("jump") == ["K:32", ""], "bad pad buttons are dropped, Menu stays the menu")

	write("[video\nthis is not a settings file {{{\n")
	var e := made()
	e.load_file()
	check(e.sensitivity == 1.0 and e.window == "windowed" and FileAccess.file_exists(PATH + ".broken"), "a broken file gives the defaults and is set aside")

	write("[player]\nname=\"Old\"\naddress=\"1.2.3.4\"\nsensitivity=1.7\nfov=80.0\nvolume=0.45\nfullscreen=true\nenemy=1\n")
	var f := made()
	f.load_file()
	check(f.name == "Old" and f.address == "1.2.3.4" and is_equal_approx(f.sensitivity, 1.7) and is_equal_approx(f.volume, 0.45) and f.enemy == 1
			and f.window == "borderless" and f.view == 110.0, "the first settings file is taken over")
	var g := made()
	g.keep = false
	g.name = "Run"
	g.save()
	g.load_file()
	check(g.name == "Run" and FileAccess.get_file_as_string(PATH).contains("Old"), "a scripted run neither reads nor writes")


# ---- keys

## What of the keyboard and mouse the input map has for an action: the pad's buttons are in it too.
func keyed(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey or e is InputEventMouseButton)


func _keys() -> void:
	var s := made()
	s.use_binds()
	Binds.apply()
	check(keyed("ability_1").size() == 1 and Binds.label("ability_1") == "RMB" and Binds.label("ultimate") == "E"
			and Binds.label("ability_3") == "F" and Binds.key("merjensy", Kit.ONE) == "Q" and Binds.key("merjensy", Kit.TWO) == "RMB", "the usual keys")
	var plain := s.clashes("jump") + s.clashes("ability_1") + s.clashes("vote_1") + s.clashes("reload")
	check(plain.is_empty(), "no clashes as it comes (%s)" % [plain])
	check(s.keys_of("ping") == ["M:3", ""] and s.keys_of("ping", "", true) == ["J:11", ""] and s.keys_of("vote_1", "", true)[0] == "J:11"
			and Binds.label("ping") == "MMB", "ping: the middle button, and on the pad the first way's D-pad up")
	check(s.clashes("ping").is_empty() and s.clashes("ping", "", true).is_empty() and s.clashes("vote_1", "", true).is_empty(), "which is not told as a clash")
	s.set_key("reload", 0, "K:81") # Q
	check(s.clashes("reload") == ["ability_2"] and s.clashes("ability_2") == ["reload"], "two actions on one key are told")
	s.set_key("reload", 0, "K:49") # 1, the Canal vote: never at the same time
	check(s.clashes("reload").is_empty(), "a vote key and a playing key do not clash")
	s.set_key("scoreboard", 0, "K:49")
	check("vote_1" in s.clashes("scoreboard"), "the scoreboard, held during the vote, does")
	s.reset_keys()
	s.set_key("ability_1", 0, "K:70") # F
	check(s.clashes("ability_1", "koshen") == ["ability_3"] and s.clashes("ability_1", "sunday").is_empty(), "a clash counts for the heroes it concerns")
	s.reset_keys()
	s.set_key("ultimate", 0, "M:%d" % MOUSE_BUTTON_XBUTTON1, "sunday")
	check(Binds.label("ultimate", "sunday") == "M4" and Binds.label("ultimate", "ines") == "E" and Binds.label("ultimate") == "E", "a key for one hero only")
	Binds.apply("sunday")
	check(InputMap.action_get_events("ultimate")[0] is InputEventMouseButton, "and it is the one that works for them")
	Binds.apply("ines")
	check(InputMap.action_get_events("ultimate")[0] is InputEventKey, "while another hero has everyone's")
	s.set_key("ultimate", 1, "K:90")
	s.set_key("ultimate", 0, "K:90")
	check(s.keys_of("ultimate") == ["K:90", ""], "one key is not put in both places of an action")
	s.set_key("jump", 0, "")
	s.set_key("jump", 1, "M:%d" % MOUSE_BUTTON_WHEEL_DOWN)
	Binds.apply()
	check(keyed("jump").size() == 1 and Binds.label("jump") == "WHEEL DN", "the wheel can be bound, a place left empty")
	s.reset_keys()
	Binds.apply()
	check(Binds.label("jump") == "SPACE" and Binds.label("ultimate", "sunday") == "E", "reset brings every key back")


# ---- crosshair codes

func _codes() -> void:
	var c := {"shape": "t", "length": 17.5, "thickness": 4.0, "gap": 0.0, "dot": 2.0, "outline": false, "outline_strength": 0.4,
			"color": "ffb02e", "opacity": 0.65, "react": false, "hit": true, "hit_size": 22.0, "hit_color": "45f0ff"}
	var code := Crosshair.encode(c)
	check(code.begins_with("DX1-") and code.length() <= 30 and Crosshair.decode(" " + code + "\n") == c, "a code holds the whole crosshair (%s)" % code)
	var bad := ["", "hello", "DX1-", "DX1-!!!!", code.substr(0, code.length() - 3), code.replace(code[7], "A" if code[7] != "A" else "B"), "DX1-" + "A".repeat(400)]
	check(bad.all(func(t: String) -> bool: return Crosshair.decode(t).is_empty()), "anything else is not taken")


# ---- in a match

func _game() -> void:
	main = MAIN.instantiate()
	main.options = {"map": "city", "name": "Tester", "no-pick": "1"}
	add_child(main)
	var ui = main.ui
	var s: Settings = ui.settings
	s.path = PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	await ticks(10)
	var root := get_tree().root
	main.game.bot_count = 1
	ui.port = 8704
	ui.play(8704)
	await ticks(20)
	main.game.rules.time_left = 0.05
	await ticks(30)
	var me: Node = Session.local
	me.place(Vector3(-62, 0.05, 0), 0.0) # open floor
	await ticks(20)
	ui.options.open("video")
	ui.set_paused(false)

	# video
	var o = ui.options
	var set := func(key: String, value: Variant) -> void:
		o._store(key, value)
	set.call("render_scale", 0.7)
	set.call("upscaler", "fsr1")
	check(is_equal_approx(root.scaling_3d_scale, 0.7) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR, "resolution scale and FSR 1 reach the renderer")
	set.call("upscaler", "fsr2")
	set.call("aa", "msaa4")
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and root.msaa_3d == Viewport.MSAA_DISABLED and not root.use_taa, "FSR 2 smooths alone")
	set.call("upscaler", "bilinear")
	check(root.msaa_3d == Viewport.MSAA_4X, "and MSAA comes back without it")
	for row: Array in [["off", Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED, false], ["fxaa", Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, false],
			["smaa", Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_SMAA, false], ["msaa2", Viewport.MSAA_2X, Viewport.SCREEN_SPACE_AA_DISABLED, false],
			["taa", Viewport.MSAA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED, true]]:
		set.call("aa", row[0])
		check(root.msaa_3d == row[1] and root.screen_space_aa == row[2] and root.use_taa == row[3], "anti-aliasing %s" % row[0])
	var lights := root.find_children("*", "Light3D", true, false)
	var casting := lights.filter(func(l: Light3D) -> bool: return l.shadow_enabled).size()
	set.call("shadows", "off")
	check(casting > 0 and lights.all(func(l: Light3D) -> bool: return not l.shadow_enabled), "shadows off: none of %d lights casts one" % lights.size())
	var sun: DirectionalLight3D = main.map.get_node("Sun")
	set.call("shadows", "low")
	check(sun.shadow_enabled and sun.directional_shadow_max_distance == 40.0 and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "low shadows reach less far")
	set.call("shadows", "high")
	check(lights.filter(func(l: Light3D) -> bool: return l.shadow_enabled).size() == casting and sun.directional_shadow_max_distance == 70.0, "high is how the map was made")
	var late := OmniLight3D.new()
	late.shadow_enabled = true
	set.call("shadows", "off")
	main.add_child(late)
	await ticks(2)
	check(not late.shadow_enabled, "a light made later follows too")
	late.queue_free()
	set.call("shadows", "high")
	# a machine without a screen builds the grey map: give it the environment a window gets, glow and all
	var holder: WorldEnvironment = main.map.get_node("Environment")
	var env: Environment = load("res://desiri_look/look.gd").environment()
	holder.environment = env
	set.call("effects", "low")
	check(not env.glow_enabled and Vfx.some(20) == 7, "low effects: no glow, a third of the pieces")
	set.call("effects", "medium")
	check(env.glow_enabled and env.get_glow_level(1) > 0.0 and env.get_glow_level(2) == 0.0 and env.get_glow_level(3) == 0.0 and Vfx.some(20) == 14, "medium: the close glow only")
	set.call("effects", "high")
	check(env.glow_enabled and env.get_glow_level(2) > 0.0 and env.get_glow_level(3) > 0.0 and Vfx.some(20) == 20, "high: all of it")
	set.call("brightness", 1.25)
	check(env.adjustment_enabled and is_equal_approx(env.adjustment_brightness, 1.25), "brightness")
	o._store("preset", "custom")
	o.settings.use_preset("low")
	for key: String in ["shadows", "effects", "aa", "render_scale", "upscaler"]:
		o.changed.emit(key)
	check(s.preset == "low" and root.scaling_3d_scale == 0.75 and root.msaa_3d == Viewport.MSAA_DISABLED and not env.glow_enabled and sun.directional_shadow_max_distance == 40.0, "the low preset sets everything of its own")
	set.call("aa", "msaa2")
	check(s.preset == "custom", "a change by hand makes it custom")
	o.settings.use_preset("high")
	for key: String in ["shadows", "effects", "aa", "render_scale", "upscaler"]:
		o.changed.emit(key)
	set.call("view", 90.0)
	var vertical: float = Apply.vertical(90.0)
	check(is_equal_approx(me.camera.fov, vertical) and absf(vertical - 58.72) < 0.1, "a sideways view field of 90 is %.1f upright" % me.camera.fov)
	var squeeze: float = tan(deg_to_rad(vertical / 2.0)) / tan(deg_to_rad(40.0))
	check(is_equal_approx(me.head.scale.x, squeeze) and is_equal_approx(me.head.scale.y, squeeze) and me.head.scale.z == 1.0
			and me.camera.get_camera_transform().basis.get_scale().is_equal_approx(Vector3.ONE), "the hands are squeezed with it, the camera is not")
	set.call("view", 110.0)
	set.call("fps_cap", 90)
	check(Engine.max_fps == 90, "frame limit")
	set.call("fps_cap", 0)
	check(Engine.max_fps == 0, "or none")
	check(Apply.frame_plan("on", 240, false) == ["on", 240] and Apply.frame_plan("adaptive", 0, false) == ["adaptive", 0], "V-sync holds while the window is looked at, hosting or not")
	check(Apply.frame_plan("on", 240, true) == ["off", 60] and Apply.frame_plan("on", 0, true) == ["off", 60] and Apply.frame_plan("on", 30, true) == ["off", 30]
			and Apply.frame_plan("off", 240, true) == ["off", 240], "looked away from: V-sync off, held to 60")
	ui.apply.set_process(false) # it would see that this run has no window at all, and put it back
	ui.apply._set_away(true)
	var at: int = main.game.now
	await get_tree().create_timer(1.0).timeout
	check(Engine.max_fps == 60 and main.game.now - at >= 55, "a host looked away from goes on at 60 ticks (%d in a second)" % (main.game.now - at))
	ui.apply._set_away(false)
	ui.apply.set_process(true)
	set.call("vsync", "off")
	set.call("fps_cap", 240)

	# sound
	var master := AudioServer.get_bus_index("Master")
	var effects := AudioServer.get_bus_index("Effects")
	var voices := AudioServer.get_bus_index("Interface")
	set.call("volume", 0.5)
	set.call("effects_volume", 0.25)
	set.call("interface_volume", 0.0)
	check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(0.5)) and is_equal_approx(AudioServer.get_bus_volume_db(effects), linear_to_db(0.25))
			and AudioServer.is_bus_mute(voices) and not AudioServer.is_bus_mute(effects), "the three volumes, each its own bus")
	set.call("interface_volume", 1.0)
	set.call("device", "No such speakers")
	check(AudioServer.output_device == "Default", "an output that is gone falls back to the default")
	set.call("mute_unfocused", true)
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var quiet := AudioServer.is_bus_mute(master)
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(quiet and not AudioServer.is_bus_mute(master), "silent in the background, and back")
	set.call("mute_unfocused", false)
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not AudioServer.is_bus_mute(master), "unless that is off")
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)

	# interface
	set.call("hud_size", 1.2)
	set.call("minimap_size", 0.8)
	check(is_equal_approx(ui.hud.map.scale.x, 0.96) and is_equal_approx(ui.hud.map.position.x, 32 * 1.2), "HUD and map size")
	set.call("enemy", 2)
	check(Look.foe == Look.FOES[2][1], "enemy colour")
	set.call("colours", "deuteranopia")
	check(ui.apply._filter.visible and ui.apply._filter_paint.get_shader_parameter("kind") == 1, "colour vision puts its filter on")
	set.call("colours", "standard")
	check(not ui.apply._filter.visible, "and standard takes it off")
	set.call("shake", 0.0)
	set.call("reduce_flashes", true)
	check(Feel.shake == 0.0 and Feel.calm, "shake and flashes are passed on")
	set.call("name", "Zed")
	check(main.game.my_name == "Zed" and ui._menu.name_field.text == "Zed", "the name shown")
	var fake := FakeGame.new()
	ui.apply.game = fake
	set.call("bots", "hard")
	check(fake.bot_level == "hard", "bot difficulty goes to the game's bot_level")
	set.call("map", "city")
	check(fake.map_wanted == "city", "and the map to its map_wanted")
	ui.apply.game = main.game
	fake.free()
	var foe: Node = Session.players.values().filter(func(p: Node) -> bool: return p != me)[0]
	me.hit_landed.emit(foe.id, 40)
	me.hit_landed.emit(foe.id, 30)
	check(ui.hud.numbers._numbers.size() == 1 and ui.hud.numbers._numbers[0].amount == 70, "damage numbers add up")
	set.call("damage_numbers", false)
	me.hit_landed.emit(foe.id, 40)
	check(ui.hud.numbers._numbers.is_empty(), "and can be off")
	set.call("show_fps", true)
	await get_tree().create_timer(0.3).timeout
	check(ui.hud._frames.size() > 5, "the frame counter counts")
	o.close()
	await ticks(5)

	# controls, in play
	var keyboard = Session.keyboard
	keyboard.look_always = true
	set.call("sensitivity", 2.0)
	me.look = Vector2.ZERO
	move_mouse(Vector2(100, 50))
	check(me.look.is_equal_approx(Vector2(-100, -50) * 0.0044), "sensitivity, by the mouse's own counts (%s)" % me.look)
	set.call("invert_y", true)
	set.call("invert_x", true)
	me.look = Vector2.ZERO
	move_mouse(Vector2(100, 50))
	check(me.look.is_equal_approx(Vector2(100, 50) * 0.0044), "inverted")
	set.call("invert_y", false)
	set.call("invert_x", false)
	set.call("raw_mouse", true)
	check(not Input.use_accumulated_input, "raw mouse: reports are not summed")
	set.call("raw_mouse", false)
	check(Input.use_accumulated_input, "or are")

	Session.set_hero(me, Built.find("sunday"))
	await ticks(5)
	set.call("aim_sensitivity", 0.5)
	me.look = Vector2(0, -0.5)
	press("K:81", true) # Drop, held
	await ticks(5)
	me.look = Vector2(0, -0.5)
	move_mouse(Vector2(100, 0))
	check(is_equal_approx(me.look.x, -100 * 0.0044 * 0.5), "while aiming, the aiming sensitivity")
	press("K:81", false)
	await ticks(10)
	check(me.kit.phase[Kit.TWO] != Kit.Phase.READY, "hold: letting go throws the bell")
	me.kit.reset()
	Session.things.clear(-1, main.game.now)
	set.call("aim_toggle", true)
	await ticks(20)
	me.look = Vector2(0, -0.5)
	await tap("K:81")
	await ticks(10)
	check(me.kit.held >> Kit.TWO & 1 == 1 and me.kit.phase[Kit.TWO] == Kit.Phase.READY, "toggle: one press aims and stays aimed")
	await tap("K:81")
	await ticks(10)
	check(me.kit.held >> Kit.TWO & 1 == 0 and me.kit.phase[Kit.TWO] != Kit.Phase.READY, "the next throws")
	set.call("aim_toggle", false)
	me.kit.reset()
	Session.things.clear(-1, main.game.now)
	await ticks(20)

	# rebinding on the page with real presses
	ui.set_paused(true)
	o.open("controls")
	await ticks(3)
	o.wait_for("ability_1", 0)
	check(o.waiting() and o.keys["ability_1:0"].text == "press", "a place waits for its key")
	await tap("K:%d" % KEY_ESCAPE)
	check(not o.waiting() and o.visible and s.keys_of("ability_1") == ["M:2", ""], "Esc keeps the old one, and the page stays")
	o.wait_for("ability_1", 0)
	await tap("K:84") # T
	check(s.keys_of("ability_1") == ["K:84", ""] and o.keys["ability_1:0"].text == "T", "a key is taken")
	o.wait_for("ability_2", 1)
	await tap("M:4")
	check(s.keys_of("ability_2") == ["K:81", "M:4"], "a second one, from the mouse")
	o.wait_for("ultimate", 0)
	await tap("M:%d" % MOUSE_BUTTON_WHEEL_UP)
	check(s.keys_of("ultimate")[0] == "M:%d" % MOUSE_BUTTON_WHEEL_UP, "the wheel")
	o.wait_for("reload", 0)
	await tap("K:84")
	check(o.fields.has("clash:reload") and o.fields.has("clash:ability_1"), "and the page shows the clash")
	o.clears["reload:0"].pressed.emit()
	await ticks(2)
	check(s.keys_of("reload") == ["", ""] and not o.fields.has("clash:ability_1"), "x empties a place")
	o.close()
	ui.set_paused(false)
	await ticks(5)
	me.kit.reset()
	await ticks(5)
	await tap("K:84")
	check(me.kit.phase[Kit.ONE] != Kit.Phase.READY, "the new key works in play")
	check(Binds.key("sunday", Kit.ONE) == "T", "and the HUD names it")
	me.kit.reset()
	me.kit.charge = me.hero.charge
	await ticks(20)
	await tap("M:%d" % MOUSE_BUTTON_WHEEL_UP)
	check(me.kit.phase[Kit.ULTIMATE] != Kit.Phase.READY, "an ultimate on the wheel goes off with one step")

	var again := made()
	again.load_file()
	check(again.keys_of("ability_1") == ["K:84", ""] and again.sensitivity == 2.0 and again.view == 110.0, "all of it was saved as it was set")
	o.open("controls")
	o.reset_button.pressed.emit()
	check(s.sensitivity == 2.0 and o.reset_button.text == "Sure?", "Reset asks first")
	o.reset_button.pressed.emit()
	check(o.reset_button.text == "Reset" and s.keys_of("ability_1") == ["M:2", ""] and s.sensitivity == 1.0 and s.view == 110.0, "Reset on the controls page resets the controls")
	o.show_section("sound")
	var link: Button = o._rows.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Credits")[0]
	link.pressed.emit()
	var words := " ".join(o._rows.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check(["juskiddink", "arakedikian", "180004", "380474", "by/4.0", "by/3.0"].all(func(w: String) -> bool: return w in words) and not o.reset_button.visible, "Credits under Sound names those whose licence asks for it")
	o.show_section("controls")
	check(o.reset_button.visible, "and Reset is back on the next page")
	o.close()
	Session.leave()
	await ticks(5)


class FakeGame extends Node:
	var bot_level := ""
	var map_wanted := ""
