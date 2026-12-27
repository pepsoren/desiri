extends SceneTree
## Sella in her splash pose with the spore and three pods, for the painter. window.sh 40 <log> --script res://splash_view.gd
const P := preload("res://poses.gd")
const Kit := preload("res://desiri_look/look.gd")
func _initialize() -> void: _run()
func _run() -> void:
	var view := SubViewport.new(); view.size = Vector2i(1920, 1080); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_8X; view.own_world_3d = true; root.add_child(view)
	Kit.setup()
	var env := Kit.environment(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("183132")
	var we := WorldEnvironment.new(); we.environment = env; view.add_child(we)
	var sun := Kit.sun(); view.add_child(sun); sun.rotation_degrees = Vector3(-34, 146, 0); sun.directional_shadow_max_distance = 12; sun.light_color = Color("eef5e0"); sun.light_energy = 0.74
	var cam := Camera3D.new(); view.add_child(cam)
	var me := P.load_glb("res://out/sella_rigged.glb"); view.add_child(me)
	for i in 2: await process_frame
	P.dress(me); var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]; ap.play("splash"); ap.seek(0.0, true); ap.pause()
	for i in 2: await process_frame
	var sk: Skeleton3D = me.find_children("*", "Skeleton3D", true, false)[0]; var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("fingersR")).origin; print("hand ", hand)
	var up := hand + Vector3(0.0, 0.080, 0)
	for q: Array in [[up, 0.026], [up + Vector3(-0.42, 0.30, -0.1), 0.014], [up + Vector3(0.50, 0.05, 0.05), 0.013], [up + Vector3(0.36, 0.42, -0.2), 0.011], [up + Vector3(-0.60, -0.10, -0.1), 0.012]]:
		var b := MeshInstance3D.new(); var m := SphereMesh.new(); m.radius = q[1]; m.height = q[1] * 2.0; b.mesh = m; b.material_override = Kit.glow(Color("ffe3e4"), 1.7); view.add_child(b); b.position = q[0]
	for q: Array in [[Vector3(-0.42, 0.0, -0.28), 1.15, 14.0], [Vector3(0.36, 0.0, -0.36), 0.95, -14.0], [Vector3(0.62, 0.0, -0.05), 1.25, -10.0]]:
		var pod := P.load_glb("res://out/sella_pod_done.glb"); view.add_child(pod); pod.position = q[0]; pod.scale = Vector3.ONE * q[1]; pod.rotation_degrees.z = -q[2]; P.dress(pod)
	for v: Array in [["a", 176.0, 0.92, 2.75, 0.85, 28.0], ["face", 178.0, 0.95, 2.4, 0.98, 10.5], ["b", 164.0, 0.92, 2.75, 0.85, 28.0]]:
		var t := deg_to_rad(v[1]); cam.fov = v[5]; cam.look_at_from_position(Vector3(sin(t) * v[3], v[2], cos(t) * v[3]), Vector3(0, v[4], 0))
		for k in 5: await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://out/splash-sella-%s.png" % v[0])
	quit()
