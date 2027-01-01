extends MeshInstance3D
## The tarp: plays what its sheet says.

const Kit := preload("res://ui/crate/kit.gd")
const Sheet := preload("res://ui/crate/sheet.gd")
const SAIL := "b9ab8c"
const PATCHES := ["8b6a4a", "5d7370"]
const BLEND := 0.15 ## seconds from how it blew into how it is pulled

var sheet: Sheet
var paint: ShaderMaterial
var _t := 0.0
var _pulled := -1.0
var _blows := false


## `picture`: sheet.picture(), ready.
func _init(from: Sheet, picture: Image) -> void:
	sheet = from
	mesh = _grid(sheet.points, sheet.side)
	var tex := ImageTexture.create_from_image(picture)
	paint = ShaderMaterial.new()
	paint.shader = preload("res://ui/crate/tarp.gdshader")
	paint.set_shader_parameter("noise_tex", Kit.NOISE)
	paint.set_shader_parameter("patches", 0.14)
	paint.set_shader_parameter("size", 0.5)
	paint.set_shader_parameter("grain", 0.25)
	var line := ShaderMaterial.new()
	line.shader = preload("res://ui/crate/tarp_ink.gdshader")
	line.set_shader_parameter("noise_tex", Kit.NOISE)
	line.set_shader_parameter("wide", 2.4)
	paint.next_pass = line
	for m: ShaderMaterial in [paint, line]:
		m.set_shader_parameter("sheet", tex)
		m.set_shader_parameter("points", sheet.points)
		m.set_shader_parameter("low", sheet.low)
		m.set_shader_parameter("span", sheet.span)
	material_override = paint
	custom_aabb = AABB(sheet.low - Vector3.ONE * 0.1, sheet.span + Vector3.ONE * 0.2)
	_show()


static func _grid(n: int, side: float) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var at := PackedVector3Array()
	var colour := PackedColorArray()
	var face := PackedFloat32Array()
	var index := PackedInt32Array()
	for y in n:
		for x in n:
			var u := float(x) / (n - 1)
			var v := float(y) / (n - 1)
			var c := Color(SAIL)
			if u > 0.2 and u < 0.36 and v > 0.55 and v < 0.76:
				c = Color(PATCHES[0])
			if u > 0.62 and u < 0.74 and v > 0.3 and v < 0.42:
				c = Color(PATCHES[1])
			if minf(minf(u, v), minf(1.0 - u, 1.0 - v)) < 0.022: # the hem
				c = (c.srgb_to_linear() * 0.62).linear_to_srgb()
			at.append(Vector3(x, y, 0))
			colour.append(Color(c, 1.0))
			face.append_array([u * side, v * side, 0.0, 0.0])
			if x < n - 1 and y < n - 1:
				var a := y * n + x
				index.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_COLOR] = colour
	arrays[Mesh.ARRAY_CUSTOM1] = face
	arrays[Mesh.ARRAY_INDEX] = index
	var normal := PackedVector3Array()
	normal.resize(at.size())
	normal.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normal
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return out


## The crate is gone from round it.
func blow() -> void:
	_blows = true


func pull() -> void:
	_pulled = 0.0


func step(dt: float) -> void:
	if not _blows:
		return
	if _pulled >= 0.0:
		_pulled += dt
		if _pulled > sheet.pulled / sheet.RATE + 0.1: # it lies where it fell
			_blows = false
	_t += dt
	_show()


func _show() -> void:
	var one := minf(_t * sheet.RATE, sheet.blown - 1.0)
	var two := clampf(_pulled * sheet.RATE, 0.0, sheet.pulled - 1.0) + sheet.blown
	var much := smoothstep(0.0, BLEND, _pulled) if _pulled > 0.0 else 0.0
	for m: ShaderMaterial in [paint, paint.next_pass]:
		m.set_shader_parameter("at", Vector3(one, two, much))
