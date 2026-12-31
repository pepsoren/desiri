extends "res://tests/abilities/rules_test.gd"
## People on foot on the hill, with a player's own body and nothing but the keys: each route both ways for both crews,
## each tunnel door outward and not inward, the base doors, and the unseen edge. One server, no network.
##   tests/hill/walk.sh            everything
##   tests/hill/walk.sh doors      one part

const TICKS_A_METRE := 60.0 / Tuning.RUN_SPEED
const Cart := preload("res://sim/cart.gd")
const Stage := preload("res://main/menu_stage.gd")
const WHEEL := 0.35 # metres of ground the cart rolls over, or that show under it

var ground: Terrain
var jumps: Array[Vector3] = [] # where one was needed


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"
	parts = ["routes", "tunnels", "steal", "gates", "edge", "ways", "cart"]


func fresh() -> void:
	super()
	ground = MapData.terrain
	ground.rooms_dug = true


## Runs along `path`. Returns the metres done before it got stuck, or -1 when it got to the end.
func walk(p: Player, path: PackedVector3Array) -> float:
	var next := 0
	var done := 0.0
	var best := INF
	var stuck := 0
	jumps.clear()
	while next < path.size():
		var to := path[next]
		var d := to - p.global_position
		if Vector2(d.x, d.z).length() < 0.7:
			if absf(d.y) > 1.3:
				return done
			done += path[next].distance_to(path[next - 1]) if next else 0.0
			next += 1
			best = INF
			stuck = 0
			continue
		aims[p.id] = Vector3(to.x, p.eye().y, to.z)
		keys[p.id] = Command.FORWARD
		if stuck > 20:
			keys[p.id] |= Command.JUMP * (stuck % 2)
			if stuck == 21:
				jumps.append(p.global_position)
		run(1)
		var left := Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length()
		stuck = 0 if left < best - 0.02 else stuck + 1
		best = minf(best, left)
		if stuck > 150 or not p.alive:
			keys[p.id] = 0
			return done
	keys[p.id] = 0
	return -1.0


func _routes() -> void:
	for crew in 2:
		for half in 2:
			for route in 2:
				for back: bool in [false, true]:
					var path := MapData.route_path(half, route)
					if back:
						path.reverse()
					var p := someone(crew, path[0])
					run(5)
					var got := walk(p, path)
					var name := "crew %d, %s of crew %d, %s" % [crew, MapData.route_names()[route], half, "homeward" if back != (crew == half) else "outward"]
					check(got < 0.0 and jumps.is_empty(), name + (": all of it" if got < 0.0 and jumps.is_empty() else ": stuck after %.0f m at %.1v" % [got, p.global_position] if got >= 0.0 else ": only with a jump at %s" % [jumps]))
					Session._drop(p.id)


func _tunnels() -> void:
	if not ground.baked.rooms.all(func(r: Dictionary) -> bool: return r.dug):
		check(false, "every door of the tunnel rooms can be walked through: the bake found one shut")
		return
	for home in 2:
		var crew := 1 - home
		for room in 2:
			var spots := MapData.tunnel_spots(home, room)
			for d in MapData.room_doors(home, room).size():
				var door: Dictionary = MapData.room_doors(home, room)[d]
				var pose: Transform3D = door.pose
				var out := pose * Vector3(0, 0, -1.6)
				var got := 0
				var fell := 0.0
				for spot in spots:
					var p := someone(crew, spot)
					run(5)
					fell = maxf(fell, absf(p.global_position.y - spot.y))
					var way := PackedVector3Array(door.trail) if door.has("trail") and door.trail else PackedVector3Array()
					var fine := walk(p, _from(spot, way, out)) < 0.0 and jumps.is_empty()
					got += int(fine)
					if not fine:
						print("    from %.1v: at %.1v%s" % [spot, p.global_position, " jumped at %s" % [jumps] if jumps else ""])
					Session._drop(p.id)
				# and back in: never for those whose half it is
				var into := 0
				for who in 2:
					var p := someone(who, out)
					run(5)
					walk(p, PackedVector3Array([pose * Vector3(0, 0, 1.2)]))
					into += int(MapData.room_of(home, p.global_position + Vector3(0, 0.1, 0)) >= 0) << who
					if who == home and into & 1 << who:
						print("    in: %.2v of the door" % [pose.affine_inverse() * p.global_position])
					Session._drop(p.id)
				check(got == spots.size() and fell < 0.3, "crew %d leaves %s of crew %d by its door %d from %d of %d places" % [crew, ground.plan.rooms[room].name, home, d, got, spots.size()])
				check(into & 1 << home == 0, "and nobody of crew %d gets in by it (%d)" % [home, into])


