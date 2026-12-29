extends Node3D
## What all effects are made of. Small shapes, lines and lumps are three batches drawn in one call each and
## written once, when they are born: the shaders work out the rest from their age. Sheets, marks on the
## ground and lights are few and come from pools. Nothing here is made during play.
##
## Lasting things are said again every frame: still(), cord(). What is not said again is gone.

const Desiri := preload("res://desiri_look/look.gd")
const Rock := preload("res://desiri_look/rock.gd")

## Cells of tex/shapes.png.
enum { SPLAT, SPLAT2, PUFF, PUFF2, STAR, BURST, SHARD, DROP, RING, CRESCENT, PLUS, SCRAP, SMEAR, NEEDLE, CURL, CHIP }
enum { FACE, ALONG, FLAT } ## How a bit lies.
enum { TORN, SOLID, DASHES, FLAME, OWN_FLAME, NEAR, BLADE, GUST, PRESS } ## Styles of a line. NEAR: solid, and whole before one's own eyes. The last three: see strips.gdshader.
enum { PLATE, BOLT, BAR, SHAVING, QUILL } ## What scrap there is. A quill's point is up its y.
enum { AREA, CRACKS, SPLASH, SOUND, GOOD, PIT, POINTS, SPLIT } ## Forms of a mark.

const BITS := 1024
const STILLS := 256
const OVERS := 96
const STRIPS := 192
const CORDS := 160
const CHUNKS := 256
const SCRAPS := 192
const STUCK := 192
const SHEETS := 40
const MARKS := 64
const LIGHTS := 4

static var off := false ## Draws nothing at all: to measure what the effects cost.
static var _timed := false # whether the shaders' clock is there

var clock := 0.0
var _bits: MultiMesh
var _stills: MultiMesh
var _overs: MultiMesh
var _strips: MultiMesh
var _cords: MultiMesh
var _chunks: MultiMesh
var _scraps: MultiMesh
var _stuck: MultiMesh
var _scrap_ends := 0.0 # when the last of the thrown scrap is gone
var _next := {} # batch -> where the next goes
var _said := {} # batch said again every frame -> how many so far
var _sheets: Array[Piece] = []
var _marks: Array[Piece] = []
var _lights: Array = [] # [OmniLight3D, born, seconds, energy]
var _forms := {} # name -> Mesh
var _rng := RandomNumberGenerator.new()


## A sheet or a mark. With `life` 0 it stays until let_go().
class Piece:
	var node: MeshInstance3D
	var free := true
	var held := false
	var born := 0.0
	var life := 0.0
	var change := Callable() # func(piece, share of its life): what else changes as it ages
	var ends := 0.0 # when let go: how long it takes to go

	func put(key: StringName, value: Variant) -> void:
		node.set_instance_shader_parameter(key, value)

	func at(place: Transform3D) -> void:
		node.global_transform = place

	## A held one starts to go.
	func let_go(clock: float, seconds := 0.25) -> void:
		if held:
			held = false
			born = clock
			life = seconds


func _init() -> void:
	name = "Vfx"
	top_level = true
	process_priority = 1000 # after everyone has said what lasts


func _ready() -> void:
	Desiri.setup()
	_rng.seed = 1
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_bits = _batch("bits", quad, BITS, false)
	_stills = _batch("bits", quad, STILLS, true)
	_overs = _batch("bits_over", quad, OVERS, true)
	_strips = _batch("strips", _ribbon(), STRIPS, false)
	_cords = _batch("strips", _strips.mesh, CORDS, true)
	_chunks = _batch("chunks", Rock._stone(_rng, 0.5), CHUNKS, false)
	_scraps = _batch("scrap", _junk(), SCRAPS, false)
	_scraps.visible_instance_count = 0
	_stuck = _batch("scrap", _scraps.mesh, STUCK, true)
	_forms = {"ring": _annulus(), "wall": _wall(0.0), "bowl": _wall(0.45), "arc": _arc(deg_to_rad(38), 0.55, 0.12),
			"sweep": _arc(deg_to_rad(66), 0.42, 0.10), "claw": _arc(deg_to_rad(52), 0.80, 0.05), "shaft": _wall(-0.12),
			"heavy": _arc(deg_to_rad(55), 0.50, 0.24), "heavy_own": _arc(deg_to_rad(55), 0.66, 0.05)}
	var sheet := material("sheet")
	for i in SHEETS:
		_sheets.append(_piece(sheet, null))
	var box := BoxMesh.new()
	var mark_ := material("mark")
	mark_.render_priority = -1
	for i in MARKS:
		_marks.append(_piece(mark_, box))
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.light_specular = 0.0
		l.omni_attenuation = 1.2
		l.hide()
		add_child(l)
		_lights.append([l, 0.0, 0.0, 0.0])


