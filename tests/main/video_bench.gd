extends Node
## What each video option costs. A match against nine bots is frozen on one view and every option is put
## on by itself, over the high preset, and timed. Needs a window:
##   tools/window_m.sh 120 <log> res://tests/main/video_bench.tscn [-- --picture]
## --picture instead saves the game picture behind the crosshair preview (ui/art/preview.webp).

const MAIN := preload("res://main/main.tscn")
const YARD := Vector3(-62, 0.05, 0)

var main: Node3D


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": "city", "scripted": "1", "name": "Bench"}
	add_child(main)
	var ui = main.ui
	await _wait(0.5)
	main.game.bot_count = 9
	ui.play(8706)
	await _wait(1.0)
	main.game.rules.time_left = 0.05
	await _wait(1.0)
	var me: Node = Session.local
	me.place(YARD, -PI / 2.0)
	me.look = Vector2(-PI / 2.0, -0.05)
	await _wait(2.5)
	ui.apply.apply("vsync")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if "--picture" in OS.get_cmdline_user_args():
		await _picture(ui)
	else:
		await _bench(ui)
	Session.leave()
	get_tree().quit()


func _picture(ui: Node) -> void:
	ui.visible = false
	var me: Node = Session.local
	# out on the street, the cart where a crosshair would be
	me.place(Vector3(0, 0.6, 12), 0.0)
	me.look = Vector2(0.0, 0.02)
	await _wait(0.5)
	get_tree().paused = true
	for held: Node in me.head.get_children() + me.camera.get_children():
		if held is Node3D and held != me.camera:
			held.visible = false # no hands behind the crosshair
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	# the middle of the screen, in the shape of the preview's three panes
	var want := Vector2i(mini(image.get_width(), 960), mini(image.get_height(), 454))
	var middle := image.get_region(Rect2i((image.get_size() - want) / 2, want))
	middle.save_webp("res://ui/art/preview.webp", true, 0.86)
	print("picture %s from %s" % [middle.get_size(), image.get_size()])


func _bench(ui: Node) -> void:
	var settings = ui.settings
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	get_tree().paused = true # the same picture for every row
	ui.visible = false
	print("window %s, %s" % [get_window().size, RenderingServer.get_video_adapter_name()])
	var rows := [["high (as it comes)", {}]]
	for level: String in ["medium", "low", "off"]:
		rows.append(["shadows " + level, {"shadows": level}])
	for level: String in ["medium", "low"]:
		rows.append(["effects " + level, {"effects": level}])
	for kind: String in ["off", "fxaa", "smaa", "msaa2", "taa"]:
		rows.append(["anti-aliasing " + kind, {"aa": kind}])
	rows.append(["scale 0.75 bilinear", {"render_scale": 0.75}])
	rows.append(["scale 0.75 FSR 1", {"render_scale": 0.75, "upscaler": "fsr1"}])
	rows.append(["scale 0.67 FSR 2", {"render_scale": 0.67, "upscaler": "fsr2"}])
	rows.append(["view 80", {"view": 80.0}])
	rows.append(["view 110", {"view": 110.0}])
	rows.append(["colour vision filter", {"colours": "deuteranopia"}])
	rows.append(["preset medium", ui.settings.PRESETS.medium])
	rows.append(["preset low", ui.settings.PRESETS.low])
	rows.append(["high again", {}])
	var base := {}
	for key: String in ["shadows", "effects", "aa", "render_scale", "upscaler", "view", "colours"]:
		base[key] = settings.get(key)
	print("%-24s %8s %8s %8s %8s" % ["", "gpu ms", "cpu ms", "frame", "draws"])
	for row: Array in rows:
		var values := base.duplicate()
		values.merge(row[1], true)
		for key: String in values:
			settings.set(key, values[key])
			ui.apply.apply(key)
		await _wait(1.2)
		var gpu := 0.0
		var cpu := 0.0
		var from := Time.get_ticks_usec()
		for i in 180:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		var frame := (Time.get_ticks_usec() - from) / 180.0 / 1000.0
		print("%-24s %8.2f %8.2f %8.2f %8d" % [row[0], gpu / 180.0, cpu / 180.0, frame,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