## The cart stolen out past the tunnels' line, through the real rules and the real spawn: the thieves still come
## back in the rooms on that half, until it has been pushed back inside the line.
func _steal() -> void:
	for a in 2:
		var b := 1 - a
		fresh()
		var rules := game.rules
		rules.debug_skip_vote() # the routes are known then
		rules.debug_set_cart(a, _share_out(a, rules.routes[a], 33.0))
		var thief := someone(b, MapData.base_spawns(b)[0])
		var dier := someone(b, MapData.base_spawns(b)[1])
		var keeper := someone(a, MapData.base_spawns(a)[0])
		var behind := func() -> void: # the way it came, clear of its sides
			var path := MapData.route_path(rules.path_crew, rules.routes[rules.path_crew])
			thief.place(MapData.path_point(path, rules.cart_s + 3.6) + Vector3(0, 0.05, 0), 0)
		var until := func(done: Callable, pushing: bool, most := 60.0) -> bool:
			for i in int(most * 60):
				if pushing:
					behind.call()
				run(1, true)
				if done.call():
					return true
			return false
		var dies_and_comes_back := func() -> Vector3:
			dier.place(MapData.path_point(MapData.route_path(b, rules.routes[b]), 12.0) + Vector3(0, 0.05, 0), 0)
			dier.safe_until = 0
			Session.server.damage(dier, 10000, keeper.id)
			check(not dier.alive, "dies")
			until.call(func() -> bool: return dier.alive, false, 12.0)
			return dier.global_position
		check(until.call(func() -> bool: return rules.holder == b, true), "crew %d steals it %.0f m out" % [b, absf(rules.cart_pos.x)])
		thief.place(MapData.base_spawns(b)[0] + Vector3(0, 0.05, 0), 0) # and it stands
		var at: Vector3 = dies_and_comes_back.call()
		check(absf(rules.cart_pos.x) > Tuning.TUNNEL_LINE_X and MapData.room_of(a, at + Vector3(0, 0.1, 0)) >= 0,
				"a thief who dies comes back in a tunnel room on crew %d's half (%.1v)" % [a, at])
		# one of them stays in there while it shuts
		var room := MapData.room_of(a, at + Vector3(0, 0.1, 0))
		var stayer := someone(b, MapData.tunnel_spots(a, maxi(room, 0))[1])
		check(until.call(func() -> bool: return not rules.tunnels_open(b), true), "pushed back inside the line the rooms shut")
		check(absf(rules.cart_pos.x) < Tuning.TUNNEL_SHUT_X and rules.path_crew == a, "at %.1f m" % absf(rules.cart_pos.x))
		thief.place(MapData.base_spawns(b)[0] + Vector3(0, 0.05, 0), 0)
		run(20, true)
		check(not Session.rooms.open(b, tick), "and are told to be shut")
		at = dies_and_comes_back.call()
		check(Array(MapData.base_spawns(b)).any(func(s: Vector3) -> bool: return at.distance_to(s) < 0.5),
				"now whoever dies comes back at base (%.1v)" % at)
		var door: Dictionary = MapData.room_doors(a, maxi(room, 0))[0]
		var trail := PackedVector3Array(door.trail) if door.has("trail") and door.trail else PackedVector3Array()
		var out: Vector3 = (door.pose as Transform3D) * Vector3(0, 0, -1.6)
		var got := walk(stayer, _from(stayer.global_position, trail, out))
		check(got < 0.0 and MapData.room_of(a, stayer.global_position + Vector3(0, 0.1, 0)) < 0, "who was in the room when it shut walks out")


