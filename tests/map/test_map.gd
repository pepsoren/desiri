extends RefCounted
## Checks the built map scene with real physics.

const R := Tuning.PLAYER_RADIUS
const H := Tuning.PLAYER_HEIGHT
var c: RefCounted
var tree: SceneTree
var map: Node3D
var space: PhysicsDirectSpaceState3D


func run(check: RefCounted, scene_tree: SceneTree) -> void:
	c = check
	tree = scene_tree
	map = load("res://map/map.tscn").instantiate()
	tree.root.add_child(map)
	map.doors_open = true
	for i in 3:
		await tree.physics_frame
	space = map.get_world_3d().direct_space_state
	_rotation()
	_cart_clearance()
	_spawns()
	_sight()
	_leaks()
	await _walk_links()
	await _walk_lanes()
	_ledge()
	_balcony()
	await _drops()
	await _forbidden_roofs()
	await _doors()
	_hidden_spots()
	await _barriers()
	map.queue_free()


func _collision_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for body in map.get_children():
		if not body is StaticBody3D or (body as StaticBody3D).collision_layer == 0:
			continue
		for shape_node in body.get_children():
			if not shape_node is CollisionShape3D:
				continue
			var shape: Shape3D = shape_node.shape
			if shape is BoxShape3D:
				out.append(AABB(shape_node.global_position - shape.size / 2, shape.size))
			elif shape is ConvexPolygonShape3D:
				var points: PackedVector3Array = shape.points
				var b := AABB(points[0], Vector3.ZERO)
				for p in points:
					b = b.expand(p)
				out.append(b)
	return out


func _rotation() -> void:
	c.group = "rotation"
	var boxes := _collision_boxes()
	c.that(boxes.size() > 50, "%d collision shapes" % boxes.size())
	for b in boxes:
		var twin := MapData.rotate_box(b)
		var same := func(o: AABB) -> bool:
			return o.position.distance_to(twin.position) < 0.001 and o.size.distance_to(twin.size) < 0.001
		c.that(boxes.any(same), "no twin for shape %s" % b)
	# Slopes: the same heights under rotated points.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad := 0
	for i in 3000:
		var p := Vector3(rng.randf_range(-81, 0), 10, rng.randf_range(-25, 25))
		if absf(_floor_height(p) - _floor_height(MapData.rotate_point(p))) > 0.01:
			bad += 1
	c.that(bad == 0, "%d of 3000 points differ in height from their twin" % bad)
	for route in 3:
		var a := MapData.route_path(0, route)
		var b := MapData.route_path(1, route)
		for i in a.size():
			c.that(MapData.rotate_point(a[i]).distance_to(b[i]) < 0.001, "route path twin")
	for room in 2:
		var mine := MapData.room_doors(0, room)
		var theirs := MapData.room_doors(1, room)
		for i in mine.size():
			c.that(MapData.rotate_point(mine[i].out).distance_to(theirs[i].out) < 0.001, "door twin")
		for spot in MapData.tunnel_spots(0, room):
			c.that(MapData.rotate_point(spot) in MapData.tunnel_spots(1, room), "tunnel spot twin")
	var w := MapData.waypoints()
	for p in w:
		var found := false
		for o in w:
			found = found or o.distance_to(MapData.rotate_point(p)) < 0.001
		c.that(found, "waypoint twin %s" % p)


func _floor_height(from: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 20, 1))
	return hit.position.y if hit else -99.0


func _overlaps(shape: Shape3D, xform: Transform3D) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xform
	q.collision_mask = 1
	return space.intersect_shape(q, 8)


