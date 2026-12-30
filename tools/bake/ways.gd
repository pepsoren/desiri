extends RefCounted
## The bots' graph over the floor cells: a place every few metres, and from which to which one can run, drop or jump.
## Every way is tried out with a body like a player's before it counts.

const Tactics := preload("res://tools/bake/tactics.gd")
const C := Terrain.CELL
const STEPS := Terrain.STEPS
const APART := 3.2 # metres on foot between places in the open
const TIGHT := 2.2 # and where it is narrow
const WALK := 0 # link kinds: there and back
const ONE_WAY := 1 # down a ledge, or a step too high to come back up
const JUMP := 2 # one way, with a jump at the start
const NOWHERE := 999.0 # metres on foot from a door that is walled up
const NOBODY := -9 # instead of the crew whose room a place is in
const SMALL := 24 # cells: pieces of floor under that do not count
const SHORT_CUT := 12.0 # metres a drop or a jump has to save to be worth having

var points := PackedVector3Array()
var links := PackedInt32Array() # from, to, kind
var inside := {} # point in a tunnel room -> the only crew that goes there

var _bake: Node3D
var _cells: RefCounted
var _doors: RefCounted
var _plan := {}
var _ground: Terrain
var _clear := PackedInt32Array() # cell -> cells to the nearest edge or wall
var _in := PackedByteArray() # 1: can be walked to
var _label := PackedInt32Array()
var _far := PackedFloat32Array()
var _at := {} # cell -> point
var _star := AStar3D.new() # without the rooms
var _body: CharacterBody3D


func _init(bake: Node3D, cells: RefCounted, doors: RefCounted, plan: Dictionary) -> void:
	_bake = bake
	_cells = cells
	_doors = doors
	_plan = plan
	_ground = Terrain.new(bake.get("key"), false)
	var g: Dictionary = cells.packed()
	for k: String in g:
		_ground.set("_" + k, g[k])
	_body = CharacterBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 1 | 32
	_body.floor_max_angle = 0.8
	_body.floor_snap_length = 0.3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = Tuning.PLAYER_RADIUS
	capsule.height = Tuning.PLAYER_HEIGHT
	shape.shape = capsule
	shape.position.y = 0.9
	_body.add_child(shape)
	bake.add_child(_body)


func make() -> void:
	_find_reachable()
	_find_clearance()
	_place()
	_bake.say("  %d places" % points.size())
	for turn in 3:
		_spread()
		if not _join(turn == 2):
			break
	_bake.say("  joined: %d places, %d ways" % [points.size(), links.size() / 3])
	_try_all()
	_bake.say("  tried")
	_short_cuts()
	_bake.say("  short cuts")
	_mirror()
	_bake.say("  both halves alike")
	_mark_rooms()
	_check()


func _index(i: int, k: int) -> int:
	return _cells.beside(i, STEPS[k], _cells.ys[i], 0.9, 0.9)


## Every cell one can get to from the base and back again, and that by drops and jumps too where walking does not do.
func _find_reachable() -> void:
	_in.resize(_cells.ys.size())
	var part := PackedInt32Array() # cell -> the piece of floor it is on: walked all over without a drop or a jump
	part.resize(_in.size())
	part.fill(-1)
	var size := PackedInt32Array()
	for start in _in.size():
		if part[start] >= 0:
			continue
		var next := [start]
		part[start] = size.size()
		var n := 0
		while next:
			var i: int = next.pop_back()
			n += 1
			for k in 8:
				if _cells.bits[i] & 1 << k:
					var j := _index(i, k)
					if j >= 0 and part[j] < 0 and _cells.bits[j] & 1 << (k + 4) % 8:
						part[j] = part[start]
						next.append(j)
		size.append(n)
	var home := part[_cells.near(_doors.spawns[0])]
	var away := part[_cells.near(MapData.rotate_point(_doors.spawns[0]))]
	var joined := {home: true, away: true}
	print("  %.0f m2 can be walked to" % (size[home] * C * C))
	var over := _leaps(part, size)
	var more := true
	while more: # a piece counts once there is a way in and one out, by way of others that count
		more = false
		for p: int in over.keys():
			if joined.has(p):
				continue
			var ways := [false, false]
			for q: int in over[p]:
				if joined.has(q):
					ways[0] = ways[0] or _any_works(over[q].get(p, []))
					ways[1] = ways[1] or _any_works(over[p][q])
			if ways[0] and ways[1]:
				joined[p] = true
				more = true
	var n := 0
	for i in _in.size():
		if joined.has(part[i]):
			_in[i] = 1
			n += 1
			_cells.marks[i] |= Terrain.OUT
	print("  %.0f m2 with what takes a drop or a jump" % (n * C * C))
	for r in _plan.routes.size():
		_check_route(r)
	_check_doors()


