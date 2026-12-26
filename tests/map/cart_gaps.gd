extends SceneTree
## Can a person get past the cart wherever it goes? For every metre of the three routes and at rest in a base:
## round it on foot, round it with a jump, by another way, or over it; and which tunnel doors and base entrances
## it stands in front of. The other half of the map is the same turned round, so crew 0's routes are enough.
##   godot --headless --path . --script res://tests/map/cart_gaps.gd [-- 0.5]      every half metre
##   ... -- fat 0.8     for somebody 1.6 m wide, to see where it gets tight (a person is 0.8 m wide)
##   ... -- wide        with a cart three times as wide, to see that this can fail

const Cart := preload("res://sim/cart.gd")
const CELL := 0.25
const X0 := -82.0
const NX := 420 # to x = 23
const Z0 := -25.5
const NZ := 204

var space: PhysicsDirectSpaceState3D
var floors := {} # column -> [[y, ...]] a person can stand on
var _fat := Tuning.PLAYER_RADIUS # half as wide as whoever has to get past
var _shape := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	var map: Node3D = load("res://map/map.tscn").instantiate()
	root.add_child(map)
	map.doors_open = true
	for i in 3:
		await physics_frame
	space = root.get_world_3d().direct_space_state
	var args := OS.get_cmdline_user_args()
	if "fat" in args:
		_fat = float(args[args.find("fat") + 1])
	_shape.radius = _fat + 0.02
	_shape.height = maxf(Tuning.PLAYER_HEIGHT, _shape.radius * 2)
	_query.shape = _shape
	_query.collision_mask = 1 | MapData.ALL_BARRIERS
	for i in NX * NZ:
		_column(i)
	print("%d columns" % floors.size())
	var every := 1.0
	var wide := "wide" in args
	if args and args[-1].is_valid_float() and "fat" not in args:
		every = float(args[-1])
	for route in 3:
		var path := MapData.route_path(0, route)
		var length := MapData.path_length(path)
		var tight := []
		var doors := {}
		var s := 0.0
		while s <= length + every:
			var at := minf(s, length)
			var pose := MapData.cart_pose(path, at)
			if wide:
				pose.basis.x *= 3.0
			var how := _past(pose)
			if how != "round":
				tight.append([at, pose.origin, how])
			for name: String in _shut(pose):
				doors.get_or_add(name, []).append(at)
			s += every
		print("route %d, %.0f m: %d places where nobody can simply walk round" % [route, length, tight.size()])
		var i := 0
		while i < tight.size(): # joined into stretches
			var j := i
			while j + 1 < tight.size() and tight[j + 1][2] == tight[i][2] and tight[j + 1][0] - tight[j][0] < every * 1.5:
				j += 1
			print("  %5.1f to %5.1f m, %s to %s: %s" % [tight[i][0], tight[j][0], tight[i][1].snapped(Vector3.ONE * 0.1), tight[j][1].snapped(Vector3.ONE * 0.1), tight[i][2]])
			i = j + 1
		for name: String in doors:
			print("  shuts %s from %.1f to %.1f m" % [name, doors[name][0], doors[name][-1]])
	quit()


func _at(i: int) -> Vector3:
	return Vector3(X0 + (i % NX + 0.5) * CELL, 0, Z0 + (i / NX + 0.5) * CELL)


func _index(p: Vector3) -> int:
	return clampi(int((p.x - X0) / CELL), 0, NX - 1) + NX * clampi(int((p.z - Z0) / CELL), 0, NZ - 1)


func _column(i: int) -> void:
	var p := _at(i)
	var y := 8.0
	var list := []
	for n in 6:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y, p.z), Vector3(p.x, -1, p.z), 1))
		if not hit:
			break
		if hit.normal.y > 0.7 and _fits(hit.position):
			list.append(hit.position.y)
		y = hit.position.y - 0.05
	if list:
		floors[i] = list


func _fits(feet: Vector3) -> bool:
	_query.transform.origin = feet + Vector3(0, _shape.height / 2 + 0.1, 0)
	return space.intersect_shape(_query, 1).is_empty()