static var _shaders := {}

## A material of vfx/shaders, with its pictures.
func material(shader: String) -> ShaderMaterial:
	Desiri.setup()
	if not _timed:
		_timed = true
		RenderingServer.global_shader_parameter_add("vfx_now", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	var m := ShaderMaterial.new()
	if not _shaders.has(shader): # kept for good: one that nothing uses is thrown away, and building it again costs 20 ms
		_shaders[shader] = load("res://vfx/shaders/%s.gdshader" % shader)
	m.shader = _shaders[shader]
	m.set_shader_parameter("noise_tex", preload("res://vfx/tex/noise.png"))
	return m


func _batch(shader: String, mesh: Mesh, most: int, every_frame: bool) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = most
	many.visible_instance_count = 0 if every_frame else -1
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material(shader)
	if shader.begins_with("bits"):
		node.material_override.set_shader_parameter("shape_tex", preload("res://vfx/tex/shapes.png"))
	node.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if every_frame:
		_said[many] = 0
	else:
		_next[many] = 0
		for i in most:
			many.set_instance_custom_data(i, Color(-1000, 0.001, 0, 0))
	return many


func _piece(m: ShaderMaterial, mesh: Mesh) -> Piece:
	var p := Piece.new()
	p.node = MeshInstance3D.new()
	p.node.mesh = mesh
	p.node.material_override = m
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.node.hide()
	add_child(p.node)
	return p


func _process(dt: float) -> void:
	clock += dt
	RenderingServer.global_shader_parameter_set("vfx_now", clock)
	for many: MultiMesh in _said:
		many.visible_instance_count = _said[many]
		_said[many] = 0
	if _scraps.visible_instance_count != 0 and clock > _scrap_ends:
		_scraps.visible_instance_count = 0
	for list: Array[Piece] in [_sheets, _marks]:
		for p in list:
			if p.free or p.held:
				continue
			var f := (clock - p.born) / maxf(p.life, 0.001)
			if f >= 1.0:
				p.free = true
				p.node.hide()
				p.change = Callable()
				continue
			p.node.visible = f >= 0.0 and not off
			p.put("age", clampf(f, 0.0, 1.0))
			if p.change.is_valid():
				p.change.call(p, clampf(f, 0.0, 1.0))
	for l: Array in _lights:
		if l[0].visible:
			var f: float = (clock - l[1]) / l[2]
			l[0].light_energy = l[3] * maxf(0.0, 1.0 - f) ** 1.5
			if f >= 1.0:
				l[0].hide()


# ---- small shapes

## One shape. `size`: metres across when born and at last. `heat`: 0 smoke, up to 1 mostly pale.
## more: pull (down, m/s2), drag, spin (rad/s; below 0 keeps it upright), long, lie, late (seconds until it is born)
func bit(cell: int, at: Vector3, way: Vector3, size: Vector2, life: float, color: Color, heat: float, more := {}) -> void:
	if off:
		return
	var i := _take(_bits, BITS)
	_bits.set_instance_transform(i, Transform3D(way, Vector3(size.x, size.y, more.get("long", 1.0)),
			Vector3(more.get("pull", 0.0), more.get("drag", 0.0), more.get("spin", 0.0)), at))
	_bits.set_instance_color(i, _ink(color, heat))
	_bits.set_instance_custom_data(i, Color(clock + more.get("late", 0.0), life, cell + minf(more.get("seed", _rng.randf()), 0.99), more.get("lie", FACE)))


## One shape for this frame only. `turn` 0..1 is how far round it stands, `share` how far eaten away it is.
## `over`: on top of everything, seen through walls.
func still(cell: int, at: Vector3, size: float, color: Color, heat: float, turn := 0.0, share := 0.0, over := false, way := Vector3.ZERO, long := 1.0, lie := FACE) -> void:
	if off:
		return
	var many := _overs if over else _stills
	var i: int = _said[many]
	if i >= many.instance_count:
		return
	_said[many] = i + 1
	if way != Vector3.ZERO: # it lies along it, without going anywhere
		way = way.normalized() * 0.0001
		lie = ALONG
	many.set_instance_transform(i, Transform3D(way, Vector3(size, size, long), Vector3.ZERO, at))
	many.set_instance_color(i, _ink(color, heat))
	many.set_instance_custom_data(i, Color(clock - 10.0 * share, 10.0, cell + clampf(turn, 0.0, 0.99), lie))


# ---- lines

## A style of line bent into a piece of a ring lying flat: `angle` radians of it, at most 1.8. The piece runs from a
## smaller to a larger angle, where x is cos and z is sin.
static func bent(style: int, angle: float) -> float:
	return style + minf(0.4, tan(angle * 0.25) * 0.5)


## A line that is there at once and tears away. more: run (seconds it takes to run out along itself), wave, flow, style, late
func strip(from: Vector3, to: Vector3, width: Vector2, life: float, color: Color, heat: float, more := {}) -> void:
	if off:
		return
	var i := _take(_strips, STRIPS)
	_strips.set_instance_transform(i, Transform3D(to, Vector3(width.x, width.y, more.get("run", 0.0)),
			Vector3(more.get("wave", 0.0), more.get("flow", 0.0), more.get("style", TORN)), from))
	_strips.set_instance_color(i, _ink(color, heat))
	_strips.set_instance_custom_data(i, Color(clock + more.get("late", 0.0), life, _rng.randf(), 0.0))


## A line for this frame only.
func cord(from: Vector3, to: Vector3, width: Vector2, color: Color, heat: float, style: float = SOLID, flow := 0.0, wave := 0.0, seed_ := 0.0) -> void:
	if off:
		return
	var i: int = _said[_cords]
	if i >= CORDS:
		return
	_said[_cords] = i + 1
	_cords.set_instance_transform(i, Transform3D(to, Vector3(width.x, width.y, 0), Vector3(wave, flow, style), from))
	_cords.set_instance_color(i, _ink(color, heat))
	_cords.set_instance_custom_data(i, Color(clock, 0.0, seed_, 0.0))


# ---- lumps

## more: pull, thin (1 round), glow (0..1)
func chunk(at: Vector3, way: Vector3, size: float, life: float, color: Color, floor_y: float, more := {}) -> void:
	if off:
		return
	var i := _take(_chunks, CHUNKS)
	_chunks.set_instance_transform(i, Transform3D(way, Vector3(size, _rng.randf_range(4, 14), floor_y),
			Vector3(more.get("pull", 15.0), more.get("thin", _rng.randf_range(0.6, 1.0)), more.get("glow", 0.0)), at))
	_chunks.set_instance_color(i, _ink(color, 1.0))
	_chunks.set_instance_custom_data(i, Color(clock + more.get("late", 0.0), life, _rng.randf(), 0))


## Scrap metal, thrown: it flies, falls, jumps once and lies there. which: PLATE, BOLT, BAR, SHAVING or QUILL.
## more: pull, drag, spin, glow (0..1, light along its edges), late
func scrap(which: int, at: Vector3, way: Vector3, size: float, life: float, color: Color, floor_y: float, more := {}) -> void:
	if off:
		return
	var i := _take(_scraps, SCRAPS)
	_scraps.visible_instance_count = -1
	_scrap_ends = maxf(_scrap_ends, clock + more.get("late", 0.0) + life)
	_scraps.set_instance_transform(i, Transform3D(way, Vector3(size, more.get("spin", _rng.randf_range(6, 18)), floor_y),
			Vector3(more.get("pull", 15.0), which + clampf(more.get("drag", 0.0) / 20.0, 0.0, 0.95), more.get("glow", 0.0)), at))
	_scraps.set_instance_color(i, _ink(color, 1.0))
	_scraps.set_instance_custom_data(i, Color(clock + more.get("late", 0.0), life, _rng.randf(), 0.0))


## A piece of scrap held at `at`, for this frame only.
func stuck(which: int, at: Vector3, turn: Quaternion, size: float, color: Color, glow := 0.0) -> void:
	if off:
		return
	var i: int = _said[_stuck]
	if i >= STUCK:
		return
	_said[_stuck] = i + 1
	turn = turn.normalized()
	if turn.w < 0.0:
		turn = -turn
	_stuck.set_instance_transform(i, Transform3D(Vector3(turn.x, turn.y, turn.z), Vector3(size, 0, 0), Vector3(0, which, glow), at))
	_stuck.set_instance_color(i, _ink(color, 1.0))
	_stuck.set_instance_custom_data(i, Color(clock, 1.0, 0.0, 1.0))


## Batches take colours as light, not as they are written.
static func _ink(color: Color, heat: float) -> Color:
	return Color(color.srgb_to_linear(), heat)


func _take(many: MultiMesh, most: int) -> int:
	var i: int = _next[many]
	_next[many] = (i + 1) % most
	return i


# ---- sheets, marks, lights

## A swept sheet: form "ring" (flat, 1 m), "wall" (1 m round and high), "bowl" (leaning out), "shaft" (leaning in),
## "arc" (76 degrees ahead) or "claw". `set_`: what it starts with, see sheet.gdshader. `life` 0: held.
func sheet(form: String, place: Transform3D, life: float, set_: Dictionary, change := Callable(), late := 0.0) -> Piece:
	var p := _free(_sheets)
	p.node.mesh = _forms[form]
	for key: String in SHEET:
		p.put(key, set_.get(key, SHEET[key]))
	if form in ["wall", "bowl", "shaft"]:
		p.put("comb", 1.0)
	p.put("seed", _rng.randf())
	return _begin(p, place, life, change, late)

const SHEET := {"tint": Color.WHITE, "lip": Color(0, 0, 0, 0), "age": 0.0, "heat": 0.5, "tile": Vector2(4, 1), "run": 0.0,
		"full": 0.5, "span": Vector2(0, 1), "thin": 0.0, "comb": 0.0}
const MARK := {"tint": Color.WHITE, "crew": Color(1, 1, 1, 0), "fill": 0.0, "age": 0.0, "inner": 0.0}


## Something drawn on the floor at `at`, `radius` metres round.
func mark(form: int, at: Vector3, radius: float, life: float, set_: Dictionary, change := Callable(), late := 0.0) -> Piece:
	var p := _free(_marks)
	for key: String in MARK:
		p.put(key, set_.get(key, MARK[key]))
	p.put("form", float(form))
	p.put("radius", radius)
	p.put("slope", _slope())
	p.put("seed", _rng.randf())
	return _begin(p, flat(at, radius), life, change, late)


## The same on a wall, or whatever faces `out`.
func mark_on(form: int, at: Vector3, out: Vector3, radius: float, life: float, set_: Dictionary, change := Callable(), late := 0.0) -> Piece:
	var p := mark(form, at, radius, life, set_, change, late)
	p.put("slope", 0.0)
	p.at(Transform3D(facing(out) * Basis.from_scale(Vector3(radius * 2.0, 1.6, radius * 2.0)), at))
	return p


## Axes whose y points along `out`.
static func facing(out: Vector3) -> Basis:
	var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, out, x.cross(out))