## Where one could drop or jump from a piece of floor to another: piece -> piece -> up to six [score, from, to].
func _leaps(part: PackedInt32Array, size: PackedInt32Array) -> Dictionary:
	var out := {}
	for i in _in.size():
		if _cells.bits[i] == 255 or size[part[i]] < SMALL or _cells.marks[i] & Terrain.ROOM:
			continue
		for k in 8:
			for far in [1, 2, 3, 4]:
				var x: int = _cells.column[i] % _cells.nx + STEPS[k].x * far
				var z: int = _cells.column[i] / _cells.nx + STEPS[k].y * far
				if x < 0 or z < 0 or x >= _cells.nx or z >= _cells.nz:
					continue
				for j in range(_cells.starts[z * _cells.nx + x], _cells.starts[z * _cells.nx + x + 1]):
					var up: float = _cells.ys[j] - _cells.ys[i]
					if part[j] == part[i] or size[part[j]] < SMALL or up > 1.75 or up < -8.0 or _cells.marks[j] & Terrain.ROOM:
						continue
					if not out.has(part[i]):
						out[part[i]] = {}
					if not out[part[i]].has(part[j]):
						out[part[i]][part[j]] = []
					var list: Array = out[part[i]][part[j]]
					var score: float = far + maxf(0.0, up) * 4.0 - up * 0.1
					if list.size() >= 6 and score >= list[5][0]:
						continue
					if list.any(func(l: Array) -> bool: return _cells.middle(l[1]).distance_to(_cells.middle(i)) < 2.0 and l[0] <= score):
						continue
					list.append([score, i, j])
					list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
					list.resize(mini(list.size(), 6))
	return out


func _any_works(list: Array) -> bool:
	return list.any(func(l: Array) -> bool:
		var up: float = _cells.ys[l[2]] - _cells.ys[l[1]]
		return _run(_cells.middle(l[1]), _cells.middle(l[2]), up > 0.1))


## Says where a cart's way cannot be walked without a jump: people walk beside it.
func _check_route(r: int) -> void:
	var path: Array = (_plan.routes[r] as Array).map(Terrain.vec)
	var fine := true
	for back: bool in [false, true]:
		var said := -10
		for i in path.size() - 2:
			if i > said + 3 and not _run(path[i], path[i + 2], false):
				var at: Vector3 = path[i + 1]
				print("  LOOK AT %s: nobody walks past %.1f, %.1f, %.1f on the way %s" % [_plan.route_names[r], at.x, at.y, at.z, "out" if back else "home"])
				said = i
				fine = false
		path.reverse()
	if fine:
		print("  %s can be walked both ways" % _plan.route_names[r])


## The same for each tunnel door, from where people come back.
func _check_doors() -> void:
	for r: Dictionary in _doors.rooms:
		if not r.dug:
			continue
		for d: Dictionary in r.doors:
			var way: PackedVector3Array = d.trail.duplicate()
			way.append(d.spot)
			for i in way.size() - 1:
				if not _run(way[i], way[i + 1], false):
					print("  LOOK AT %s, %s: nobody walks from %.1v to %.1v" % [r.name, d.name, way[i], way[i + 1]])


func _find_clearance() -> void:
	_clear.resize(_in.size())
	_clear.fill(99)
	var edge := []
	for i in _in.size():
		if _in[i] and _cells.bits[i] != 255:
			_clear[i] = 0
			edge.append(i)
	var n := 0
	while edge:
		n += 1
		var next := []
		for i: int in edge:
			for k in 8:
				var j := _index(i, k)
				if j >= 0 and _clear[j] > n:
					_clear[j] = n
					next.append(j)
		edge = next