## The share of `crew`'s route at which the cart is `out` metres from the middle in x.
func _share_out(crew: int, route: int, out: float) -> float:
	var path := MapData.route_path(crew, route)
	var length := MapData.path_length(path)
	var s := 0.0
	while s < length and absf(MapData.path_point(path, s).x) < out:
		s += 0.05
	return s / length


## The line on the floor from where one stands: its nearest point first.
func _from(at: Vector3, line: PackedVector3Array, out: Vector3) -> PackedVector3Array:
	var way := PackedVector3Array()
	if line:
		var first := 0
		for i in line.size():
			if line[i].distance_to(at) < line[first].distance_to(at):
				first = i
		way = line.slice(first)
	way.append(out)
	return way


## The wall in the crew's yard (a tram in the Ring's) stands between where one comes back and the doors: one goes round the end that is nearer.
func _round_yard_wall(from: Vector3, to: Vector3) -> PackedVector3Array:
	var turned := from.x > 0.0
	var a := Vector2(-from.x, -from.z) if turned else Vector2(from.x, from.z)
	var b := Vector2(-to.x, -to.z) if turned else Vector2(to.x, to.z)
	var out := PackedVector3Array()
	var ring := MapData.key == "ring" # there it is a tram
	if Geometry2D.segment_intersects_segment(a, b, Vector2(-79.6, -6.3) if ring else Vector2(-71.3, 21.4), Vector2(-79.6, 2.3) if ring else Vector2(-71.3, 32.1)) == null:
		return out
	var ends := [[Vector2(-81.6, -6.4), Vector2(-79.6, -7.0), Vector2(-77.6, -6.4)], [Vector2(-81.6, 2.4), Vector2(-79.6, 3.0), Vector2(-77.6, 2.4)]] if ring else [[Vector2(-72.4, 21.6), Vector2(-71.3, 21.2), Vector2(-70.2, 21.6)], [Vector2(-72.2, 32.1), Vector2(-71.3, 32.5), Vector2(-70.4, 32.1)]]
	var length := func(e: Array) -> float: return a.distance_to(e[0]) + b.distance_to(e[2])
	for q: Vector2 in ends[0] if length.call(ends[0]) < length.call(ends[1]) else ends[1]:
		out.append(Vector3(-q.x, from.y, -q.y) if turned else Vector3(q.x, from.y, q.y))
	return out


func _gates() -> void:
	_framed()
	_menu()
	for crew in 2:
		for shut: bool in [true, false]:
			map.doors_open = not shut
			run(3)
			var out := 0
			var tried := 0
			for spot in MapData.base_spawns(crew):
				for d in MapData.doors().filter(func(g: Dictionary) -> bool: return g.crew == crew):
					var p := someone(crew, spot)
					run(5)
					tried += 1
					var way := _round_yard_wall(spot, d.pose * Vector3(0, 0, 1.5))
					if MapData.key == "ring" and d.size.x < 6.0: # round the tree before it
						way.append(d.pose * Vector3(2.6, 0, 3.2))
					walk(p, way + PackedVector3Array([d.pose * Vector3(0, 0, 1.5), d.pose * Vector3(0, 0, -2.5)]))
					out += int(MapData.base_of(p.global_position) != crew)
					Session._drop(p.id)
			check(out == (0 if shut else tried), "crew %d with its base doors %s: %d of %d get out" % [crew, "shut" if shut else "open", out, tried])
	map.doors_open = true


