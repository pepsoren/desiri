extends RefCounted
## What is over and under a point of the fixed map, for Morra's kite. On a map of free ground the physics
## world is asked.

static var _boxes: Array[AABB] = []
static var _wedges: Array = [] # [ramp, planes]
static var _barriers: Array[AABB] = []
## The same by squares of CELL metres, so a question looks at a handful of them and not at the whole map.
const CELL := 4.0
const EMPTY := [[], [], [], []]
const DEEP := 14.0 # metres down that count: over a drop its floor is there
const OPEN := 20.0 # metres up that count
static var _near := {} # Vector2i -> [boxes, wedges, hulls, barriers]


static func _load() -> void:
	if not _boxes.is_empty():
		return
	for item in MapData.solid_items():
		_boxes.append(item.box)
	for r in MapData.ramps():
		_wedges.append([r, MapData._wedge_planes(r)])
	for b in MapData.barriers():
		_barriers.append(b.box)
	for box in _boxes:
		_file(0, box, box)
	for w: Array in _wedges:
		_file(1, w[0].box, w)
	for h: Array in MapData.hull_shapes():
		_file(2, h[0], h[1])
	for box in _barriers:
		_file(3, box, box)


static func _file(kind: int, bounds: AABB, what: Variant) -> void:
	bounds = bounds.grow(0.05)
	for x in range(floori(bounds.position.x / CELL), floori(bounds.end.x / CELL) + 1):
		for z in range(floori(bounds.position.z / CELL), floori(bounds.end.z / CELL) + 1):
			var key := Vector2i(x, z)
			if not _near.has(key):
				_near[key] = [[], [], [], []]
			_near[key][kind].append(what)


static func _at(x: float, z: float) -> Array:
	return _near.get(Vector2i(floori(x / CELL), floori(z / CELL)), EMPTY)


## The floor under (x, z) as seen from height `y`: the highest top that is not above it.
static func floor_below(x: float, z: float, y: float) -> float:
	if MapData.terrain:
		return maxf(y - DEEP, MapData.terrain.floor_below(Vector3(x, y + 0.01, z), DEEP))
	_load()
	var best := 0.0
	var near := _at(x, z)
	for b: AABB in near[0]:
		if b.end.y > best and b.end.y <= y + 0.01 and x >= b.position.x and x <= b.end.x and z >= b.position.z and z <= b.end.z:
			best = b.end.y
	for w: Array in near[1]:
		var b: AABB = w[0].box
		if x < b.position.x or x > b.end.x or z < b.position.z or z > b.end.z:
			continue
		var rise: Vector3 = w[0].rise
		var length := absf(b.size.dot(rise.abs()))
		var share := clampf(0.5 + (Vector3(x, 0, z) - Vector3(b.get_center().x, 0, b.get_center().z)).dot(rise) / length, 0.0, 1.0)
		var h := b.position.y + share * b.size.y
		if h > best and h <= y + 0.01:
			best = h
	for planes: Array[Plane] in near[2]:
		var h := _span(planes, x, z).y
		if h > best and h <= y + 0.01:
			best = h
	return best


## From where to where the column at (x, z) is inside a sloped solid: y is -INF beside it.
static func _span(planes: Array[Plane], x: float, z: float) -> Vector2:
	var low := -INF
	var high := INF
	for p in planes:
		var d := p.d - p.normal.x * x - p.normal.z * z
		if absf(p.normal.y) < 0.001:
			if d < 0.0:
				return Vector2(INF, -INF)
		elif p.normal.y > 0.0:
			high = minf(high, d / p.normal.y)
		else:
			low = maxf(low, d / p.normal.y)
	return Vector2(low, high) if low < high else Vector2(INF, -INF)


static func inside(p: Vector3) -> bool:
	if MapData.terrain:
		return MapData.terrain.touches(p, 0.15)
	_load()
	for b: AABB in _at(p.x, p.z)[0]:
		if b.has_point(p):
			return true
	for planes: Array[Plane] in _at(p.x, p.z)[2]:
		var span := _span(planes, p.x, p.z)
		if p.y > span.x and p.y < span.y:
			return true
	return false


## Metres of air over the floor at height `floor` in the column at (x, z): INF under the open sky.
## A column that is solid at the floor already (a side of the kite over a wall) says nothing.
static func clear_above(x: float, z: float, floor: float) -> float:
	if MapData.terrain: # from chest height: beside her the ground may be higher
		var from_there := Vector3(x, floor + 1.5, z)
		var roof := MapData.terrain.roof_above(from_there, OPEN)
		return roof - floor if roof < INF else INF
	_load()
	var from := floor + 0.15
	if inside(Vector3(x, from, z)):
		return INF
	var lowest := INF
	for b: AABB in _at(x, z)[0]:
		if b.position.y > from and b.position.y < lowest and x >= b.position.x and x <= b.end.x and z >= b.position.z and z <= b.end.z:
			lowest = b.position.y
	for planes: Array[Plane] in _at(x, z)[2]:
		var foot := _span(planes, x, z).x
		if foot > from and foot < lowest:
			lowest = foot
	return lowest - floor if lowest < INF else INF


## Anything solid, or a tunnel door, between a and b.
static func blocked(a: Vector3, b: Vector3) -> bool:
	if MapData.terrain:
		return MapData.terrain.segment_blocked(a, b, MapData.ALL_BARRIERS | 1)
	_load()
	for x in range(floori(minf(a.x, b.x) / CELL), floori(maxf(a.x, b.x) / CELL) + 1):
		for z in range(floori(minf(a.z, b.z) / CELL), floori(maxf(a.z, b.z) / CELL) + 1):
			var near: Array = _near.get(Vector2i(x, z), EMPTY)
			for box: AABB in near[0]:
				if box.intersects_segment(a, b):
					return true
			for box: AABB in near[3]:
				if box.intersects_segment(a, b):
					return true
			for w: Array in near[1]:
				if MapData._segment_hits_convex(a, b, w[1]):
					return true
			for planes: Array[Plane] in near[2]:
				if MapData._segment_hits_convex(a, b, planes):
					return true
	return false
