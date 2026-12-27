extends RefCounted
## How the practice yard looks: a walled yard behind the crew's base where people have trained for years.
## map/yard/yard_map.gd calls dress() once, never on a headless machine. Everything solid is drawn from the
## same boxes and slopes it is made of (map/yard/yard.gd), so what one sees is what one touches; the rest is
## paint on the floor and walls, things under half a metre at the foot of a wall, and things above head height.

const Look := preload("res://desiri_look/look.gd")
const MenuLook := preload("res://ui/look.gd")
const Yard := preload("res://map/yard/yard.gd")
const Scenery := preload("res://desiri_look/scenery.gd")
const PLACE := preload("res://map/hill/look/place.gdshader") # the hill's painted surfaces, by vertex colour

## Clearer and a little warmer than the hill's air: the far end of the yard must read.
const AIR := {
	"fog_shape": Vector4(24.0, 0.006, 160.0, 0.93), "mist_shape": Vector4(0.1, 0.0, 14.0, 0.0),
	"fog_near_col": Color("1b3d46"), "fog_far_col": Color("4f8682"), "sky_top_col": Color("1f4652"),
}
const SUN := Color("ffe6c4")
const SUN_TURN := Vector3(-54, -114, 0) # from behind whoever comes in, onto the climb and the run
const PAINTS := {
	# the floor is the calmest thing on the screen
	"earth": {"two_tone": 0.3, "patch_scale": 0.032, "patch_amount": 0.06, "blot": 0.07, "tone": Color("4f453c"), "shade_energy": 1.45},
	"stone": {"moss": 0.3, "edge": 0.35, "patch_amount": 0.12, "shade": Color("7f8f98"), "shade_energy": 1.5},
	"plaster": {"flake": 1.0, "under": Color("63605a"), "patch_amount": 0.12, "blot": 0.12, "shade": Color("7f8f98"), "shade_energy": 1.5},
	"wood": {"grain": 1.0, "edge": 0.25, "shade_energy": 1.45},
	"cloth": {"sway": 0.015, "patch_scale": 0.3, "patch_amount": 0.2, "shade_energy": 1.45},
	"sack": {"patch_scale": 0.5, "patch_amount": 0.18, "blot": 0.16, "shade_energy": 1.45},
	"iron": {"glint": 1.0},
	"paint": {"patch_scale": 0.9, "patch_amount": 0.05, "blot": 0.22, "shade_energy": 1.45},
}

const EARTH := Color("655a4f")
const TRODDEN := Color("7d7062")
const WALL := Color("56706c")
const PILLAR := Color("435557")
const REPAIR: Array[Color] = [Color("657b76"), Color("4c6462"), Color("5f716b")]
const OLD := Color("737a76")
const BLOCK := Color("7b8179")
const COPING := Color("34454a")
const WOOD := Color("7c5a3d")
const DARK_WOOD := Color("4a372a")
const SACK := Color("8d8673")
const RAGS: Array[Color] = [Color("c9c6b8"), Color("2f6ea8"), Color("4e7b74"), Color("6d5570")] # washed out, none of them amber
const IRON := Color("37343a")
const CHALK := Color("d9d5c3")
const CREW := Color("2f6ea8")

static var _mats := {}


static func dress(map: Node3D) -> void:
	Look.setup()
	var breathe := func() -> void:
		for k: String in AIR:
			Look.set_air(k, AIR[k])
	breathe.call()
	map.tree_entered.connect(breathe) # it is kept while another map is up, and put back as it was
	map.tree_exiting.connect(func() -> void: # the city's air again
		for k: String in Look.FOG:
			Look.set_air(k, Look.FOG[k])
		Look.set_air("fog_shape", Look.FOG_SHAPE)
		Look.set_air("mist_shape", Look.MIST_SHAPE))
	var air := WorldEnvironment.new()
	var env := Look.environment()
	var sun := Look.tune_sun(DirectionalLight3D.new())
	sun.name = "Sun"
	sun.light_color = SUN
	sun.light_energy = 1.3
	sun.rotation_degrees = SUN_TURN
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_dir", sun.basis.z)
	air.environment = env
	map.add_child(air)
	map.add_child(sun)
	var root := Node3D.new()
	root.name = "Yard"
	map.add_child(root)
	var terrain: Yard = map.terrain
	_floor(root, terrain)
	_walls(root)
	for item in terrain.boxes:
		match item.kind:
			"old": _old(root, item.box)
			"block": _block(root, item.box)
			"deck": _deck(root, item.box)
			"sacks": _cover(root, item.box)
	for r in terrain.ramps:
		_ramp(root, r)
	_marks(root)
	_track(root, terrain)
	_clutter(root)
	_overhead(root)
	_lamps(root)
	_far(root)


