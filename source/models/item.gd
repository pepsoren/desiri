extends SceneTree
## A prop from six sides in the game look: tools/window.sh 30 <log> --script res://item.gd -- <key> <metres across> [middle x y z]
const Kit := preload("res://desiri_look/look.gd")
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var key := a[0]; var wide := float(a[1]); var mid := Vector3(float(a[2]), float(a[3]), float(a[4])) if a.size() > 4 else Vector3.ZERO
	await process_frame
	var view := SubViewport.new(); view.size = Vector2i(960, 540); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132"); var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.directional_shadow_max_distance = 12
	var me := Node3D.new(); view.add_child(me); var cam := Camera3D.new(); view.add_child(cam); cam.near = 0.01; cam.current = true
	for f in DirAccess.get_files_at("res://out/%s" % key):
		if f.ends_with(".glb"):
			var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(ProjectSettings.globalize_path("res://out/%s/%s" % [key, f]), st); me.add_child(doc.generate_scene(st))
	Kit.dress(me, true)
	for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m.resource_name.begins_with("glow"): mi.set_surface_override_material(s, Kit.glow(m.albedo_color, 1.7)); continue
			var o: ShaderMaterial = mi.get_surface_override_material(s); o.set_shader_parameter("patch_amount", 0.05); o.set_shader_parameter("blot", 0.03); o.set_shader_parameter("edge_jitter", 0.05); o.next_pass = null
	var sheet := Image.create(1920, 1620, false, Image.FORMAT_RGB8); var i := 0
	for v: Array in [[Vector3(1, 0, 0), Vector3.UP], [Vector3(-1, 0, 0), Vector3.UP], [Vector3(0, 1, 0), Vector3.RIGHT], [Vector3(0, 0, -1), Vector3.UP], [Vector3(0.7, 0.55, 0.9), Vector3.UP], [Vector3(-0.8, 0.45, -0.75), Vector3.UP]]:
		sun.rotation = Vector3.ZERO; cam.projection = Camera3D.PROJECTION_ORTHOGONAL if i < 4 else Camera3D.PROJECTION_PERSPECTIVE; cam.size = wide * 540.0 / 960.0; cam.fov = 30
		cam.look_at_from_position(mid + v[0].normalized() * (wide * 1.35), mid, v[1]); sun.global_basis = cam.global_basis * Basis.from_euler(Vector3(deg_to_rad(-46), deg_to_rad(-40), 0))
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		sheet.blit_rect(view.get_texture().get_image(), Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540)); i += 1
	sheet.save_jpg("res://out/item-%s.jpg" % key, 0.93); quit()
