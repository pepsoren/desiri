extends SceneTree
## Renders a model in the game look, laid out like the approved sheet.
## tools/window.sh 40 <log> --script res://view.gd -- <model> <height m> [sheet|round|face]
const Kit := preload("res://desiri_look/look.gd")
var view := SubViewport.new()
var cam := Camera3D.new()
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var key := a[0]; var tall := float(a[1]); var what := a[2] if a.size() > 2 else "sheet,round,face"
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
	if "item" in what:
		var gun := key.begins_with("ines_gun"); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; view.size = Vector2i(1344, 560 if gun else 700); cam.size = 0.94 if gun else 1.9
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74
		for v: Array in ([["1", -90.0, 0.0, 0.54], ["2", 90.0, 0.0, -0.54]] if gun else [["1", 180.0, 0.0, 0.0], ["2", 0.0, 0.0, 0.0]]):
			hold.rotation_degrees = Vector3(0, v[1], 0); cam.position = Vector3(v[3], 0, 6); cam.rotation = Vector3.ZERO
			await _save("%s-%s" % [key, v[0]])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 30; view.size = Vector2i(672, 560)
		for v: Array in ([["3", -128.0, Vector3(0.05, 0.03, 0.0), 1.05], ["4", -50.0, Vector3(1.0, 0.0, 0.0), 1.5]] if gun else [["3", 135.0, Vector3.ZERO, 5.6], ["4", 35.0, Vector3.ZERO, 5.6]]):
			hold.rotation_degrees = Vector3(0, v[1], 0); hold.position = -(hold.basis * Vector3(0, 0, -0.10)) if gun and v[0] == "3" else (-(hold.basis * Vector3(0, 0, -1.3)) if gun else Vector3.ZERO); cam.position = Vector3(0, 0.35, v[3]) if gun else Vector3(0, 0.8, v[3]); cam.look_at(Vector3.ZERO)
			await _save("%s-%s" % [key, v[0]])
		quit(); return
	if "flat_thing" in what: # lying things, from above, below and close by
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 26; view.size = Vector2i(1000, 760)
		for w: Array in [["1", Vector3(0, 2.6, 0.3), Vector3(0, 0, 0)], ["2", Vector3(-0.75, 1.0, 0.75), Vector3(-0.30, 0, 0.13)], ["3", Vector3(-0.9, -0.8, 0.5), Vector3(-0.30, 0, 0.13)]]:
			cam.position = w[1]; cam.look_at(w[2]); await _save("%s-%s" % [key, w[0]])
		quit(); return
	if "sheet" in what: # same scale and framing as the doubled sheet crop: px per metre, floor, and the middle of each view
		var m: Array = {"sunday": [445.3, 1085.0, 539.0, 501.0, 357.0], "merjensy": [535.0, 1280.0, 541.0, 449.0, 354.0], "ines": [624.0, 1247.0, 537.0, 449.0, 360.0], "morra": [613.0, 1152.0, 541.0, 349.0, 356.0], "koshen": [534.0, 1090.0, 540.0, 479.0, 356.0]}.get(key, [535.0, 1190.0, 520.0, 520.0, 520.0])
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; view.size = Vector2i(1040, 1300); cam.size = 1300.0 / m[0]
		for v: Array in [["front", 180.0, m[2]], ["side", 90.0, m[3]], ["back", 0.0, m[4]]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3((520.0 - v[2]) / m[0], (m[1] - 650.0) / m[0], 6); cam.rotation = Vector3.ZERO
			await _save("%s-%s" % [key, v[0]])
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 32
	if "round" in what:
		sun.light_color = Kit.SUN_COLOUR; sun.light_energy = Kit.SUN_ENERGY
		view.size = Vector2i(1100 if key.begins_with("moda") or key.begins_with("reva") else 760, 1000)
		for v: Array in [["a", 150.0, 1.7], ["b", 215.0, 1.4], ["c", 325.0, 1.9], ["d", 40.0, 1.2]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3(0, v[2], tall * 2.35); cam.look_at(Vector3(0, tall * 0.49, 0))
			await _save("%s-%s" % [key, v[0]])
	if "turn" in what: # front, side, back, straight on, as on a turnaround sheet
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; view.size = Vector2i(900, 1100); cam.fov = 12
		if key.begins_with("bali"): view.size = Vector2i(1350, 1650)
		if key == "bali_spear": me.position.y = 0.85 # his spear, standing on the floor at his scale
		for v: Array in [["t1", 180.0], ["t2", 90.0], ["t3", 0.0]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3(0, tall * 0.55, tall * 5.6); cam.look_at(Vector3(0, tall * 0.5, 0))
			await _save("%s-%s" % [key, v[0]])
	if "trace" in what: # the same scale and framing as the designer's two close-ups of Anka
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.rotation_degrees = Vector3(-40, -26, 0); view.size = Vector2i(1344, 756); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 756.0 / 1780.0 * 0.985
		hold.rotation_degrees.y = 180.0; cam.position = Vector3(0.0011, 1.692 + 185.0 / 1780.0 * 0.985, 6); cam.rotation = Vector3.ZERO; await _save("%s-tf" % key)
		cam.size = 756.0 / 1740.0 * 0.985; hold.rotation_degrees.y = 90.0; cam.position = Vector3(-0.034 - 18.0 / 1740.0 * 0.985, 1.692 + 169.0 / 1740.0 * 0.985, 6); await _save("%s-ts" % key)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	if "lying" in what: # his spear lying as in the designer's picture, 1144 px a metre (twice the picture)
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.rotation_degrees = Vector3(-52, -20, 0); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.rotation = Vector3.ZERO; view.size = Vector2i(2688, 400); cam.size = 400.0 / 1144.0; hold.rotation_degrees = Vector3(0, 0, 90)
		cam.position = Vector3(-1.30 + (672.0 - 57.0) / 572.0, 0, 6); await _save("%s-j1" % key); cam.size = 0.16; view.size = Vector2i(1600, 400); cam.position = Vector3(-1.02, 0, 6); await _save("%s-j2" % key); cam.projection = Camera3D.PROJECTION_PERSPECTIVE; hold.rotation_degrees = Vector3.ZERO
	if "bali" in what: # Bali only: the scale and framing of the designer's own pictures (round-11), the sheet doubled and the face at its own size
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.rotation_degrees = Vector3(-42, -34, 0); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.rotation = Vector3.ZERO
		sun.directional_shadow_max_distance = 14.0;
		view.size = Vector2i(1344, 756); cam.size = 756.0 / 1538.0
		hold.rotation_degrees.y = 180.0; cam.position = Vector3(336.0 / 1538.0, 1.553 + 122.0 / 1538.0, 6); await _save("%s-jf" % key)
		hold.rotation_degrees.y = 90.0; cam.position = Vector3(-320.0 / 1538.0, 1.553 + 122.0 / 1538.0, 6); await _save("%s-js" % key)
		view.size = Vector2i(1260, 2040); cam.size = 680.0 / 354.0
		for v: Array in [["j1", 180.0, 223.0, 230.0], ["j2", 90.0, 668.0, 668.0], ["j3", 0.0, 1120.0, 1120.0]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3((v[3] - v[2]) / 354.0, (718.0 - 400.0) / 354.0, 6); await _save("%s-%s" % [key, v[0]])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	if "hands" in what: # close to both hands, from the front and the outside
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; view.size = Vector2i(700, 700); cam.fov = 9
		for h: Array in [["R", Vector3(0.605, 0.80, -0.045)], ["L", Vector3(-0.575, 0.985, -0.045)]]:
			for t: Array in [["1", 180.0], ["2", 90.0], ["3", -90.0], ["4", 0.0]]:
				hold.rotation_degrees.y = t[1]; var at: Vector3 = hold.basis * (h[1] as Vector3); cam.position = at + Vector3(0, 0.12, 2.6); cam.look_at(at)
				await _save("%s-hand%s%s" % [key, h[0], t[0]])
	if "beast" in what: # the creature's two faces
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; view.size = Vector2i(800, 800); cam.fov = 14
		for t: Array in [["f1", 180.0], ["f2", 145.0], ["f3", 218.0], ["f4", 100.0]]:
			hold.rotation_degrees.y = t[1]; var at: Vector3 = hold.basis * Vector3(0, 0.40, -0.20); cam.position = at + Vector3(0, 0.05, 1.75); cam.look_at(at)
			await _save("%s-%s" % [key, t[0]])
	if "pistol" in what: # a hand gun: both sides, and from the front
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; view.size = Vector2i(1200, 620); cam.size = 0.29; sun.light_color = Color("eef5e0"); sun.light_energy = 0.74
		for v: Array in [["p1", -90.0, 0.0], ["p2", 90.0, 0.0], ["p3", 215.0, 12.0]]:
			hold.rotation_degrees = Vector3(v[2], v[1], 0); hold.position = -(hold.basis * Vector3(0, 0.03, -0.155)); cam.position = Vector3(0, 0, 6); cam.rotation = Vector3.ZERO; await _save("%s-%s" % [key, v[0]])
		quit(); return
	if "grip" in what: # a hand on a gun: his left side, his right side, from in front on the left, from his eye
		view.size = Vector2i(800, 700); cam.fov = 12; sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.rotation_degrees = Vector3(-40, -20, 0)
		for v: Array in [["g1", Vector3(-1.4, .05, 0)], ["g2", Vector3(1.4, .05, 0)], ["g3", Vector3(-.75, .1, -1.15)], ["g4", Vector3(-.25, .65, 1.2)]]:
			cam.position = Vector3(0, 0.02, -.03) + v[1]; cam.look_at(Vector3(0, 0.02, -.03)); await _save("%s-%s" % [key, v[0]])
		quit(); return
	if "lookup" in what: # under a wide hat: from a little below, the light low
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.rotation_degrees = Vector3(-12, -34, 0); view.size = Vector2i(800, 800); cam.fov = 13
		for v: Array in [["u1", 180.0], ["u2", 148.0], ["u3", 214.0]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3(0, tall * 0.80, 2.6); cam.look_at(Vector3(0, tall * 0.895, 0)); await _save("%s-%s" % [key, v[0]])
		sun.rotation_degrees = Vector3(-46, -40, 0)
	if "face" in what:
		sun.light_color = Color("eef5e0"); sun.light_energy = 0.74
		view.size = Vector2i(800, 800); cam.fov = 14
		for v: Array in [["face", 180.0], ["face34", 145.0], ["side", 92.0], ["face34b", 212.0]]:
			hold.rotation_degrees.y = v[1]; cam.position = Vector3(0, tall * 0.92, 2.6); cam.look_at(Vector3(0, tall * 0.9, 0))
			await _save("%s-%s" % [key, v[0]])
	quit()
func _save(n: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://out/%s.png" % n); print("saved ", n)
