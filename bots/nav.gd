extends RefCounted
## Finds the way over the map's waypoints, and tells whether a straight walk is possible. The city's are in MapData;
## a terrain map brings its own (map/terrain.gd), with drops and jumps in them, and its floor cells to walk by.

const WORLD := 1
const KNEE := Vector3(0, 0.6, 0)
const SIDE := 0.45
const CHEST := Vector3(0, 1.3, 0)

const SIGHT := WORLD | MapData.ALL_BARRIERS # nobody shoots through a tunnel door

var space: PhysicsDirectSpaceState3D
var _star := AStar3D.new() # without the tunnel rooms
var _rooms: Array[AStar3D] = [AStar3D.new(), AStar3D.new()] # per crew: with its own rooms, for the way out
var _points := PackedVector3Array()
var _ray := PhysicsRayQueryParameters3D.new()
var _ground: Terrain # null in the city
var _near := {} # Vector2i -> the waypoints in that square of NEAR metres, on a terrain map
var _jumps := {} # Vector2i -> true: from the one waypoint to the other with a jump
var _ids := {} # Vector3 -> waypoint, for those jumps start from or end at
var _places := PackedInt32Array() # a waypoint every few metres, for the crews to choose from
var _order := {} # square of the map -> the waypoints near it, nearest first

# Places to stand, a grid over every floor: for fighting and hiding, not for finding the way.
const GRID := 1.5
const CELL := 4.5 # metres, a square of the lookup
const EDGE := 74.0 # not in the bases
var stands := PackedVector3Array()
var _cover := PackedFloat32Array() # how much there is to stand behind there, 0 to 1, -1 not looked at yet
var _cells := {} # Vector2i -> PackedInt32Array
static var _surveyed := [] # of the map that was up at `_edition`
static var _edition := -1
const NEAR := 6.0

# Ways found this tick, so that ten bots do not all think at once
const WAYS := 2
var _tick := -1
var _found := 0


func _init(state: PhysicsDirectSpaceState3D) -> void:
	space = state
	_ground = MapData.terrain
	if _ground:
		_learn(_ground.baked.nav)
		return
	_points = MapData.waypoints().duplicate()
	var inside := MapData.room_points()
	var graphs: Array[AStar3D] = [_star, _rooms[0], _rooms[1]]
	for g in graphs.size():
		for i in _points.size():
			graphs[g].add_point(i, _points[i])
			graphs[g].set_point_disabled(i, inside.has(i) and inside[i] != g - 1)
		for l: Vector2i in MapData.links():
			graphs[g].connect_points(l.x, l.y)


func _learn(ways: Dictionary) -> void:
	_points = ways.points
	_places = ways.places
	var graphs: Array[AStar3D] = [_star, _rooms[0], _rooms[1]]
	for g in graphs.size():
		graphs[g].reserve_space(_points.size())
		for i in _points.size():
			graphs[g].add_point(i, _points[i])
			graphs[g].set_point_disabled(i, ways.inside.has(i) and ways.inside[i] != g - 1)
	var links: PackedInt32Array = ways.links
	for l in range(0, links.size(), 3):
		for g in graphs:
			g.connect_points(links[l], links[l + 1], links[l + 2] == 0)
		if links[l + 2] == 2:
			_jumps[Vector2i(links[l], links[l + 1])] = true
			_ids[_points[links[l]]] = links[l]
			_ids[_points[links[l + 1]]] = links[l + 1]
	for i in _points.size():
		var square := Vector2i(floori(_points[i].x / NEAR), floori(_points[i].z / NEAR))
		if not _near.has(square):
			_near[square] = PackedInt32Array()
		_near[square].append(i)


## Whether the way from one stop of a path to the next begins with a jump.
func jumps(from: Vector3, to: Vector3) -> bool:
	return _ids.has(from) and _ids.has(to) and _jumps.has(Vector2i(_ids[from], _ids[to]))