## Places, the roomiest cells first, each half like the other.
func _place() -> void:
	var order := []
	for i in _in.size():
		var p: Vector3 = _cells.middle(i)
		if _in[i] and (p.x < 0.0 or p.x == 0.0 and p.z < 0.0):
			order.append([-mini(_clear[i], 5), hash(i * 7919) % 10007, i])
	order.sort()
	var covered := PackedByteArray()
	covered.resize(_in.size())
	var add := func(i: int) -> void:
		_add(i)
		_cover(i, APART if _clear[i] >= 3 else TIGHT, covered)
	for d: Dictionary in _doors.rooms.filter(func(r: Dictionary) -> bool: return r.dug).map(func(r: Dictionary) -> Array: return r.doors).reduce(func(a: Array, b: Array) -> Array: return a + b, []):
		for p: Vector3 in [d.spot, d.at - d.out * 0.8]: # both sides of every tunnel door
			var i: int = _cells.near(p, 2, func(j: int) -> bool: return _in[j] == 1)
			if i >= 0:
				add.call(i)
				var other: int = _cells.twin(i)
				if other >= 0 and _in[other]:
					add.call(other)
	for o: Array in order:
		var i: int = o[2]
		if covered[i]:
			continue
		add.call(i)
		var other: int = _cells.twin(i)
		if other >= 0 and _in[other] and not covered[other]:
			add.call(other)
	for i in _in.size(): # what the turned half missed
		if _in[i] and not covered[i]:
			add.call(i)


func _add(i: int) -> int:
	if not _at.has(i):
		_at[i] = points.size()
		points.append(_cells.middle(i))
	return _at[i]


func _cover(from: int, reach: float, covered: PackedByteArray) -> void:
	var far := {from: 0.0}
	var next := [from]
	covered[from] = 1
	while next:
		var i: int = next.pop_front()
		for k in 8:
			if _cells.bits[i] & 1 << k == 0:
				continue
			var j := _index(i, k)
			var d: float = far[i] + (C if k % 2 == 0 else C * 1.4143)
			if j >= 0 and d <= reach and d < far.get(j, INF):
				far[j] = d
				covered[j] = 1
				next.append(j)


## Which place every cell is nearest to, on foot.
func _spread() -> void:
	_label.resize(_in.size())
	_label.fill(-1)
	_far.resize(_in.size())
	_far.fill(INF)
	var rings := [[]]
	for i: int in _at:
		_label[i] = _at[i]
		_far[i] = 0.0
		rings[0].append(i)
	var r := 0
	while r < rings.size():
		for i: int in rings[r]:
			if int(_far[i] / C) != r:
				continue
			for k in 8:
				if _cells.bits[i] & 1 << k == 0:
					continue
				var j := _index(i, k)
				var d := _far[i] + (C if k % 2 == 0 else C * 1.4143)
				if j >= 0 and _in[j] and d < _far[j] - 0.001:
					_far[j] = d
					_label[j] = _label[i]
					while rings.size() <= int(d / C):
						rings.append([])
					rings[int(d / C)].append(j)
		r += 1


## Joins places whose cells touch. Where one cannot run straight from one to the other, a place is put between.
## Returns whether it did.
func _join(last: bool) -> bool:
	var borders := {} # Vector2i -> [score, cell]
	for i in _in.size():
		if _label[i] < 0:
			continue
		for k in 8:
			if _cells.bits[i] & 1 << k == 0:
				continue
			var j := _index(i, k)
			if j < 0 or _label[j] < 0 or _label[j] == _label[i]:
				continue
			var pair := Vector2i(mini(_label[i], _label[j]), maxi(_label[i], _label[j]))
			var score := mini(_clear[i], 4) * 2.0 - _far[i]
			if not borders.has(pair) or score > borders[pair][0]:
				borders[pair] = [score, i]
	links.clear()
	var added := 0
	for pair: Vector2i in borders:
		var there := _ground.straight(points[pair.x], points[pair.y])
		var back := _ground.straight(points[pair.y], points[pair.x])
		if there and back:
			links.append_array([pair.x, pair.y, WALK])
		elif there:
			links.append_array([pair.x, pair.y, ONE_WAY])
		elif back:
			links.append_array([pair.y, pair.x, ONE_WAY])
		elif not last and _far[borders[pair][1]] > 0.6:
			_add(borders[pair][1])
			added += 1
	return added > 0


