extends RefCounted
## A length of tape between two points of Korda's own hands: hangs when it is long, straight when it is not, and
## when an end is let go it whips and flutters after the other. Worked out in the axes of the skeleton it hangs on.

const Shapes := preload("res://abilities/korda_shapes.gd")
const H := 1.0 / 100.0
const MOST := 5 # steps a frame
const ROUNDS := 5
const CLEAR := 0.085 # of the height of the screen round the crosshair it keeps out of
const VIEW := 1.678 # that height a metre away, ui/apply.gd

var length := 0.2
var weight := 3.0 ## how fast it falls, m/s2
var air := 3.5 ## how much stops it, 1/s
var held := [1.0, 1.0] ## how firmly each end is in its hand, 0: let go
var wide := 0.0085 ## of the strip, 0: only the bright line
var line := 0.0022 ## and of the bright line along its edge
var runs := 1.0 ## how fast what is on it runs from the left to the right, lengths a second
var shown := true
var at := PackedVector3Array()

var _v := PackedVector3Array()
var _n := 0
var _run := 0.0
var _twist := 0.0
var _strip: MultiMesh
var _edge: MultiMesh
var _nodes: Array[MultiMeshInstance3D] = []
var _new := true
var _above := false # it goes by over the crosshair, not under it


func _init(on: Node3D, points := 12, bright := true, dark := true) -> void:
	_n = points
	at.resize(points)
	_v.resize(points)
	if dark:
		_strip = _many(on, Shapes.tape())
	if bright:
		_edge = _many(on, Shapes.line())


func _many(on: Node3D, paint: Material) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = BoxMesh.new()
	m.instance_count = _n - 1
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	on.add_child(node)
	_nodes.append(node)
	return m


## Straight from hand to hand at the next step.
func reset() -> void:
	_new = true
	_v.fill(Vector3.ZERO)


## Plucks it: `by` metres a second in its middle, or at `where` along it.
func pluck(by: Vector3, where := 0.5, share := 0.35) -> void:
	for i in _n:
		_v[i] += by * maxf(0.0, 1.0 - absf(i / (_n - 1.0) - where) / share)


## `a` and `b`: the left and the right hand's ends. `carried`: where a point that stands still has gone since the last
## frame because the eyes have turned. `eye`: where they are.
func step(a: Vector3, b: Vector3, carried: Transform3D, eye: Vector3, dt: float) -> void:
	for node in _nodes:
		node.visible = shown
	if not shown:
		_new = true
		return
	if dt <= 0.0: # two pictures of one moment
		return
	if _new:
		_new = false
		for i in _n:
			at[i] = a.lerp(b, i / (_n - 1.0))
	var last := _n - 1
	var from := at[0]
	var to := at[last]
	for i in _n:
		at[i] = carried * at[i]
	var steps := clampi(ceili(dt / H), 1, MOST)
	var h := dt / steps
	var slow := exp(-air * h)
	var firm := [1.0 - exp(-60.0 * h * float(held[0])) if held[0] < 1.0 else 1.0, 1.0 - exp(-60.0 * h * float(held[1])) if held[1] < 1.0 else 1.0]
	var bend := 0.05 if held[0] * held[1] > 0.0 else 0.11
	for s in steps:
		var was := at.duplicate()
		var f := (s + 1.0) / steps
		for i in _n:
			_v[i] = (_v[i] + Vector3(0, -weight * h, 0)) * slow
			at[i] += _v[i] * h
		var left := from.lerp(a, f) if held[0] >= 1.0 else at[0].lerp(a, firm[0])
		var right := to.lerp(b, f) if held[1] >= 1.0 else at[last].lerp(b, firm[1])
		at[0] = left
		at[last] = right
		var part := maxf(length, left.distance_to(right) * minf(1.0, held[0] * held[1])) / last
		var fix_a := 1.0 if held[0] >= 1.0 else 0.0
		var fix_b := 1.0 if held[1] >= 1.0 else 0.0
		var pts := at # a local copy is far quicker to reach
		var least := part * 0.8
		for r in ROUNDS:
			for i in last:
				var d := pts[i + 1] - pts[i]
				var l := d.length()
				if l < 0.00001 or l <= part and l >= least:
					continue
				var off := d * ((l - (part if l > part else least)) / l)
				var x := 0.5
				if i == 0 and fix_a > 0.0:
					x = 0.0
				elif i == last - 1 and fix_b > 0.0:
					x = 1.0
				pts[i] += off * x
				pts[i + 1] -= off * (1.0 - x)
			for i in range(1, last): # it does not fold
				pts[i] += (pts[i - 1].lerp(pts[i + 1], 0.5) - pts[i]) * bend
		at = pts
		_keep_off(eye)
		for i in _n:
			_v[i] = ((at[i] - was[i]) / h).limit_length(9.0)
	_draw(eye, dt)


