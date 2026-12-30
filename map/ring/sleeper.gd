extends Node3D
## The man asleep in a hammock, up in a broken-open room of Danton: an easter egg. Nobody can get to him and he matters to
## nothing. On one side of the map only. Models: work/models/build/sleeper.py; the room itself: SECRET in tools/ring/layout.py.
const Look := preload("res://desiri_look/look.gd")
const SWING := preload("res://map/ring/look/sleeper.glb")
const ROOM := preload("res://map/ring/look/sleeper_room.glb")
const PLACE := Vector3(-15.40, 10.2, -29.13) # the middle of the open side of his room, on its floor
const TURN := 27.5 # degrees: the way it looks out
const HOOKS := Vector3(0, 1.98, -0.52) # the line between them is what he swings about
const LAMP := Vector3(1.36, 1.63, -0.24)
const SWAY := 1.7 # degrees either way
const SWAY_TIME := 4.3
const BREATH_TIME := 5.1
const CHEST := Vector3(-0.3, 0.92, -0.52)

var _swing := Node3D.new()
var _shirt: Array[MeshInstance3D] = []
var _clock := 0.0


func _ready() -> void:
	name = "Sleeper"
	position = PLACE
	rotation_degrees.y = TURN
	_swing.position = HOOKS
	add_child(_swing)
	var man: Node3D = SWING.instantiate()
	man.position = -HOOKS
	_swing.add_child(man)
	var room: Node3D = ROOM.instantiate()
	add_child(room)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var kind := mi.mesh.surface_get_material(0) as BaseMaterial3D
		mi.set_surface_override_material(0, _paint(kind))
		mi.lod_bias = 2.0
		if mi.name.begins_with("Shirt") or mi.name.begins_with("Brace") or mi.name.begins_with("FoldS"):
			_shirt.append(mi)
	var lamp := OmniLight3D.new()
	lamp.position = LAMP
	lamp.light_color = Color("e3eef0")
	lamp.light_specular = 0.0
	lamp.light_energy = 3.0
	lamp.omni_range = 5.0
	lamp.omni_attenuation = 1.3
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	var halo := Look.halo(2.2)
	halo.position = LAMP
	add_child(halo)


static func _paint(kind: BaseMaterial3D) -> ShaderMaterial:
	if kind.resource_name.begins_with("glow"):
		return Look.make("glow", {"glow": Color("7ff0c4"), "energy": 3.2})
	return Look.make("surface_other", {"base": kind.albedo_color, "shade": Look.BODY_SHADE, "shade_energy": Look.BODY_SHADE_ENERGY,
		"fog_scale": 0.8, "patch_scale": 0.22, "patch_amount": 0.10, "blot": 0.05, "edge_jitter": 0.06})


func _process(dt: float) -> void:
	_clock += dt
	_swing.rotation.x = deg_to_rad(SWAY) * sin(_clock * TAU / SWAY_TIME) * (0.75 + 0.25 * sin(_clock * 0.31))
	var full := 1.0 + 0.02 * sin(_clock * TAU / BREATH_TIME) # he breathes: his chest rises off his back
	for mi in _shirt:
		mi.scale.y = full
		mi.position.y = CHEST.y * (1.0 - full)
