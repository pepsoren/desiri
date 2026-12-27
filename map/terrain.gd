class_name Terrain
extends RefCounted
## A map that is free ground instead of boxes, from the files in map/<key>/:
##   plan.json   the layout, by hand: routes, base, gates, tunnel rooms (crew 0's half; the other is it turned)
##   solid.bin   all that is solid, triangles; fence.bin the unseen edge that stops people but not shots
##   baked.bin   worked out from those two by tools/hill_bake.sh: door sizes, the floor cells, the ways
## MapData asks this one while such a map is up. Anything about solid things goes to the physics world.

const ROOM_FOR_STEP := 2.0 # metres between the entries of `walks`
const AHEAD := 6.0 # metres the cart goes on while somebody runs to it
const DOOR_T := 0.3
const POINT_REACH := 7.5
const TURN_IN := 7.0 # metres in which the cart turns from its place on the point into its way

# marks of a floor cell
const BASE0 := 1
const BASE1 := 2
const ROOM := 4 # a tunnel room, or its way out
const OUT := 8 # can be walked to from the bases
# steps of the cell grid, by bit
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const CELL := 0.5
const SHOULDER := 0.3

var key := ""
var plan := {}
var baked := {}
var low := -100.0 ## Whoever falls below this is gone.
var box := Rect2() ## What map.jpg covers: x, z.
var route_names: Array[String] = []
var base_middle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var base_radius := 0.0
var tactics := {} ## What the bots' plans need, for crew 0: tools/bake/tactics.gd says what.
var rooms_dug := true ## False while solid.bin has no tunnel rooms yet: nobody comes back in rock.
var space: PhysicsDirectSpaceState3D ## Of the world it stands in, set by map/terrain_map.gd.

var _paths := [[], []] # crew -> route -> points
var _lengths: Array[float] = []
var _doors: Array[Dictionary] = []
var _barriers: Array[Dictionary] = []
var _room_doors := [[], []] # home crew -> room -> doors
var _inside := [] # room -> door -> metres from the middle of its places out through that door
var _rooms: Array[Dictionary] = [] # crew 0's half: {cells: Vector2i -> floor, box: AABB}
var _spots := [[], []]
var _spawns := [PackedVector3Array(), PackedVector3Array()]
# the floor cells
var _x0 := 0
var _z0 := 0
var _nx := 0
var _nz := 0
var _starts := PackedInt32Array()
var _ys := PackedFloat32Array()
var _bits := PackedByteArray()
var _marks := PackedByteArray()


## HILL_FILES=res://map/other/ in the environment tries other files for the same map.
static func folder(of: String) -> String:
	var other := OS.get_environment("HILL_FILES")
	return other if other and of == "hill" else "res://map/%s/" % of


