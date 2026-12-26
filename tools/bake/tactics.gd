extends RefCounted
## Where a crew's bots meet, go in, shoot from and come round, on a map nobody knows by heart: found from the ways,
## for crew 0. `wing` is the side of the smaller group, as in bots/crew.gd: -1 the first route's, 1 the second's.

const EYE := Vector3(0, 1.5, 0)
const RING := 11.0 # metres from the middle of the point: beside it

var _ways: RefCounted
var _cells: RefCounted
var _routes: Array[PackedVector3Array] = []
var _middle := Vector3.ZERO
var _seen_from: Array[Vector3] = []
var _usable: Array[int] = []


func _init(ways: RefCounted, cells: RefCounted, plan: Dictionary) -> void:
	_ways = ways
	_cells = cells
	for route: Array in plan.routes:
		var path := PackedVector3Array()
		for p: Array in route:
			path.append(Terrain.vec(p))
		_routes.append(path)
	_middle = _routes[0][0]
	for off: Vector3 in [Vector3.ZERO, Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
		_seen_from.append(_middle + off + EYE)
	for i: int in ways.points.size():
		if ways.good(i):
			_usable.append(i)


func find() -> Dictionary:
	var out := {"gather": [], "street": [], "way_in": [], "doors": [], "flank": [], "flank_to": [], "guard": [], "perch": []}
	for r in 2:
		var w := -1.0 if r == 0 else 1.0
		var path := _routes[r]
		out.gather.append(_meeting(path))
		out.street.append(_on(path, MapData.path_length(path) * 0.5))
		out.way_in.append(PackedVector3Array([_on(path, 18.0), _on(path, 13.0)]))
		out.flank_to.append(_near(_middle + Vector3(0.72, 0, 0.7 * w) * RING))
		out.guard.append(_near(_middle + Vector3(0.3, 0, 0.95 * w) * RING))
		out.flank.append(_round(w))
		out.perch.append([_high(w), _near(_middle + Vector3(-0.67, 0, 0.74 * w) * RING), _near(_middle + Vector3(-0.75, 0, -0.65 * w) * 8.5)])
	for r in 2: # theirs
		out.doors.append(MapData.rotate_point(out.way_in[r][1]))
	print("  meet %s, high %s, round %s" % [out.gather, out.perch.map(func(p: Array) -> Vector3: return p[0]), out.flank])
	return out


func _on(path: PackedVector3Array, s: float) -> Vector3:
	return _near(MapData.path_point(path, s))


## The place nearest to `at`, a storey counting as far more than a few steps.
func _near(at: Vector3, fits := Callable()) -> Vector3:
	var best := at
	var off := INF
	for i in _usable:
		var p: Vector3 = _ways.points[i]
		var d := Vector2(p.x - at.x, p.z - at.z).length() + absf(p.y - at.y) * 1.5
		if d < off and (not fits.is_valid() or fits.call(p)):
			off = d
			best = p
	return best


func _sees(p: Vector3) -> int:
	return _seen_from.reduce(func(n: int, at: Vector3) -> int: return n + int(_cells.hit(p + EYE, at).is_empty()), 0)


## Beside the way, as near to the point as one can be without being seen from it.
func _meeting(path: PackedVector3Array) -> Vector3:
	for s in range(18, 46, 2):
		var on := MapData.path_point(path, s)
		var best := Vector3.INF
		for i in _usable:
			var p: Vector3 = _ways.points[i]
			var d := p.distance_to(on)
			if d < 6.0 and p.length() > 17.0 and _ways.roomy(i) and _sees(p) == 0 and (best == Vector3.INF or d < best.distance_to(on)):
				best = p
		if best != Vector3.INF:
			return best
	return _on(path, 28.0)


## Above the point with a view of it, on that side of ours. Without one, a place beside it.
func _high(w: float) -> Vector3:
	var best := Vector3.INF
	var most := 0.0
	for i in _usable:
		var p: Vector3 = _ways.points[i]
		var far := Vector2(p.x, p.z).length()
		var up := p.y - _middle.y
		if far < 6.0 or far > 20.0 or up < 1.0 or p.x > 3.0 or p.z * w < -2.0:
			continue
		var seen := _sees(p)
		var score := seen + minf(up, 4.0) * 0.5 - absf(far - 12.0) * 0.1
		if seen >= 2 and score > most:
			most = score
			best = p
	return best if best != Vector3.INF else _near(_middle + Vector3(-0.8, 0, 0.6 * w) * RING)


## Stops on the way round the point to its far side, never near it: [beside, behind].
func _round(w: float) -> PackedVector3Array:
	var goal := _middle + Vector3(0.72, 0, 0.7 * w) * RING
	var best := PackedVector3Array()
	var least := INF
	for beside: float in [22.0, 28.0, 34.0]:
		for behind: float in [18.0, 24.0]:
			var a := _near(_middle + Vector3(-0.3, 0, 0.95 * w) * beside)
			var b := _near(_middle + Vector3(0.6, 0, 0.8 * w) * behind)
			var way: PackedVector3Array = _ways.between(a, b)
			if way.is_empty() or a.distance_to(b) < 6.0:
				continue
			var length := b.distance_to(goal)
			for i in way.size():
				length += way[i].distance_to(way[i - 1]) if i else 0.0
				if way[i].length() < 12.0:
					length += 30.0
			if length < least:
				least = length
				best = PackedVector3Array([a, b])
	return best if best else PackedVector3Array([_near(_middle + Vector3(-0.3, 0, 0.95 * w) * 20.0)])
