extends SceneTree
## Pictures of the shut gates of crew 0, from inside and outside, to see that they fill their openings:
##   tests/motion/window.sh 60 <log> --audio-driver Dummy --script res://tests/look/gates.gd -- <folder> [map,map]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	for key: String in (a[1] if a.size() > 1 else "ring,valla,hill").split(","):
		MapData.use(key)
		var view := SubViewport.new()
		view.size = Vector2i(1280, 720)
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var map: Node3D = load("res://map/terrain_map.gd").new()
		map.terrain = MapData.ground(key)
		map.doors_open = false
		view.add_child(map)
		var camera := Camera3D.new()
		camera.fov = 80
		camera.far = 300
		view.add_child(camera)
		camera.current = true
		map.set_viewer(0, false)
		var n := 0
		for d: Dictionary in MapData.doors():
			if d.crew != 0:
				continue
			for side: float in [5.5, -5.5]:
				var pose: Transform3D = d.pose
				camera.look_at_from_position(pose * Vector3(0.8, 1.7, side), pose * Vector3(0, 2.4, 0))
				for i in 8:
					await process_frame
				await RenderingServer.frame_post_draw
				view.get_texture().get_image().save_jpg(a[0].path_join("%s_%d_%s.jpg" % [key, n, "in" if side > 0 else "out"]), 0.9)
			n += 1
		view.queue_free()
		await process_frame
	print("done")
	quit()
