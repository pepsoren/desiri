extends Node3D
## A walk through a map for a film, at eye height and at a walking pace.
##   tests/motion/window.sh 200 <log> --audio-driver Dummy --fixed-fps 30 --resolution 1280x720 --write-movie <file.avi> res://tests/look/tour.tscn -- --map=ring --path=<points.json, every .25 m> [--speed=5.2]
##   --check=1, without a window: only where the way comes closer than 0.45 m to anything
const Terrain := preload("res://map/terrain_map.gd")
var args := {}
var points: Array
var cam := Camera3D.new()
var gone := 0.0
var speed := 5.2
var look := Vector3.ZERO
var wait := 20


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	speed = float(args.get("speed", "5.2"))
	points = JSON.parse_string(FileAccess.get_file_as_string(args.path))
	MapData.use(args.map)
	var map := Terrain.new()
	map.terrain = MapData.ground(args.map)
	add_child(map)
	map.doors_open = true
	var cart: Node3D = load("res://map/cart.tscn").instantiate()
	add_child(cart)
	cart.transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
	if args.has("check"):
		_check()
		return
	cam.fov = 72
	cam.far = 1200
	add_child(cam)
	cam.current = true
	get_viewport().msaa_3d = Viewport.MSAA_4X
	look = _at(6.0) - _at(0.0)
	_put(1.0)


func _at(d: float) -> Vector3:
	var f := clampf(d / 0.25, 0.0, points.size() - 1.001)
	var a: Array = points[int(f)]
	var b: Array = points[int(f) + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), f - int(f))


func _put(share: float) -> void:
	var here := _at(gone)
	var to := (_at(gone + 6.5) - here) * Vector3(1, 0.6, 1)
	if to.length() > 1.5:
		look = look.lerp(to.normalized(), share).normalized()
	var eye := here + Vector3.UP * (1.62 + 0.018 * sin(gone * 2.9))
	cam.look_at_from_position(eye, eye + look)


func _process(delta: float) -> void:
	if wait > 0:
		wait -= 1
		return
	gone += speed * delta
	_put(1.0 - exp(-4.0 * delta))
	if gone > (points.size() - 1) * 0.25 - 1.0:
		get_tree().quit()


func _check() -> void:
	set_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = 0.45
	q.shape.height = 1.2
	q.collision_mask = 1 | 16
	for i in points.size():
		q.transform.origin = Vector3(points[i][0], points[i][1] + 1.15, points[i][2])
		if get_world_3d().direct_space_state.intersect_shape(q, 1):
			print("near %d (%.1f, %.1f, %.1f)" % [i, points[i][0], points[i][1], points[i][2]])
	print("checked %d" % points.size())
	get_tree().quit()
