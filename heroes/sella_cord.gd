extends Node3D
## Sella's sling: white strands of mycelium with one big pod in them. They stretch between her hands as the pod
## swells, whirl about her right hand once the left lets go, and whip after it and shrink back when it has flown.
## A child of her figure, all in the figure's own axes. heroes/sella_body.gd says where her hands are and how far
## into it she is; the time it flies at is that of abilities/sella_sling.gd.

const Figure := preload("res://desiri_look/figure.gd")
const Sling := preload("res://abilities/sella_sling.gd")

const APART := 0.24 # seconds in: her left hand lets go
const FLIES := Sling.WINDUP_TICKS / 60.0
const ROUND := 1.5 # turns from hanging down until it flies, over the top
const WHIPS := 0.24 # seconds the empty strands take to go
const BONE := Color("f4efe6")
const MIDDLE := Vector3(0, 0.15, 0) # of the pod, from its foot
const POINTS := 9
const SIDES := 5
const STRANDS := [Vector3(0.9, 0.5, 0.0), Vector3(-0.6, 0.4, 2.1), Vector3(-0.2, -0.9, 4.2)] # how each lies beside the others, and its own wave

var pod: Node3D
var gone := true ## the pod has flown, or there is none

var _own := false
var _size := 1.0 # of the pod, grown
var _far := 0.4 # metres from her hand to it as it goes round
var _wide := 0.004 # half as thick as a strand
var _mesh := ImmediateMesh.new()
var _drawn := MeshInstance3D.new()
var _line := PackedVector3Array() # the empty strands, from her hand
var _was := PackedVector3Array()
var _whip := 9.0
var _long := 0.0
var _swell := 0.0
var _hung := Vector3.DOWN


func _init(own: bool, rim: Color, whose: Object = null) -> void:
	_own = own
	_size = 0.42 if own else 1.5
	_far = 0.25 if own else 0.62
	_wide = 0.0034 if own else 0.011
	pod = Figure.thing("sella", "res://art/sella_pod.glb", rim, own, whose)
	add_child(pod)
	for m: MeshInstance3D in pod.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drawn.mesh = _mesh
	_drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drawn.extra_cull_margin = 2.0
	add_child(_drawn)
	set_rim(rim)
	hide()


func set_rim(rim: Color) -> void:
	if _own: # white against her sleeves, whichever way it lies to the light
		var paint: ShaderMaterial = Figure.paint("sella", BONE, rim, true).duplicate()
		paint.set_shader_parameter("shade", Color("d9d2dc"))
		paint.set_shader_parameter("shade_energy", 0.85)
		_drawn.material_override = paint
	else:
		_drawn.material_override = Figure.paint("sella", BONE, rim)
	Figure.rim_thing("sella", pod, rim, _own)


## Every frame. `t`: seconds into it, less than 0 where she does no such thing. `right`, `left`: what her hands hold.
func step(t: float, right: Vector3, left: Vector3, dt: float) -> void:
	if t >= 0.0 and t < 0.12 and gone and _whip > 0.0:
		gone = false
		_whip = 0.0
		_swell = 0.0
		_hung = Vector3.DOWN
	if not gone and (t < 0.0 or t > FLIES + 0.05):
		_loosen(right, pod.transform * MIDDLE, Vector3.ZERO)
	if gone:
		_after(right, dt)
		return
	show()
	pod.show()
	# it swells out of nothing between her hands, a little too far, and settles
	var k := clampf((t - 0.05) / 0.27, 0.0, 1.0)
	_swell = smoothstep(0.0, 1.0, k) * (1.0 + 0.24 * sin(k * PI))
	var size := maxf(0.01, _swell) * _size
	var free := smoothstep(APART - 0.02, APART + 0.10, t)
	var between := (right + left) * 0.5 + Vector3(0, -0.03 if _own else -0.05, 0) * _swell
	var way := _about(t)
	var at := between.lerp(right + way * _far, free)
	_hung = (at - right).normalized() if free > 0.0 and at.distance_to(right) > 0.01 else Vector3.DOWN
	# its pink top is up between her hands and toward her hand as it goes round: `at` is its middle
	var stands := Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, -_hung) if _hung.y < 0.999 else Quaternion(Vector3.RIGHT, PI), free))
	stands = stands.scaled_local(Vector3.ONE * size)
	pod.transform = Transform3D(stands, at - stands * MIDDLE)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# taut, but the middle of it is always a little behind
	var behind := (_about(t) - _about(t - 0.03)) * _far
	_tube(_bent(right, at, right.lerp(at, 0.5) - behind * free + Vector3(0, -0.02, 0) * (1.0 - free)), 1.0)
	if t < APART + 0.09: # what her left hand had springs back to the pod
		var end := left.lerp(at, smoothstep(APART, APART + 0.09, t))
		if end.distance_to(at) > 0.005:
			_tube(_bent(at, end, at.lerp(end, 0.5) + Vector3(0, -0.02, 0)), 1.0)
	_mesh.surface_end()


