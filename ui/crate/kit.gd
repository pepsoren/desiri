extends RefCounted
## What the crate and everything round it is made of: boards, tubes and rods built by hand, painted like the game's
## own things (paint.gdshaderinc) with an ink line round them, and the springs and clocks that move them.

const PAINT := preload("res://ui/crate/paint.gdshader")
const PAINT_BOTH := preload("res://ui/crate/paint_both.gdshader")
const INK := preload("res://ui/crate/ink.gdshader")
const NOISE := preload("res://ui/crate/noise.res")
const WOODS := ["8a6b4a", "7c5f42", "96774f", "6f5a45", "85694e", "a08058"]
const UP := Vector3.UP


## Always the same throws for the same crate.
class Dice:
	var s := 7

	func _init(from := 7) -> void:
		s = from

	func roll(a := 0.0, b := 1.0) -> float:
		s = (s * 16807 + 11) % 2147483647
		return a + (b - a) * (float(s & 0xfffff) / 0x100000)

	func of(list: Array) -> Variant:
		return list[int(roll(0.0, list.size()))]


## Triangles with a colour and, per corner, where on its face it is: u, v, width and height in metres.
class Shape:
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	var colour := PackedColorArray()
	var face := PackedFloat32Array()

	func corner(p: Vector3, n: Vector3, c: Color, f := Vector4.ZERO) -> void:
		at.append(p)
		normal.append(n)
		colour.append(c)
		face.append_array([f.x, f.y, f.z, f.w])

	func moved(to: Transform3D) -> Shape:
		at = to * at
		normal = Transform3D(to.basis, Vector3.ZERO) * normal
		return self

	func put(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> Shape:
		return moved(Transform3D(Basis.from_euler(Vector3(rx, ry, rz), EULER_ORDER_XYZ), Vector3(x, y, z)))

	func add(other: Shape) -> void:
		at.append_array(other.at)
		normal.append_array(other.normal)
		colour.append_array(other.colour)
		face.append_array(other.face)


static func mesh(shapes: Array) -> ArrayMesh:
	var all := Shape.new()
	for s: Shape in shapes:
		all.add(s)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	# built with corners against the clock, as they are usually thought of; here the front is the other way
	for i in range(0, all.at.size(), 3):
		var p := all.at[i]
		all.at[i] = all.at[i + 1]
		all.at[i + 1] = p
		var n := all.normal[i]
		all.normal[i] = all.normal[i + 1]
		all.normal[i + 1] = n
		var c := all.colour[i]
		all.colour[i] = all.colour[i + 1]
		all.colour[i + 1] = c
		for k in 4:
			var f := all.face[i * 4 + k]
			all.face[i * 4 + k] = all.face[i * 4 + 4 + k]
			all.face[i * 4 + 4 + k] = f
	arrays[Mesh.ARRAY_VERTEX] = all.at
	arrays[Mesh.ARRAY_NORMAL] = all.normal
	arrays[Mesh.ARRAY_COLOR] = all.colour
	arrays[Mesh.ARRAY_CUSTOM1] = all.face
	arrays[Mesh.ARRAY_TANGENT] = outward(all.at, all.normal)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return out


## The way out at every corner, the same for all faces that meet there: the ink line is pushed along it, so it has
## no gaps. Kept as the tangent, because that turns with the bones.
static func outward(at: PackedVector3Array, normal: PackedVector3Array) -> PackedFloat32Array:
	var sums := {}
	var seen := {}
	for i in at.size():
		var key := Vector3i((at[i] * 2000.0).round())
		var n := normal[i]
		var way := [key, Vector3i((n * 20.0).round())]
		if seen.has(way):
			continue
		seen[way] = true
		sums[key] = sums.get(key, Vector3.ZERO) + n
	var out := PackedFloat32Array()
	out.resize(at.size() * 4)
	for i in at.size():
		var n: Vector3 = (sums[Vector3i((at[i] * 2000.0).round())] as Vector3).normalized()
		if n == Vector3.ZERO:
			n = normal[i]
		out[i * 4] = n.x
		out[i * 4 + 1] = n.y
		out[i * 4 + 2] = n.z
		out[i * 4 + 3] = 1.0
	return out


# ---- shapes

static func _quad(s: Shape, p: Array, c: Color) -> void:
	for i: int in [0, 1, 3, 1, 2, 3]:
		s.corner(p[i], Vector3.ZERO, c)


## A board, its long side along y. `jag`: broken ends, [bottom, top] in metres.
static func board(dice: Dice, w: float, h: float, d: float, colour: String, jag: Array = []) -> Shape:
	const J := 0.004
	var c := Color(colour)
	var sx := 6 if jag else 1
	var half := Vector3(w, h, d) / 2.0
	var s := Shape.new()
	var known := {}
	var off := func(key: String, a: float) -> float:
		if not known.has(key):
			known[key] = dice.roll(-a, a)
		return known[key]
	# the six sides: along, down, out (0 x, 1 y, 2 z), their directions, pieces
	for side: Array in [[2, 1, 0, -1, -1, 1, 1, 4], [2, 1, 0, 1, -1, -1, 1, 4], [0, 2, 1, 1, 1, 1, sx, 1],
			[0, 2, 1, 1, -1, -1, sx, 1], [0, 1, 2, 1, -1, 1, sx, 4], [0, 1, 2, -1, -1, -1, sx, 4]]:
		var nu: int = side[6]
		var nv: int = side[7]
		var grid: Array[Vector3] = []
		for iv in nv + 1:
			for iu in nu + 1:
				var p := Vector3.ZERO
				p[side[0]] = (float(iu) / nu * 2.0 - 1.0) * half[side[0]] * side[3]
				p[side[1]] = (float(iv) / nv * 2.0 - 1.0) * half[side[1]] * side[4]
				p[side[2]] = half[side[2]] * side[5]
				var row := floori(p.y * 97.0 + 0.5)
				var q := p
				q.x += off.call("x%d%d" % [int(signf(p.x)) * int(absf(p.x) > w * 0.49), row], J)
				q.z += off.call("z%d%d" % [int(signf(p.z)), row], J * 0.5)
				var top := p.y > h * 0.49
				if top or p.y < -h * 0.49:
					var key := "%d%s" % [floori(q.x * 50.0 + 0.5), "t" if top else "b"]
					var e: float = off.call(key, J * 1.5)
					if jag and jag[int(top)]:
						var tooth := 1.0 if floori(q.x / w * sx + 0.5) & 1 else -0.4
						e = tooth * jag[int(top)] * (0.5 + 0.5 * _hash(key)) * (1.0 if top else -1.0)
					q.y += e
				grid.append(q)
		for iv in nv:
			for iu in nu:
				var a := iu + (nu + 1) * iv
				_quad(s, [grid[a], grid[a + nu + 1], grid[a + nu + 2], grid[a + 1]], c)
	dice.roll()
	dice.roll()
	for i in range(0, s.at.size(), 3):
		var n := (s.at[i + 1] - s.at[i]).cross(s.at[i + 2] - s.at[i]).normalized()
		var a := n.abs()
		for k in range(i, i + 3):
			var p := s.at[k]
			s.normal[k] = n
			var f := Vector4(p.x + half.x, p.z + half.z, w, d)
			if a.z >= a.x and a.z >= a.y:
				f = Vector4(p.x + half.x, p.y + half.y, w, h)
			elif a.x >= a.y:
				f = Vector4(p.z + half.z, p.y + half.y, d, h)
			for j in 4:
				s.face[k * 4 + j] = f[j]
	return s


static func _hash(key: String) -> float:
	var h := 7
	for i in key.length():
		h = (h * 31 + key.unicode_at(i)) % 997
	return h / 997.0


## A rod along y.
static func rod(r: float, h: float, colour: String, sides := 14) -> Shape:
	var s := Shape.new()
	var c := Color(colour)
	for i in sides:
		var a := Vector3(sin(TAU * i / sides), 0.0, cos(TAU * i / sides))
		var b := Vector3(sin(TAU * (i + 1) / sides), 0.0, cos(TAU * (i + 1) / sides))
		var up := UP * h / 2.0
		var n := [a, a, b, b]
		var p := [a * r + up, a * r - up, b * r - up, b * r + up]
		for k: int in [0, 1, 3, 1, 2, 3]:
			s.corner(p[k], n[k], c, Vector4(float(i + int(k > 1)) / sides * r * 6.0, p[k].y + h / 2.0, 0, 0))
		for end: float in [1.0, -1.0]:
			for q: Vector3 in ([Vector3.ZERO, a, b] if end > 0.0 else [Vector3.ZERO, b, a]):
				s.corner(q * r + up * end, UP * end, c)
	return s


## A bent rod through `points`.
static func tube(points: PackedVector3Array, r: float, colour: String, pieces := 30, sides := 8) -> Shape:
	var s := Shape.new()
	var c := Color(colour)
	var line := PackedVector3Array()
	var last := points.size() - 1
	for i in pieces + 1:
		var at := float(i) / pieces * last
		var k := mini(int(at), last - 1)
		line.append(points[k].cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, last)], at - k))
	var across := Vector3.RIGHT
	var rings: Array[PackedVector3Array] = []
	for i in line.size():
		var along := (line[mini(i + 1, pieces)] - line[maxi(i - 1, 0)]).normalized()
		across = (across - along * across.dot(along)).normalized()
		if across == Vector3.ZERO:
			across = along.cross(Vector3.FORWARD).normalized()
		var third := along.cross(across)
		var ring := PackedVector3Array()
		for j in sides + 1:
			ring.append(across * cos(TAU * j / sides) + third * sin(TAU * j / sides))
		rings.append(ring)
	for i in pieces:
		for j in sides:
			var n := [rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]]
			var p := [line[i] + n[0] * r, line[i] + n[1] * r, line[i + 1] + n[2] * r, line[i + 1] + n[3] * r]
			for k: int in [0, 1, 3, 1, 2, 3]:
				s.corner(p[k], n[k], c, Vector4(float(i + int(k > 1)) / pieces * 2.0, float(j) / sides * 0.2, 0, 0))
	return s