## Shut doors reach from post to post.
func _framed() -> void:
	map.doors_open = true
	run(2)
	for d: Dictionary in MapData.doors():
		var pose: Transform3D = d.pose
		var gap := 0.0
		for h: float in [0.8, 1.6, 2.4]:
			for side: float in [-1.0, 1.0]:
				var hit := _ray(pose * Vector3(0, h, 0), pose * Vector3(side * 8.0, h, 0))
				gap = maxf(gap, hit - d.size.x / 2.0)
		check(gap < 0.03 and d.size.x > 3.0, "a base door of crew %d is %.1f m wide, %.2f m short of its frame" % [d.crew, d.size.x, maxf(gap, 0.0)])


## Behind the menu nothing stands before the camera, and all who wait there are seen.
func _menu() -> void:
	var shot: Dictionary = Stage.SHOTS.get(where, Stage.SHOTS.hill)
	var up := Vector3(0, MapData.point_y(), 0)
	var eye: Vector3 = shot.camera
	var view := Transform3D(Basis.looking_at(shot.at - shot.camera), eye)
	var tall := tan(deg_to_rad(shot.fov / 2.0))
	var near := INF
	for x: float in [-2.2, -1.6, -1.0, -0.5, 0.0, 0.5, 1.0]: # the picture sits to the right: the left shows more
		for y: float in [-0.3, 0.2, 0.8]:
			near = minf(near, _ray(eye, view * (Vector3(x * tall * 16.0 / 9.0 * 0.58, y * tall, -1.0) * 40.0)))
	var hidden := 0
	for at: Vector2 in shot.stand:
		var to := up + Vector3(at.x, 1.3, at.y)
		hidden += int(_ray(eye, to) < eye.distance_to(to))
	check(near > 3.5 and hidden == 0, "the menu's camera: the nearest wall is %.1f m off, %d of %d people hidden" % [near, hidden, shot.stand.size()])


## Metres to the first wall on the way, or INF.
func _ray(from: Vector3, to: Vector3) -> float:
	var hit := map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return from.distance_to(hit.position) if hit else INF


## Runs and jumps at the edge of the world from all sides.
func _edge() -> void:
	var gone := 0
	var n := 0
	var stands := ground.stands()
	for i in 72:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 72.0)
		var at := Vector3.ZERO
		for s in stands:
			if s.normalized().dot(way) > 0.98 and s.length() > at.length():
				at = s
		if at == Vector3.ZERO:
			continue
		n += 1
		var p := someone(i % 2, at)
		aims[p.id] = at + way * 200.0
		keys[p.id] = Command.FORWARD | Command.JUMP * (i % 2)
		for k in 180:
			run(1)
			if i % 2:
				keys[p.id] ^= Command.JUMP
			aims[p.id] = p.global_position + way * 50.0
		gone += int(not p.alive or not ground.box.has_point(Vector2(p.global_position.x, p.global_position.z)) or p.global_position.y < MapData.low())
		Session._drop(p.id)
	check(n > 40 and gone == 0, "%d of %d get off the hill over its edge" % [gone, n])


## A share of the bots' ways, by a player and not by the bake's body.
func _ways() -> void:
	var nav: Dictionary = ground.baked.nav
	var links: PackedInt32Array = nav.links
	var bad := {0: [], 1: [], 2: []}
	var n := {0: 0, 1: 0, 2: 0}
	for l in range(0, links.size(), 3 * 7):
		var a: Vector3 = nav.points[links[l]]
		var b: Vector3 = nav.points[links[l + 1]]
		var kind := links[l + 2]
		if MapData.kept(a) or MapData.kept(b):
			continue
		var p := someone(0, a)
		run(3)
		n[kind] += 1
		var got := false
		aims[p.id] = Vector3(b.x, p.eye().y, b.z)
		for k in int(a.distance_to(b) * TICKS_A_METRE * 1.6) + 60:
			aims[p.id] = Vector3(b.x, p.eye().y, b.z)
			keys[p.id] = Command.FORWARD | (Command.JUMP if kind == 2 and k in [1, 3, 5] else 0)
			run(1)
			var d := b - p.global_position
			if Vector2(d.x, d.z).length() < 0.7 and absf(d.y) < 0.9:
				got = true
				break
		if not got:
			bad[kind].append("%.1v to %.1v" % [a, b])
		Session._drop(p.id)
	for kind in 3:
		check(bad[kind].size() <= n[kind] * [0.02, 0.05, 0.12][kind], "%d of %d %s fail with a player: %s" % [bad[kind].size(), n[kind], ["ways", "drops", "jumps"][kind], bad[kind].slice(0, 3)])