## Where the pod hangs from her hand: down, back past her side, over the top and round again, faster and faster.
func _about(t: float) -> Vector3:
	var turned := TAU * ROUND * pow(clampf((t - APART) / (FLIES - APART), 0.0, 1.0), 1.55)
	return Vector3(0.10 + 0.16 * (1.0 - cos(turned)) * 0.5, -cos(turned), sin(turned)).normalized()


## The pod flies: where it is, for what goes on from there.
func let_go(right: Vector3) -> Transform3D:
	var as_it_is := pod.global_transform
	if not gone:
		_loosen(right, pod.transform * MIDDLE, Vector3(-0.5, 0.6, -4.0) * (_far / 0.25))
	return as_it_is


## The middle of the pod in the world, INF without one.
func place() -> Vector3:
	return pod.global_transform * MIDDLE if not gone and visible else Vector3.INF


func _loosen(right: Vector3, end: Vector3, speed: Vector3) -> void:
	gone = true
	pod.hide()
	_whip = 0.0
	_long = right.distance_to(end)
	_line = _bent(right, end, right.lerp(end, 0.5))
	_was.resize(POINTS)
	for i in POINTS:
		_was[i] = _line[i] - speed * (1.0 / 60.0) * i / float(POINTS - 1)


## Empty, they whip on after it and shrink back into her hand.
func _after(right: Vector3, dt: float) -> void:
	_whip += dt
	if _whip >= WHIPS or _line.is_empty():
		_line.clear()
		hide()
		return
	var left := 1.0 - _whip / WHIPS
	var piece := _long * (0.15 + 0.85 * left) / (POINTS - 1)
	var ticks := clampf(dt * 60.0, 0.0, 3.0)
	for i in range(1, POINTS):
		var on := (_line[i] - _was[i]) * 0.94 * ticks
		_was[i] = _line[i]
		_line[i] += on + Vector3(0, -9.0 * dt * dt, 0)
	_line[0] = right
	for again in 4:
		for i in range(1, POINTS):
			var off := _line[i] - _line[i - 1]
			_line[i] = _line[i - 1] + off.normalized() * minf(off.length(), piece)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(_line, 0.35 + 0.65 * left)
	_mesh.surface_end()


static func _bent(a: Vector3, b: Vector3, over: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in POINTS:
		var k := i / float(POINTS - 1)
		out.append(a.lerp(over, k).lerp(over.lerp(b, k), k))
	return out


## Three thin strands along `line`, wound about each other, meeting at both ends.
func _tube(line: PackedVector3Array, thick: float) -> void:
	for strand: Vector3 in STRANDS:
		var rings := []
		for i in line.size():
			var k := i / float(line.size() - 1)
			var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var x := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
			var y := way.cross(x)
			var belly := sin(k * PI)
			var turn := strand.z + k * 1.7
			var mid := line[i] + (x * cos(turn) + y * sin(turn)) * _wide * (1.7 + 0.5 * sin(k * 9.0 + strand.z * 2.0)) * belly
			var r := _wide * thick * (1.35 - 0.6 * belly)
			var ring := []
			for s in SIDES:
				var out := x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES)
				ring.append([mid + out * r, out])
			rings.append(ring)
		for i in rings.size() - 1:
			for s in SIDES:
				var n := (s + 1) % SIDES
				for v: Array in [rings[i][s], rings[i][n], rings[i + 1][s], rings[i][n], rings[i + 1][n], rings[i + 1][s]]:
					_mesh.surface_set_color(Color.WHITE)
					_mesh.surface_set_normal(v[1])
					_mesh.surface_add_vertex(v[0])
