extends SceneTree
const P := preload("res://poses.gd")
const Kit := preload("res://desiri_look/look.gd")
func _initialize() -> void: _run()
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://out/clip")
	var view := SubViewport.new(); view.size = Vector2i(720, 800); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132")
	var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.rotation_degrees = Vector3(-46, -40, 0); sun.directional_shadow_max_distance = 30
	var cam := Camera3D.new(); cam.fov = 28; view.add_child(cam); cam.look_at_from_position(Vector3(0, 1.5, 5.4), Vector3(0, 1.0, 0))
	var me: Node3D = P.load_glb("res://out/sunday_rigged.glb"); view.add_child(me)
	for i in 2: await process_frame
	P.dress(me, true); var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]
	for f in 150:
		var t := f / 30.0; me.rotation_degrees.y = 155.0 + t / 5.0 * 360.0; ap.play("run"); ap.seek(fmod(t * 0.8, ap.get_animation("run").length), true); ap.pause()
		await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_jpg("res://out/clip/%03d.jpg" % f, 0.95)
	quit()