static func flat(at: Vector3, radius: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(radius * 2.0, 1.6 + radius * 2.0 * _slope(), radius * 2.0)), at)


## How much higher or lower the floor may be for each metre from the middle of a mark.
static func _slope() -> float:
	return 0.35 if MapData.terrain else 0.0


func _begin(p: Piece, place: Transform3D, life: float, change: Callable, late: float) -> Piece:
	p.free = false
	p.held = life <= 0.0
	p.born = clock + late
	p.life = life
	p.change = change
	p.node.global_transform = place
	p.node.visible = late <= 0.0 and not off
	if change.is_valid():
		change.call(p, 0.0)
	return p


## One that is not in use, or the timed one nearest its end.
func _free(list: Array[Piece]) -> Piece:
	var oldest: Piece = null
	for p in list:
		if p.free:
			return p
		if not p.held and (oldest == null or p.born + p.life < oldest.born + oldest.life):
			oldest = p
	return oldest if oldest else list[0]


func flash(at: Vector3, color: Color, energy: float, far: float, life: float) -> void:
	if off:
		return
	var best: Array = _lights[0]
	for l: Array in _lights:
		if not l[0].visible:
			best = l
			break
		if l[1] < best[1]:
			best = l
	var light: OmniLight3D = best[0]
	light.global_position = at
	light.light_color = color
	light.omni_range = far
	light.light_energy = energy
	light.show()
	best[1] = clock
	best[2] = life
	best[3] = energy