# ---- trying them out

## Whether a body gets from `a` to `b` with the keys a bot would press.
func _run(a: Vector3, b: Vector3, jump: bool) -> bool:
	_body.global_position = a + Vector3(0, 0.03, 0)
	_body.velocity = Vector3.DOWN
	_body.move_and_slide()
	var v := Vector3.ZERO
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	var most := int((flat / Tuning.RUN_SPEED * 1.5 + 0.35) * 60.0) + (60 if absf(b.y - a.y) > 0.8 or jump else 0)
	for n in most:
		var d := b - _body.global_position
		var on := _body.is_on_floor()
		if Vector2(d.x, d.z).length() < 0.55 and d.y > -0.8 and d.y < 0.35 and on: # and not from under a ledge
			return true
		var way := Vector3(d.x, 0, d.z).normalized()
		var level := Vector3(v.x, 0, v.z).move_toward(way * Tuning.RUN_SPEED * minf(1.0, Vector2(d.x, d.z).length() * 3.0), (70.0 if on else 20.0) / 60.0)
		v = Vector3(level.x, v.y, level.z)
		if on and jump and n < 12 and n > 0:
			var hit := KinematicCollision3D.new()
			var wall := _body.test_move(_body.global_transform.translated(Vector3(0, 0.3, 0)), way * Tuning.WALL_REACH, hit) and absf(hit.get_normal().y) < 0.4
			v.y = Tuning.WALL_JUMP_SPEED if wall else Tuning.JUMP_SPEED
		else:
			v.y -= Tuning.GRAVITY / 60.0
		_body.velocity = v
		_body.move_and_slide()
		v = _body.velocity
	return false


func _try_all() -> void:
	var good := PackedInt32Array()
	var lost := 0
	for l in range(0, links.size(), 3):
		var a := points[links[l]]
		var b := points[links[l + 1]]
		var there := _run(a, b, false)
		var back := links[l + 2] == WALK and _run(b, a, false)
		if there and (back or links[l + 2] == ONE_WAY):
			good.append_array([links[l], links[l + 1], links[l + 2]])
		elif there:
			good.append_array([links[l], links[l + 1], ONE_WAY])
		elif back:
			good.append_array([links[l + 1], links[l], ONE_WAY])
		lost += int(not there) + int(links[l + 2] == WALK and not back)
	links = good
	print("  %d ways did not work with a body" % lost)
	_weave()


func _weave() -> void:
	_star.clear()
	for i in points.size():
		_star.add_point(i, points[i])
	for l in range(0, links.size(), 3):
		_star.connect_points(links[l], links[l + 1], links[l + 2] == WALK)


func _length(a: int, b: int) -> float:
	var path := _star.get_point_path(a, b)
	if path.is_empty():
		return INF
	var out := 0.0
	for i in path.size() - 1:
		out += path[i].distance_to(path[i + 1])
	return out


# ---- drops and jumps

