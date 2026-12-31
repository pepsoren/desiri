extends SceneTree
## What a rigged hero sees of their own arms: tools/window.sh 40 <log> --script res://eyes.gd -- <rigged file> <clip>=<bone,bone,...>[@R|@L|@RL] ...   (out/eyes-<clip>.png, clear behind)
const Kit := preload("res://desiri_look/look.gd")
const Poses := preload("res://poses.gd")
func _initialize() -> void: _run()
static func keep(mi: MeshInstance3D, sk: Skeleton3D, bones: PackedStringArray) -> Mesh:
	var arr := mi.mesh.surface_get_arrays(0); var B: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]; var n: int = arr[Mesh.ARRAY_VERTEX].size(); var k := B.size() / n; var ok := PackedByteArray(); ok.resize(n)
	var want := {}
	for i in mi.skin.get_bind_count():
		var nm := String(mi.skin.get_bind_name(i)); if nm == "": nm = sk.get_bone_name(mi.skin.get_bind_bone(i))
		want[i] = nm in bones
	for i in n:
		var t := 0.0
		for j in k: t += W[i * k + j] if want.get(B[i * k + j], false) else 0.0
		ok[i] = 1 if t > 0.55 else 0
	var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]; var o := PackedInt32Array()
	for t in range(0, I.size(), 3):
		if ok[I[t]] and ok[I[t + 1]] and ok[I[t + 2]]: o.append_array([I[t], I[t + 1], I[t + 2]])
	arr[Mesh.ARRAY_INDEX] = o; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mi.mesh.surface_get_format(0) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)); m.surface_set_material(0, mi.mesh.surface_get_material(0)); return m
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var view := SubViewport.new(); view.size = Vector2i(1920, 1080); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; view.transparent_bg = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.fog_enabled = false; env.glow_enabled = false
	var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.rotation_degrees = Vector3(-50, 40, 0); sun.directional_shadow_max_distance = 5
	var cam := Camera3D.new(); cam.fov = 58; cam.near = 0.02; view.add_child(cam); cam.position = Vector3(0, 1.80, -.10)
	if a[0] == "static": # folders of out/ that are already posed, his eye at the origin
		cam.position = Vector3.ZERO
		for i in range(1, a.size()):
			var me := Poses.load_glb("res://out/%s/all.glb" % a[i]); view.add_child(me); await process_frame; Poses.dress(me)
			for k in 5: await process_frame
			await RenderingServer.frame_post_draw; view.get_texture().get_image().save_png("res://out/eyes-%s.png" % a[i].trim_prefix("lejen_")); me.queue_free(); await process_frame
		quit(); return
	for i in range(1, a.size()):
		var p := a[i].split("="); var q := p[1].split("@"); var me := Poses.load_glb("res://out/%s" % a[0]); view.add_child(me); await process_frame
		var sk: Skeleton3D = me.find_children("*", "Skeleton3D", true, false)[0]
		for mi: MeshInstance3D in me.find_children("*", "MeshInstance3D", true, false): mi.mesh = keep(mi, sk, q[0].split(",")); mi.extra_cull_margin = 5
		Poses.dress(me); var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]; ap.play(p[0]); ap.seek(0, true); ap.pause()
		if q.size() > 1:
			for s in q[1]:
				var m := 1.0 if s == "R" else -1.0; var g := Poses.load_glb("res://out/lejen_gun/gun.glb"); view.add_child(g); Poses.dress(g)
				var at := Vector3(.275 if s == "R" else -.235, 1.80 - .205, -.10 - .43); g.look_at_from_position(at, at + Vector3(-.015 * m, .02, -1), Vector3(.10 * m, 1, 0)); g.name = "extra"
		for k in 5: await process_frame
		await RenderingServer.frame_post_draw; view.get_texture().get_image().save_png("res://out/eyes-%s.png" % p[0])
		for c in view.get_children(): if c is Node3D and c != sun and c != cam: c.queue_free()
		await process_frame
	quit()