## The cart along both ways: it goes through nothing, nor do those who ride on it, its wheels are on the ground,
## and somebody gets past it.
func _cart() -> void:
	var boxes: Array[BoxShape3D] = []
	for part: Array in Cart.BOXES:
		var box := BoxShape3D.new()
		box.size = part[1] * 2.0 - Vector3(0, WHEEL, 0) # what is lower than a wheel is driven over
		boxes.append(box)
	var rider := BoxShape3D.new()
	rider.size = Vector3(1.6, Tuning.PLAYER_HEIGHT, 3.2)
	for route in 2:
		var path := MapData.route_path(0, route)
		var clips := []
		var heads := []
		var hangs := []
		var tight := []
		var s := 0.0
		while s <= MapData.path_length(path):
			var pose := MapData.cart_pose(path, s)
			for i in boxes.size():
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = boxes[i]
				query.transform = pose.translated_local(Cart.BOXES[i][0] + Vector3(0, WHEEL / 2, 0))
				query.collision_mask = 1
				var hits: PackedVector3Array = ground.space.collide_shape(query, 8)
				if hits:
					clips.append("%.1f m, box %d: %.1v" % [s, i, hits[1]])
			var above := PhysicsShapeQueryParameters3D.new()
			above.shape = rider
			above.transform = Transform3D(Basis(Vector3.UP, pose.basis.get_euler().y), pose * Vector3(0, Tuning.CART_LOAD.y, 0) + Vector3(0, Tuning.PLAYER_HEIGHT / 2 + 0.05, 0))
			above.collision_mask = 1
			var over: PackedVector3Array = ground.space.collide_shape(above, 8)
			if over:
				heads.append("%.1f m: %.1f m over its floor at %.1v" % [s, over[1].y - pose.origin.y, over[1]])
			for x: float in [-1.5, 1.5]:
				for z: float in [-1.9, 1.9]:
					var wheel := pose * Vector3(x, 0, z)
					var gap := wheel.y - MapData.terrain.floor_below(wheel + Vector3(0, 1.0, 0), 6.0)
					if absf(gap) > WHEEL:
						hangs.append("%.1f m: %+.2f at %.1v" % [s, gap, wheel])
			var free := 0
			for side: float in [-1.0, 1.0]:
				free += int([-2.4, -1.2, 0.0, 1.2, 2.4].all(func(z: float) -> bool: return _stands_by(pose * Vector3(side * 2.35, 0, z))))
			if free == 0:
				tight.append("%.1f m %.1v" % [s, pose.origin])
			s += 0.5
		var name: String = MapData.route_names()[route]
		for list: Array in [clips, heads, hangs, tight]:
			if list:
				print("    ", "\n    ".join(list))
		check(clips.is_empty(), "%s: the cart goes through nothing (%d)" % [name, clips.size()])
		check(heads.is_empty(), "%s: nor do those who ride on it (%d)" % [name, heads.size()])
		check(hangs.is_empty(), "%s: its wheels are on the ground (%d)" % [name, hangs.size()])
		check(tight.is_empty(), "%s: one gets past it on foot (%d)" % [name, tight.size()])


func _stands_by(at: Vector3) -> bool:
	var y := MapData.terrain.floor_below(at + Vector3(0, 1.2, 0), 3.0)
	if not is_finite(y):
		return false
	var body := CapsuleShape3D.new()
	body.radius = Tuning.PLAYER_RADIUS
	body.height = Tuning.PLAYER_HEIGHT - 0.3 # its feet may be on a slope
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = Vector3(at.x, y + 0.35 + body.height / 2, at.z)
	query.collision_mask = 1 | MapData.FENCE
	return ground.space.intersect_shape(query, 1).is_empty()
