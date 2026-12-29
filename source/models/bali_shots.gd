extends SceneTree
## Bali photographed from anywhere: tools/window.sh 40 <log> --script res://bali_shots.gd -- <file> clip:time:name:camx,camy,camz:tox,toy,toz:fov ...   (metres, he looks along -z, his right is +x); size: PX PY
const Poses := preload("res://poses.gd")
const Kit := preload("res://desiri_look/look.gd")
func _initialize() -> void: _run()
func v(s: String) -> Vector3: var q := s.split(","); return Vector3(float(q[0]), float(q[1]), float(q[2]))
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var e := func(n: String, d: int) -> int: return int(OS.get_environment(n)) if OS.get_environment(n) else d
	var view := SubViewport.new(); view.size = Vector2i(e.call("PX", 640), e.call("PY", 640)); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; view.own_world_3d = true; root.add_child(view)
	Kit.setup(); var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132"); var we := WorldEnvironment.new(); we.environment = env; view.add_child(we); var cam := Camera3D.new(); cam.near = 0.02; view.add_child(cam); cam.position = Vector3(0, 1, 5)
	var sun := Kit.sun(); view.add_child(sun); sun.light_color = Color("eef5e0"); sun.light_energy = 0.74; sun.directional_shadow_max_distance = 6
	var me := Poses.load_glb("res://" + a[0]); view.add_child(me)
	for i in 2: await process_frame
	Poses.dress(me); var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]
	for i in range(1, a.size()):
		var p := a[i].split(":"); ap.play(p[0]); ap.seek(float(p[1]), true); ap.pause(); cam.look_at_from_position(v(p[3]), v(p[4])); cam.fov = float(p[5]); var f := cam.position - v(p[4]); sun.rotation = Vector3(-0.70, atan2(f.x, f.z) - 0.45, 0)
		for q in me.find_children("Spear", "", true, false): q.visible = not p[0] in ["fist", "open_guard"]
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://out/shot-%s.png" % p[2])
	quit()
