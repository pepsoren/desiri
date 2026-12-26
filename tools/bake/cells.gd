extends RefCounted
## The floor in half-metre cells, every level of it, and from which to which one can walk.

const C := Terrain.CELL
const STEPS := Terrain.STEPS
const PEOPLE := 1 | 32
const STEEP := 0.70 # least floor_normal.y to stand on
const SLOPE := 1.05 # metres up per metre
const STUB := 0.10 # and this much of a step on top
const LEDGE := 0.6 # one can step down this far without noticing

var x0 := 0
var z0 := 0
var nx := 0
var nz := 0
var starts := PackedInt32Array()
var ys := PackedFloat32Array()
var bits := PackedByteArray()
var marks := PackedByteArray()
var column := PackedInt32Array() # cell -> its column
var steps := 0

var _space: PhysicsDirectSpaceState3D
var _low := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _body := PhysicsShapeQueryParameters3D.new()


func _init(space: PhysicsDirectSpaceState3D, plan: Dictionary) -> void:
	_space = space
	_low = plan.low
	x0 = floori(plan.box[0] / C)
	z0 = floori(plan.box[1] / C)
	nx = -2 * x0
	nz = -2 * z0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.5
	_body.shape = shape
	_body.collision_mask = PEOPLE


func hit(from: Vector3, to: Vector3, mask := 1) -> Dictionary:
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = mask
	return _space.intersect_ray(_ray)


## Whether a body has room with its feet on the floor at `p`.
func fits(p: Vector3, normal_y := 1.0) -> bool:
	_body.transform.origin = p + Vector3(0, 0.75 + 0.27 + 0.4 / normal_y - 0.4, 0)
	return _space.intersect_shape(_body, 1).is_empty()


func find() -> void:
	starts.resize(nx * nz + 1)
	for iz in nz:
		for ix in nx:
			var c := iz * nx + ix
			starts[c] = ys.size()
			var at := Vector3((x0 + ix + 0.5) * C, 40.0, (z0 + iz + 0.5) * C)
			var levels := []
			while at.y > _low:
				var h := hit(at, Vector3(at.x, _low, at.z))
				if h.is_empty():
					break
				at.y = h.position.y - 0.02
				if h.normal.y >= STEEP and fits(h.position, h.normal.y):
					levels.append(h.position.y)
			for y: float in levels:
				ys.append(y)
				column.append(c)
	starts[nx * nz] = ys.size()
	bits.resize(ys.size())
	marks.resize(ys.size())


func middle(i: int) -> Vector3:
	var c := column[i]
	return Vector3((x0 + c % nx + 0.5) * C, ys[i], (z0 + c / nx + 0.5) * C)


## The cell `step` columns away nearest in height to `y`, or -1.
func beside(i: int, step: Vector2i, y: float, above: float, below: float) -> int:
	var x := column[i] % nx + step.x
	var z := column[i] / nx + step.y
	if x < 0 or z < 0 or x >= nx or z >= nz:
		return -1
	return level(z * nx + x, y, above, below)


## The cell of a column between `y` - below and `y` + above, nearest to y.
func level(c: int, y: float, above: float, below: float) -> int:
	var best := -1
	var off := INF
	for i in range(starts[c], starts[c + 1]):
		var d := ys[i] - y
		if d <= above and d >= -below and absf(d) < off:
			off = absf(d)
			best = i
	return best


func at(p: Vector3, above := 1.0, below := 1.0) -> int:
	var x := floori(p.x / C) - x0
	var z := floori(p.z / C) - z0
	if x < 0 or z < 0 or x >= nx or z >= nz:
		return -1
	return level(z * nx + x, p.y, above, below)


## The nearest cell to `p` within `reach` cells that `good` likes.
func near(p: Vector3, reach := 4, good := Callable()) -> int:
	var best := -1
	var off := INF
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var i := at(p + Vector3(dx, 0, dz) * C, 1.5, 1.5)
			if i >= 0 and (not good.is_valid() or good.call(i)):
				var d := middle(i).distance_to(p)
				if d < off:
					off = d
					best = i
	return best


## The same cell on the other half, or -1.
func twin(i: int) -> int:
	return at(MapData.rotate_point(middle(i)), 0.4, 0.4)


func connect_all() -> void:
	for i in ys.size():
		for k in 4:
			var d := C if k % 2 == 0 else C * 1.4143
			for j: int in _levels_beside(i, STEPS[k], d * SLOPE + STUB + LEDGE):
				var ways := _step(i, j, d)
				if ways & 1:
					bits[i] |= 1 << k
				if ways & 2:
					bits[j] |= 1 << (k + 4)
				steps += (ways & 1) + (ways >> 1)


func _levels_beside(i: int, step: Vector2i, within: float) -> Array:
	var x := column[i] % nx + step.x
	var z := column[i] / nx + step.y
	if x < 0 or z < 0 or x >= nx or z >= nz:
		return []
	var c := z * nx + x
	return range(starts[c], starts[c + 1]).filter(func(j: int) -> bool: return absf(ys[j] - ys[i]) <= within)


## 1: one can walk from a to b, 2: from b to a. `d`: metres between them.
func _step(a: int, b: int, d: float) -> int:
	var from := middle(a)
	var to := middle(b)
	if hit(from + Vector3(0, 0.45, 0), to + Vector3(0, 0.45, 0), PEOPLE):
		return 0
	var last := from.y
	var out := 3
	var top := maxf(from.y, to.y) + 0.45
	for n in range(1, 5):
		var y := to.y
		if n < 4:
			var p := from.lerp(to, n / 4.0)
			var h := hit(Vector3(p.x, top, p.z), Vector3(p.x, minf(from.y, to.y) - 1.0, p.z))
			if h.is_empty():
				return 0
			y = h.position.y
		var rise := y - last
		var most := d / 4.0 * SLOPE + STUB
		if rise > most:
			out &= 2 if rise <= LEDGE else 0
		elif rise < -most:
			out &= 1 if rise >= -LEDGE else 0
		last = y
	return out


func packed() -> Dictionary:
	return {"x0": x0, "z0": z0, "nx": nx, "nz": nz, "starts": starts, "ys": ys, "bits": bits, "marks": marks}