## Finds the places to stand. Takes a moment, so only whoever runs whole crews asks for it, and it is done once:
## the map is always the same.
func survey() -> void:
	if _edition != MapData.edition:
		_edition = MapData.edition
		_surveyed = []
	if not _surveyed.is_empty():
		stands = _surveyed[0]
		_cover = _surveyed[1]
		_cells = _surveyed[2]
		return
	if _ground:
		stands = _ground.stands()
		for i in stands.size():
			var cell := Vector2i(floori(stands[i].x / CELL), floori(stands[i].z / CELL))
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(i)
		_cover.resize(stands.size())
		_cover.fill(-1.0)
		_surveyed = [stands, _cover, _cells]
		return
	var body := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 1.3
	body.shape = shape
	body.collision_mask = SIGHT
	for ix in range(int(-EDGE / GRID), int(EDGE / GRID) + 1):
		for iz in range(-16, 17):
			for from: float in [2.2, 4.9]:
				var top := Vector3(ix * GRID, from, iz * GRID)
				_ray.collision_mask = WORLD
				_ray.from = top
				_ray.to = Vector3(top.x, -0.5 if from < 3.0 else 2.4, top.z)
				var hit := space.intersect_ray(_ray)
				if hit.is_empty() or hit.normal.y < 0.8:
					continue
				var at: Vector3 = hit.position
				if hit.normal.y > 0.999 and at.y > 0.45 and at.y < 2.9: # on top of a low wall
					continue
				if MapData.room_of(0, at) >= 0 or MapData.room_of(1, at) >= 0:
					continue
				body.transform.origin = at + Vector3(0, 1.15, 0)
				if not space.intersect_shape(body, 1).is_empty():
					continue
				var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				_cells[cell].append(stands.size())
				stands.append(at)
	_cover.resize(stands.size())
	_cover.fill(-1.0)
	if stands:
		_surveyed = [stands, _cover, _cells]


## The places to stand within `reach` metres and on about the same floor or one a stair away.
func around(at: Vector3, reach: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var far := reach * reach
	for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			var cell := Vector2i(x, z)
			if _cells.has(cell):
				for i: int in _cells[cell]:
					if stands[i].distance_squared_to(at) <= far:
						out.append(i)
	return out


## Whether there is something to step behind at that place.
func cover(i: int) -> float:
	if _cover[i] < 0.0:
		var n := 0
		var from := stands[i] + Vector3(0, 0.9, 0)
		for k in 8:
			n += int(blocked(from, from + Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 8.0) * 1.5, WORLD))
		_cover[i] = minf(1.0, n / 3.0)
	return _cover[i]


## Whether there is still time this tick to find a way.
func may_think(tick: int) -> bool:
	if tick != _tick:
		_tick = tick
		_found = 0
	_found += 1
	return _found <= WAYS


func point_count() -> int:
	return _places.size() if _ground else _points.size()


func blocked(from: Vector3, to: Vector3, mask := SIGHT) -> bool:
	_ray.collision_mask = mask
	_ray.from = from
	_ray.to = to
	return not space.intersect_ray(_ray).is_empty()


## True if someone on the floor at `a` can walk straight to the floor at `b`: nothing in the way at
## knee height, both shoulders included, and floor all along.
func walkable(a: Vector3, b: Vector3, mask := SIGHT) -> bool:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := flat.length()
	if length < 0.3:
		return absf(b.y - a.y) < 0.8
	if length > 40.0:
		return false
	if _ground:
		return _ground.open_way(a, b) and not blocked(a + KNEE, b + KNEE, mask & MapData.ALL_BARRIERS)
	var side := flat.normalized().cross(Vector3.UP) * SIDE
	if blocked(a + KNEE, b + KNEE, mask) or blocked(a + KNEE + side, b + KNEE + side, mask) or blocked(a + KNEE - side, b + KNEE - side, mask):
		return false
	var steps := ceili(length / 1.5)
	for i in range(1, steps):
		var at := a.lerp(b, float(i) / steps) + KNEE
		if not blocked(at, at + Vector3(0, -1.4, 0), WORLD):
			return false
	return true


## The waypoints near a place, nearest first, as from the middle of its square of the map.
func _nearest_ids(at: Vector3) -> Array:
	var square := Vector3i(roundi(at.x / 2.0), roundi(at.y / 1.5), roundi(at.z / 2.0))
	if not _order.has(square):
		_order[square] = _ranked(Vector3(square.x * 2.0, square.y * 1.5, square.z * 2.0))
	return _order[square]


func _ranked(to: Vector3) -> Array:
	var scored := []
	var from: Variant = _points.size()
	if _ground:
		from = PackedInt32Array()
		var square := Vector2i(floori(to.x / NEAR), floori(to.z / NEAR))
		var wide := 1
		while from.size() < 12 and wide < 6:
			from.clear()
			for x in range(-wide, wide + 1):
				for z in range(-wide, wide + 1):
					from.append_array(_near.get(square + Vector2i(x, z), PackedInt32Array()))
			wide += 1
	for i: int in from:
		var d := _points[i] - to
		scored.append([Vector2(d.x, d.z).length() + absf(d.y) * 4.0, i])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for s: Array in scored.slice(0, 12):
		out.append(s[1])
	return out


