extends Node3D
## A training figure: a stuffed sack on a post, with the rim every other person has, so that it reads as
## friend or enemy at any distance. Hung under a dummy's View in place of a body (main/practice.gd): feet at
## the origin, facing -Z, about as tall and broad as a person, its head where eyes are.
## What it stands on says what it does: boards for one that stays, wheels for one that goes, a spring for
## one that jumps. The one that shoots back has a pipe to shoot with.

const Look := preload("res://desiri_look/look.gd")
const Yard := preload("res://map/yard/look.gd")

const CANVAS := Color("b39a72")
const PALE := Color("d8cfb4")
const WOOD := Color("6f4f36")
const ROPE := Color("8a7454")
const IRON := Color("3c393f")

static var _mats := {}

var _rim := Color.WHITE
var _rim_key := ""


func _init(kind: String, friend: bool) -> void:
	name = "Dummy"
	_rim = Look.rim(friend)
	_rim_key = _rim.to_html()
	var crew := Color("2f6ea8") if friend else Color("a63a4a")
	_stand_of(kind)
	# the sack, tied at the neck and waist, with the crew's cloth round it
	_capsule(Vector3(0, 1.1, 0), 0.29, 0.86, CANVAS, Vector3(1.0, 1.0, 0.82))
	_band(Vector3(0, 0.84, 0), 0.27, 0.16, crew)
	_torus(Vector3(0, 0.93, 0), 0.265, 0.03, ROPE, Vector3(1.0, 1.0, 0.84))
	_torus(Vector3(0, 1.47, 0), 0.11, 0.03, ROPE)
	_ball(Vector3(0, 1.66, 0), 0.19, CANVAS.lightened(0.06), Vector3(1.0, 1.06, 1.0))
	_rod(Vector3(-0.4, 1.33, 0), Vector3(0.4, 1.33, 0), 0.05, WOOD)
	for side: float in [-1.0, 1.0]:
		_ball(Vector3(0.4 * side, 1.3, 0), 0.085, CANVAS.darkened(0.12))
	# where to aim, painted on
	for ring: Array in [[0.15, PALE, 0.238], [0.1, crew.darkened(0.1), 0.246], [0.045, PALE, 0.254]]:
		_disc(Vector3(0, 1.17, -ring[2]), ring[0], ring[1])
	# a face of two stitches
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(0.07 * side - 0.025, 1.69, -0.185), Vector3(0.07 * side + 0.025, 1.66, -0.185), 0.022, IRON)
	if friend: # patched up, and in need of it
		for wrap: Array in [[Vector3(0, 1.72, 0), 0.19, 0.35], [Vector3(0, 1.28, 0), 0.29, -0.3]]:
			var t := _torus(wrap[0], wrap[1], 0.028, PALE, Vector3(1.0, 1.0, 1.0 if wrap[1] < 0.2 else 0.84))
			t.rotation.z = wrap[2]
	if kind == "shooter":
		_rod(Vector3(0.24, 1.42, 0.05), Vector3(0.24, 1.42, -0.62), 0.11, IRON)
		_torus(Vector3(0.24, 1.42, -0.62), 0.06, 0.022, IRON).rotation.x = PI / 2
		_ball(Vector3(0.24, 1.42, 0.08), 0.09, WOOD)


func _stand_of(kind: String) -> void:
	_rod(Vector3(0, 0.12, 0), Vector3(0, 0.76, 0), 0.13, WOOD)
	match kind:
		"walk", "run":
			_box(Vector3(0, 0.17, 0), Vector3(0.6, 0.1, 0.5), WOOD.darkened(0.15))
			for side: float in [-1.0, 1.0]:
				var w := _cylinder(Vector3(0.34 * side, 0.13, 0), 0.13, 0.07, IRON)
				w.rotation.z = PI / 2
		"jump":
			for i in 4:
				_torus(Vector3(0, 0.07 + i * 0.075, 0), 0.19, 0.026, IRON).rotation.x = 0.09 if i % 2 else -0.09
			_box(Vector3(0, 0.37, 0), Vector3(0.46, 0.07, 0.46), WOOD.darkened(0.15))
		_:
			_box(Vector3(0, 0.05, 0), Vector3(0.78, 0.1, 0.16), WOOD.darkened(0.15))
			_box(Vector3(0, 0.05, 0), Vector3(0.16, 0.1, 0.78), WOOD.darkened(0.15))
			for turn in 4:
				var way := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2)
				_rod(way * 0.3 + Vector3(0, 0.08, 0), Vector3(0, 0.38, 0), 0.06, WOOD.darkened(0.1))


func _mat(colour: Color) -> ShaderMaterial:
	var key := colour.to_html() + _rim_key
	if not _mats.has(key):
		_mats[key] = Look.other(colour, _rim)
	return _mats[key]


func _hang(mesh: Mesh, at: Vector3, colour: Color, stretch := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(colour)
	mi.position = at
	mi.scale = stretch
	add_child(mi)
	return mi


func _capsule(at: Vector3, radius: float, height: float, colour: Color, stretch := Vector3.ONE) -> void:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	_hang(m, at, colour, stretch)


func _ball(at: Vector3, radius: float, colour: Color, stretch := Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	_hang(m, at, colour, stretch)


func _cylinder(at: Vector3, radius: float, height: float, colour: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	return _hang(m, at, colour)


func _band(at: Vector3, radius: float, height: float, colour: Color) -> void:
	_cylinder(at, radius, height, colour).scale.z = 0.86


func _torus(at: Vector3, radius: float, thick: float, colour: Color, stretch := Vector3.ONE) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = radius - thick
	m.outer_radius = radius + thick
	m.rings = 24
	m.ring_segments = 8
	return _hang(m, at, colour, stretch)


func _rod(from: Vector3, to: Vector3, thick: float, colour: Color) -> void:
	var d := to - from
	var m := CapsuleMesh.new()
	m.radius = thick / 2.0
	m.height = d.length() + thick
	var mi := _hang(m, (from + to) / 2.0, colour)
	mi.basis = Basis(Quaternion(Vector3.UP, d.normalized()))


## A rounded board, the yard's own shape.
func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	var mi: MeshInstance3D = Yard._round(self, AABB(at - size / 2.0, size), 0.035, colour, "wood")
	mi.material_override = _mat(colour)


func _disc(at: Vector3, radius: float, colour: Color) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	var mi := _hang(m, at + Vector3(0, 0, radius * 0.08), colour, Vector3(1.0, 1.0, 0.11))
	# painted on, inside the figure's outline: no rim of its own, which on a shape this flat sprays out
	var flat := _mat(colour).duplicate() as ShaderMaterial
	flat.next_pass = null
	mi.material_override = flat