func _cart_clearance() -> void:
	c.group = "cart"
	var lift := 0.35 # ignore the floor it rolls on
	var box := BoxShape3D.new()
	box.size = Vector3(Tuning.CART_SIZE.x, Tuning.CART_SIZE.y - lift, Tuning.CART_SIZE.z)
	for crew in 2:
		for route in 3:
			var path := MapData.route_path(crew, route)
			var length := MapData.path_length(path)
			var hits: Array[String] = []
			var s := 0.0
			while s <= length:
				var pose := MapData.cart_pose(path, s)
				if _overlaps(box, pose.translated_local(Vector3(0, lift + box.size.y / 2, 0))):
					hits.append("%.1f %s" % [s, pose.origin])
				s += 0.25
			c.that(hits.is_empty(), "crew %d route %d clips at %d places, first %s" % [crew, route,
				hits.size(), hits.slice(0, 3)])
			c.that(absf(path[path.size() - 1].x) == 72.0, "ends at home")
			# The path itself stays on the floor.
			s = 0.0
			var off := 0
			while s <= length:
				var p := MapData.path_point(path, s)
				if absf(_floor_height(p + Vector3.UP * 1.5) - p.y) > 0.12:
					off += 1
				s += 0.25
			c.that(off == 0, "crew %d route %d: path leaves the floor at %d samples" % [crew, route, off])


func _capsule() -> CapsuleShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = R
	shape.height = H
	return shape


func _stands(p: Vector3, what: String) -> void:
	c.near(_floor_height(p + Vector3.UP), p.y, 0.05, "floor under %s %s" % [what, p])
	c.that(_overlaps(_capsule(), Transform3D(Basis.IDENTITY, p + Vector3.UP * (H / 2 + 0.03))).is_empty(),
		"no room at %s %s" % [what, p])


func _spawns() -> void:
	c.group = "spawns"
	for crew in 2:
		var base := MapData.base_spawns(crew)
		c.that(base.size() >= 5, "five base spawns")
		for p in base:
			_stands(p, "base spawn")
		for room in 2:
			var spots := MapData.tunnel_spots(crew, room)
			c.that(spots.size() == 5, "five spots in a room")
			for i in spots.size():
				_stands(spots[i], "tunnel room %d/%d spot %d" % [crew, room, i])
				c.that(MapData.room_of(crew, spots[i]) == room, "spot %d/%d/%d is in its room" % [crew, room, i])
				c.that(MapData.in_own_room(1 - crew, spots[i]) and not MapData.in_own_room(crew, spots[i]), "and only the other crew's")
				for j in i:
					c.that(spots[i].distance_to(spots[j]) >= R * 2, "spots overlap")
	for p in MapData.waypoints():
		_stands(p, "waypoint")


## The line of sight helper the server uses must agree with the physics world.
func _sight() -> void:
	c.group = "sight"
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var wrong := 0
	var blocked := 0
	for i in 2000:
		var a := Vector3(rng.randf_range(-70, 70), rng.randf_range(0.5, 5), rng.randf_range(-24, 24))
		var b := a + Vector3(rng.randf_range(-20, 20), rng.randf_range(-2, 2), rng.randf_range(-10, 10))
		var q := PhysicsRayQueryParameters3D.create(a, b, 1)
		q.hit_from_inside = true
		var hit := not space.intersect_ray(q).is_empty()
		blocked += int(hit)
		if hit != MapData.segment_blocked(a, b):
			wrong += 1
	c.that(wrong <= 4, "%d of 2000 lines disagree" % wrong)
	c.that(blocked > 200 and blocked < 1800, "lines of both kinds: %d blocked" % blocked)


## Flood the free space a capsule could be in, at any height a jump could reach,
## and see that it never gets outside the walls. Uses the built scene's boxes.
func _leaks() -> void:
	_flood(false)
	_flood(true)


