extends Node3D
## Sunday's bell standing on its mouth, as big as the ability says. Its metal is told what to do by the
## plain material the drawing of abilities keeps: how brightly it shines and whether you are under it.

const Look := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const SCENE := preload("res://art/sunday_bell.glb")
const RADIUS := 0.40 # of the model
const HEIGHT := 0.86

var _solid: ShaderMaterial
var _glow: ShaderMaterial
var _parts: Array = [] # [mesh, whether it is the glowing crack]
var _thin := false


static func make(parent: Node, radius: float, height: float, rim := Look.FRIEND, whose: Object = null) -> Node3D:
	var b: Node3D = load("res://desiri_look/bell.gd").new()
	parent.add_child(b)
	b._build(Vector3(radius / RADIUS, height / HEIGHT, radius / RADIUS), rim, whose)
	return b


func _build(size: Vector3, rim: Color, whose: Object) -> void:
	var body: Node3D = load(Figure.worn(SCENE.resource_path, whose)).instantiate()
	body.scale = size
	add_child(body)
	_solid = Figure.paint("bell", Color.WHITE, rim).duplicate()
	_glow = Look.glow(Color("ffd9a0"), 1.2)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var shining: bool = mi.mesh.surface_get_material(s).resource_name.begins_with("glow")
			_parts.append([mi, s, shining])
			mi.set_surface_override_material(s, _glow if shining else _solid)


func follow(metal: StandardMaterial3D) -> void:
	_glow.set_shader_parameter("energy", 1.2 + metal.emission_energy_multiplier * 2.0)
	var lit := minf(1.0, metal.emission_energy_multiplier) * 0.6
	_solid.set_shader_parameter("base", Color(1 + lit, 1 + lit, 1 + lit * 0.8))
	var thin := metal.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if thin == _thin:
		return
	_thin = thin
	for p: Array in _parts:
		p[0].set_surface_override_material(p[1], metal if thin and not p[2] else _glow if p[2] else _solid)
