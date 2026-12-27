extends RefCounted
## Azza's colours, in one place: her fire burns black inside a thin white-hot edge, her cold is white
## frost. Nobody else has black. Orange is the cart's.

const BLACK := Color("060408")
const EDGE := Color("fff1c9") # the white-hot edge
const FROST := Color("eef6ff")
const FROST_DEEP := Color("9fb8d8")


## Where the head of her staff is in a shot's own axes, from where the shot's true line starts: in her own
## hands, and as others see it, above her head on the right.
static func muzzle(own: bool) -> Vector3:
	return Vector3(0.28, 0.13, 0) if own else Vector3(0.36, 0.55, 0)


static var _shader: Shader

## Black inside a thin jagged edge: see vfx/shaders/char.gdshader. `edge` is how wide the edge is, `jag`
## how far the surface flickers, in the mesh's own units. Put "age" on the instance to eat it away.
static func burning(edge := 0.34, jag := 0.1, inside := BLACK, lip := EDGE) -> Material:
	var Vfx := load("res://vfx/vfx.gd")
	if not is_instance_valid(Vfx.stage):
		var plain := StandardMaterial3D.new()
		plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		plain.albedo_color = inside
		return plain
	var m: ShaderMaterial = Vfx.stage.material("char")
	m.set_shader_parameter("tint", inside)
	m.set_shader_parameter("lip", lip)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("jag", jag)
	return m