## With `shut` the tunnel doors count as walls: then no room may be reachable any other way.
func _flood(shut: bool) -> void:
	c.group = "rooms sealed" if shut else "leaks"
	const CELL := 0.5
	var origin := Vector3(-85, 0, -29)
	var size := Vector3i(341, 13, 117) # up to 6 m, above the highest jump
	var solid := PackedByteArray()
	solid.resize(size.x * size.y * size.z)
	for body in map.get_children():
		if not body is StaticBody3D or (body as StaticBody3D).collision_layer == 0:
			continue
		if not shut and (body as StaticBody3D).collision_layer != 1:
			continue
		for node in body.get_children():
			if not (node is CollisionShape3D and node.shape is BoxShape3D):
				continue
			var lo: Vector3 = node.global_position - node.shape.size / 2
			var hi: Vector3 = node.global_position + node.shape.size / 2
			if hi.y <= 0.01:
				continue # the floor
			var r := R * 0.75
			var from := Vector3i(((Vector3(lo.x - r, lo.y - H, lo.z - r) - origin) / CELL).floor()) + Vector3i.ONE
			var to := Vector3i(((Vector3(hi.x + r, hi.y - 0.01, hi.z + r) - origin) / CELL).floor())
			from = from.clamp(Vector3i.ZERO, size)
			to = to.clamp(-Vector3i.ONE, size - Vector3i.ONE)
			for x in range(from.x, to.x + 1):
				for y in range(from.y, to.y + 1):
					for z in range(from.z, to.z + 1):
						solid[x + size.x * (y + size.y * z)] = 1
	var start := Vector3i(((Vector3(0, 0.5, 0) - origin) / CELL).round())
	var stack: Array[Vector3i] = [start]
	solid[start.x + size.x * (start.y + size.y * start.z)] = 1
	var seen := 0
	var out := 0
	var first_out := Vector3.ZERO
	var reached_bases := [false, false]
	while not stack.is_empty():
		var at: Vector3i = stack.pop_back()
		seen += 1
		var p := origin + Vector3(at) * CELL
		if absf(p.x) > 82 or absf(p.z) > 25.6 or (absf(p.x) > 66 and absf(p.z) > 13):
			out += 1
			first_out = p
			continue
		if absf(p.x) > 78:
			reached_bases[0 if p.x < 0 else 1] = true
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
				Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var n := at + d
			if n.x < 0 or n.y < 0 or n.z < 0 or n.x >= size.x or n.y >= size.y or n.z >= size.z:
				continue
			var i := n.x + size.x * (n.y + size.y * n.z)
			if solid[i] == 0:
				solid[i] = 1
				stack.append(n)
	c.that(out == 0, "%d open cells outside the map, e.g. %s" % [out, first_out])
	c.that(seen > 100000 and reached_bases[0] and reached_bases[1], "flood covered the map: %d cells" % seen)
	for home in 2:
		for room in 2:
			var at := Vector3i(((MapData.tunnel_spots(home, room)[0] + Vector3(0, 0.5, 0) - origin) / CELL).round())
			var reached := solid[at.x + size.x * (at.y + size.y * at.z)] == 1
			c.that(reached != shut, "room %d/%d %s" % [home, room, "has another way in" if shut else "cannot be reached"])


# --- walking ---

func _walker() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 1
	body.floor_snap_length = 0.3
	body.floor_max_angle = 0.8 # as player.tscn
	var shape := CollisionShape3D.new()
	shape.shape = _capsule()
	shape.position.y = H / 2
	body.add_child(shape)
	tree.root.add_child(body)
	return body


## Walk every track (a list of points) at run speed, all at once.
## With `jumping` they hop all the time; a track with "hop" jumps whatever it walks into.
func _walk(tracks: Array, jumping: bool, mask := 1) -> Array[String]:
	var walkers := []
	for track: Dictionary in tracks:
		var body := _walker()
		body.collision_mask = mask
		var points: PackedVector3Array = track.points
		body.global_position = points[0] + Vector3.UP * 0.05
		var length := MapData.path_length(points)
		walkers.append({"body": body, "points": points, "next": 1, "name": track.name,
			"hop": track.get("hop", false), "frames": int((length / Tuning.RUN_SPEED * 1.5 + 2.5) * 60)})
	var failures: Array[String] = []
	var frame := 0
	while not walkers.is_empty():
		await tree.physics_frame
		frame += 1
		for w: Dictionary in walkers.duplicate():
			var body: CharacterBody3D = w.body
			var target: Vector3 = w.points[w.next]
			var to := target - body.global_position
			var last: bool = w.next == w.points.size() - 1
			if Vector2(to.x, to.z).length() < 0.35 and (absf(to.y) < 0.4 or (jumping and not last)) \
					and (not w.hop or body.is_on_floor()):
				w.next += 1
				if w.next >= w.points.size():
					walkers.erase(w)
					body.queue_free()
				continue
			var flat := Vector3(to.x, 0, to.z).normalized() * Tuning.RUN_SPEED
			body.velocity.x = flat.x
			body.velocity.z = flat.z
			if body.is_on_floor():
				var hop: bool = (jumping and frame % 50 == 0) or (w.hop and body.is_on_wall())
				body.velocity.y = (Tuning.WALL_JUMP_SPEED if w.hop or body.is_on_wall() else Tuning.JUMP_SPEED) if hop else 0.0
			else:
				body.velocity.y -= Tuning.GRAVITY / 60.0
			body.move_and_slide()
			if frame > w.frames:
				failures.append("%s stuck at %s going to %s" % [w.name, body.global_position, target])
				walkers.erase(w)
				body.queue_free()
	return failures


