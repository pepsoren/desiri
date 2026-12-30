extends SceneTree
## Saves map screenshots to screens/. Needs a real window:
## tools/window.sh 90 <log> --script res://tests/map/shots.gd [-- part of a name ...]

const SIZE := Vector2i(1600, 900)
const SHOTS := [ # name, camera, looking at, doors open, then maybe: viewer's crew, lit door [home, room, door], its own doors shut
	["hall_from_point", Vector3(5, 2.02, 4), Vector3(-10, 2.2, -8), true],
	["hall_gate", Vector3(-19, 1.62, 1.5), Vector3(0, 1.2, -1), true],
	["balcony", Vector3(-11, 4.62, -11), Vector3(3, 1.0, 3), true],
	["balcony_along", Vector3(-13.3, 4.62, -12.4), Vector3(6, 4.0, -12), true],
	["under_balcony", Vector3(-13.6, 1.62, -12.6), Vector3(0, 1.4, -10.6), true],
	["balcony_stairs", Vector3(-9, 1.62, -1), Vector3(-13.5, 2.0, -9), true],
	["back_lane", Vector3(-6, 1.62, -23), Vector3(-6, 3.4, -10), true],
	["street", Vector3(-18, 1.62, 13), Vector3(-18, 1.4, -8), true],
	["canal", Vector3(-58, 1.62, -19), Vector3(-20, 1.2, -20), true],
	["arcade", Vector3(-59, 1.62, 1.0), Vector3(-20, 1.4, 0), true],
	["rooftops_ramp", Vector3(-62, 1.62, 19), Vector3(-45, 3.0, 20), true],
	["ledge", Vector3(-22.75, 4.62, 9.75), Vector3(-16, 0.6, -2), true],
	["roof", Vector3(-55.5, 4.62, 20), Vector3(-25, 3.6, 11), true],
	["cut_through", Vector3(-40, 1.62, -1), Vector3(-40, 2.6, 14), true],
	["base_inside", Vector3(-79, 1.62, 0), Vector3(-75.5, 1.4, -6), true],
	["base_doors_shut", Vector3(-66, 1.62, 2), Vector3(-78, 1.6, -3), false],
	["room_north", Vector3(-48.7, 1.62, -8.3), Vector3(-52.5, 0.8, -6.6), true, 1, [0, 0, 0]],
	["room_north_other", Vector3(-50, 1.62, -10.5), Vector3(-47.3, 0.8, -13), true, 1, [0, 0, 1]],
	["room_north_door", Vector3(-54.6, 1.62, -8), Vector3(-54, 1.3, -14), true, 1, [0, 0, 0]],
	["room_south", Vector3(-48.8, 1.62, 9.6), Vector3(-54.4, 0.8, 6.6), true, 1, [0, 1, 0]],
	["room_south_stairs", Vector3(-48.8, 1.62, 8.0), Vector3(-52.5, 1.2, 13.1), true, 1, [0, 1, 2]],
	["room_south_stairwell", Vector3(-53.6, 1.62, 13.15), Vector3(-48, 2.8, 13.15), true, 1, [0, 1, 2]],
	["door_enemy_canal", Vector3(-48, 1.62, -20), Vector3(-54, 1.4, -14.5), true, 0],
	["door_enemy_arcade", Vector3(-39.5, 1.62, -1), Vector3(-45, 1.4, -5), true, 0],
	["door_enemy_cut", Vector3(-39, 1.62, 2), Vector3(-42, 1.4, 6.5), true, 0],
	["door_enemy_rooftops", Vector3(-43, 4.62, 19), Vector3(-48, 4.2, 14.5), true, 0],
	["door_own_canal", Vector3(-50, 1.62, -19), Vector3(-54, 1.3, -14.5), true, 1],
	["door_own_canal_shut", Vector3(-50, 1.62, -19), Vector3(-54, 1.3, -14.5), true, 1, [0, 0, -1], true],
	["door_own_arcade_shut", Vector3(-39.5, 1.62, -1), Vector3(-45, 1.4, -5), true, 1, [0, 0, -1], true],
]


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
	var view := SubViewport.new()
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var map: Node3D = load("res://map/map.tscn").instantiate()
	view.add_child(map)
	var cart: Node3D = load("res://map/cart.tscn").instantiate()
	view.add_child(cart)
	cart.transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
	var camera := Camera3D.new()
	camera.fov = 80
	camera.far = 300
	view.add_child(camera)
	camera.current = true
	var only := Array(OS.get_cmdline_user_args())
	for shot: Array in SHOTS:
		if only and not only.any(func(part: String) -> bool: return part in str(shot[0])):
			continue
		map.doors_open = shot[3]
		map.set_viewer(shot[4] if shot.size() > 4 else 0, shot.size() > 6)
		var lit: Array = shot[5] if shot.size() > 5 else [0, 0, -1]
		map.mark_door(lit[0], lit[1], lit[2])
		camera.look_at_from_position(shot[1], shot[2])
		await _save(view, shot[0])
	if only:
		quit()
		return
	# Top view, roofs off, to compare with mockups/map-01.html.
	map.doors_open = true
	get_nodes_in_group("map_roof").map(func(n: Node) -> void: n.visible = false)
	(map.get_node("Environment") as WorldEnvironment).environment.fog_enabled = false
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 170.0 * SIZE.y / SIZE.x
	camera.position = Vector3(0, 80, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await _save(view, "top")
	quit()


func _save(view: SubViewport, name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://screens/%s.png" % name)
	print("saved ", name)
