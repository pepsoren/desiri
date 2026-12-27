extends RefCounted
## How the city looks: stones, houses, roofs and what stands about, all from tools/city (map/city/look.glb), its lamps and the mill's sails.
## desiri_look/scenery.gd calls dress(), never on a headless server.
const Look := preload("res://desiri_look/look.gd")
const Blimps := preload("res://map/blimps.gd")
const CITY := preload("res://map/city/look.glb")
const SAILS := preload("res://map/city/sails.glb")
const LAMPS := preload("res://map/city/lamps.json")
const PLACE := preload("res://map/hill/look/place.gdshader")
const LEAF := preload("res://map/hill/look/leaf.gdshader")
const LAMP_LIGHT := Color("d4f0da")
const HUB := Vector3(0, 19.6, 18.62) # the axle of the mill's sails, toward the point
const TURN := 0.16 # radians a second: slow, or it draws every eye
const PAINTS := {
	"stone": {"moss": 0.55, "edge": 0.12}, "soft": {"patch_scale": 0.045}, "plaster": {"flake": 1.0, "under": Color("77705f")}, "roof": {"moss": 0.4},
	"wood": {"grain": 1.0, "edge": 0.25}, "metal": {"glint": 1.0}, "leaf": {"sway": 0.03, "patch_scale": 0.3, "patch_amount": 0.3}, "cloth": {"sway": 0.02},
}

static var _made := {}


static func dress(map: Node3D) -> void:
	var root: Node3D = CITY.instantiate()
	root.name = "City"
	_paint(root)
	for p: Array in LAMPS.data:
		var at := Vector3(p[0], p[1], p[2])
		var l := OmniLight3D.new()
		l.position = at
		l.light_color = LAMP_LIGHT
		var near := 0 # where many hang, each gives less
		for q: Array in LAMPS.data:
			near += int(at.distance_to(Vector3(q[0], q[1], q[2])) < 9.0)
		l.light_energy = 1.9 / (1.0 + 0.22 * (near - 1))
		l.omni_range = 8.5
		l.omni_attenuation = 1.25
		l.distance_fade_enabled = true
		l.distance_fade_begin = 38.0
		l.distance_fade_length = 10.0
		root.add_child(l)
		var halo := Look.halo()
		halo.position = at
		root.add_child(halo)
	map.add_child(root)
	var sails := Sails.new()
	sails.name = "Sails"
	sails.position = HUB
	sails.rotation.y = PI
	var wheel: Node3D = SAILS.instantiate()
	_paint(wheel)
	sails.add_child(wheel)
	map.add_child(sails)
	map.add_child(Blimps.new())


static func _paint(root: Node3D) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind: String = mi.mesh.surface_get_material(0).resource_name
		mi.set_surface_override_material(0, paint(kind))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if kind == "caster" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func paint(kind: String) -> ShaderMaterial:
	if _made.has(kind):
		return _made[kind]
	var m: ShaderMaterial
	if kind == "glow":
		m = Look.make("glow", {"glow": Color("7ff0c4"), "energy": 3.2})
	elif kind == "caster":
		m = Look.make("caster", {})
	else:
		Look.setup()
		m = ShaderMaterial.new()
		m.shader = LEAF if kind == "leaf" else PLACE
		var settings: Dictionary = PAINTS.get(kind, {})
		for k: String in settings:
			m.set_shader_parameter(k, settings[k])
	_made[kind] = m
	return m


## They turn as long as the map is up.
class Sails extends Node3D:
	func _process(delta: float) -> void:
		get_child(0).rotate_z(-TURN * delta)