static func _paint(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = PLACE
		for k: String in PAINTS.get(kind, {}):
			m.set_shader_parameter(k, PAINTS[kind][k])
		_mats[kind] = m
	return _mats[kind]


## A colour as the shader reads it from a vertex, with how open the spot is (1) or shut in (0).
static func _col(c: Color, open := 1.0) -> Color:
	var out := c.srgb_to_linear() / 1.6
	out.a = open
	return out


static func _mesh(parent: Node3D, kind: String, points: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, index: PackedInt32Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _paint(kind)
	parent.add_child(mi)
	return mi


static func _samples(lo: float, hi: float, r: float, step: float, extra: Array) -> Array:
	var out: Array = [lo, lo + r * 0.3, lo + r]
	var n := int((hi - lo - 2.0 * r) / step)
	for i in n:
		out.append(lo + r + (hi - lo - 2.0 * r) * (i + 1) / (n + 1))
	for e: float in extra:
		if e > lo + r + 0.05 and e < hi - r - 0.05:
			out.append(e)
	out.append_array([hi - r, hi - r * 0.3, hi])
	out.sort()
	return out


## A box with rounded edges, `r` round. Darker toward the floor it stands on if `grounded`.
## `pose` turns and moves it; without one the box is where it says.
static func _round(parent: Node3D, box: AABB, r: float, colour: Color, kind: String, grounded := false, pose := Transform3D.IDENTITY) -> MeshInstance3D:
	r = minf(r, minf(box.size.x, minf(box.size.y, box.size.z)) * 0.49)
	var lo := box.position
	var hi := box.end
	var axes := []
	for a in 3:
		axes.append(_samples(lo[a], hi[a], r, 2.0, [lo.y + 0.45, lo.y + 1.1] if a == 1 and grounded else []))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	var inner_lo := lo + Vector3.ONE * r
	var inner_hi := hi - Vector3.ONE * r
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for side in 2:
			var first := points.size()
			var us: Array = axes[u]
			var vs: Array = axes[v]
			for i in us.size():
				for j in vs.size():
					var p := Vector3.ZERO
					p[a] = hi[a] if side else lo[a]
					p[u] = us[i]
					p[v] = vs[j]
					var c := p.clamp(inner_lo, inner_hi)
					var n := (p - c).normalized()
					var at := c + n * r
					points.append(pose * at)
					normals.append(pose.basis * n)
					var open := 1.0
					if grounded:
						open = lerpf(0.42, 1.0, smoothstep(0.0, 1.1, at.y - lo.y))
					colours.append(_col(colour, open))
			for i in us.size() - 1:
				for j in vs.size() - 1:
					var p00 := first + i * vs.size() + j
					var p01 := p00 + 1
					var p10 := p00 + vs.size()
					var p11 := p10 + 1
					if side:
						index.append_array([p00, p01, p11, p00, p11, p10])
					else:
						index.append_array([p00, p11, p01, p00, p10, p11])
	return _mesh(parent, kind, points, normals, colours, index)


static func _slab(parent: Node3D, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, r: float, colour: Color, kind: String, grounded := false) -> MeshInstance3D:
	return _round(parent, AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0)), r, colour, kind, grounded)


# ---- the ground

## Metres from a spot to a line of spots.
static func _from_way(p: Vector2, way: PackedVector2Array) -> float:
	var best := INF
	for i in way.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])))
	return best


static func _floor(root: Node3D, terrain: Yard) -> void:
	var ways: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-22, 0), Vector2(-19, -17), Vector2(21, -17)]),
		PackedVector2Array([Vector2(-21, 0), Vector2(-4, 1), Vector2(14, 3)]),
		PackedVector2Array([Vector2(-21, 0), Vector2(-24, 9), Vector2(-22, 20.8)]),
		PackedVector2Array([Vector2(-16, Yard.STRAIGHT_Z), Vector2(Yard.STRAIGHT_X.y - 0.6, Yard.STRAIGHT_Z)]),
		PackedVector2Array([Vector2(8, 14), Vector2(14, 19), Vector2(16, 19)]),
	]
	var x := Yard.HALF.x
	var z := Yard.HALF.y
	var nx := 90
	var nz := 68
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var p := Vector2(-x + 2.0 * x * i / nx, -z + 2.0 * z * j / nz)
			var near := INF # how far the nearest thing standing on the floor is
			near = minf(x - absf(p.x), z - absf(p.y))
			for item in terrain.boxes:
				var b: AABB = item.box
				if item.kind != "floor" and item.kind != "wall":
					var d := Vector2(maxf(0.0, maxf(b.position.x - p.x, p.x - b.end.x)), maxf(0.0, maxf(b.position.z - p.y, p.y - b.end.z)))
					near = minf(near, d.length())
			var walked := 0.0
			for way in ways:
				walked = maxf(walked, 1.0 - smoothstep(0.7, 2.4, _from_way(p, way)))
			points.append(Vector3(p.x, 0, p.y))
			normals.append(Vector3.UP)
			colours.append(_col(EARTH.lerp(TRODDEN, walked), lerpf(0.34, 1.0, smoothstep(0.0, 1.3, near))))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + nx + 1
			index.append_array([a, a + 1, b + 1, a, b + 1, b])
	_mesh(root, "earth", points, normals, colours, index).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---- the walls

