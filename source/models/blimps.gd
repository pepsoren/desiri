extends SceneTree
## The airships in the game look: tools/window.sh 40 <log> --script res://blimps.gd -- one|two  > out/blimp-<key>.jpg (six views) and out/blimp-<key>-big.png
const Kit := preload("res://desiri_look/look.gd")
func _initialize() -> void: _run()
func _run() -> void:
	var key := OS.get_cmdline_user_args()[0]
	await process_frame
	var view := SubViewport.new(); view.size = Vector2i(960, 600); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("2d5a5c"); var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.light_color = Color("ffe6c4"); sun.light_energy = 1.1; sun.directional_shadow_max_distance = 90
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(ProjectSettings.globalize_path("res://out/blimps/%s.glb" % key), st); var me := doc.generate_scene(st); view.add_child(me)
	for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false):
		var kind := mi.mesh.surface_get_material(0).resource_name; var m: Material
		if kind == "glow": m = Kit.make("glow", {"glow": Color.WHITE, "energy": 2.2})
		elif kind.begins_with("ad"): m = Kit.make("surface", {"base": Color("cfc7b2"), "patch_amount": 0.0, "blot": 0.0, "fog_scale": 0.0})
		else: m = Kit.make("surface", {"base": Color.WHITE, "paint": 1.6, "joints": 0.0, "patch_scale": 0.06, "patch_amount": 0.12, "blot": 0.10, "edge_jitter": 0.05, "fog_scale": 0.0, "glint": 1.0 if kind == "metal" else 0.0})
		mi.set_surface_override_material(0, m)
	var cam := Camera3D.new(); view.add_child(cam); cam.current = true; cam.far = 400; cam.near = 0.5
	var mid := Vector3(0, -1.2, 0.4) if key == "one" else Vector3(0, -2.2, 0.6)
	var sheet := Image.create(1920, 1800, false, Image.FORMAT_RGB8); var i := 0
	for v: Array in [[Vector3(1, 0, 0), 32.0], [Vector3(0, 0, -1), 26.0], [Vector3(0.75, -0.42, -0.62), 0.0], [Vector3(-0.8, -0.35, 0.65), 0.0], [Vector3(0.55, 0.75, -0.75), 0.0], [Vector3(-0.05, -1, 0.35), 0.0]]:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL if v[1] > 0.0 else Camera3D.PROJECTION_PERSPECTIVE; cam.size = v[1] * 0.625 if v[1] > 0.0 else 10.0; cam.fov = 32
		cam.look_at_from_position(mid + v[0].normalized() * 50.0, mid, Vector3.UP); sun.rotation_degrees = Vector3(-43, 35 if v[0].x > 0 else 215, 0)
		for k in 5: await process_frame
		await RenderingServer.frame_post_draw
		sheet.blit_rect(view.get_texture().get_image(), Rect2i(0, 0, 960, 600), Vector2i(i % 2 * 960, i / 2 * 600)); i += 1
	sheet.save_jpg("res://out/blimp-%s.jpg" % key, 0.93); quit()
