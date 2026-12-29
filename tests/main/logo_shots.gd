extends Node
## The start logo by itself, one picture for every 1/60 s of its clock, to lay beside the mock-up. In a window:
##   tests/motion/window.sh 60 <log> --resolution 1280x720 res://tests/main/logo_shots.tscn -- --to=<folder> [--size=2560x1080] [--calm] [--frames=10,30]

const Logo := preload("res://ui/logo.gd")


func _ready() -> void:
	var said := {}
	for a in OS.get_cmdline_user_args():
		said[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var size_of: PackedStringArray = str(said.get("--size", "1280x720")).split("x")
	var page := SubViewport.new()
	page.size = Vector2i(int(size_of[0]), int(size_of[1]))
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(page)
	var behind := TextureRect.new()
	behind.texture = ImageTexture.create_from_image(Image.load_from_file(said["--behind"])) if said.has("--behind") else null
	behind.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	behind.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	behind.size = page.size
	page.add_child(behind)
	var logo := Logo.new()
	logo.sound = ""
	logo.calm = said.has("--calm")
	page.add_child(logo)
	logo.set_process(false) # the clock is set by hand
	logo.playing = true
	var wanted: Array = Array(str(said.get("--frames", "")).split(",", false)).map(func(s: String) -> int: return int(s))
	for i: int in wanted if wanted else range(132):
		logo.clock = i / 60.0
		logo._pose()
		logo._sheet.visible = logo.clock < Logo.OFF
		for k in 2:
			await RenderingServer.frame_post_draw
		page.get_texture().get_image().save_png("%s/%03d.png" % [said["--to"], i])
	print("done")
	get_tree().quit()