# ---- paint

## `o`: what paint.gdshaderinc knows, by its names there. `ink`: how wide its line is, 0 for none.
static func paint(o := {}, ink := 2.2, both := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT_BOTH if both else PAINT
	m.set_shader_parameter("noise_tex", NOISE)
	for k: String in o:
		m.set_shader_parameter(k, o[k])
	if ink > 0.0:
		m.next_pass = line(ink)
	return m


static func line(wide: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = INK
	m.set_shader_parameter("noise_tex", NOISE)
	m.set_shader_parameter("wide", wide)
	return m


static func part(shapes: Array, with: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(shapes)
	m.material_override = with
	return m


# ---- movement

static func out(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


static func damp(a: float, b: float, k: float, dt: float) -> float:
	return lerpf(b, a, exp(-k * dt))


## A knock gives it speed, it comes back by itself.
class Spring:
	var x := 0.0
	var v := 0.0
	var k: float
	var c: float

	func _init(stiff: float, calm: float) -> void:
		k = stiff
		c = calm

	func hit(by: float) -> void:
		v += by

	func step(dt: float) -> float:
		for i in 2:
			v += (-k * x - c * v) * dt / 2.0
			x += v * dt / 2.0
		return x


## What happens later, in the crate's own time: that can run faster than the clock on the wall.
class Clock:
	var now := 0.0
	var _list: Array[Array] = []

	func after(wait: float, what: Callable) -> void:
		_list.append([now + wait, 0.0, what, Callable()])

	## Calls `what` with 0..1 for `takes` seconds.
	func tween(takes: float, what: Callable, ease_by := Callable(), wait := 0.0) -> void:
		_list.append([now + wait, takes, what, ease_by])

	func step(dt: float) -> void:
		now += dt
		var due := _list
		_list = []
		for e in due:
			if now < e[0]:
				_list.append(e)
			elif e[1] > 0.0:
				var u := clampf((now - e[0]) / e[1], 0.0, 1.0)
				(e[2] as Callable).call((e[3] as Callable).call(u) if (e[3] as Callable).is_valid() else u)
				if u < 1.0:
					_list.append(e)
			else:
				(e[2] as Callable).call()
