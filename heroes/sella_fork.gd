extends MeshInstance3D
## The stem of the cap Sella hangs under, where a skin gives her one: it forks over her head, and a branch of it comes
## down into each fist. As others see her they pass in front of what grows on her head.

const Figure := preload("res://desiri_look/figure.gd")
const POINTS := 14
const SIDES := 9
const BELOW := 0.075 # metres of it that stick out under her fist
const THIN := [0.0125, 0.0078] # half as thick as a branch is in her hand, as others see it and for her own eyes
const THICK := 0.0165 # and where they meet
const KNOT := 0.027 # the knot they come out of

var foot := Vector3.ZERO ## The lower end of the stem, in the world.
var open := 0.0 ## How far it has come down to her hands, 0..1.

var _mesh := ArrayMesh.new()
var _at := PackedVector3Array()
var _out := PackedVector3Array()
var _index := PackedInt32Array()
var _knot := MeshInstance3D.new()
var _own: bool


func _init(color: Color, rim: Color, own: bool) -> void:
	_own = own
	mesh = _mesh
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := SphereMesh.new()
	ball.radius = KNOT
	ball.height = KNOT * 3.0
	ball.radial_segments = 12
	ball.rings = 6
	_knot.mesh = ball
	_knot.cast_shadow = cast_shadow
	add_child(_knot)
	paint(Figure.paint("sella", color, rim, own))


func paint(with: Material) -> void:
	material_override = with
	_knot.material_override = with


## Every frame, once her hands are where they will be drawn. `fists`: where it lies in each, which way, and, for
## others, what it has to go round on its way up; in the world.
func step(fists: Array) -> void:
	visible = open > 0.0
	if not visible:
		return
	global_transform = Transform3D(Basis.IDENTITY, foot)
	_mesh.clear_surfaces()
	_at.clear()
	_out.clear()
	_index.clear()
	for fist: Array in fists:
		var hand: Vector3 = fist[0] - foot
		var way: Vector3 = fist[1]
		var line := PackedVector3Array([(hand - way * BELOW) * open, hand * open]) # straight through her fist, and on up
		var from := hand + way * 0.20
		var to := Vector3(0, -0.12, 0)
		if fist.size() > 2: # half way it is there
			var mid: Vector3 = ((fist[2] - foot) * 8.0 - hand) / 6.0
			from = mid + hand * 0.25
			from.y = maxf(from.y, hand.y + 0.04) # however far she swings, it never sags below her fist
			to = mid - hand * 0.25
		for i in range(1, POINTS):
			line.append(hand.bezier_interpolate(from, to, Vector3.ZERO, i / float(POINTS - 1)) * open)
		_tube(line)
	_knot.scale = Vector3.ONE * open
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _at
	arrays[Mesh.ARRAY_NORMAL] = _out
	arrays[Mesh.ARRAY_INDEX] = _index
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _tube(line: PackedVector3Array) -> void:
	var last := line.size() - 1
	var tip := _at.size() # the end below her fist, rounded off
	_out.append((line[0] - line[1]).normalized())
	_at.append(line[0] + _out[tip] * THIN[int(_own)] * 0.7 * open)
	var x := (line[1] - line[0]).cross(Vector3(0.3, 0.2, 1.0)).normalized()
	for i in last + 1:
		var way := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
		x = (x - way * x.dot(way)).normalized() # carried along, so that it never twists
		var y := way.cross(x)
		var k := i / float(last)
		var r := lerpf(THIN[int(_own)], THICK, k * k) * open
		var first := _at.size()
		for s in SIDES:
			var out := x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES)
			_at.append(line[i] + out * r)
			_out.append(out)
			if i < last:
				var n := first + (s + 1) % SIDES
				_index.append_array([first + s, n, first + s + SIDES, n, n + SIDES, first + s + SIDES])
			if i == 0:
				_index.append_array([first + (s + 1) % SIDES, first + s, tip])