# ---- meshes

static func _ribbon() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 14
	for i in STEPS:
		var a := i / float(STEPS)
		var b := (i + 1) / float(STEPS)
		for v: Vector3 in [Vector3(a, -1, 0), Vector3(b, -1, 0), Vector3(b, 1, 0), Vector3(a, -1, 0), Vector3(b, 1, 0), Vector3(a, 1, 0)]:
			st.add_vertex(v)
	return st.commit()


## Rows of points [place, uv] -> quads.
static func _weave(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for j in rows[i].size() - 1:
			for q: Array in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.set_uv(q[1])
				st.add_vertex(q[0])
	return st.commit()


## Five pieces of scrap in one mesh, each about a metre long; UV.x says which one a corner belongs to, and UV.y how
## raw it is there: the root of a quill.
static func _junk() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a plate, torn along one side and bent over
	_slab(st, PLATE, [Vector2(-0.50, -0.34), Vector2(0.06, -0.38), Vector2(0.04, 0.33), Vector2(-0.22, 0.20), Vector2(-0.46, 0.36)], 0.05, Transform3D.IDENTITY)
	_slab(st, PLATE, [Vector2(0.0, -0.38), Vector2(0.44, -0.26), Vector2(0.36, 0.02), Vector2(0.50, 0.22), Vector2(0.0, 0.33)], 0.05, Transform3D(Basis(Vector3.FORWARD, 0.62), Vector3(0.04, 0, 0)))
	# a bolt: its head, its shaft and the washer still on it
	var round_ := func(r: float, sides: int) -> Array: return range(sides).map(func(i: int) -> Vector2: return Vector2.from_angle(i * TAU / sides) * r)
	_slab(st, BOLT, round_.call(0.25, 6), 0.20, Transform3D(Basis.IDENTITY, Vector3(0, 0.40, 0)))
	_slab(st, BOLT, round_.call(0.11, 5), 0.80, Transform3D(Basis.IDENTITY, Vector3(0, -0.10, 0)))
	_slab(st, BOLT, round_.call(0.22, 6), 0.06, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.12, 0)))
	# a bar somebody bent
	var beam := [Vector2(-0.055, -0.055), Vector2(0.055, -0.055), Vector2(0.055, 0.055), Vector2(-0.055, 0.055)]
	_slab(st, BAR, beam, 0.60, Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.10, -0.26, 0)))
	_slab(st, BAR, beam, 0.44, Transform3D(Basis(Vector3.BACK, -0.62), Vector3(0.12, 0.17, 0)))
	_slab(st, BAR, beam, 0.26, Transform3D(Basis(Vector3.BACK, -1.75), Vector3(0.36, 0.33, 0)))
	# a shaving
	_slab(st, SHAVING, [Vector2(-0.5, 0.0), Vector2(0.0, -0.10), Vector2(0.5, 0.03), Vector2(0.02, 0.07)], 0.03, Transform3D.IDENTITY)
	# a quill: a dark cut root, a belly and a long point, a little bent like the ones on its back
	const RINGS: Array[Vector3] = [Vector3(-0.50, 0.014, 1.0), Vector3(-0.465, 0.031, 0.55), Vector3(-0.28, 0.036, 0.0), Vector3(0.08, 0.023, 0.0), Vector3(0.50, 0.001, 0.0)] # how high, how thick, how dark
	for i in RINGS.size() - 1:
		for side in 4:
			var out := [Vector2.from_angle(side * TAU / 4.0), Vector2.from_angle((side + 1) * TAU / 4.0)]
			var at := func(ring: Vector3, k: int) -> Array: return [Vector3(out[k].x * ring.y + 0.035 * (1.0 - 4.0 * ring.x * ring.x), ring.x, out[k].y * ring.y), ring.z]
			var n := Vector3(out[0].x + out[1].x, 0.0, out[0].y + out[1].y).normalized()
			for v: Array in [at.call(RINGS[i], 0), at.call(RINGS[i + 1], 0), at.call(RINGS[i + 1], 1), at.call(RINGS[i], 0), at.call(RINGS[i + 1], 1), at.call(RINGS[i], 1)]:
				st.set_uv(Vector2(QUILL, v[1]))
				st.set_normal(n)
				st.add_vertex(v[0])
	return st.commit()