func _walk_links() -> void:
	c.group = "links"
	var w := MapData.waypoints()
	var tracks := []
	for l in MapData.links():
		tracks.append({"name": "link %s-%s" % [w[l.x], w[l.y]], "points": PackedVector3Array([w[l.x], w[l.y]])})
		tracks.append({"name": "link %s-%s" % [w[l.y], w[l.x]], "points": PackedVector3Array([w[l.y], w[l.x]])})
	var failures := await _walk(tracks, false)
	c.passed += tracks.size() - failures.size()
	for f in failures:
		c.that(false, f)
	# Every waypoint can be reached from the first.
	var seen := {0: true}
	var queue := [0]
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for l in MapData.links():
			for pair: Array in [[l.x, l.y], [l.y, l.x]]:
				if pair[0] == i and not seen.has(pair[1]):
					seen[pair[1]] = true
					queue.append(pair[1])
	c.that(seen.size() == w.size(), "graph is one piece: %d of %d" % [seen.size(), w.size()])


func _walk_lanes() -> void:
	c.group = "lanes"
	var left := {
		"canal north": [[-62, 0, -18.5], [-18, 0, -18.5], [-13, 0, -23], [-6.4, 0, -20], [-3, 0, -17.6], [0, 0, -17.6]],
		"canal south": [[-62, 0, -21.5], [-18, 0, -21.5], [-9, 0, -17], [-7.2, 0, -19.4], [-4.5, 0, -17], [0, 0, -16.4]],
		"arcade a": [[-62, 0, 1.8], [-8, 0, 1.8], [-6, 0.4, 1.8], [0, 0.4, 1.8]],
		"arcade b": [[-62, 0, -1.8], [-8, 0, -1.8], [-6, 0.4, -1.8], [0, 0.4, -1.8]],
		"roof a": [[-62, 0, 17], [-57, 0, 17], [-50, 3, 17], [-29, 3, 17], [-22, 0, 17], [-9, 0, 17], [-7.2, 0, 19.4], [-4.5, 0, 17], [0, 0, 16.4]],
		"roof b": [[-62, 0, 22], [-57, 0, 22], [-50, 3, 22], [-29, 3, 22], [-22, 0, 22], [-13, 0, 22], [-6.4, 0, 20], [-3, 0, 17.6], [0, 0, 17.6]],
		"cut north": [[-40, 0, 0], [-40, 0, -19]],
		"cut south": [[-40, 0, 0], [-40, 0, 7], [-40, 3, 14.6], [-40, 3, 20]],
		"balcony n": [[-13.1, 0, -3.2], [-13.1, 3, -10.6], [-13.1, 3, -13], [0, 3, -13], [0, 3, -10.2]],
		"balcony s": [[-13.1, 0, 3.2], [-13.1, 3, 10.6], [-13.1, 3, 13], [0, 3, 13], [0, 3, 10.2]],
		"under balcony": [[-17, 0, -11.4], [-13, 0, -11.4], [-4.5, 0, -11.4], [0, 0, -11.4]],
		"back door": [[-9.1, 0, -18], [-9.1, 0, -13.5], [-8, 0, -8], [0, 0, -8.6]],
		"street n": [[-17, 0, -19], [-16, 0, -11.4], [-16, 0, 0], [-6, 0.4, 0]],
		"base": [[-79, 0, 0], [-79, 0, 6], [-73.8, 0, 6], [-72.4, 0, 3.4], [-62, 0, 0]],
		"base outside": [[-79, 0, 0], [-79, 0, 6], [-73.8, 0, 6], [-72.4, 0, 9.4], [-64, 0, 9], [-62, 0, 18]],
	}
	var tracks := []
	for name: String in left:
		for right in 2:
			var points := PackedVector3Array()
			for p: Array in left[name]:
				var v := Vector3(p[0], p[1], p[2])
				points.append(MapData.rotate_point(v) if right else v)
			var back := points.duplicate()
			back.reverse()
			tracks.append({"name": "%s %d out" % [name, right], "points": points})
			tracks.append({"name": "%s %d back" % [name, right], "points": back})
	for crew in 2:
		for route in 3:
			tracks.append({"name": "cart path %d %d" % [crew, route], "points": MapData.route_path(crew, route)})
	for jumping: bool in [false, true]:
		var failures := await _walk(tracks, jumping)
		c.passed += tracks.size() - failures.size()
		for f in failures:
			c.that(false, ("jumping: " if jumping else "") + f)


