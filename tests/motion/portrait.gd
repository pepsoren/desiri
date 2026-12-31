extends SceneTree
## A hero's own model, posed by the game and cut out, for a poster or an icon until somebody paints one. Needs a window:
##   tests/motion/window.sh 40 <log> --script res://tests/motion/portrait.gd -- <folder> <hero> <colour of the rim> <name:slot:phase:seconds:turn:height:away:look at:fov> ...
## slot -1: stands. A tenth part: how high the sun is, for a face under a wide hat (40). `turn`: degrees the camera is to the side of straight in front.
const Film := preload("res://tests/motion/film.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var Look: GDScript = load("res://desiri_look/look.gd")
	var hero: RefCounted = load("res://heroes/%s.gd" % args[1]).make()
	hero.ready(0)
	for n in range(3, args.size()):
		var a := args[n].split(":")
		var view := SubViewport.new()
		view.size = Vector2i(2688, 1512)
		view.msaa_3d = Viewport.MSAA_8X
		view.transparent_bg = true
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var we := WorldEnvironment.new()
		we.environment = Look.environment()
		we.environment.background_mode = Environment.BG_CLEAR_COLOR
		we.environment.glow_enabled = false
		we.environment.fog_enabled = false
		view.add_child(we)
		var sun: DirectionalLight3D = Look.sun()
		view.add_child(sun)
		sun.directional_shadow_max_distance = 8
		var p := Film.Stub.new()
		p.is_local = false
		p.hero = hero
		p.view = Node3D.new()
		p.add_child(p.view)
		p.view.add_child(p.head)
		p.head.position.y = hero.eye
		view.add_child(p)
		var body: Node3D = load("res://heroes/%s_body.gd" % args[1]).new()
		body.player = p
		p.view.add_child(body)
		body.set_rim(Color(args[2]))
		p.grounded = true
		var slot := a[1].to_int()
		var ends := a[3].to_float()
		for f in 60:
			body.show_act(-1, 0, f * DT, DT)
		var steps := roundi(ends / DT)
		for f in steps:
			body.show_act(slot, a[2].to_int(), f * DT, DT)
		body.figure.set_glow(1.6)
		var t := deg_to_rad(a[4].to_float())
		var far := a[6].to_float()
		sun.rotation_degrees = Vector3(-a[9].to_float() if a.size() > 9 else -40.0, 180.0 + a[4].to_float() + 62.0, 0)
		var cam := Camera3D.new()
		view.add_child(cam)
		cam.fov = a[8].to_float()
		cam.look_at_from_position(Vector3(sin(t) * far, a[5].to_float(), -cos(t) * far), Vector3(0, a[7].to_float(), 0))
		cam.current = true
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/%s-%s.png" % [args[0], args[1], a[0]])
		view.queue_free()
		await process_frame
	quit()