## Down from ledges and up onto them, where that saves a long way round.
func _short_cuts() -> void:
	var best := {} # [label, label] -> [score, cell, cell, jump]
	for i in _in.size():
		if not _in[i] or _clear[i] > 0 or _cells.marks[i] & (Terrain.ROOM | Terrain.BASE0 | Terrain.BASE1):
			continue
		var p: Vector3 = _cells.middle(i)
		for k in 8:
			for far in [2, 3, 4]:
				var x: int = _cells.column[i] % _cells.nx + STEPS[k].x * far
				var z: int = _cells.column[i] / _cells.nx + STEPS[k].y * far
				if x < 0 or z < 0 or x >= _cells.nx or z >= _cells.nz:
					continue
				for j in range(_cells.starts[z * _cells.nx + x], _cells.starts[z * _cells.nx + x + 1]):
					var up: float = _cells.ys[j] - p.y
					if not _in[j] or up > 1.75 or up < -8.0 or absf(up) < 0.12 or _cells.marks[j] & (Terrain.ROOM | Terrain.BASE0 | Terrain.BASE1):
						continue
					var key := [_label[i], _label[j]]
					if key[0] == key[1] or key[0] < 0 or key[1] < 0:
						continue
					var score: float = far * 1.0 + _far[i] + _far[j] + maxf(0.0, up) * 4.0
					if best.has(key) and best[key][0] <= score:
						continue
					var q: Vector3 = _cells.middle(j)
					var high := maxf(p.y, q.y) + (0.5 if up > 0.0 else 0.7)
					if _cells.hit(Vector3(p.x, high, p.z), Vector3(q.x, high, q.z), 1 | 32) or _cells.hit(Vector3(p.x, high + 1.0, p.z), Vector3(q.x, high + 1.0, q.z), 1 | 32) \
							or _cells.hit(Vector3(q.x, high, q.z), q + Vector3(0, 0.2, 0)):
						continue
					best[key] = [score, i, j, up > 0.0]
	var list := []
	for key: Array in best:
		var saves := _length(key[0], key[1]) - points[key[0]].distance_to(points[key[1]])
		if saves > SHORT_CUT:
			list.append([-saves, best[key][1], best[key][2], best[key][3], key])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var made := [0, 0]
	for c: Array in list:
		if _length(c[4][0], c[4][1]) - points[c[4][0]].distance_to(points[c[4][1]]) <= SHORT_CUT:
			continue # another one did it
		var a: Vector3 = _cells.middle(c[1])
		var b: Vector3 = _cells.middle(c[2])
		if not _run(a, b, c[3]):
			continue
		var from := _tie(c[1], c[4][0], true)
		var to := _tie(c[2], c[4][1], false)
		if from < 0 or to < 0 or from == to:
			continue
		links.append_array([from, to, JUMP if c[3] else ONE_WAY])
		_star.connect_points(from, to, false)
		made[int(c[3])] += 1
	print("  %d drops, %d jumps" % made)


## A place at that cell, joined to the one it belongs to.
func _tie(i: int, to: int, leaving: bool) -> int:
	if _at.has(i):
		return _at[i]
	var p: Vector3 = _cells.middle(i)
	var there := _run(points[to], p, false)
	var back := _run(p, points[to], false)
	if not (there if leaving else back):
		return -1
	var n := _add(i)
	_star.add_point(n, p)
	if there and back:
		links.append_array([to, n, WALK])
		_star.connect_points(to, n)
	else:
		links.append_array([to, n, ONE_WAY] if there else [n, to, ONE_WAY])
		_star.connect_points(to if there else n, n if there else to, false)
	return n


## What one crew's half has the other's gets too: neither may have the shorter way.
func _mirror() -> void:
	var jumped := {} # Vector2i: from, to -> whether it takes a jump
	for l in range(0, links.size(), 3):
		var way := Vector2i(links[l], links[l + 1])
		jumped[way] = links[l + 2] == JUMP and jumped.get(way, true)
		if links[l + 2] == WALK:
			jumped[Vector2i(way.y, way.x)] = false
	var added := 0
	var odd := 0
	for way: Vector2i in jumped.keys():
		var other := Vector2i(_mate(way.x), _mate(way.y))
		if other.x >= 0 and other.y >= 0 and (not jumped.has(other) or jumped[other] and not jumped[way]):
			if _run(points[other.x], points[other.y], jumped[way]):
				jumped[other] = jumped[way]
				added += 1
			else:
				odd += 1
	links.clear()
	for way: Vector2i in jumped:
		var back := Vector2i(way.y, way.x)
		if jumped[way]:
			links.append_array([way.x, way.y, JUMP])
		elif jumped.get(back, true):
			links.append_array([way.x, way.y, ONE_WAY])
		elif way.x < way.y:
			links.append_array([way.x, way.y, WALK])
	print("  %d ways added that only the other half had, %d work on one side alone" % [added, odd])
	_weave()


