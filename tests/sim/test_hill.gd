extends "res://tests/sim/test_rules.gd"
## The same rules on the hill: two routes that wind and slope, and its tunnel rooms.

const TerrainMap := preload("res://map/terrain_map.gd")


func run(check: RefCounted, tree: SceneTree) -> void:
	c = check
	MapData.use("hill")
	var map := TerrainMap.new() # a door is watched only by who can see it
	map.terrain = MapData.terrain
	tree.root.add_child(map)
	for i in 3:
		await tree.physics_frame
	MapData.terrain.rooms_dug = true
	for test in [_capture_speeds, _contest_and_drain, _scoring, _steal, _two_routes, _pose, _back_and_forth, _rooms, _doors, _match]:
		c.group = (test as Callable).get_method().trim_prefix("_")
		(test as Callable).call()
	MapData.use("city")
	map.queue_free()
	c.that(MapData.route_count() == 3 and MapData.terrain == null, "and the city is back as it was")


func _two_routes() -> void:
	c.that(MapData.route_count() == 2 and MapData.route_names() == (["Old town", "Gorge"] as Array[String]), "two routes with names")
	var z := Vector3.ZERO
	c.that(_tally_over_seeds([], [P(1, 0, z)]).seen == [0, 1], "no votes is one of the two")
	c.that(_tally_over_seeds([[1, 1, false], [2, 0, false]], []).seen == [0, 1], "tie is random")
	c.that(_tally_over_seeds([[1, 1, false], [2, 1, false], [3, 0, false]], []).seen == [1], "majority")
	c.that(_tally_over_seeds([[1, 0, false], [2, 1, true], [3, 1, true]], [P(1, 0, z), P(2, 0, z, true, true)]).seen == [0], "bot votes ignored with a human")
	var r := RoundRules.new(1)
	r.cast_vote(1, 0, 1)
	r.cast_vote(1, 0, 2)
	c.that(r.public_state(0).my_votes == {1: 1}, "there is no third")
	c.that(r.public_state(1).my_votes == {}, "the other crew is not told")
	for crew in 2:
		for route in 2:
			r = _new(route, route)
			r.debug_set_cart(crew, 0.0)
			var steps := 0
			while r.phase == RoundRules.Phase.PLAY and steps < 12000:
				r.step(1.0 / 60, _escort(r, crew))
				steps += 1
			c.near(steps / 60.0, Tuning.HAUL_TIME, 0.03, "crew %d route %d haul time" % [crew, route])
			c.that(r.result.reason == "delivered" and MapData.base_of(r.cart_pos) == crew, "and it ends in their base")


## Turns and slopes come on gently, the cart lies on its way, and the halves are alike.
func _pose() -> void:
	for route in 2:
		for crew in 2:
			var path := MapData.route_path(crew, route)
			var turn := 0.0
			var tilt := 0.0
			var off := 0.0
			var where := 0.0
			var last := MapData.cart_pose(path, 0.0)
			c.that(last.basis.z.abs().is_equal_approx(Vector3.RIGHT), "on the point it stands along x whoever has it")
			var s := 0.0
			while s < MapData.path_length(path) - 0.05:
				s += 0.05
				var pose := MapData.cart_pose(path, s)
				turn = maxf(turn, rad_to_deg(last.basis.z.angle_to(pose.basis.z)))
				tilt = maxf(tilt, rad_to_deg(absf(asin(pose.basis.z.y))))
				if absf(pose.origin.y - MapData.path_point(path, s).y) > off:
					off = absf(pose.origin.y - MapData.path_point(path, s).y)
					where = s
				c.that(absf(pose.basis.x.y) < 0.001, "never on its side") if absf(pose.basis.x.y) >= 0.001 else null
				last = pose
			c.that(turn < 2.0, "%d/%d turns %.2f degrees at most in 5 cm" % [crew, route, turn])
			c.that(tilt < 20.0 and tilt > 3.0, "slopes with its way, %.0f degrees at most" % tilt)
			c.that(off < 0.5, "%d/%d %.2f m off its way at most, at %.0f m" % [crew, route, off, where])
			print("  %d/%d: %.2f m over its way at most, %.0f m out; %.0f degrees" % [crew, route, off, where, tilt])
		var a := MapData.cart_pose(MapData.route_path(0, route), 30.0)
		var b := MapData.cart_pose(MapData.route_path(1, route), 30.0)
		c.that(b.origin.distance_to(MapData.rotate_point(a.origin)) < 0.001 and b.basis.z.distance_to(MapData.rotate_point(a.basis.z)) < 0.001, "the other half is this one turned")