## A spot on the inside of a wall: `side` 0 north, 1 south, 2 west, 3 east, `along` it, up `y`, `out` from its face.
static func _on_wall(side: int, along: float, y: float, out: float) -> Vector3:
	match side:
		0: return Vector3(along, y, -Yard.HALF.y + out)
		1: return Vector3(along, y, Yard.HALF.y - out)
		2: return Vector3(-Yard.HALF.x + out, y, along)
		_: return Vector3(Yard.HALF.x - out, y, along)


## A flat thing on the inside of a wall, `wide` along it and `proud` of it.
static func _on(root: Node3D, side: int, along: float, y0: float, y1: float, wide: float, proud: float, colour: Color, kind: String, r := 0.04) -> MeshInstance3D:
	var a := _on_wall(side, along - wide / 2.0, y0, -0.05)
	var b := _on_wall(side, along + wide / 2.0, y1, proud)
	return _round(root, AABB(a, b - a).abs(), r, colour, kind)


static func _walls(root: Node3D) -> void:
	var x := Yard.HALF.x
	var z := Yard.HALF.y
	var tall := Yard.WALL
	# in bays between the piers: some still keep their plaster, some are bare old concrete
	var bays := [[-x - 1, -20.0, -10.0, 0.0, 10.0, 20.0, x + 1], [-x - 1, -20.0, -10.0, 0.0, 10.0, 20.0, x + 1], [-z, -12.0, 0.0, 12.0, z], [-z, -12.0, 0.0, 12.0, z]]
	var kept := [[true, false, false, true, false, true], [false, true, false, false, true, false], [true, false, false, true], [false, true, true, false]]
	for side in 4:
		for i in bays[side].size() - 1:
			var a := _on_wall(side, bays[side][i], 0.0, -1.0)
			var b := _on_wall(side, bays[side][i + 1], tall, 0.0)
			_round(root, AABB(a, b - a).abs(), 0.03, WALL if kept[side][i] else WALL.darkened(0.07), "plaster" if kept[side][i] else "stone", true)
	# a capping of dark stone, and a stone foot
	for side in 4:
		var half := x if side < 2 else z
		var a := _on_wall(side, -half - 0.2, tall - 0.2, -1.05)
		var b := _on_wall(side, half + 0.2, tall + 0.28, 0.22)
		_round(root, AABB(a, b - a).abs(), 0.16, COPING, "stone")
		_on(root, side, 0.0, 0.0, 0.42, half * 2.0, 0.045, COPING, "stone", 0.03)
	# old concrete piers, evenly, as it was built
	for along: float in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		_on(root, 0, along, 0.0, tall - 0.2, 0.9, 0.048, PILLAR, "stone", 0.04)
		if along < 12.0: # the climb stands against the south wall's east end
			_on(root, 1, along, 0.0, tall - 0.2, 0.9, 0.048, PILLAR, "stone", 0.04)
	for along: float in [-12.0, 12.0]:
		_on(root, 2, along, 0.0, tall - 0.2, 0.9, 0.048, PILLAR, "stone", 0.04)
		_on(root, 3, along, 0.0, tall - 0.2, 0.9, 0.048, PILLAR, "stone", 0.04)
	# and patched since: [side, along, from, to, wide, which]
	for p: Array in [[0, -25.0, 0.6, 3.4, 4.2, 0], [0, -6.5, 2.2, 5.0, 3.0, 2], [0, 15.5, 0.4, 2.6, 5.0, 1], [0, 25.0, 3.8, 6.6, 3.4, 0],
			[1, -26.0, 1.8, 4.4, 3.2, 2], [1, -4.5, 3.6, 5.8, 4.6, 0], [1, 7.0, 4.2, 6.2, 2.4, 1],
			[2, -17.0, 0.5, 3.0, 3.6, 1], [2, 17.5, 3.0, 5.6, 4.0, 2], [3, -17.0, 1.4, 4.8, 4.4, 2], [3, 3.5, 0.5, 3.2, 5.2, 0], [3, -3.5, 4.0, 6.4, 3.0, 1]]:
		_patch(root, p[0], p[1], (p[2] + p[3]) / 2.0, p[4] / 2.0, (p[3] - p[2]) / 2.0, REPAIR[p[5]])