## The same place on the other half, -1 if there is no floor.
func _mate(i: int) -> int:
	var other: int = _cells.twin(_cells.at(points[i]))
	return _add(other) if other >= 0 and _in[other] else -1


func _mark_rooms() -> void:
	for i in points.size():
		var c: int = _cells.at(points[i])
		if _cells.marks[c] & Terrain.ROOM:
			inside[i] = 1 if points[i].x < 0.0 else 0
			_star.set_point_disabled(i)


## Every place can be reached from the base and left again. Those that cannot are nobody's: from beside one a bot
## makes for the nearest that leads on.
func _check() -> void:
	var home := _star.get_closest_point(_doors.spawns[0])
	var bad := 0
	for i in points.size():
		if not inside.has(i) and (_star.get_id_path(home, i).is_empty() or _star.get_id_path(i, home).is_empty()):
			bad += 1
			inside[i] = NOBODY
			_star.set_point_disabled(i)
	print("  %d places that cannot be reached or left" % bad)


# ---- tables

## Metres on foot from each tunnel door to the cart's ways: room -> door -> route -> one every 2 m.
func walks() -> Array:
	var out := []
	for r: Dictionary in _doors.rooms:
		var doors := []
		for d: Dictionary in r.doors:
			var routes := []
			var from := _first_place(d)
			if from < 0:
				print("  LOOK AT %s, %s: it leads nowhere, nobody gets away from %.1v" % [r.name, d.name, d.spot])
			for route: Array in _plan.routes:
				var path := PackedVector3Array()
				for p: Array in route:
					path.append(Terrain.vec(p))
				var length := MapData.path_length(path)
				var list := PackedFloat32Array()
				for n in ceili(length / Terrain.ROOM_FOR_STEP) + 1:
					var to := MapData.path_point(path, n * Terrain.ROOM_FOR_STEP)
					var id := _star.get_closest_point(to)
					list.append(d.spot.distance_to(points[from]) + _length(from, id) + points[id].distance_to(to) if from >= 0 else NOWHERE)
				routes.append(list)
			doors.append(routes)
			print("  %s, %s: to the old way %s" % [r.name, d.name, " | ".join(routes.map(func(l: PackedFloat32Array) -> String:
				return " ".join([0, 0.25, 0.5, 0.75, 1].map(func(f: float) -> String: return "%.0f" % l[int(f * (l.size() - 1))]))))])
		out.append(doors)
	return out


## The first place somebody runs to who has come out of that door, -1 if there is none.
func _first_place(d: Dictionary) -> int:
	var near := []
	for i in points.size():
		if points[i].distance_to(d.spot) < 7.0 and good(i):
			near.append([points[i].distance_to(d.spot), i])
	near.sort()
	for n: Array in near:
		if (n[0] < 0.4 or _run(d.spot, points[n[1]], false)) and is_finite(_length(n[1], _star.get_closest_point(_middle_of_all()))):
			return n[1]
	return -1


func _middle_of_all() -> Vector3:
	return Terrain.vec(_plan.routes[0][0])


## Every seven metres one, outside the bases and the tunnel rooms.
func places() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in points.size():
		var c: int = _cells.at(points[i])
		if _star.is_point_disabled(i) or _cells.marks[c] != Terrain.OUT:
			continue
		if not Array(out).any(func(j: int) -> bool: return points[j].distance_to(points[i]) < 7.0):
			out.append(i)
	return out


## What the crews' plans need, see tactics.gd.
func spots() -> Dictionary:
	return Tactics.new(self, _cells, _plan).find()


## A place to send somebody to: not in a base or a room.
func good(i: int) -> bool:
	return not _star.is_point_disabled(i) and _cells.marks[_cells.at(points[i])] == Terrain.OUT


func roomy(i: int) -> bool:
	return _clear[_cells.at(points[i])] >= 2


func between(a: Vector3, b: Vector3) -> PackedVector3Array:
	return _star.get_point_path(_star.get_closest_point(a), _star.get_closest_point(b))
