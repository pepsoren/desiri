extends SceneTree
## Strip of poses: tools/window.sh 40 <log> --script res://poses.gd -- <rigged file> <clip:time:turn> ...
static var HELD := held()
static func held() -> Transform3D:
	var D := Vector3(.244, -.946, -.214).normalized(); var S := Vector3(-.35, 0, -.92); S = (S - D * S.dot(D)).normalized(); var N := S.cross(D) # hand: fingers, thumb, back
	if N.x < 0: N = -N
	var at := Vector3(.505, .985, -.060) + (D * .100 - N * .040) * .74
	# the blade lies flat in x and z; its grip runs along g, the rest of it bends away to the side b
	var g := Vector3(.7417, 0, -.6707); var b := Vector3(.6707, 0, .7417)
	var to := Basis(S, D, S.cross(D)); var from := Basis(g, b, g.cross(b))
	var R := to * from.inverse(); return Transform3D(R, at - R * Vector3(-.3528, 0, .184))
const Kit := preload("res://desiri_look/look.gd")
static func dress(me: Node3D, rim := false) -> void:
	Kit.dress(me, true)
	for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m.resource_name.begins_with("glow"): mi.set_surface_override_material(s, Kit.glow(m.albedo_color, 0.8 if m.resource_name == "glow_pane" else 1.7))
			else:
				var o: ShaderMaterial = mi.get_surface_override_material(s)
				o.set_shader_parameter("patch_amount", 0.05); o.set_shader_parameter("blot", 0.03); o.set_shader_parameter("edge_jitter", 0.05)
				if "koshen" in me.get_meta("file", ""): o.set_shader_parameter("shade", Color("a8949c")); o.set_shader_parameter("shade_energy", 0.8)
				if not rim: o.next_pass = null
static func load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(path), st); var n: Node3D = doc.generate_scene(st); n.set_meta("file", path)
	if "ines_rigged" in path or "ines_winter_rigged" in path:
		var at := BoneAttachment3D.new(); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(at); at.bone_name = "weapon"
		var gun := load_glb("res://out/ines_gun_%sdone.glb" % ("winter_" if "winter" in path else "")); at.add_child(gun)
		# the bone's axes in the file: x right, y up, z back, once its own rest turn is undone
		gun.transform = Transform3D(sk.get_bone_global_rest(sk.find_bone("weapon")).basis.inverse(), Vector3.ZERO)
	if "azza_rigged" in path:
		var at := BoneAttachment3D.new(); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(at); at.bone_name = "weapon"
		for w: Array in [["azza_staff", 0.0], ["azza_flame", 0.738]]:
			var gun := load_glb("res://out/%s_done.glb" % w[0]); at.add_child(gun); var un := sk.get_bone_global_rest(sk.find_bone("weapon")).basis.inverse(); gun.transform = Transform3D(un, un * Vector3(0, w[1], 0))
	if "anka_rigged" in path:
		var at := BoneAttachment3D.new(); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(at); at.bone_name = "weapon"
		var gun := load_glb("res://out/anka_hammer_done.glb"); at.add_child(gun); gun.transform = Transform3D(sk.get_bone_global_rest(sk.find_bone("weapon")).basis.inverse(), Vector3.ZERO)
	if "bali_rigged" in path or "bali_arms" in path:
		var at := BoneAttachment3D.new(); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(at); at.bone_name = "weapon"; at.name = "Spear"
		var spear := load_glb("res://out/bali_spear_done.glb"); at.add_child(spear); spear.transform = Transform3D(sk.get_bone_global_rest(sk.find_bone("weapon")).basis.inverse(), Vector3.ZERO)
	if "reva_rigged" in path:
		var at := BoneAttachment3D.new(); var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(at); at.bone_name = "handR"
		var b := load_glb("res://out/reva_blade_done.glb"); at.add_child(b); b.transform = Transform3D(sk.get_bone_global_rest(sk.find_bone("handR"))).affine_inverse() * HELD
	return n
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var view := SubViewport.new(); view.size = Vector2i(int(OS.get_environment("PX")) if OS.get_environment("PX") else 620, int(OS.get_environment("PY")) if OS.get_environment("PY") else 800); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	if a[0].begins_with("lejen"): view.size = Vector2i(900, 1200) # PRE_L
	Kit.setup()
	var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132")
	var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.rotation_degrees = Vector3(-46, -40, 0); sun.directional_shadow_max_distance = 30
	var cam := Camera3D.new(); cam.fov = 30; view.add_child(cam); cam.look_at_from_position(Vector3(0, 1.5, 6.0), Vector3(0, 1.12, 0)); var pre := a[0].get_slice("_", 0)
	var me := load_glb("res://out/%s" % a[0]); view.add_child(me)
	for i in 2: await process_frame
	dress(me); var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]; print(ap.get_animation_list())
	for i in range(1, a.size()):
		var p := a[i].split(":"); ap.play(p[0]); ap.seek(float(p[1]), true); ap.pause(); me.rotation_degrees.y = float(p[2]); cam.fov = float(p[4]) if p.size() > 4 else 30.0; cam.look_at_from_position(Vector3(0, float(p[5]) if p.size() > 5 else 1.5, float(p[6]) if p.size() > 6 else 6.0), Vector3(0, float(p[3]) if p.size() > 3 else 1.12, 0))
		if pre == "bali": for q in me.find_children("Spear", "", true, false): q.visible = not p[0] in ["fist", "open_guard"]
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://out/pose-%s-%d.png" % [pre, i])
	quit()