## New mortar over a hole: an uneven shape, a finger proud of the wall.
static func _patch(root: Node3D, side: int, along: float, y: float, wide: float, high: float, colour: Color) -> void:
	var facing := _on_wall(side, 0, 0, 1) - _on_wall(side, 0, 0, 0)
	var u := facing.cross(Vector3.UP).normalized()
	var rim := PackedVector3Array()
	var r := RandomNumberGenerator.new()
	r.seed = hash([side, along, y])
	for i in 18:
		var a := TAU * i / 18.0
		var k := r.randf_range(0.72, 1.08)
		# squarish, as a trowel leaves it
		var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.5), signf(sin(a)) * pow(absf(sin(a)), 0.5)) * k
		rim.append(_on_wall(side, along, y, 0.022) + u * c.x * wide + Vector3.UP * c.y * high)
	_fan(root, "stone", _on_wall(side, along, y, 0.022), rim, facing, colour)


static func _fan(root: Node3D, kind: String, middle: Vector3, rim: PackedVector3Array, facing: Vector3, colour: Color) -> void:
	var points := PackedVector3Array([middle])
	points.append_array(rim)
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for i in points.size():
		normals.append(facing)
		colours.append(_col(colour))
	var index := PackedInt32Array()
	for i in rim.size():
		var p := 1 + i
		var q := 1 + (i + 1) % rim.size()
		var forward := (points[q] - middle).cross(points[p] - middle).dot(facing) > 0.0
		index.append_array([0, p, q] if forward else [0, q, p])
	_mesh(root, kind, points, normals, colours, index).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---- what stands in it

## The high walls of the climb and the one at the end of the dash straight.
static func _old(root: Node3D, b: AABB) -> void:
	_round(root, b, 0.06, OLD, "plaster", true)
	var cap := AABB(Vector3(b.position.x - 0.03, b.end.y - 0.22, b.position.z - 0.03), Vector3(b.size.x + 0.04, 0.23, b.size.z + 0.06))
	cap = cap.intersection(AABB(Vector3(-Yard.HALF.x, 0, -Yard.HALF.y), Vector3(Yard.HALF.x * 2, 20, Yard.HALF.y * 2)))
	_round(root, cap, 0.07, COPING, "stone")


## The platforms of the run and the steps of the climb: blocks with their top edges chalked, so they read.
static func _block(root: Node3D, b: AABB) -> void:
	_round(root, b, 0.07, BLOCK, "stone", true)
	var top := b.end.y
	for x: float in [b.position.x + 0.09, b.end.x - 0.19]:
		_slab(root, x, x + 0.1, top - 0.03, top + 0.008, b.position.z + 0.1, b.end.z - 0.1, 0.015, CHALK, "paint")
	for x: float in [b.position.x - 0.008, b.end.x - 0.022]:
		_slab(root, x, x + 0.03, top - 0.17, top - 0.05, b.position.z + 0.12, b.end.z - 0.12, 0.012, CHALK, "paint")


static func _deck(root: Node3D, b: AABB) -> void:
	# a dark core, stone under, boards on top
	_slab(root, b.position.x, b.end.x - 0.02, 0.0, b.end.y - 0.05, b.position.z + 0.02, b.end.z - 0.02, 0.05, COPING, "stone", true)
	var boards := int(b.size.z / 0.55)
	var wide := b.size.z / boards
	for i in boards:
		var z := b.position.z + wide * i
		var shade := WOOD.darkened(0.12 * ((i * 7) % 3) / 2.0)
		_slab(root, b.position.x, b.end.x, b.end.y - 0.12, b.end.y + 0.002, z + 0.006, z + wide - 0.006, 0.025, shade, "wood")


