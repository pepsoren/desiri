extends Node
## Pictures of every settings section, on the screen shapes people have, and of what the settings change
## in a match. Saved to work/night/settings/. Needs a window:
##   tools/window_m.sh 150 <log> res://tests/main/settings_shots.tscn

const MAIN := preload("res://main/main.tscn")
const Built := preload("res://heroes/list.gd")

const SHAPES := {"1080p": Vector2i(1920, 1080), "16x10": Vector2i(1920, 1200), "21x9": Vector2i(2560, 1080),
		"768p": Vector2i(1366, 768), "4k": Vector2i(3840, 2160)}
const YARD := Vector3(-62, 0.05, 0)

var main: Node3D
var screen: SubViewport
var folder := ""


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


## The viewport at this size, laid out as the game lays out a window of that size.
func _shape(shape: String) -> void:
	var size: Vector2i = SHAPES[shape]
	var scale_by := minf(size.x / 1920.0, size.y / 1080.0)
	screen.size = size
	screen.size_2d_override = Vector2i((Vector2(size) / scale_by).round())
	screen.size_2d_override_stretch = true
	await _wait(0.35)


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := screen.get_texture().get_image()
	image.save_png(folder + shot + ".png")
	print("saved %s %s" % [shot, image.get_size()])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(140.0, true).timeout.connect(func() -> void: get_tree().quit(1))
	folder = ProjectSettings.globalize_path("res://").path_join("../../night/settings/").simplify_path() + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0, true)
	screen = SubViewport.new()
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.msaa_3d = Viewport.MSAA_4X
	add_child(screen)
	Session._root.reparent(screen) # the players and their cameras go in it too
	await _shape("1080p")
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": "city", "scripted": "1", "name": "You"}
	screen.add_child(main)
	await _wait(1.0)
	await _save("menu")
	var ui = main.ui
	var o = ui.options

	# every section, every shape
	screen.disable_3d = true # the page covers it
	o.open("controls")
	for shape: String in ["1080p", "16x10", "21x9", "768p"]:
		await _shape(shape)
		for section: String in ["controls", "crosshair", "video", "sound", "interface", "match"]:
			o.show_section(section)
			await _wait(0.25)
			await _save("%s_%s" % [section, shape])

	# the awkward states
	await _shape("1080p")
	o.show_section("controls")
	await _wait(0.2)
	o._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await _save("controls_bottom")
	o.settings.set_key("reload", 0, "K:81")
	o.show_section("video")
	o.show_section("controls")
	await _wait(0.1)
	o._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await _save("controls_clash")
	o.settings.reset_keys()
	o.hero = "koshen"
	o._again()
	await _wait(0.3)
	await _save("controls_koshen")
	o.show_section("crosshair")
	o.settings.cross_per_hero = true
	o.hero = "ines"
	o._again()
	o._cross("shape", "circle")
	o._cross("color", "45f0ff")
	await _wait(1.3)
	await _save("crosshair_per_hero")
	o._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await _save("crosshair_bottom")
	o.fields["pick.color"].get_popup().popup(Rect2i(700, 300, 320, 420))
	await _wait(0.4)
	await _save("crosshair_picker")
	o.fields["pick.color"].get_popup().hide()
	o.settings.reset("crosshair")
	o.show_section("video")
	o.fields.shadows.show_popup()
	await _wait(0.3)
	await _save("video_dropdown")
	o.close()
	screen.disable_3d = false

	# in a match
	main.game.bot_count = 9
	ui.port = 8708
	ui.play(8708)
	await _wait(1.5)
	await _save("pick")
	for who: String in ["koshen", "merjensy"]:
		ui._vote.look(Built.find(who))
		await _wait(0.5)
		await _save("pick_%s" % who)
	main.game.rules.time_left = 0.05
	await _wait(1.5)
	var me: Node = Session.local
	Session.set_hero(me, Built.find("sunday"))
	await _wait(0.5)
	me.place(YARD, -PI / 2.0)
	me.look = Vector2(-PI / 2.0, -0.03)
	o.settings.show_fps = true
	ui._apply("show_fps")
	await _wait(1.0)
	var foe: Node = Session.players.values().filter(func(p: Node) -> bool: return p.crew != me.crew)[0]
	foe.place(YARD + Vector3(7, 0, 0.6), PI / 2.0)
	await _wait(0.15)
	get_tree().paused = true # the foe stays where it is for the pictures
	me.hit_landed.emit(foe.id, 55)
	await _wait(0.12)
	await _save("match_hud_1080p")
	for view: float in [80.0, 103.0, 110.0]:
		o.settings.view = view
		ui.apply.apply("view")
		await _wait(0.3)
		await _save("match_view_%d" % view)
	o.settings.view = 103.0
	ui.apply.apply("view")
	o.settings.hud_size = 1.3
	o.settings.minimap_size = 1.3
	ui._apply("hud_size")
	for shape: String in ["768p", "21x9"]:
		await _shape(shape)
		await _save("match_big_hud_%s" % shape)
	o.settings.hud_size = 0.8
	o.settings.minimap_size = 0.7
	o.settings.colours = "deuteranopia"
	o.settings.enemy = 1
	ui._apply("hud_size")
	ui._apply("colours")
	ui._apply("enemy")
	await _shape("1080p")
	await _save("match_small_hud_deuteranopia")
	get_tree().paused = false
	ui.set_paused(true)
	await _wait(0.4)
	await _save("pause")
	o.open("interface")
	await _wait(0.4)
	await _save("pause_settings")
	Session.leave()
	await _wait(0.5)

	# 4K last, and lean: it is a lot of video memory
	screen.msaa_3d = Viewport.MSAA_DISABLED
	screen.disable_3d = true
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	await _shape("4k")
	for section: String in ["controls", "crosshair"]:
		o.open(section)
		await _wait(0.4)
		await _save("%s_4k" % section)
	get_tree().quit()