func _doors() -> void:
	c.group = "doors"
	var tracks := []
	for d in MapData.doors():
		var mid: Vector3 = d.box.get_center()
		var sx := signf(mid.x)
		var inside := Vector3(mid.x + sx * 2, 0, mid.z)
		var outside := Vector3(mid.x - sx * 2, 0, mid.z)
		tracks.append({"name": "door %s" % mid, "points": PackedVector3Array([inside, outside])})
	c.that(tracks.size() == 4, "two exits per base")
	var open_failures := await _walk(tracks, false)
	c.that(open_failures.is_empty(), "open doors let players through: %s" % [open_failures])
	map.doors_open = false
	for i in 2:
		await tree.physics_frame
	for jumping: bool in [false, true]:
		var closed := await _walk(tracks, jumping)
		c.that(closed.size() == 4, "closed doors hold players in (%d of 4 held)" % closed.size())


# --- the high roof ---

func _turned(v: Vector3, right: int) -> Vector3:
	return MapData.rotate_point(v) if right else v


func _sees(a: Vector3, b: Vector3) -> bool:
	var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return ray.is_empty() and not MapData.segment_blocked(a, b)


## The ledge looks over the street, and can be shot at from it.
func _ledge() -> void:
	c.group = "ledge"
	var deck := MapData.ROOFTOP_H
	for right in 2:
		var at := _turned(Vector3(-22.75, deck, 9.75), right)
		_stands(at, "ledge")
		var eye := at + Vector3.UP * Tuning.PLAYER_EYE
		for z: float in [3.0, 9.75, 15.0]:
			var target := _turned(Vector3(-16, 1.4, z), right)
			c.that(_sees(eye, target), "ledge %d cannot see the street at %s" % [right, target])
			c.that(_sees(target + Vector3.UP * 0.22, eye), "the street at %s cannot see the ledge %d" % [target, right])
		# The hall's wall is between the ledge and the point, and the roof does not look into the arcade.
		c.that(not _sees(eye, _turned(Vector3(-4, 1.4, 9.75), right)), "ledge %d sees into the hall" % right)
		c.that(not _sees(_turned(Vector3(-30, deck + 1.62, 6), right), _turned(Vector3(-30, 1, 0), right)),
			"arcade wall open %d" % right)


## The balconies: open to the hall floor and the point, and to the back lane through their windows.
func _balcony() -> void:
	c.group = "balcony"
	for right in 2:
		for z: float in [-1.0, 1.0]:
			var head := _turned(Vector3(-3.7, 4.62, 10.8 * z), right)
			for from: Vector3 in [Vector3(0, MapData.POINT_H, 0), Vector3(-7, 0, 2 * z), Vector3(3, 0.4, -3 * z)]:
				var eye := _turned(from, right) + Vector3.UP * Tuning.PLAYER_EYE
				c.that(_sees(eye, head), "%s cannot see balcony %s" % [eye, head])
			var lane := _turned(Vector3(-5.1, Tuning.PLAYER_EYE, 20.4 * z), right) # beside the tower, or the mill
			c.that(_sees(lane, _turned(Vector3(-4.0, 4.5, 12.5 * z), right)), "no shot from the back lane through the window %s" % lane)
			c.that(not _sees(lane, _turned(Vector3(-13, 4.2, 12.5 * z), right)), "the back wall is solid elsewhere")