## One filled sack, `size` long (x), high and wide: a pillow, pinched where it is tied.
static func _sack(root: Node3D, pose: Transform3D, size: Vector3, colour: Color) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	var around := 24
	var up := 12
	for j in up + 1:
		var v := -PI / 2.0 + PI * j / up
		for i in around + 1:
			var w := -PI + TAU * i / around
			var c := Vector3(cos(v), sin(v), cos(v))
			c = Vector3(_puff(c.x, 0.45) * _puff(cos(w), 0.4), _puff(sin(v), 0.7), _puff(c.z, 0.45) * _puff(sin(w), 0.4))
			var pinch := 1.0 - 0.45 * pow(absf(c.x), 7.0)
			points.append(Vector3(c.x * size.x, c.y * size.y * pinch, c.z * size.z * (1.0 - 0.18 * pow(absf(c.x), 7.0))) / 2.0)
	# normals from the neighbours, so that the pinch is lit as it is shaped
	var row := around + 1
	for j in up + 1:
		for i in row:
			var k := j * row + i
			var du := points[j * row + (i + 1) % around] - points[j * row + (i + around - 1) % around]
			var dv := points[mini(j + 1, up) * row + i] - points[maxi(j - 1, 0) * row + i]
			var n := dv.cross(du)
			n = Vector3(0, signf(points[k].y), 0) if j == 0 or j == up or n.length() < 1e-9 else n.normalized()
			if n.dot(points[k]) < 0.0:
				n = -n
			normals.append(pose.basis * n)
			colours.append(_col(colour, lerpf(0.55, 1.0, smoothstep(-0.5, 0.1, points[k].y / size.y))))
	for k in points.size():
		points[k] = pose * points[k]
	for j in up:
		for i in around:
			var p := j * row + i
			for t: Array in [[p, p + 1, p + row + 1], [p, p + row + 1, p + row]]:
				var face := (points[t[2]] - points[t[0]]).cross(points[t[1]] - points[t[0]])
				index.append_array(t if face.dot(normals[t[0]] + normals[t[1]] + normals[t[2]]) > 0.0 else [t[0], t[2], t[1]])
	_mesh(root, "sack", points, normals, colours, index)


static func _puff(c: float, e: float) -> float:
	return signf(c) * pow(absf(c), e)


## Sacks of earth to get behind, stacked to fill the box that stops shots.
static func _cover(root: Node3D, b: AABB) -> void:
	_slab(root, b.position.x + 0.16, b.end.x - 0.16, 0.0, b.end.y - 0.16, b.position.z + 0.16, b.end.z - 0.16, 0.05, SACK.darkened(0.55), "sack")
	var layers := 5
	var high := b.size.y / layers
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in layers:
		# along the wall of them, every other layer half a sack on; the ends of a layer are turned across
		var long := b.size.z / 3.0
		var z := b.position.z
		var cuts: Array[float] = [z]
		if i % 2:
			cuts.append(z + long / 2.0)
		while cuts[-1] + long * 0.75 < b.end.z:
			cuts.append(minf(cuts[-1] + long, b.end.z))
		cuts[-1] = b.end.z
		for k in cuts.size() - 1:
			for side in 2:
				var at := Vector3(b.position.x + b.size.x * (0.27 + 0.46 * side), high * (i + 0.5), (cuts[k] + cuts[k + 1]) / 2.0)
				var turn := Basis(Vector3.UP, PI / 2 + r.randf_range(-0.05, 0.05))
				_sack(root, Transform3D(turn, at), Vector3(cuts[k + 1] - cuts[k] + 0.04, high * 1.22, b.size.x * 0.56), SACK.darkened(r.randf_range(0.0, 0.2)))


## A slope of boards: a wedge, closed, with battens to walk up.
static func _ramp(root: Node3D, ramp: Dictionary) -> void:
	var b: AABB = ramp.box
	var rise: Vector3 = ramp.rise
	var run := absf(b.size.dot(rise.abs()))
	var across := rise.cross(Vector3.UP)
	var wide := absf(b.size.dot(across.abs()))
	var foot := Vector3(b.get_center().x, b.position.y, b.get_center().z) - rise * run / 2.0
	var side := across * wide / 2.0
	var up := Vector3(0, b.size.y, 0)
	var a := foot - side
	var c := foot + side
	var d := a + rise * run
	var e := c + rise * run
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	var inside := foot + rise * run * 0.66 + up * 0.33
	for face: Array in [[a, c, e + up, d + up], [a, d, e, c], [d, d + up, e + up, e], [a, d + up, d], [c, e, e + up]]:
		var middle := Vector3.ZERO
		for p: Vector3 in face:
			middle += p / face.size()
		var n: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
		if n.dot(middle - inside) < 0.0:
			n = -n
		var first := points.size()
		for p: Vector3 in face:
			points.append(p)
			normals.append(n)
			colours.append(_col(WOOD.darkened(0.08) if n.y < 0.5 else WOOD, 0.75 if p.y - b.position.y < 0.1 and n.y < 0.5 else 1.0))
		for i in range(1, face.size() - 1):
			# the front of a triangle is the side it runs clockwise from
			var forward: bool = (face[i + 1] - face[0]).cross(face[i] - face[0]).dot(n) > 0.0
			index.append_array([first, first + i, first + i + 1] if forward else [first, first + i + 1, first + i])
	_mesh(root, "wood", points, normals, colours, index)
	var slope := (rise * run + up).normalized()
	var battens := int(run / 0.7)
	for i in battens:
		var at := foot + (rise * run + up) * (i + 0.5) / battens
		var out := across.cross(slope).normalized()
		out = -out if out.y < 0.0 else out
		var pose := Transform3D(Basis(slope, out, slope.cross(out)), at)
		_round(root, AABB(Vector3(-0.05, -0.02, -wide / 2.0 + 0.06), Vector3(0.1, 0.045, wide - 0.12)), 0.018, DARK_WOOD, "wood", false, pose)


