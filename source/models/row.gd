extends SceneTree
## Sella's rain things in the game look: row.gd -- -> out/row-pods.png and out/row-sella.png
const Kit := preload("res://desiri_look/look.gd")
var view: SubViewport; var sun: DirectionalLight3D; var cam: Camera3D; var me: Node3D
func _initialize() -> void: _run()
func put(path: String, at: Vector3, turn := 0.0, big := 1.0) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(ProjectSettings.globalize_path("res://" + path), st); var n := doc.generate_scene(st); me.add_child(n); n.position = at; n.rotation.y = turn; n.scale = Vector3.ONE * big; return n
func dress() -> void:
	Kit.dress(me, true)
	for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var o := mi.get_surface_override_material(s) as ShaderMaterial
			if o: o.set_shader_parameter("patch_amount", 0.05); o.set_shader_parameter("blot", 0.03); o.set_shader_parameter("edge_jitter", 0.05); o.next_pass = null
func shoot(from: Vector3, to: Vector3, fov: float, file: String, size: Vector2i) -> void:
	view.size = size; cam.fov = fov; cam.look_at_from_position(from, to); sun.global_basis = cam.global_basis * Basis.from_euler(Vector3(deg_to_rad(-46), deg_to_rad(-40), 0))
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://out/" + file)
func _run() -> void:
	await process_frame
	view = SubViewport.new(); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132"); var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	sun = Kit.sun(); view.add_child(sun); sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.directional_shadow_max_distance = 12
	cam = Camera3D.new(); view.add_child(cam); cam.near = 0.01; cam.current = true
	me = Node3D.new(); view.add_child(me)
	var i := 0
	for k: String in ["old/pod", "a/a", "b/b", "c/c"]:
		put("out/sella_r_%s.glb" % k, Vector3(i * .50 - .75, 0, 0), .5); i += 1
	dress(); await shoot(Vector3(0, .62, 2.6), Vector3(0, .155, 0), 15, "row-pods.png", Vector2i(1600, 420))
	me.free(); me = Node3D.new(); view.add_child(me)
	put("out/sella_rain_rigged.glb", Vector3(-.60, 0, 0), PI + .2)
	put("out/sella_r_cap/cap.glb", Vector3(.60, 0, -.1), .0, 1.5)
	dress(); await shoot(Vector3(0, .25, 5.2), Vector3(0.05, .84, 0), 21.5, "row-sella.png", Vector2i(1600, 1000))
	quit()