## Every edge can be jumped over and dropped from, and you can walk on afterwards.
func _drops() -> void:
	c.group = "drops"
	var edges := {
		"base yard": [[-54.8, 3, 9.75], [-59, 0, 9.75], [-62, 0, 0]],
		"cut west": [[-44.5, 3, 7], [-40.5, 0, 7], [-40, 0, 0]],
		"cut east": [[-35.5, 3, 7], [-39.5, 0, 7], [-40, 0, 0]],
		"cut west high": [[-44.5, 3, 12], [-40.5, 1.93, 12], [-40, 0, 0]],
		"cut east high": [[-35.5, 3, 12], [-39.5, 1.93, 12], [-40, 0, 0]],
		"square a": [[-24.5, 3, 5.8], [-19, 0, 5.8], [-17, 0, 0]],
		"square b": [[-24.5, 3, 11], [-18, 0, 11], [-17, 0, 2]],
		"square c": [[-24.5, 3, 13], [-18, 0, 13], [-13, 0, 17.5]],
		"ramp west": [[-53, 3, 12.5], [-53, 1.71, 17.5], [-61, 0, 17.5]],
		"ramp east": [[-26, 3, 12.5], [-26, 1.71, 17.5], [-18, 0, 17.5]],
	}
	var tracks := []
	for name: String in edges:
		for right in 2:
			var points := PackedVector3Array()
			for p: Array in edges[name]:
				points.append(_turned(Vector3(p[0], p[1], p[2]), right))
			tracks.append({"name": "%s %d" % [name, right], "points": points, "hop": true})
	var failures := await _walk(tracks, false)
	c.passed += tracks.size() - failures.size()
	for f in failures:
		c.that(false, f)


## Places a player can stand in a region: tops of boxes, and whatever rays find.
func _standing_spots() -> PackedVector3Array:
	var found := {}
	var shape := _capsule()
	var consider := func(p: Vector3) -> void:
		var key := Vector3i((p * 4).round())
		if not found.has(key) and _overlaps(shape, Transform3D(Basis.IDENTITY, p + Vector3.UP * (H / 2 + 0.03))).is_empty():
			found[key] = p
	# tops of everything low enough to be meant for standing (edges and cover included)
	for b in MapData.solids():
		if b.end.y < 0.5 or b.end.y > 4.45 or b.position.x > 0 or b.end.x < -60 or b.end.z < -17 or b.position.z > 27:
			continue
		var x := b.position.x + 0.15
		while x < b.end.x:
			var z := b.position.z + 0.15
			while z < b.end.z:
				consider.call(Vector3(x, b.end.y, z))
				z += 0.75
			x += 0.75
	# ground and slopes around the roof and in the square
	var x := -60.0
	while x <= 0.0:
		var z := -17.0
		while z <= 19.0:
			if x < -20 and z < 4.0: # arcade and canal side are not near anything high
				z += 1.0
				continue
			for from: float in [2.4, 3.9, 5.4]:
				var y := _floor_height(Vector3(x, from, z))
				if y > -1 and y < 4.45:
					consider.call(Vector3(x, y, z))
			z += 1.0
		x += 1.0
	return PackedVector3Array(found.values())


