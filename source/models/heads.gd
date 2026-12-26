extends SceneTree
## Renders a model in the game look, laid out like the approved sheet.
## tools/window.sh 40 <log> --script res://view.gd -- <model> <height m> [sheet|round|face]
const Kit := preload("res://desiri_look/look.gd")
var view := SubViewport.new()
var cam := Camera3D.new()
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var key := a[0]; var tall := (float(a[1]) if a.size() > 1 else 1.8); var what := a[2] if a.size() > 2 else "sheet,round,face"
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true
	root.add_child(view); view.add_child(cam)
	Kit.setup()
	var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132")
	var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.rotation_degrees = Vector3(-46, -40, 0); sun.directional_shadow_max_distance = 30
	var me := Node3D.new()
	for f in DirAccess.get_files_at("res://out/%s" % key):
		if not f.ends_with(".glb"): continue
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path("res://out/%s/%s" % [key, f]), st) == OK:
			var part: Node3D = doc.generate_scene(st); me.add_child(part)
			if f == "clapper.glb": part.hide()

	var hold := Node3D.new(); view.add_child(hold); hold.add_child(me)
	for i in 2: await process_frame
	Kit.dress(me, true)
	for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name.begins_with("glow"): mi.set_surface_override_material(s, Kit.glow(m.albedo_color, 0.8 if m.resource_name == "glow_pane" else 1.7))
			elif mi.get_active_material(s) is ShaderMaterial:
				var o: ShaderMaterial = mi.get_active_material(s)
				o.set_shader_parameter("patch_amount", 0.05); o.set_shader_parameter("blot", 0.03); o.set_shader_parameter("edge_jitter", 0.05)
				if key == "koshen": o.set_shader_parameter("shade", Color("a8949c")); o.set_shader_parameter("shade_energy", 0.8)
				if not "rim" in what: o.next_pass = null
			elif not "rim" in what:
				var o := mi.get_active_material(s); if o: o.next_pass = null
	sun.light_color = Color("eef5e0"); sun.light_energy = 0.74
	sun.light_color = Kit.SUN_COLOUR if OS.get_environment("GAME") != "" else Color("eef5e0"); view.size = Vector2i(480, 540); cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 8
	var y: float = {"ines": 1.70, "morra": 1.70, "sunday": 1.90}.get(key, 1.7); var n := 0
	var box := AABB(); for mi: MeshInstance3D in me.find_children("Head*", "MeshInstance3D", true, false): box = mi.global_transform * mi.get_aabb()
	if box.size.y > 0.0: y = box.end.y - 0.15
	for t in [180.0, 150.0, 120.0, 90.0, 215.0]:
		n += 1; hold.rotation_degrees.y = t; var c := hold.basis * Vector3(0, 0, -0.05); cam.position = Vector3(c.x, y, 2.9); cam.look_at(Vector3(c.x, y, 0)); await _save("head-%s-%d" % [key, n])
	quit()
func _save(n: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://out/%s.png" % n); print("saved ", n)
