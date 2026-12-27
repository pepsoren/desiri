extends RefCounted
## The plain shapes of Korda's tape and machines: thin magenta lines and flat strips of dark, glossy tape.
## Nothing round and soft, nothing of another hero's. Meshes are made once.

const Parts := preload("res://abilities/parts.gd")
const Ink := preload("res://vfx/ink.gd")

static var _meshes := {}
static var _paints := {}


static func line() -> StandardMaterial3D:
	if not _paints.has("line"):
		_paints.line = Parts.light(Ink.KORDA)
		_paints.line.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _paints.line


static func tape() -> StandardMaterial3D:
	if not _paints.has("tape"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Ink.KORDA_TAPE
		m.roughness = 0.2
		m.metallic = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paints.tape = m
	return _paints.tape


## Of what flies: `paint`, gone where it would fill the eye of who threw it or is about to be hit.
static func flying(paint: StandardMaterial3D, name: String) -> StandardMaterial3D:
	if not _paints.has(name):
		var m: StandardMaterial3D = paint.duplicate()
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		m.distance_fade_min_distance = 1.0
		m.distance_fade_max_distance = 1.5
		_paints[name] = m
	return _paints[name]


static func body() -> StandardMaterial3D:
	if not _paints.has("body"):
		_paints.body = Parts.paint(Color("6d665c"))
		_paints.body.roughness = 0.55
		_paints.body.metallic = 0.25
	return _paints.body


## A flat ribbon along -z, `long` metres, `half` wide at its widest and pointed at both ends, bent `wave`
## metres to the sides. `edge`: only the two thin strips along its sides.
static func _ribbon(long: float, half: float, wave: float, edge: float) -> ArrayMesh:
	var key := [long, half, wave, edge]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 18
	for i in STEPS:
		var rows := []
		for k in 2:
			var f := float(i + k) / STEPS
			var wide := half * pow(maxf(0.0, sin(f * PI)), 0.8)
			var mid := Vector3(sin(f * PI * 2.0) * wave, 0, (f - 0.5) * long)
			rows.append([mid, wide])
		var sides := [[-1.0, -1.0 + edge], [1.0 - edge, 1.0]] if edge > 0.0 else [[-1.0, 1.0]]
		for s: Array in sides:
			var a: Vector3 = rows[0][0] + Vector3(0, rows[0][1] * s[0], 0)
			var b: Vector3 = rows[0][0] + Vector3(0, rows[0][1] * s[1], 0)
			var c: Vector3 = rows[1][0] + Vector3(0, rows[1][1] * s[1], 0)
			var d: Vector3 = rows[1][0] + Vector3(0, rows[1][1] * s[0], 0)
			for v: Vector3 in [a, b, c, a, c, d]:
				st.set_normal(Vector3.RIGHT)
				st.add_vertex(v)
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


static func _piece(on: Node3D, mesh: Mesh, paint: Material, at := Vector3.ZERO, roll := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint
	m.position = at
	m.rotation.z = roll
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)
	return m


## A needle of thread: a short bright line with its dark thread behind it.
static func needle() -> Node3D:
	var n := Node3D.new()
	for roll: float in [0.0, PI / 2.0]:
		_piece(n, _ribbon(0.7, 0.036, 0.0, 0.0), flying(line(), "line_out"), Vector3.ZERO, roll)
	_piece(n, _ribbon(1.1, 0.024, 0.04, 0.0), flying(tape(), "tape_out"), Vector3(0, 0, 0.75), PI / 4.0)
	return n


## The Lash: a stiff blade of black tape, edged in magenta, leaning as it flies.
static func lash() -> Node3D:
	var n := Node3D.new()
	_piece(n, _ribbon(1.15, 0.23, 0.0, 0.0), flying(tape(), "tape_out"), Vector3.ZERO, 0.55)
	_piece(n, _ribbon(1.17, 0.26, 0.0, 0.18), flying(line(), "line_out"), Vector3.ZERO, 0.55)
	for s: float in [-1.0, 1.0]: # two threads torn off behind it
		_piece(n, _ribbon(1.3, 0.016, 0.07, 0.0), flying(line(), "line_out"), Vector3(s * 0.11, s * 0.16, 1.0), 0.55)
	return n


## The strip that marks: a long loose tape, waving.
static func strip() -> Node3D:
	var n := Node3D.new()
	for roll: float in [PI / 2.0, 0.3]: # twisted, so it is never only an edge
		_piece(n, _ribbon(1.4, 0.11, 0.12, 0.0), flying(tape(), "tape_out"), Vector3.ZERO, roll)
		_piece(n, _ribbon(1.42, 0.135, 0.12, 0.28), flying(line(), "line_out"), Vector3(0, 0.004, 0), roll)
	return n


## A reel `radius` metres across the middle, flat in x-y, in three spokes. Turns about z.
static func reel(on: Node3D, radius: float, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	on.add_child(n)
	var rim := Parts.torus(n, radius, radius * 0.14, Vector3.ZERO, body())
	rim.rotation.x = PI / 2.0
	Parts.torus(n, radius * 0.62, radius * 0.16, Vector3.ZERO, tape()).rotation.x = PI / 2.0
	for i in 3:
		var spoke := Parts.box(n, Vector3(radius * 0.14, radius * 1.9, 0.012), Vector3.ZERO, body())
		spoke.rotation.z = i * PI / 3.0
	Parts.box(n, Vector3(radius * 0.22, radius * 0.22, 0.03), Vector3.ZERO, line())
	return n


## The Loop's machine, standing on the floor: a low case with two reels on its lid.
static func machine(on: Node3D) -> Dictionary:
	var case_ := Node3D.new()
	on.add_child(case_)
	Parts.box(case_, Vector3(0.66, 0.20, 0.44), Vector3(0, 0.10, 0), body())
	Parts.box(case_, Vector3(0.70, 0.04, 0.48), Vector3(0, 0.215, 0), tape())
	Parts.box(case_, Vector3(0.56, 0.028, 0.02), Vector3(0, 0.12, 0.224), line())
	Parts.box(case_, Vector3(0.56, 0.028, 0.02), Vector3(0, 0.12, -0.224), line())
	var reels := []
	for side: float in [-1.0, 1.0]:
		var stem := Node3D.new()
		stem.position = Vector3(side * 0.17, 0.42, 0)
		case_.add_child(stem)
		Parts.box(stem, Vector3(0.03, 0.20, 0.03), Vector3(0, -0.10, 0), body())
		reels.append(reel(stem, 0.15, Vector3.ZERO))
	return {"case": case_, "reels": reels}