## Jump from every spot every way, with and without turning in the air (freer than a real
## player), and never land on a forbidden roof, outside the walls, or up on the roof from below.
func _forbidden_roofs() -> void:
	c.group = "forbidden"
	var spots := _standing_spots()
	var jumps := []
	for p in spots:
		for d in 8:
			for turn: float in [0.0, 90.0, -90.0]:
				jumps.append([p, deg_to_rad(d * 45.0), deg_to_rad(turn)])
	var bodies: Array[CharacterBody3D] = []
	for i in 1500:
		bodies.append(_walker())
	var bad: Array[String] = []
	var onto_roof := 0
	var walls := 0
	var next := 0
	var state := []
	state.resize(bodies.size())
	var busy := 0
	while next < jumps.size() or busy > 0:
		for i in bodies.size():
			if state[i] == null and next < jumps.size():
				var j: Array = jumps[next]
				next += 1
				busy += 1
				bodies[i].global_position = j[0] + Vector3.UP * 0.02
				var into := Vector3(-sin(j[1]), 0, -cos(j[1])) # with a wall in front it goes higher, see Player._into_wall
				var hit := KinematicCollision3D.new()
				var wall: bool = bodies[i].test_move(bodies[i].global_transform.translated(Vector3(0, 0.3, 0)), into * Tuning.WALL_REACH, hit) and absf(hit.get_normal().y) < 0.4 and hit.get_normal().dot(into) < -0.35
				walls += int(wall)
				bodies[i].velocity = Vector3.UP * (Tuning.WALL_JUMP_SPEED if wall else Tuning.JUMP_SPEED)
				state[i] = {"jump": j, "frame": 0}
		await tree.physics_frame
		for i in bodies.size():
			if state[i] == null:
				continue
			var body := bodies[i]
			var j: Array = state[i].jump
			state[i].frame += 1
			var frame: int = state[i].frame
			var yaw: float = j[1] + (j[2] if frame > 18 else 0.0)
			body.velocity.x = -sin(yaw) * Tuning.RUN_SPEED
			body.velocity.z = -cos(yaw) * Tuning.RUN_SPEED
			if frame > 1:
				body.velocity.y -= Tuning.GRAVITY / 60.0
			body.move_and_slide()
			var p := body.global_position
			var landed := body.is_on_floor() and frame > 3
			var high := p.y > 4.45
			var outside := absf(p.x) > 82 or absf(p.z) > 27 or p.y < -1
			if outside or (landed and high):
				bad.append("from %s to %s" % [j[0], p])
			elif landed and _room(j[0]) < 0 and _room(p) < 0 and (j[0] as Vector3).y < 1.45 and p.y > 2.6 and absf(p.z) > 4.9 and absf(p.z) < 14.6 \
					and absf(p.x) > 21.9 and absf(p.x) < 57.1 and not (absf(p.x) > 37.9 and absf(p.x) < 42.1):
				onto_roof += 1
				bad.append("climbed from %s to %s" % [j[0], p])
			if outside or landed or frame > 150:
				state[i] = null
				busy -= 1
	for body in bodies:
		body.queue_free()
	c.that(spots.size() > 1500, "%d standing spots, %d jumps" % [spots.size(), jumps.size()])
	c.that(bad.is_empty(), "%d bad jumps (%d up from below), e.g. %s" % [bad.size(), onto_roof, bad.slice(0, 4)])
	print("  forbidden roofs: %d spots, %d jumps, %d of them up a wall" % [spots.size(), jumps.size(), walls])


func _room(p: Vector3) -> int:
	return maxi(MapData.room_of(0, p), MapData.room_of(1, p))


# --- tunnel rooms ---

## No standing spot can be seen, or see out, through any door.
func _hidden_spots() -> void:
	c.group = "hidden"
	for home in 2:
		for room in 2:
			var doors := MapData.room_doors(home, room)
			for spot in MapData.tunnel_spots(home, room):
				for side: Vector3 in [Vector3.ZERO, Vector3(R, 0, 0), Vector3(-R, 0, 0), Vector3(0, 0, R), Vector3(0, 0, -R)]:
					for y: float in [0.2, 0.9, Tuning.PLAYER_EYE]:
						var from := spot + side + Vector3(0, y, 0)
						for i in doors.size():
							c.that(not _through(from, doors[i].box), "door %d/%d/%d shows %s" % [home, room, i, from])
			# and the check can see: someone just inside a door is in sight through it
			for i in doors.size():
				var box: AABB = doors[i].box
				var mid := box.get_center()
				var inward := _inward(doors[i])
				c.that(_through(mid + inward * 1.2, box), "nothing seen through door %d/%d/%d" % [home, room, i])
			# no single place outside watches all three
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			var all := 0
			for n in 1500:
				var eye: Vector3 = doors[n % 3].out + Vector3(rng.randf_range(-14, 14), Tuning.PLAYER_EYE, rng.randf_range(-14, 14))
				var seen := 0
				for door in doors:
					var mid: Vector3 = (door.box as AABB).get_center()
					seen += int((mid - eye).dot(_inward(door)) > 0 and _sees(eye, mid - _inward(door) * 0.15))
				all += int(seen == 3)
			c.that(all == 0, "%d places see all three doors of room %d/%d" % [all, home, room])