# ---- paint

static func _label(root: Node3D, text: String, at: Vector3, size: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = MenuLook.font("black")
	l.font_size = 128
	l.pixel_size = size / 128.0
	l.modulate = Color(CHALK, 0.85)
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	# flat on the floor, read by someone looking east
	l.transform = Transform3D(Basis(Vector3.UP, -PI / 2) * Basis(Vector3.RIGHT, -PI / 2), at)
	root.add_child(l)


static func _line(root: Node3D, from: Vector2, to: Vector2, wide: float) -> void:
	var d := to - from
	var pose := Transform3D(Basis(Vector3.UP, -d.angle()), Vector3((from.x + to.x) / 2.0, 0, (from.y + to.y) / 2.0))
	_round(root, AABB(Vector3(-d.length() / 2.0, -0.02, -wide / 2.0), Vector3(d.length(), 0.028, wide)), 0.012, CHALK.darkened(0.12), "paint", false, pose).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _marks(root: Node3D) -> void:
	# the line to shoot from, and how far each one stands from it
	_line(root, Vector2(Yard.LINE.x, Yard.LINE.z - 4.0), Vector2(Yard.LINE.x, Yard.LINE.z + 4.0), 0.22)
	for l in Yard.LANE:
		var at := Vector3(Yard.LINE.x + sqrt(l.x * l.x - l.y * l.y), 0.012, Yard.LINE.z + l.y)
		_line(root, Vector2(at.x - 0.75, at.z - 0.8), Vector2(at.x - 0.75, at.z + 0.8), 0.1)
		_label(root, str(int(l.x)), at + Vector3(-1.6, 0, 0), 1.35)
	# the open ground inside the loop
	var last := Vector2(Yard.PIT.x + Yard.PIT_RADIUS, Yard.PIT.z)
	for i in range(1, 49):
		var a := TAU * i / 48.0
		var p := Vector2(Yard.PIT.x + cos(a) * Yard.PIT_RADIUS, Yard.PIT.z + sin(a) * Yard.PIT_RADIUS)
		if i % 2:
			_line(root, last, p, 0.09)
		last = p
	# the straight: a mark every five metres, and something to run at
	for x: float in [-16.0, -11.0, -6.0, -1.0]:
		_line(root, Vector2(x, Yard.STRAIGHT_Z - 1.2), Vector2(x, Yard.STRAIGHT_Z + 1.2), 0.1)
	var face := Yard.STRAIGHT_X.y
	for ring: Array in [[0.8, CHALK], [0.55, OLD], [0.3, CHALK]]:
		_disc(root, Vector3(face - 0.008 - 0.004 * (0.8 - ring[0]) * 10.0, 1.4, Yard.STRAIGHT_Z), Vector3.LEFT, ring[0], ring[1])
	# where to jump into the steps: two chalk points up, and the boot marks of everyone who has
	for i in range(1, 4):
		var x := Yard.CLIMB_X[i] - 0.012
		var floor_y := Yard.STEP_UP * (i - 1)
		var mid := (Yard.CLIMB_Z.x + Yard.CLIMB_Z.y) / 2.0
		for tip: float in [0.95, 1.3]:
			for side: float in [-1.0, 1.0]:
				_mark(root, Vector3(x, floor_y + tip - 0.3, mid + 0.42 * side), Vector3(x, floor_y + tip, mid), 0.11)
		for m: Array in [[0.5, -0.8, 0.08], [0.72, 0.75, 0.1], [0.4, 0.55, 0.06], [1.05, -0.72, 0.07]]:
			_disc(root, Vector3(x, floor_y + m[0], mid + m[1]), Vector3.LEFT, m[2], CHALK.darkened(0.35))


## A stroke of chalk on a face that looks west.
static func _mark(root: Node3D, from: Vector3, to: Vector3, wide: float) -> void:
	var side := (to - from).cross(Vector3.LEFT).normalized() * wide / 2.0
	_fan(root, "paint", (from + to) / 2.0, PackedVector3Array([from - side, to - side, to + side, from + side]), Vector3.LEFT, CHALK)


static func _disc(root: Node3D, at: Vector3, facing: Vector3, radius: float, colour: Color) -> void:
	var points := PackedVector3Array([at])
	var normals := PackedVector3Array([facing])
	var colours := PackedColorArray([_col(colour)])
	var index := PackedInt32Array()
	var u := facing.cross(Vector3.UP).normalized()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(at + (u * cos(a) + Vector3.UP * sin(a)) * radius)
		normals.append(facing)
		colours.append(_col(colour))
	for i in 24:
		var p := 1 + i
		var q := 1 + (i + 1) % 24
		var forward := (points[q] - points[0]).cross(points[p] - points[0]).dot(facing) > 0.0
		index.append_array([0, p, q] if forward else [0, q, p])
	_mesh(root, "paint", points, normals, colours, index).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lays the track again, where the cart's way has changed (map: map/yard/yard_map.gd).
static func retrack(map: Node3D) -> void:
	var root: Node3D = map.get_node_or_null("Yard")
	if not root:
		return
	var old := root.get_node_or_null("Track")
	if old:
		root.remove_child(old)
		old.queue_free()
	_track(root, map.terrain)


## The cart's own track: two iron rails on sleepers, flush with the ground.
static func _track(root: Node3D, terrain: Yard) -> void:
	var track := Node3D.new()
	track.name = "Track"
	root.add_child(track)
	var length := MapData.route_length(0)
	var path := MapData.route_path(0, 0)
	var steps := int(length / 0.9)
	var last: Array[Vector3] = []
	for i in steps + 1:
		var s := length * i / steps
		var pose := terrain.cart_pose(path, s)
		var rails: Array[Vector3] = [pose * Vector3(-1.05, 0, 0), pose * Vector3(1.05, 0, 0)]
		if i < steps:
			_round(track, AABB(Vector3(-1.45, -0.05, -0.14), Vector3(2.9, 0.062, 0.28)), 0.02, DARK_WOOD, "wood", false, pose)
		if i > 0:
			for k in 2:
				var d := rails[k] - last[k]
				var lay := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (rails[k] + last[k]) / 2.0)
				_round(track, AABB(Vector3(-d.length() / 2.0 - 0.03, 0.0, -0.05), Vector3(d.length() + 0.06, 0.045, 0.1)), 0.015, IRON, "iron", false, lay)
		last = rails


