extends SceneTree
## Close look at a closed hand with the thumb turned different ways: -- <out.jpg> <hero>
const Figure := preload("res://desiri_look/figure.gd")
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var sheet := Image.create(330 * 6, 330 * 4, false, Image.FORMAT_RGB8)
	var view := SubViewport.new()
	view.size = Vector2i(330, 330)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var Look := load("res://desiri_look/look.gd")
	var we := WorldEnvironment.new()
	we.environment = Look.environment()
	view.add_child(we)
	view.add_child(Look.sun())
	var f: Node3D = Figure.make(a[1], true)
	view.add_child(f)
	f.bend.fist["R"] = 1.0
	var camera := Camera3D.new()
	camera.fov = 26
	view.add_child(camera)
	camera.current = true
	var sk: Skeleton3D = f.skeleton
	var i := 0
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for deg: float in [-90, -60, -30, 0, 30, 60, 90, 120]:
			f.bend.thumb = Quaternion(axis, deg_to_rad(deg))
			for k in 3: await process_frame
			var hand: Vector3 = f.mark("handR").global_position
			var tip: Vector3 = f.mark("tipsR").global_position
			var mid: Vector3 = (hand + tip) / 2
			camera.look_at_from_position(mid + Vector3(-0.35, 0.35, -0.75), mid)
			await process_frame
			await RenderingServer.frame_post_draw
			sheet.blit_rect(view.get_texture().get_image(), Rect2i(0, 0, 330, 330), Vector2i(i % 6 * 330, i / 6 * 330))
			i += 1
	sheet.save_jpg(a[0])
	quit()
