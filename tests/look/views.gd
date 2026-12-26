extends SceneTree
## Pictures of the finished map in the game: tools/window_m.sh 50 <log> --script res://tests/look/views.gd -- <folder> [names]
const SHOTS := [ # name, camera, looking at, cart position or null, cart facing, gates open
	["hall", Vector3(-13.6, 1.75, 1.2), Vector3(4, 1.6, -2.5), Vector3(0, 0.4, 0), Vector3.LEFT, true],
	["street", Vector3(-19.6, 1.75, 17.5), Vector3(-17.6, 1.9, -6), Vector3(-18.5, 0, 1.5), Vector3.FORWARD, true],
	["arcade", Vector3(-60.5, 1.75, 1.6), Vector3(-25, 1.7, -0.6), Vector3(-44, 0, 0), Vector3.LEFT, true],
	["gates", Vector3(-84, 1.75, 1.0), Vector3(-74, 1.9, -2.5), null, Vector3.LEFT, false],
	["gates_out", Vector3(-64, 1.75, 1.0), Vector3(-76, 1.9, 5), null, Vector3.LEFT, false],
	["room", Vector3(-52, 1.7, -7.2), Vector3(-44, 1.3, -10.5), null, Vector3.LEFT, true],
	["door", Vector3(-50.6, 1.7, -18.6), Vector3(-53.8, 1.3, -14.4), null, Vector3.LEFT, true],
]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var view := SubViewport.new()
	var wide := int(OS.get_environment("VIEW_W")) if OS.has_environment("VIEW_W") else 1920
	view.size = Vector2i(wide, wide * 9 / 16)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var map: Node3D = load("res://map/map.tscn").instantiate()
	view.add_child(map)
	var cart: Node3D = load("res://map/cart.tscn").instantiate()
	view.add_child(cart)
	var camera := Camera3D.new()
	camera.fov = 75
	camera.far = 300
	view.add_child(camera)
	camera.current = true
	for s: Array in SHOTS:
		if a.size() > 1 and not s[0] in a:
			continue
		map.doors_open = s[5]
		map.set_viewer(1 if s[0] == "room" else 0, false)
		cart.visible = s[3] != null
		if s[3] != null:
			cart.transform = Transform3D(Basis.looking_at(s[4]), s[3])
		if s[0] == "room":
			map.mark_door(0, 0, 0)
		camera.look_at_from_position(s[1], s[2])
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_jpg(a[0].path_join(s[0] + ".jpg"), 0.92)
		print("saved ", s[0])
	quit()