## Sacks and boards left at the foot of walls: low, against something, and no more than a few in one place.
static func _clutter(root: Node3D) -> void:
	var x := Yard.HALF.x
	var z := Yard.HALF.y
	# [spot, turn, what]
	for c: Array in [[Vector3(-x + 0.55, 0, -z + 0.75), 0.2, "sacks"], [Vector3(-x + 0.45, 0, 11.5), PI / 2 + 0.1, "sacks"],
			[Vector3(x - 0.6, 0, -z + 0.7), -0.5, "sacks"], [Vector3(-12.0, 0, -z + 0.4), 0.05, "boards"], [Vector3(x - 0.45, 0, -2.0), PI / 2, "boards"],
			[Vector3(2.0, 0, z - 0.45), -0.06, "sacks"]]:
		var base := Transform3D(Basis(Vector3.UP, c[1]), c[0])
		if c[2] == "sacks":
			for s: Array in [[Vector3(-0.35, 0.13, 0.0), 0.15], [Vector3(0.38, 0.12, 0.05), -0.25], [Vector3(0.05, 0.33, -0.02), 0.5]]:
				var pose := base * Transform3D(Basis(Vector3.UP, s[1]), s[0])
				_sack(root, pose, Vector3(0.76, 0.28, 0.48), SACK.darkened(0.1 * absf(s[1])))
		else:
			for s: Array in [[Vector3(0, 0.04, -0.14), 0.02], [Vector3(0.12, 0.04, 0.16), -0.04], [Vector3(-0.05, 0.12, 0.0), 0.09]]:
				var pose := base * Transform3D(Basis(Vector3.UP, s[1]), s[0])
				_round(root, AABB(Vector3(-1.2, -0.04, -0.13), Vector3(2.4, 0.08, 0.26)), 0.02, WOOD.darkened(0.15), "wood", false, pose)


# ---- above head height

static func _rod(root: Node3D, from: Vector3, to: Vector3, thick: float, colour: Color, kind: String) -> void:
	var d := to - from
	var side := d.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length() < 0.001 else side.normalized()
	var pose := Transform3D(Basis(d.normalized(), side.cross(d.normalized()), side), (from + to) / 2.0)
	_round(root, AABB(Vector3(-d.length() / 2.0, -thick / 2.0, -thick / 2.0), Vector3(d.length(), thick, thick)), thick * 0.45, colour, kind, false, pose)


