extends Terrain
## The practice yard: a closed yard of 60 x 45 m for one person and their dummies. It is free ground like
## map/terrain.gd's, so every ability asks it the same questions as on the hill, but nothing is baked: the
## ground is boxes and wedges written down here, and the floor cells and ways are worked out as it is made.
## It is not in MapData.MAPS: no list, map turn or server offers it.
##
## x east, z south. The way in is the deck in the middle of the west side, looking east.

const HALF := Vector2(30.0, 22.5) ## The inside, x and z.
const WALL := 8.0
const SKY := 40.0 # the unseen edge goes on up over the walls, so nothing thrown or flung leaves

const DECK := 1.2 ## The deck one comes in on.
const LINE := Vector3(-19, 0, -17) ## Where one stands to shoot down the lane.
## Metres from the line, and how far to the side, so that no dummy stands in front of another.
const LANE: Array[Vector2] = [Vector2(5, 2.6), Vector2(10, -3.0), Vector2(15, 3.2), Vector2(20, -1.8), Vector2(30, 1.6), Vector2(40, -0.2)]
## [x, z from, z to, how]: those that go to and fro.
const WALKERS := [[-9.0, -9.0, 1.0, "walk"], [-3.0, -9.0, 1.0, "run"], [3.0, -9.0, 1.0, "jump"]]
const PIT := Vector3(16.5, 0, 3) ## The middle of the open ground inside the cart's loop.
const PIT_RADIUS := 7.5
const GROUP: Array[Vector2] = [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]
const FRIENDS: Array[Vector3] = [Vector3(-20, 0, 6), Vector3(-17.5, 0, 9)]
const SHOOTER := Vector3(-2, 0, 8)
const COVER := [-8.4, -7.6, 0.0, 1.3, 6.2, 8.8] ## Sacks to get behind from the one that shoots.
const STEP_UP := 1.75 ## One ledge of the climb: a jump into a wall reaches it, a plain one does not.
const CLIMB_X: Array[float] = [15.0, 19.0, 22.5, 26.0, 30.0] # the floor, then three ledges
const CLIMB_Z := Vector2(17.5, 20.5)
const RUN_Z := Vector2(19.5, 22.5)
const RUN_TOP := 1.6
## The platforms of the run, x from and to, with gaps of 2.5, 3.5 and 4.5 m.
const RUN: Array[Vector2] = [Vector2(-18, -14), Vector2(-11.5, -8.5), Vector2(-5, -2), Vector2(2.5, 5.5)]
const LEDGE := [5.5, 8.0, 2.8] # one more jump up: x from, to and its top
const STRAIGHT_Z := 15.5 ## A straight of 20 m for dashes, with a wall at its end.
const STRAIGHT_X := Vector2(-16, 4)

var boxes: Array[Dictionary] = [] ## {kind, box}: all that is solid and square.
var ramps: Array[Dictionary] = [] ## {kind, box, rise}: the slopes, see MapData.ramp_points().


func _init() -> void:
	super("yard", false)
	rooms_dug = false
	_build()
	# where one comes in
	var deck := PackedVector3Array()
	for p: Vector2 in [Vector2(-27.5, 0), Vector2(-27.5, -2), Vector2(-27.5, 2), Vector2(-26, -1), Vector2(-26, 1)]:
		deck.append(Vector3(p.x, DECK, p.y))
	_spawns = [deck, deck]
	base_middle = [deck[0], -deck[0]]
	route_names = ["Yard"]
	use_loop()
	_cells_from_boxes()
	baked = {"nav": _ways()}


func _box(kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	boxes.append({"kind": kind, "box": AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0))})


func _ramp(kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, rise: Vector3) -> void:
	ramps.append({"kind": kind, "box": AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0)), "rise": rise})


