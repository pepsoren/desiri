extends SceneTree
## The cart's wheels: how far they turn against how far it is moved, and pictures of it rolling by on the city's street.
## tests/motion/window.sh 60 <log> --script res://tests/look/wheels.gd -- <folder>
const STEP := 0.12 # metres between the pictures

var bad := 0


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var view := SubViewport.new()
	view.size = Vector2i(960, 540)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var map: Node3D = load("res://map/map.tscn").instantiate()
	view.add_child(map)
	var cart: Node3D = load("res://map/cart.tscn").instantiate()
	view.add_child(cart)
	var camera := Camera3D.new()
	camera.fov = 60
	view.add_child(camera)
	camera.current = true
	var ground := Vector3(0, load("res://map/map_data.gd").POINT_H, 0)
	var turn := Basis.looking_at(Vector3.LEFT)
	cart.transform = Transform3D(turn, ground)
	camera.look_at_from_position(ground + Vector3(0.5, 1.3, 5.5), ground + Vector3(-0.5, 0.8, 0))
	for i in 5:
		await process_frame
	var axles: Array[Node3D] = cart._axles
	_near(axles[0].rotation.x, 0.0, "stands still")
	for i in 24:
		cart.position += Vector3.LEFT * STEP
		await RenderingServer.frame_post_draw
		await process_frame
		view.get_texture().get_image().save_png(folder.path_join("%02d.png" % i))
	_near(axles[0].rotation.x, wrapf(-24 * STEP / 0.5, -PI, PI), "front wheels, forward")
	_near(axles[1].rotation.x, wrapf(-24 * STEP / 0.6, -PI, PI), "back wheels, forward")
	var was := axles[0].rotation.x
	var rim := axles[0].global_basis.inverse() * Vector3.UP # the bit of the wheel that is on top right now
	cart.position += Vector3.LEFT * 0.1
	await process_frame
	_near(signf((axles[0].global_basis * rim).dot(Vector3.LEFT)), 1.0, "the top runs ahead")
	cart.position += Vector3.RIGHT * 0.1
	await process_frame
	_near(axles[0].rotation.x, was, "back again")
	cart.transform = Transform3D(Basis.looking_at(Vector3.RIGHT), cart.position)
	await process_frame
	_near(axles[0].rotation.x, was, "its front changes ends")
	cart.position += Vector3.LEFT * 20.0
	await process_frame
	_near(axles[0].rotation.x, was, "put somewhere else")
	# another map, another cart: the same wheels, the old one gone
	for key: String in ["ring", "valla", "hill", "city"]:
		load("res://map/map_data.gd").use(key)
		cart.dress()
		await process_frame
		await process_frame
		var own: String = {"ring": "cart_ring", "valla": "cart_valla"}.get(key, "cart")
		var one: bool = cart.get_child_count() == 1 and cart.get_child(0).scene_file_path == "res://art/%s.glb" % own
		_near(1.0 if one else 0.0, 1.0, "on %s: only %s" % [key, own])
		axles = cart._axles
		var before := [axles[0].rotation.x, axles[1].rotation.x]
		cart.position += Vector3.LEFT * 0.3
		await process_frame
		var gone := (Vector3.LEFT * 0.3).dot(-cart.global_basis.z)
		_near(absf(axles[0].rotation.x - before[0]) * axles[0].position.y, absf(gone), "on %s: front wheels do not slip" % key)
		_near(absf(axles[1].rotation.x - before[1]) * axles[1].position.y, absf(gone), "on %s: back wheels do not slip" % key)
	print("%d wrong" % bad)
	quit(bad)


func _near(a: float, b: float, what: String) -> void:
	if absf(angle_difference(a, b)) > 0.01:
		bad += 1
	print("  %s  %s: %.3f, should be %.3f" % ["ok  " if absf(angle_difference(a, b)) <= 0.01 else "FAIL", what, a, b])