## A torn cloth hung on a line that runs `along`, seen from both sides.
static func _rag(root: Node3D, at: Vector3, along: Vector3, colour: Color, which: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = which
	var u := Vector3(along.x, 0, along.z).normalized() * r.randf_range(0.3, 0.42)
	var rim := PackedVector3Array([at - u, at + u])
	for i in 6:
		rim.append(at + u * (1.0 - 2.0 * i / 5.0) * r.randf_range(0.82, 1.0) + Vector3.DOWN * r.randf_range(0.7, 1.15))
	var facing := u.normalized().cross(Vector3.UP)
	for side: float in [1.0, -1.0]:
		_fan(root, "cloth", at + Vector3.DOWN * 0.4 + facing * 0.004 * side, _shift(rim, facing * 0.004 * side), facing * side, colour)


static func _shift(points: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in points:
		out.append(p + by)
	return out


static func _overhead(root: Node3D) -> void:
	var x := Yard.HALF.x
	var z := Yard.HALF.y
	# posts on the capping, with lines strung across the yard and washed-out rags on them
	for at: float in [-15.0, 5.0]:
		var a := Vector3(at, Yard.WALL + 1.5, -z - 0.3)
		var b := Vector3(at + 3.0, Yard.WALL + 1.5, z + 0.3)
		for end: Vector3 in [a, b]:
			_slab(root, end.x - 0.13, end.x + 0.13, Yard.WALL, Yard.WALL + 1.75, end.z - 0.13, end.z + 0.13, 0.08, DARK_WOOD, "wood")
		var was := a
		for i in range(1, 17):
			var t := i / 16.0
			var p := a.lerp(b, t) + Vector3(0, -2.2 * sin(PI * t), 0)
			_rod(root, was, p, 0.05, DARK_WOOD.darkened(0.2), "wood")
			if i % 3 == 0 and i < 15:
				_rag(root, p, (b - a).normalized(), RAGS[(i / 3 + int(at)) & 3], i + int(at) * 7)
			was = p
	# the crew's own cloth on the wall one comes in under
	for at: float in [-6.5, 6.5]:
		_rod(root, Vector3(-x + 0.14, 6.35, at - 1.25), Vector3(-x + 0.14, 6.35, at + 1.25), 0.12, DARK_WOOD, "wood")
		_on(root, 2, at, 2.9, 6.3, 2.1, 0.07, CREW, "cloth", 0.03)
		_on(root, 2, at, 3.35, 3.65, 2.1, 0.09, CHALK.darkened(0.15), "cloth", 0.02)


static func _lamps(root: Node3D) -> void:
	for l: Array in [[2, -3.2], [2, 3.2], [0, -5.0], [0, 15.0], [1, -15.0], [1, 5.0], [3, -9.0], [3, 9.0]]:
		var at := _on_wall(l[0], l[1], 3.55, 0.45)
		_rod(root, _on_wall(l[0], l[1], 3.95, 0.0), _on_wall(l[0], l[1], 3.95, 0.5), 0.07, IRON, "iron")
		var lantern: Node3D = Scenery.piece("lantern")
		lantern.position = at + Vector3(0, -0.34, 0)
		root.add_child(lantern)
		var light := OmniLight3D.new()
		light.position = at + _on_wall(l[0], l[1], 0, 0.3) - _on_wall(l[0], l[1], 0, 0.0)
		light.light_color = Look.LAMP_LIGHT
		light.light_energy = 0.9
		light.omni_range = 6.5
		light.omni_attenuation = 1.3
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 10.0
		root.add_child(light)
		var halo := Look.halo(1.1)
		halo.position = light.position
		root.add_child(halo)


## What is left of the city, beyond the walls: flat shapes in the air.
static func _far(root: Node3D) -> void:
	for f: Array in [["tower_a", 52.0, -30.0, 70.0, 1.7, 0.45], ["tower_b", 66.0, 6.0, 20.0, 1.4, 0.55], ["arch", 48.0, 30.0, 96.0, 1.5, 0.45],
			["tower_b", 12.0, -52.0, -12.0, 1.3, 0.52], ["arch", -22.0, -46.0, 4.0, 1.6, 0.5], ["tower_a", -48.0, -44.0, 30.0, 1.5, 0.58],
			["tower_a", 8.0, 58.0, 186.0, 1.6, 0.55], ["tower_b", -36.0, 50.0, 40.0, 1.3, 0.52], ["tower_a", -66.0, -6.0, 90.0, 1.8, 0.6],
			["cliff", 130.0, -40.0, 100.0, 3.0, 0.78], ["cliff", 20.0, -120.0, 0.0, 3.0, 0.78], ["cliff", -40.0, 118.0, 180.0, 3.0, 0.78]]:
		var t: Node3D = Scenery.piece(f[0], f[5])
		t.position = Vector3(f[1], -1.0, f[2])
		t.rotation_degrees.y = f[3]
		t.scale = Vector3.ONE * f[4]
		root.add_child(t)