func _build() -> void:
	var x := HALF.x
	var z := HALF.y
	_box("floor", -x - 1, x + 1, -1, 0, -z - 1, z + 1)
	_box("wall", -x - 1, x + 1, 0, WALL, -z - 1, -z)
	_box("wall", -x - 1, x + 1, 0, WALL, z, z + 1)
	_box("wall", -x - 1, -x, 0, WALL, -z, z)
	_box("wall", x, x + 1, 0, WALL, -z, z)
	# the deck one comes in on, and the way down off it
	_box("deck", -x, -24, 0, DECK, -5, 5)
	_ramp("ramp", -24, -21, 0, DECK, -2.5, 2.5, Vector3.LEFT)
	# sacks between the way in and the dummy that shoots
	_box("sacks", COVER[0], COVER[1], COVER[2], COVER[3], COVER[4], COVER[5])
	# the end of the dash straight
	_box("old", STRAIGHT_X.y, STRAIGHT_X.y + 1.0, 0, 3.0, STRAIGHT_Z - 1.7, STRAIGHT_Z + 1.7)
	# the run: a slope up, platforms with gaps, a ledge a jump higher and a slope down
	_ramp("ramp", -22, RUN[0].x, 0, RUN_TOP, RUN_Z.x, RUN_Z.y, Vector3.RIGHT)
	for p in RUN:
		_box("block", p.x, p.y, 0, RUN_TOP, RUN_Z.x, RUN_Z.y)
	_box("block", LEDGE[0], LEDGE[1], 0, LEDGE[2], RUN_Z.x, RUN_Z.y)
	_ramp("ramp", LEDGE[1], 13.0, 0, LEDGE[2], RUN_Z.x, RUN_Z.y, Vector3.LEFT)
	# the climb: three ledges between two walls
	for i in range(1, CLIMB_X.size() - 1):
		_box("block", CLIMB_X[i], CLIMB_X[i + 1], 0, STEP_UP * i, CLIMB_Z.x, CLIMB_Z.y)
	_box("old", CLIMB_X[1], x, 0, 7.6, CLIMB_Z.x - 0.6, CLIMB_Z.x)
	_box("old", CLIMB_X[1], x, 0, 7.6, CLIMB_Z.y, z)


## A rounded rectangle as points, closed, from the middle of its east side southward: the cart waits there,
## out of the way of the view from the deck.
static func _loop(at: Rect2, r: float) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(at.end.x, 0, at.get_center().y)])
	# the middles of the four corner circles, and the angle each begins at
	for corner: Array in [[Vector2(at.end.x - r, at.end.y - r), 0.0], [Vector2(at.position.x + r, at.end.y - r), PI * 0.5],
			[Vector2(at.position.x + r, at.position.y + r), PI], [Vector2(at.end.x - r, at.position.y + r), PI * 1.5]]:
		for i in 9:
			var a: float = corner[1] + PI / 2.0 * i / 8.0
			var p: Vector2 = corner[0] + Vector2(cos(a), sin(a)) * r
			out.append(Vector3(p.x, 0, p.y))
	out.append(out[0])
	return out


## The cart's way round the pit, as it is in practice.
func use_loop() -> void:
	use_route(_loop(Rect2(7, -7.5, 19, 20.5), 4.0))


## Another way for the cart: the tutorial's, from the middle home.
func use_route(path: PackedVector3Array) -> void:
	_paths = [[path], [_turned(path)]]
	_lengths = [MapData.path_length(path)]
	MapData.edition += 1 # whatever was remembered of the old one


## The loop has no ends: whatever is past one comes round from the other.
func cart_pose(path: PackedVector3Array, s: float) -> Transform3D:
	if path[0].distance_to(path[path.size() - 1]) > 0.1:
		return super(path, s)
	var length := _lengths[0]
	var half := Tuning.CART_SIZE.z / 2.0
	var here := MapData.path_point(path, fposmod(s, length))
	var dir := MapData.path_point(path, fposmod(s + half, length)) - MapData.path_point(path, fposmod(s - half, length))
	return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), here)


## No tunnel rooms: nothing to come back in, and no doors for anything to keep clear of.
func room_doors(_home_crew: int, _room: int) -> Array[Dictionary]:
	return []


func tunnel_spots(_home_crew: int, _room: int) -> PackedVector3Array:
	return PackedVector3Array()


func picture() -> Texture2D:
	return null


func plain_picture() -> Texture2D:
	return null


# ---- the floor cells, as tools/bake would find them