func _nearest(p: Vector3, blocked: Dictionary) -> Vector2i:
	var best := Vector2i(-1, 0)
	var far := 2.0
	for dx in range(-6, 7):
		for dz in range(-6, 7):
			var i := _index(p + Vector3(dx * CELL, 0, dz * CELL))
			for k in floors.get(i, []).size():
				var node := Vector2i(i, k)
				var d := (_at(i) + Vector3(0, floors[i][k], 0)).distance_to(p)
				if d < far and not blocked.has(node):
					far = d
					best = node
	return best


## Walks from node to node; `up` is how high a step may be, `reach` how far from `middle`.
func _joined(from: Vector2i, to: Vector2i, blocked: Dictionary, up: float, middle: Vector3, reach: float) -> bool:
	if from.x < 0 or to.x < 0:
		return false
	var seen := {from: true}
	var open := [from]
	while open:
		var at: Vector2i = open.pop_back()
		if at == to:
			return true
		var y: float = floors[at.x][at.y]
		for step: int in [1, -1, NX, -NX]:
			var i := at.x + step
			if not floors.has(i):
				continue
			var p := _at(i)
			if Vector2(p.x - middle.x, p.z - middle.z).length() > reach:
				continue
			for k in floors[i].size():
				var node := Vector2i(i, k)
				var rise: float = floors[i][k] - y
				if not seen.has(node) and not blocked.has(node) and rise <= up and rise >= -up:
					seen[node] = true
					open.append(node)
	return false


func _blocked(pose: Transform3D) -> Dictionary:
	var out := {}
	for dx in range(-16, 17):
		for dz in range(-16, 17):
			var i := _index(pose.origin + Vector3(dx * CELL, 0, dz * CELL))
			for k in floors.get(i, []).size():
				if Cart.press(_at(i) + Vector3(0, floors[i][k], 0), pose, _fat - Tuning.PLAYER_RADIUS)[0] > 0.0:
					out[Vector2i(i, k)] = true
	return out


func _past(pose: Transform3D) -> String:
	var blocked := _blocked(pose)
	var ahead := _nearest(pose * Vector3(0, 0, -3.4), blocked)
	var behind := _nearest(pose * Vector3(0, 0, 3.4), blocked)
	if ahead.x < 0 or behind.x < 0:
		return "end of the line" # against the wall of a base
	if _joined(ahead, behind, blocked, 0.15, pose.origin, 7.0):
		return "round"
	var ways: Array[String] = []
	if _joined(ahead, behind, blocked, 1.4, pose.origin, 7.0):
		ways.append("round with a jump")
	if _joined(ahead, behind, blocked, 0.15, Vector3.ZERO, INF):
		ways.append("another way")
	var clear := true
	for z in range(-4, 5):
		clear = clear and _fits(pose * Vector3(0, Tuning.CART_LOAD.y, z * 0.5))
	if clear:
		ways.append("over it")
	return ", ".join(ways) if ways else "NO WAY"


## Doors whose way out is cut off from the rest of the map while the cart stands here.
func _shut(pose: Transform3D) -> Array[String]:
	var out: Array[String] = []
	var spots := {}
	for room in 2:
		var doors := MapData.room_doors(0, room)
		for d in doors.size():
			spots["tunnel door %d %d" % [room, d]] = doors[d].out
	for d in MapData.doors():
		if d.crew == 0:
			var c: Vector3 = (d.box as AABB).get_center()
			spots["base entrance z %.0f" % c.z] = Vector3(c.x + 1.2, 0, c.z)
	for name: String in spots:
		if pose.origin.distance_to(spots[name]) > 9.0:
			continue
		var blocked := _blocked(pose)
		var from := _nearest(spots[name], {})
		if blocked.has(from) or not _joined(from, _nearest(Vector3(-40, 0, -1), blocked), blocked, 0.15, Vector3.ZERO, INF):
			out.append(name)
	return out
