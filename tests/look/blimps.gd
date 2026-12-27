extends Node3D
## The airships as people see them: how much of the time an ad is in sight from the ways of a map, and pictures.
## tests/motion/window.sh 55 <log> --audio-driver Dummy res://tests/look/blimps.tscn -- --out=<folder> --map=city|hill
const Terrain := preload("res://map/terrain_map.gd")
const MapData := preload("res://map/map_data.gd")

var args := {}
var cam := Camera3D.new()
var view := SubViewport.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(args.out)
	MapData.use(args.map)
	view.size = Vector2i(1600, 900)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	add_child(view)
	var map: Node3D = load("res://map/map.tscn").instantiate() if args.map == "city" else Terrain.new()
	if args.map != "city":
		map.terrain = MapData.ground(args.map)
	view.add_child(map)
	view.add_child(cam)
	cam.far = 400
	cam.current = true
	var blimps: Node3D = map.find_child("Blimps", true, false)
	blimps.set_process(false)
	for i in 4:
		await get_tree().physics_frame
	var space := map.get_world_3d().direct_space_state
	var ways := MapData.waypoints()
	var seen := [0, 0]
	var tries := 0
	var best := {} # ship -> [[how near, eye, time]]
	for t in 35:
		blimps.show_at(t * 3.0)
		for w in range(0, ways.size(), 3):
			var eye := ways[w] + Vector3(0, 1.7, 0)
			tries += 1
			for i in 2:
				var ad: Node3D = blimps._ships[i].find_child("ad_left", true, false)
				var at := (ad as MeshInstance3D).global_transform * (ad as MeshInstance3D).get_aabb().get_center()
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, 1)).is_empty():
					seen[i] += 1
					var side := absf((at - eye).normalized().dot(ad.global_basis.x)) # seen flat, not from its end
					best.get_or_add(i, []).append([side - absf((at - eye).normalized().y - 0.45), eye, t * 3.0, at])
	print("in sight: grapple %d%%, tether %d%% of the time, from %d places" % [100 * seen[0] / tries, 100 * seen[1] / tries, ways.size() / 3])
	for i in 2:
		var list: Array = best[i]
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for k in 2:
			var shot: Array = list[k * list.size() / 6]
			blimps.show_at(shot[2])
			cam.fov = 80
			cam.look_at_from_position(shot[1], shot[1] + ((shot[3] - shot[1]) * Vector3(1, 0.62, 1)))
			await _save("%s_%s%d" % [args.map, ["grapple", "tether"][i], k])
		blimps.show_at(20.0)
		var ship: Node3D = blimps._ships[i]
		cam.fov = 50
		cam.look_at_from_position(ship.global_transform * Vector3(38, -14, -4 if i == 0 else 8), ship.global_transform * Vector3(0, -4.5, 0 if i == 0 else 15))
		await _save("%s_%s_near" % [args.map, ["grapple", "tether"][i]])
	# what they cost: the same view with and without them, both in it
	blimps.show_at(20.0)
	cam.fov = 80
	cam.look_at_from_position(Vector3(0, 90, 95), Vector3(0, 45, 0))
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	for on: bool in [true, false]:
		blimps.visible = on
		var gpu := 0.0
		for i in 90:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()) if i >= 30 else 0.0
		print("%s: %.2f ms on the card" % ["with them" if on else "without", gpu / 60])
	get_tree().quit()


func _save(shot: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(str(args.out).path_join(shot + ".png"))