func _init(name: String, with_bake := true) -> void:
	key = name
	plan = JSON.parse_string(FileAccess.get_file_as_string(folder(key) + "plan.json"))
	low = plan.low
	box = Rect2(plan.box[0], plan.box[1], plan.box[2], plan.box[3])
	for n: String in plan.route_names:
		route_names.append(n)
	for route: Array in plan.routes:
		var points := PackedVector3Array()
		for p: Array in route:
			points.append(vec(p))
		_paths[0].append(points)
		_paths[1].append(_turned(points))
		_lengths.append(MapData.path_length(points))
	if with_bake:
		var file := FileAccess.open_compressed(folder(key) + "baked.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file:
			baked = file.get_var()
			_take(baked)
		else:
			push_error("map/%s/baked.bin is missing: run tools/hill_bake.sh" % key)


static func vec(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


static func _turned(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in points:
		out.append(MapData.rotate_point(p))
	return out


## The triangles of solid.bin or fence.bin.
static func triangles(path: String) -> PackedVector3Array:
	var numbers := FileAccess.get_file_as_bytes(path).to_float32_array()
	var out := PackedVector3Array()
	out.resize(numbers.size() / 3)
	for i in out.size():
		out[i] = Vector3(numbers[i * 3], numbers[i * 3 + 1], numbers[i * 3 + 2])
	return out


func _take(b: Dictionary) -> void:
	base_radius = b.base.radius
	tactics = b.spots
	base_middle = [b.base.at, MapData.rotate_point(b.base.at)]
	_spawns = [b.spawns, _turned(b.spawns)]
	for gate: Dictionary in b.gates:
		for crew in 2:
			var d := _door(gate, crew, DOOR_T)
			d.crew = crew
			_doors.append(d)
	for i: int in b.rooms.size():
		var room: Dictionary = b.rooms[i]
		rooms_dug = rooms_dug and room.dug
		var extent := AABB(room.spots[0], Vector3.ZERO)
		for c: Vector2i in room.cells:
			extent = extent.expand(Vector3((c.x + 0.5) * CELL, room.cells[c], (c.y + 0.5) * CELL))
		_rooms.append({"cells": room.cells, "box": extent.grow(2.5)})
		var middle := Vector3.ZERO
		for p: Vector3 in room.spots:
			middle += p / room.spots.size()
		_inside.append(room.doors.map(func(d: Dictionary) -> float: return middle.distance_to(d.at) + d.at.distance_to(d.spot)))
		for home in 2:
			var doors: Array[Dictionary] = []
			for d: Dictionary in room.doors:
				doors.append(_door(d, home, MapData.BARRIER_T))
			_room_doors[home].append(doors)
			_spots[home].append(room.spots if home == 0 else _turned(room.spots))
	for home in 2:
		for i in _rooms.size():
			for k: int in _room_doors[home][i].size():
				var d: Dictionary = _room_doors[home][i][k]
				_barriers.append({"home_crew": home, "room": i, "door": k, "box": d.box, "pose": d.pose, "size": d.size})
	var g: Dictionary = b.grid
	_x0 = g.x0
	_z0 = g.z0
	_nx = g.nx
	_nz = g.nz
	_starts = g.starts
	_ys = g.ys
	_bits = g.bits
	_marks = g.marks


## A door as the game wants it. `pose`: on the floor in its middle, -z outward.
func _door(d: Dictionary, crew: int, thick: float) -> Dictionary:
	var turn := func(p: Vector3) -> Vector3: return p if crew == 0 else MapData.rotate_point(p)
	var pose := Transform3D(Basis.looking_at(turn.call(d.out)), turn.call(d.at))
	var size := Vector3(d.width, d.height, thick)
	var out := {"pose": pose, "size": size, "box": pose * AABB(Vector3(-size.x / 2, 0, -size.z / 2), size)}
	for k: String in ["spot", "face", "lamp"]:
		if d.has(k):
			out["out" if k == "spot" else k] = turn.call(d[k])
	if d.has("trail"):
		out.trail = d.trail if crew == 0 else _turned(d.trail)
	return out


## The picture from above, covering `box`.
func picture() -> Texture2D:
	return load(folder(key) + "map.jpg")


## The same as flat shapes, for the small map in the corner.
func plain_picture() -> Texture2D:
	return load(folder(key) + "mini.png")


# ---- what MapData asks

func doors() -> Array[Dictionary]:
	return _doors


func room_doors(home_crew: int, room: int) -> Array[Dictionary]:
	return _room_doors[home_crew][room]


func barriers() -> Array[Dictionary]:
	return _barriers


func base_spawns(crew: int) -> PackedVector3Array:
	return _spawns[crew]


func tunnel_spots(home_crew: int, room: int) -> PackedVector3Array:
	return _spots[home_crew][room]


func room_of(home_crew: int, p: Vector3) -> int:
	var at := p if home_crew == 0 else MapData.rotate_point(p)
	for i in _rooms.size():
		var r := _rooms[i]
		if (r.box as AABB).has_point(at):
			var floor_y: float = r.cells.get(Vector2i(floori(at.x / CELL), floori(at.z / CELL)), INF)
			if at.y > floor_y - 0.8 and at.y < floor_y + 2.6 and not _just_outside(i, at):
				return i
	return -1


## The rim of a room's cells reaches out through its doors.
func _just_outside(room: int, at: Vector3) -> bool:
	for d: Dictionary in _room_doors[0][room]:
		var p: Vector3 = (d.pose as Transform3D).affine_inverse() * at
		if p.z < 0.0 and p.z > -2.0 and absf(p.x) < d.size.x / 2.0 + 1.0:
			return true
	return false


func in_base(crew: int, p: Vector3) -> bool:
	var m := base_middle[crew]
	return Vector2(p.x - m.x, p.z - m.z).length() < base_radius and p.y > m.y - 2.0 and p.y < m.y + 9.0


func route_path(crew: int, route: int) -> PackedVector3Array:
	return _paths[crew][route]


func route_length(route: int) -> float:
	return _lengths[route]


## The cart stands across the point the same way whoever takes it and wherever it goes from there; it turns
## into its path on the first metres. So neither a capture nor a change of route turns it on the spot.
func cart_pose(path: PackedVector3Array, s: float) -> Transform3D:
	var half := Tuning.CART_SIZE.z / 2
	var here := MapData.path_point(path, s)
	var front := MapData.path_point(path, s + half)
	var back := MapData.path_point(path, maxf(s - half, 0.0))
	if s < half: # as if it had come straight on to the point
		back = path[0] - (front - path[0]).normalized() * (half - s)
		back.y = path[0].y
	var dir := front - back
	here.y = maxf(here.y, (front.y + back.y) / 2)
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := atan2(dir.y, Vector2(dir.x, dir.z).length()) * smoothstep(0.0, half, s) # level on the point, the same for both crews
	if s < TURN_IN:
		var axis := PI / 2 if path[path.size() - 1].x < 0.0 else -PI / 2
		yaw = lerp_angle(axis, yaw, smoothstep(0.0, TURN_IN, s))
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), here)


# ---- the tunnel rooms and the cart

## The room to come back in while the cart is `s` metres out on `route`: the one with the shorter run to where
## the cart will be.
func room_for(route: int, s: float) -> int:
	var best := 0
	var least := INF
	for room in _rooms.size():
		for door: int in _room_doors[0][room].size():
			var d := door_walk(room, door, route, s)
			if d < least:
				least = d
				best = room
	return best


## Metres on foot from the middle of a room out through one of its doors to the cart's way a little ahead of `s`.
func door_walk(room: int, door: int, route: int, s: float) -> float:
	var list: PackedFloat32Array = baked.walks[room][door][route]
	var at := clampf(minf(s + AHEAD, _lengths[route]) / ROOM_FOR_STEP, 0.0, list.size() - 1.0)
	return _inside[room][door] + lerpf(list[floori(at)], list[ceili(at)], at - floorf(at))


# ---- the floor cells

## The floor cell under `p` (feet, or up to `above` over the floor and `below` under it), or -1.
func cell_at(p: Vector3, above := 1.2, below := 0.7) -> int:
	return cell_in(floori(p.x / CELL) - _x0, floori(p.z / CELL) - _z0, p.y, above, below)


func cell_in(ix: int, iz: int, y: float, above: float, below: float) -> int:
	if ix < 0 or iz < 0 or ix >= _nx or iz >= _nz:
		return -1
	var column := iz * _nx + ix
	var best := -1
	var off := INF
	for i in range(_starts[column], _starts[column + 1]):
		var d := y - _ys[i]
		if d < above and d > -below and absf(d) < off:
			off = absf(d)
			best = i
	return best


## A free floor cell next to `p` when the one under it has no room to stand, or -1.
func cell_near(p: Vector3) -> int:
	var at := cell_at(p)
	if at >= 0:
		return at
	var best := -1
	var off := INF
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var q := p + Vector3(dx, 0, dz) * CELL
			var i := cell_at(q)
			if i >= 0:
				var middle := Vector2((floorf(q.x / CELL) + 0.5) * CELL, (floorf(q.z / CELL) + 0.5) * CELL)
				var d := middle.distance_to(Vector2(p.x, p.z)) + absf(_ys[i] - p.y)
				if d < off:
					off = d
					best = i
	return best


func cell_y(i: int) -> float:
	return _ys[i]


func cell_marks(i: int) -> int:
	return _marks[i]


## Floor that can be walked to from the bases, no more than a step from `p`.
func trodden(p: Vector3) -> bool:
	var i := cell_near(p)
	return i >= 0 and _marks[i] & OUT != 0


## Whether one can walk straight over the floor from `a` to `b` with a shoulder's room on both sides.
func open_way(a: Vector3, b: Vector3) -> bool:
	if not straight(a, b):
		return false
	var side := Vector3(a.z - b.z, 0, b.x - a.x).normalized() * SHOULDER
	var steps := ceili(Vector2(b.x - a.x, b.z - a.z).length() / CELL)
	var y := a.y
	for n in range(1, steps):
		var at := a.lerp(b, float(n) / steps)
		at.y = y
		var i := cell_near(at)
		if i < 0:
			return false
		y = _ys[i]
		if _bits[i] == 255: # nothing within half a metre of the cell
			continue
		at.y = y
		if cell_at(at + side) < 0 or cell_at(at - side) < 0:
			return false
	return true


## The same cell by cell, however narrow.
func straight(a: Vector3, b: Vector3) -> bool:
	var i := cell_near(a)
	if i < 0:
		return false
	var x := floori(a.x / CELL) - _x0
	var z := floori(a.z / CELL) - _z0
	var y := _ys[i]
	if cell_at(a) < 0: # start from the free one beside it
		var c := _column_of(i, x, z)
		x = c.x
		z = c.y
	var end := Vector2i(floori(b.x / CELL) - _x0, floori(b.z / CELL) - _z0)
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var steps := ceili(flat.length() / (CELL * 0.5))
	for n in range(1, steps + 1):
		var f := float(n) / steps
		var nx := floori((a.x + flat.x * f) / CELL) - _x0
		var nz := floori((a.z + flat.y * f) / CELL) - _z0
		var step := Vector2i(nx - x, nz - z)
		if step == Vector2i.ZERO:
			continue
		if absi(step.x) > 1 or absi(step.y) > 1:
			return false
		if _bits[i] & 1 << STEPS.find(step) == 0:
			return Vector2i(x, z) != end and (end - Vector2i(x, z)).length_squared() <= 2 and y - b.y < 0.8 and b.y - y < 0.35 # the last bit: something to stand against
		i = cell_in(nx, nz, y, 0.9, 0.9)
		if i < 0:
			return false
		x = nx
		z = nz
		y = _ys[i]
	return absf(y - b.y) < 1.2


## Places to stand, a grid over every floor that can be walked to: not in the bases or the tunnel rooms.
func stands() -> PackedVector3Array:
	var out := PackedVector3Array()
	for iz in range(0, _nz, 3):
		for ix in range(0, _nx, 3):
			var c := iz * _nx + ix
			for i in range(_starts[c], _starts[c + 1]):
				if _marks[i] == OUT and _bits[i] == 255:
					out.append(Vector3((_x0 + ix + 0.5) * CELL, _ys[i], (_z0 + iz + 0.5) * CELL))
	return out


func _column_of(i: int, x: int, z: int) -> Vector2i:
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := (z + dz) * _nx + x + dx
			if x + dx >= 0 and x + dx < _nx and z + dz >= 0 and z + dz < _nz and i >= _starts[c] and i < _starts[c + 1]:
				return Vector2i(x + dx, z + dz)
	return Vector2i(x, z)


# ---- the physics world

## True if anything solid (not doors) is between a and b.
func segment_blocked(a: Vector3, b: Vector3, mask := 1) -> bool:
	return space != null and not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask)).is_empty()


## Whether anything solid comes within `radius` of a point.
func touches(p: Vector3, radius: float) -> bool:
	if space == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.transform.origin = p
	query.collision_mask = 1
	return not space.intersect_shape(query, 1).is_empty()


## Whether there is something over `p` within `reach` metres.
func roofed(p: Vector3, reach := 7.0) -> bool:
	return segment_blocked(p, p + Vector3.UP * reach)


## The height of what is over `p`, INF if nothing is within `reach` metres.
func roof_above(p: Vector3, reach: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * reach, 1)) if space else {}
	return hit.position.y if hit else INF


## The floor under `p`, or -INF.
func floor_below(p: Vector3, reach := 40.0) -> float:
	if space == null:
		return -INF
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * reach, 1))
	return hit.position.y if hit else -INF