## Out of the way of what is aimed at: over it or under it, whichever it hangs nearer to.
func _keep_off(eye: Vector3) -> void:
	var a := at[0] - eye
	var b := at[_n - 1] - eye
	if a.z > -0.05 or b.z > -0.05:
		return
	var p := Vector2(a.x, a.y) / (-a.z * VIEW)
	var q := Vector2(b.x, b.y) / (-b.z * VIEW)
	var mid := lerpf(p.y, q.y, clampf(-p.x / (q.x - p.x), 0.0, 1.0)) if absf(q.x - p.x) > 0.001 else (p.y + q.y) * 0.5
	_above = mid > (0.0 if _above else 0.04) and held[0] * held[1] > 0.0 # a loose end always falls past under it
	for i in range(0 if held[0] < 1.0 else 1, _n if held[1] < 1.0 else _n - 1):
		var r := at[i] - eye
		if r.z > -0.05:
			continue
		var on := Vector2(r.x, r.y) / (-r.z * VIEW)
		if on.length_squared() < CLEAR * CLEAR:
			var y := sqrt(CLEAR * CLEAR - on.x * on.x) * (1.0 if _above else -1.0)
			at[i].y += (y - on.y) * -r.z * VIEW * 0.85


func _draw(eye: Vector3, dt: float) -> void:
	_run = fposmod(_run + runs * dt, 1.0)
	_twist += dt
	var last := _n - 1
	var strip: Array[Transform3D] = []
	var edge: Array[Transform3D] = []
	for i in last:
		var a := at[i]
		var b := at[i + 1]
		var way := b - a
		var l := way.length()
		if l < 0.0002:
			way = Vector3(0, 0, 0.0002)
			l = 0.0002
		way /= l
		var mid := a.lerp(b, 0.5)
		var flat := way.cross(eye - mid) # its face to the eyes, but never all of it
		flat = flat.normalized() if flat.length_squared() > 0.0000001 else Vector3.UP
		flat = flat.rotated(way, 0.75 * sin(_twist * 1.3 + i * 0.55))
		var turned := Basis(way.cross(flat), flat, -way)
		if _strip:
			strip.append(Transform3D(turned * Basis.from_scale(Vector3(0.0012, wide, l * 1.12)), mid))
		if _edge:
			var glint := maxf(0.0, 1.0 - absf(fposmod((i + 0.5) / last - _run + 0.5, 1.0) - 0.5) * 7.0)
			edge.append(Transform3D(turned * Basis.from_scale(Vector3(0.0018, line * (1.0 + 1.5 * glint), l * 1.12)), mid + flat * wide * 0.5))
	_give(_strip, strip)
	_give(_edge, edge)


func _give(to: MultiMesh, its: Array[Transform3D]) -> void:
	if to == null:
		return
	for i in its.size():
		to.set_instance_transform(i, its[i])
	if OS.has_feature("editor"): # tests/motion/dump.gd, which has no graphics card to ask
		to.set_meta("at", its)