## A flat piece cut out along `outline` (x and z), `thick` metres high, with hard edges.
static func _slab(st: SurfaceTool, which: int, outline: Array, thick: float, place: Transform3D) -> void:
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (place.basis * (c - a).cross(b - a)).normalized()
		for v: Vector3 in [a, b, c]:
			st.set_uv(Vector2(which, 0))
			st.set_normal(n)
			st.add_vertex(place * v)
	var h := Vector3(0, thick / 2.0, 0)
	var at := func(i: int) -> Vector3: return Vector3(outline[i % outline.size()].x, 0, outline[i % outline.size()].y)
	var mid := Vector3.ZERO
	for i in outline.size():
		mid += at.call(i) / outline.size()
	for i in outline.size():
		var a: Vector3 = at.call(i)
		var b: Vector3 = at.call(i + 1)
		tri.call(mid + h, a + h, b + h)
		tri.call(mid - h, b - h, a - h)
		tri.call(a + h, a - h, b - h)
		tri.call(a + h, b - h, b + h)


## Flat, 1 m from middle to edge; the outer third.
static func _annulus() -> ArrayMesh:
	var rows := []
	for i in 49:
		var a := i * TAU / 48.0
		var way := Vector3(cos(a), 0, sin(a))
		rows.append([[way * 0.62, Vector2(i / 48.0, 0)], [way * 0.85, Vector2(i / 48.0, 0.6)], [way, Vector2(i / 48.0, 1)]])
	return _weave(rows)


## Round, 1 m wide and high, open above and below; `lean` metres further out at the top. The foot leads.
static func _wall(lean: float) -> ArrayMesh:
	var rows := []
	for i in 49:
		var a := i * TAU / 48.0
		var way := Vector3(cos(a), 0, sin(a))
		var row := []
		for j in 4:
			var h := j / 3.0
			row.append([way * (1.0 + lean * h * h) + Vector3(0, h, 0), Vector2(i / 48.0, 1.0 - h)])
		rows.append(row)
	return _weave(rows)


## A sweep ahead from right to left, 1 m reach, its inner side lower than its edge so that it shows from the eye.
static func _arc(half: float, inside: float, dip: float) -> ArrayMesh:
	var rows := []
	for i in 25:
		var s := i / 24.0
		var a := lerpf(half, -half, s)
		var way := Vector3(sin(a), 0, -cos(a))
		var deep := lerpf(inside, 0.93, absf(s * 2.0 - 1.0) ** 2.5)
		var row := []
		for j in 4:
			var k := j / 3.0
			var r := lerpf(deep, 1.0, k)
			row.append([way * r + Vector3(0, -dip * (1.0 - k) ** 2, 0), Vector2(s, k)])
		rows.append(row)
	return _weave(rows)
