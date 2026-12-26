extends Node3D
## Every place a hole may be, over the whole map: holes are dug from a spot every 2 m, in 24 directions
## and at 7 distances, and each one the game allows is checked here by other means than the game uses:
## a fine grid of where a body can stand and walk, flooded from the point and from the entrance.
##   tests/abilities/koshen.sh map <from x> <to x>

const Game := preload("res://main/game.gd")
const Heroes := preload("res://heroes/list.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Command := preload("res://net/command.gd")
const Gun := preload("res://player/gun.gd")
const MAP := preload("res://map/map.tscn")

const CELL := 0.5
const X0 := -84.0
const Z0 := -27.0
const W := 336
const H := 108
const MASK := Gun.WORLD_LAYER | MapData.ALL_BARRIERS
const STEP := 2.0 # metres between the spots dug from
const FAR := 45.0 # metres on foot: 40, and what walking on a grid adds

var floor_y := PackedFloat32Array() # per cell, NAN where nobody can stand
var links := PackedByteArray() # per cell, a bit per way out
var main_part := PackedByteArray() # 1 if it can be walked to from the point
const WAYS := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
var space: PhysicsDirectSpaceState3D
var _body := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	var map: Node3D = MAP.instantiate()
	add_child(map)
	var game := Game.new()
	game.name = "Game"
	game.map = map
	game.bot_count = 0
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	map.doors_open = true
	Session.things.all.clear()
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	var args := OS.get_cmdline_user_args()
	var from_x := float(args[0]) if args.size() > 0 else -84.0
	var to_x := float(args[1]) if args.size() > 1 else 84.0
	space = get_world_3d().direct_space_state
	_body.radius = 0.38
	_body.height = 1.7
	_query.shape = _body
	_query.collision_mask = MASK
	_grid()
	var k := Session.add_bot(func(_p, _c) -> void: pass, 0)
	Session.set_hero(k, Heroes.find("koshen"))

	var spots := 0
	var legal := 0
	var why := {}
	var bad := {"bounds": [], "room": [], "spawn": [], "height": [], "pocket": [], "walk": [], "body": []}
	var z := Z0 + 1.0
	while z < Z0 + H * CELL:
		var x := snappedf(maxf(from_x, X0 + 1.0), STEP)
		while x < minf(to_x, X0 + W * CELL - 1.0):
			var i := _cell(Vector3(x, 0, z))
			x += STEP
			if i < 0 or is_nan(floor_y[i]) or floor_y[i] > Dig.FLOOR_HIGH or not main_part[i]:
				continue
			var at := Vector3(X0 + (i % W + 0.5) * CELL, floor_y[i], Z0 + (i / W + 0.5) * CELL)
			k.global_position = at + Vector3(0, 0.001, 0)
			k.grounded = true
			spots += 1
			var exits := []
			for turn in 24:
				for far: float in [4.0, 5.5, 7.0, 8.5, 10.0, 12.0, 14.0]:
					var found := Dig.plan(k, turn * TAU / 24.0, Dig.pitch_for(far, k.hero.eye), Session.things)
					if found.ok:
						exits.append([found.entrance, found.exit])
					else:
						why[found.why] = why.get(found.why, 0) + 1
			if exits.is_empty():
				continue
			var dist := _flood(i, int(FAR / CELL * 2.0))
			for e: Array in exits:
				legal += 1
				for kind: String in _wrong(e[0], e[1], dist):
					if bad[kind].size() < 4:
						bad[kind].append([e[0], e[1]])
					elif bad[kind].size() < 5:
						bad[kind].append("and more")
		z += STEP
	var words := {"bounds": "out of bounds", "room": "into a tunnel room or by a door", "spawn": "into a spawn room or by a spawn spot",
			"height": "off the ground and the point", "pocket": "into a sealed pocket", "walk": "further than 40 m on foot", "body": "where a body does not fit"}
	print("  x %.0f..%.0f: %d spots, %d holes allowed, refused: %s" % [from_x, to_x, spots, legal, why])
	var wrong := 0
	for kind: String in bad:
		if bad[kind]:
			wrong += 1
			print("  FAIL  a hole leads %s: %s" % [words[kind], bad[kind]])
		else:
			print("  ok    none leads %s (%d holes)" % [words[kind], legal])
	var enough := spots > 20 and legal > 200
	print(("  ok    " if enough else "  FAIL  ") + "and holes can be dug there at all")
	print("%d passed, %d failed" % [bad.size() - wrong + int(enough), wrong + int(not enough)])
	get_tree().quit(1 if wrong or not enough else 0)


func _wrong(entrance: Vector3, exit: Vector3, dist: PackedInt32Array) -> Array:
	var out := []
	for at: Vector3 in [entrance, exit]:
		if absf(at.x) > 82.0 - 0.4 or absf(at.z) > 25.5 - 0.4:
			out.append("bounds")
		if at.y < -0.05 or at.y > 0.45:
			out.append("height")
		if absf(at.x) >= 75.0:
			out.append("spawn")
		if MapData.room_of(0, at + Vector3(0, 0.1, 0)) >= 0 or MapData.room_of(1, at + Vector3(0, 0.1, 0)) >= 0:
			out.append("room")
		for d in MapData.doors() + MapData.barriers():
			if (d.box as AABB).grow(1.9).has_point(at + Vector3(0, 0.1, 0)):
				out.append("room")
		for crew in 2:
			for p: Vector3 in MapData.base_spawns(crew):
				if at.distance_to(p) < 2.8:
					out.append("spawn")
			for room in 2:
				for p: Vector3 in MapData.tunnel_spots(crew, room):
					if at.distance_to(p) < 2.8:
						out.append("room")
	var near := _near(exit)
	if near.is_empty() or not near.any(func(i: int) -> bool: return main_part[i] == 1):
		out.append("pocket")
	elif not near.any(func(i: int) -> bool: return dist[i] >= 0):
		out.append("walk")
	# the body that comes up: lifted a little where the floor slopes
	var fits := false
	for lift: float in [0.03, 0.12, 0.25]:
		_query.transform.origin = exit + Vector3(0, 0.9 + lift, 0)
		_body.radius = 0.4
		_body.height = 1.8
		fits = fits or space.intersect_shape(_query, 1).is_empty()
	_body.radius = 0.38
	_body.height = 1.7
	if not fits:
		out.append("body")
	return out


func _cell(at: Vector3) -> int:
	var x := int((at.x - X0) / CELL)
	var z := int((at.z - Z0) / CELL)
	return z * W + x if x >= 0 and z >= 0 and x < W and z < H else -1


## Walkable cells within 0.6 m of `at`, at its height.
func _near(at: Vector3) -> Array:
	var out := []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var i := _cell(at + Vector3(dx * CELL, 0, dz * CELL))
			if i >= 0 and not is_nan(floor_y[i]) and absf(floor_y[i] - at.y) < 0.45:
				out.append(i)
	return out


func _fits(at: Vector3) -> bool:
	_query.transform.origin = at + Vector3(0, 0.85 + 0.12, 0)
	return space.intersect_shape(_query, 1).is_empty()


## The floor and the low steps up onto the point. Balconies and roofs are left out: a way that needs
## them is no way here.
func _grid() -> void:
	floor_y.resize(W * H)
	links.resize(W * H)
	var at := PackedVector3Array()
	at.resize(W * H)
	for i in W * H:
		var x := X0 + (i % W + 0.5) * CELL
		var z := Z0 + (i / W + 0.5) * CELL
		floor_y[i] = NAN
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 1.4, z), Vector3(x, -0.6, z), MASK)
		var hit := space.intersect_ray(ray)
		if hit and hit.position.y < 1.0 and _fits(hit.position):
			floor_y[i] = hit.position.y
			at[i] = hit.position
	for i in W * H:
		if is_nan(floor_y[i]):
			continue
		for way in 4:
			var x: int = i % W + WAYS[way].x
			var z: int = i / W + WAYS[way].y
			if x < 0 or x >= W or z < 0 or z >= H:
				continue
			var j := z * W + x
			if is_nan(floor_y[j]) or absf(floor_y[i] - floor_y[j]) > 0.4 or not _fits((at[i] + at[j]) / 2.0):
				continue
			links[i] |= 1 << way
			links[j] |= 1 << (way + 4)
	var from := _cell(Vector3.ZERO)
	var reached := _flood(from, 1000000)
	main_part.resize(W * H)
	for i in W * H:
		main_part[i] = int(reached[i] >= 0)


## Distance over the grid from `start`, in half cells (a diagonal is three), -1 beyond `most`.
func _flood(start: int, most: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(W * H)
	dist.fill(-1)
	var buckets := [[start], [], [], []]
	var best := {start: 0}
	var d := 0
	var waiting := 1
	while waiting > 0 and d <= most:
		var now: Array = buckets[d % 4]
		buckets[d % 4] = []
		for i: int in now:
			waiting -= 1
			if dist[i] >= 0:
				continue
			dist[i] = d
			var bits := links[i]
			for way in 8:
				if not bits >> way & 1:
					continue
				var j: int = i + WAYS[way].x + WAYS[way].y * W
				if dist[j] >= 0:
					continue
				var next := d + (3 if way & 1 else 2)
				if best.get(j, 1000000) <= next:
					continue
				best[j] = next
				buckets[next % 4].append(j)
				waiting += 1
		d += 1
	return dist