func _entry(at: Vector3, leaving: bool, star: AStar3D, mask: int) -> int:
	var near := _nearest_ids(at).filter(func(n: int) -> bool: return not star.is_point_disabled(n))
	for n: int in near:
		if walkable(at, _points[n], mask) if leaving else walkable(_points[n], at, mask):
			return n
	if _ground: # through a narrow place
		for n: int in near:
			if _ground.straight(at, _points[n]) if leaving else _ground.straight(_points[n], at):
				return n
	for n: int in near: # behind something low, say: over it is better than nowhere
		if absf(_points[n].y - at.y) < 1.5 and not blocked(at + CHEST, _points[n] + CHEST, mask):
			return n
	return near[0] if near else 0


## Metres on foot from floor point `a` to floor point `b`, never through a tunnel room; INF if there is no
## way of at most `most`.
func on_foot(a: Vector3, b: Vector3, most: float) -> float:
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	if flat >= most:
		return INF
	if walkable(a, b):
		return flat
	var best := INF
	var tried := 0
	var ends: Array = []
	for n: int in _ranked(b):
		if ends.size() < (3 if _ground else 12) and not _star.is_point_disabled(n) and walkable(_points[n], b):
			ends.append([n, _points[n].distance_to(b)])
	for n: int in _ranked(a):
		if _star.is_point_disabled(n) or not walkable(a, _points[n]):
			continue
		for e: Array in ends:
			var length: float = a.distance_to(_points[n]) + e[1]
			if length >= best:
				continue
			tried += 1
			var path := _star.get_point_path(n, e[0])
			if path.is_empty():
				continue
			for i in path.size() - 1:
				length += path[i].distance_to(path[i + 1])
			best = minf(best, length)
		if best < most or _ground and tried > 2: # the hill's ways are many
			break
	return best


## Floor points to walk through, ending at `to`. `crew` matters only for someone in their own tunnel
## room, who walks out through its doors; nobody is ever routed through a room otherwise.
func path(from: Vector3, to: Vector3, crew := -1) -> PackedVector3Array:
	var star := _star
	var mask := SIGHT
	if crew >= 0 and MapData.in_own_room(crew, from):
		star = _rooms[crew]
		mask = WORLD | MapData.barrier_layer(crew)
	if walkable(from, to, mask):
		return PackedVector3Array([to])
	var out := star.get_point_path(_entry(from, true, star, mask), _entry(to, false, star, mask))
	out.append(to)
	# Skip stops that can be walked past.
	while out.size() > 1 and walkable(from, out[1], mask):
		out.remove_at(0)
	return out


## One of the point_count() places to choose from: somewhere on the map one can walk to.
func point(id: int) -> Vector3:
	return _points[_places[id]] if _ground else _points[id]


## `at`, or if nobody can stand there the place nearest to it.
func sound(at: Vector3) -> Vector3:
	if not _ground or _ground.trodden(at) or _ground.cell_near(at) >= 0 and MapData.kept(at):
		return at
	var under := _ground.cell_at(at, 2.4)
	if under >= 0 and _ground.cell_marks(under) & Terrain.OUT: # up on something, the cart say: the floor below
		return Vector3(at.x, _ground.cell_y(under), at.z)
	for i: int in _nearest_ids(at):
		if not _star.is_point_disabled(i):
			return _points[i]
	return at


## Whether that one is of no use to a crew: in a base or a tunnel room.
func aside(id: int) -> bool:
	return false if _ground else absf(_points[id].x) > 66.0 or MapData.room_points().has(id)




## A waypoint farther from `danger` than `from` is, not far from `from`.
func away(from: Vector3, danger: Vector3, home_x: float) -> Vector3:
	var best := from
	var score := -INF
	for i: int in (Array(_ranked_wide(from)) if _ground else range(_points.size())):
		var p := _points[i]
		var d := p.distance_to(from)
		if d < 4.0 or d > 16.0 or absf(p.y - from.y) > 3.5 or _star.is_point_disabled(i):
			continue
		var s := p.distance_to(danger) - d * 0.6 - absf(p.x - home_x) * 0.05
		if blocked(p + Vector3(0, 1.5, 0), danger + Vector3(0, 1.5, 0)):
			s += 6.0 # out of their sight is best
		if s > score:
			score = s
			best = p
	return best


## The waypoints within about 16 metres.
func _ranked_wide(from: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var square := Vector2i(floori(from.x / NEAR), floori(from.z / NEAR))
	for x in range(-2, 3):
		for z in range(-2, 3):
			out.append_array(_near.get(square + Vector2i(x, z), PackedInt32Array()))
	return out