## The height of a slope at a spot, or -INF beside it.
static func _height(ramp: Dictionary, x: float, z: float) -> float:
	var b: AABB = ramp.box
	if x < b.position.x or x > b.end.x or z < b.position.z or z > b.end.z:
		return -INF
	var rise: Vector3 = ramp.rise
	var share := (Vector3(x, 0, z) - Vector3(b.get_center().x, 0, b.get_center().z)).dot(rise) / absf(b.size.dot(rise.abs())) + 0.5
	return b.position.y + b.size.y * share


## Whether a body has room above the floor at (x, y, z).
func _room_at(x: float, y: float, z: float) -> bool:
	var body := AABB(Vector3(x - 0.3, y + 0.3, z - 0.3), Vector3(0.6, 1.5, 0.6))
	for item in boxes:
		if (item.box as AABB).intersects(body):
			return false
	for r in ramps:
		var b: AABB = r.box
		if not AABB(Vector3(b.position.x, body.position.y, b.position.z), Vector3(b.size.x, body.size.y, b.size.z)).intersects(body):
			continue
		for dx: float in [-0.3, 0.3]:
			for dz: float in [-0.3, 0.3]:
				if _height(r, clampf(x + dx, b.position.x, b.end.x), clampf(z + dz, b.position.z, b.end.z)) > y + 0.3:
					return false
	return true


func _floors(x: float, z: float) -> PackedFloat32Array:
	var tops: Array[float] = []
	for item in boxes:
		var b: AABB = item.box
		if x > b.position.x and x < b.end.x and z > b.position.z and z < b.end.z and b.end.y < 6.0:
			tops.append(b.end.y)
	for r in ramps:
		var y := _height(r, x, z)
		if y > -INF:
			tops.append(y)
	tops.sort()
	var out := PackedFloat32Array()
	for y in tops:
		if (out.is_empty() or y - out[-1] > 0.1) and _room_at(x, y, z):
			out.append(y)
	return out


func _cells_from_boxes() -> void:
	_x0 = floori(-HALF.x / CELL)
	_z0 = floori(-HALF.y / CELL)
	_nx = ceili(HALF.x / CELL) - _x0
	_nz = ceili(HALF.y / CELL) - _z0
	_starts.resize(_nx * _nz + 1)
	_ys = PackedFloat32Array()
	for iz in _nz:
		for ix in _nx:
			_starts[iz * _nx + ix] = _ys.size()
			_ys.append_array(_floors((_x0 + ix + 0.5) * CELL, (_z0 + iz + 0.5) * CELL))
	_starts[_nx * _nz] = _ys.size()
	_marks.resize(_ys.size())
	_marks.fill(OUT)
	_bits.resize(_ys.size())
	for iz in _nz:
		for ix in _nx:
			for i in range(_starts[iz * _nx + ix], _starts[iz * _nx + ix + 1]):
				var bits := 0
				for k in STEPS.size():
					var s := STEPS[k]
					if cell_in(ix + s.x, iz + s.y, _ys[i], 0.45, 0.45) < 0:
						continue
					# cornerwise only where both ways round are open too
					if s.x != 0 and s.y != 0 and (cell_in(ix + s.x, iz, _ys[i], 0.45, 0.45) < 0 or cell_in(ix, iz + s.y, _ys[i], 0.45, 0.45) < 0):
						continue
					bits |= 1 << k
				_bits[i] = bits


## The waypoints, every 2 m of floor, for the abilities that ask how far it is on foot.
func _ways() -> Dictionary:
	var points := PackedVector3Array()
	var at := {} # Vector2i of the grid of points -> [indexes]
	for iz in range(1, _nz, 4):
		for ix in range(1, _nx, 4):
			for i in range(_starts[iz * _nx + ix], _starts[iz * _nx + ix + 1]):
				if _bits[i] != 255:
					continue
				var key := Vector2i(ix / 4, iz / 4)
				if not at.has(key):
					at[key] = []
				at[key].append(points.size())
				points.append(Vector3((_x0 + ix + 0.5) * CELL, _ys[i], (_z0 + iz + 0.5) * CELL))
	var links := PackedInt32Array()
	for key: Vector2i in at:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			for a: int in at[key]:
				for b: int in at.get(key + step, []):
					if open_way(points[a], points[b]):
						links.append_array(PackedInt32Array([a, b, 0]))
	var places := PackedInt32Array()
	for i in range(0, points.size(), 4):
		places.append(i)
	return {"points": points, "places": places, "inside": {}, "links": links}