func _back_and_forth() -> void:
	for a in 2:
		for mine in 2:
			var b := 1 - a
			var theirs := 1 - mine
			var r := _captured(a, mine if a == 0 else theirs, theirs if a == 0 else mine)
			_run_for(r, 20.0, _escort.bind(r, a))
			c.near(r.cart_s, 20.0 * MapData.route_length(mine) / Tuning.HAUL_TIME, 0.1, "out along %s" % MapData.route_names()[mine])
			_steal_by(r, b)
			var last := r.cart_pos
			var jump := 0.0
			while r.path_crew == a and r.phase == RoundRules.Phase.PLAY:
				r.step(DT, _escort(r, b))
				jump = maxf(jump, last.distance_to(r.cart_pos))
				last = r.cart_pos
			c.that(jump < 0.1 and r.path_crew == b and r.cart_s < 0.2, "back to the point the way it came")
			_run_for(r, 10.0, _escort.bind(r, b))
			c.that(r.cart_pos.distance_to(MapData.path_point(MapData.route_path(b, theirs), r.cart_s)) < 0.01 and r.cart_s > 5, "then the thieves' own route")


## Shares of a route at which the cart is `out` metres from the middle in x.
func _share(crew: int, route: int, out: float) -> float:
	var path := MapData.route_path(crew, route)
	var length := MapData.path_length(path)
	var s := 0.0
	while s < length and absf(MapData.path_point(path, s).x) < out:
		s += 0.02
	return s / length


func _rooms() -> void:
	for a in 2:
		var b := 1 - a
		for route in 2:
			var r := _new(route, route)
			r.debug_set_cart(a, _share(a, route, 30.9))
			c.that(not r.tunnels_open(b) and r.respawn_points(b) == MapData.base_spawns(b), "closed at 30.9 m out")
			r.debug_set_cart(a, _share(a, route, 31.1))
			c.that(r.tunnels_open(b) and not r.tunnels_open(a), "open for the others at 31.1")
			var used := {}
			for step in 40:
				var share := lerpf(_share(a, route, 31.1), 0.99, step / 39.0)
				r.debug_set_cart(a, share)
				var room := r.respawn_room(b)
				used[room] = true
				c.that(r.respawn_points(b) == MapData.tunnel_spots(a, room), "they come back in it")
				var door: Dictionary = MapData.room_doors(a, room)[r.best_door(b, room)]
				var walk := MapData.door_way(a, room, r.best_door(b, room), route, r.cart_s)
				for other in 2:
					for d in 3:
						c.that(MapData.door_way(a, other, d, route, r.cart_s) >= walk - 0.001, "no door of either room is a shorter run")
				c.that(walk < 75.0, "%s, %.0f%%: %.0f m on foot from %s" % [MapData.route_names()[route], share * 100, walk, door.pose.origin])
			print("  %s, crew %d hauls: rooms %s" % [MapData.route_names()[route], a, used.keys()])
			_steal_by(r, b)
			c.that(r.tunnels_open(b) and not r.tunnels_open(a), "the thieves keep them while it is still out there")
			_time_until(r, _escort.bind(r, b), func() -> bool: return r.path_crew == b)
			c.that(not r.tunnels_open(a) and not r.tunnels_open(b), "shut once it is pushed all the way back")
	MapData.terrain.rooms_dug = false
	var r := _new(0, 0)
	r.debug_set_cart(0, 0.8)
	c.that(not r.tunnels_open(1) and r.respawn_points(1) == MapData.base_spawns(1), "while no room is dug they start at the base")
	MapData.terrain.rooms_dug = true


func _doors() -> void:
	for home in 2:
		for room in 2:
			c.that(MapData.tunnel_spots(home, room).size() == 5, "five places")
			for spot in MapData.tunnel_spots(home, room):
				c.that(MapData.room_of(home, spot) == room and MapData.in_own_room(1 - home, spot) and not MapData.in_own_room(home, spot), "in the room, the other crew's")
			for d in MapData.room_doors(home, room):
				var pose: Transform3D = d.pose
				c.that(MapData.room_of(home, pose * Vector3(0, 0.1, -1.6)) < 0, "outside is outside")
				c.that(MapData.passes(d, pose * Vector3(0, 1, 1), pose * Vector3(0, 1, -1)), "through it")
				c.that(not MapData.passes(d, pose * Vector3(3, 1, 1), pose * Vector3(3, 1, -1)), "not beside it")
	var a := MapData.room_doors(0, 0)
	var r := _new(0, 0)
	r.debug_set_cart(0, _share(0, 0, 33.0))
	r.step(0.01, [])
	var best := r.best_door(1, 0)
	r.step(0.01, [P(1, 0, a[best].out)])
	c.that(r.best_door(1, 0) != best, "not the door with an enemy at it")
	r.step(0.01, [P(1, 1, a[best].out)])
	c.that(r.best_door(1, 0) == best, "a friend there is no threat")