static func _inward(door: Dictionary) -> Vector3:
	var box: AABB = door.box
	var to: Vector3 = box.get_center() - door.out
	return Vector3(0, 0, signf(to.z)) if box.size.x > box.size.z else Vector3(signf(to.x), 0, 0)


## True if some straight line from `from` passes through the doorway and goes on 1.5 m outside.
func _through(from: Vector3, box: AABB) -> bool:
	var across := 0 if box.size.x > box.size.z else 2
	for i in 21:
		for j in 7:
			var at := box.get_center()
			at[across] = box.position[across] + 0.02 + (box.size[across] - 0.04) * i / 20.0
			at.y = box.position.y + 0.02 + (box.size.y - 0.04) * j / 6.0
			var beyond := at + (at - from).normalized() * 1.5
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, beyond, 1)).is_empty():
				return true
	return false


## Each door lets its own crew walk through both ways, holds the other crew, and stops every shot.
func _barriers() -> void:
	c.group = "barriers"
	map.doors_open = true
	var list := MapData.barriers()
	c.that(list.size() == 12, "three doors, two rooms, two halves")
	for crew in 2:
		var tracks := []
		var theirs := []
		for b in list:
			var door: Dictionary = MapData.room_doors(b.home_crew, b.room)[b.door]
			var out: Vector3 = door.out
			var box: AABB = door.box
			var mid := box.get_center()
			var within := Vector3(mid.x, out.y, mid.z) + _inward(door) * 1.3
			var outside := Vector3(mid.x, out.y, mid.z) - _inward(door) * 1.3
			var list_for: Array = tracks if b.home_crew != crew else theirs
			list_for.append({"name": "crew %d in %d/%d/%d" % [crew, b.home_crew, b.room, b.door], "points": PackedVector3Array([outside, within])})
			if b.home_crew != crew:
				list_for.append({"name": "crew %d out %d/%d/%d" % [crew, b.home_crew, b.room, b.door], "points": PackedVector3Array([within, outside])})
		c.that(tracks.size() == 12 and theirs.size() == 6, "%d doors to use, %d to be kept out of" % [tracks.size() / 2, theirs.size()])
		var mask := 1 | MapData.barrier_layer(crew)
		var failures := await _walk(tracks, false, mask)
		c.that(failures.is_empty(), "crew %d walks through its own doors: %s" % [crew, failures.slice(0, 3)])
		for jumping: bool in [false, true]:
			var held := await _walk(theirs, jumping, mask)
			c.that(held.size() == 6, "crew %d kept out, jumping %s (%d of 6 held)" % [crew, jumping, held.size()])
		var player: CharacterBody3D = load("res://player/player.tscn").instantiate()
		player.set("crew", crew)
		tree.root.add_child(player)
		c.that(player.collision_mask == mask | MapData.FENCE, "a player of crew %d collides with %d" % [crew, player.collision_mask])
		player.free()
	const Gun := preload("res://player/gun.gd")
	for b in list:
		var door: Dictionary = MapData.room_doors(b.home_crew, b.room)[b.door]
		var box: AABB = door.box
		var mid := box.get_center()
		var inward := _inward(door)
		for from: Vector3 in [mid - inward * 1.2, mid + inward * 1.2]:
			var way := (mid - from).normalized()
			var end := Gun.wall_point(space, from, way)
			c.that(from.distance_to(end) < 1.25, "shot through door %s from %s reached %s" % [mid, from, end])
			var open := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 2.0, 1))
			c.that(open.is_empty(), "and only the barrier is there to stop it")
		var deep := Gun.wall_point(space, mid, inward)
		c.that(mid.distance_to(deep) < 0.01, "an eye in a door shoots nothing")
