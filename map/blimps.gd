extends Node3D
## Two old airships that go round over a map, high over its roofs, each with a picture to show. To look at only:
## nothing meets them, they throw no shadow, and a server without a screen has none. They go by the clock, so
## everybody sees them in the same place. The models: work/models/build/blimp.py.

const Look := preload("res://desiri_look/look.gd")
const ROUND := Vector2(74, 60) # half the way round, in x and z
const BIG := 1.4 # the models are 24 to 27 m long: too small to read from the street
const LAP := 105.0 # seconds: about 4 m a second
const SHIPS := [ # model, picture, height, where on the round, from the swinging point to the cloth's pole
	{"model": preload("res://art/blimp_grapple.glb"), "ad": preload("res://art/ad_grapple.png"), "height": 62.0, "at": 0.0, "pole": 0.0},
	{"model": preload("res://art/blimp_tether.glb"), "ad": preload("res://art/ad_tether.png"), "height": 52.0, "at": 0.5, "pole": 7.5},
]
const SPINS := {"spin_ring": 1.3, "spin_right": 8.0, "spin_left": -10.0} # radians a second

var _ships: Array[Node3D] = []


func _ready() -> void:
	name = "Blimps"
	for s: Dictionary in SHIPS:
		var ship: Node3D = s.model.instantiate()
		for mi: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
			var pulled: bool = s.pole > 0.0 and mi.get_parent().name == "tow"
			mi.set_surface_override_material(0, _paint(mi.mesh.surface_get_material(0).resource_name, pulled, s))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if pulled:
				mi.extra_cull_margin = 1.0
		add_child(ship)
		_ships.append(ship)
	_process(0.0)


func _paint(kind: String, pulled: bool, s: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial
	if kind == "ad":
		m = Look.make("ad", {"picture": s.ad})
	elif kind == "glow":
		m = Look.make("glow_tow" if pulled else "glow", {"energy": 2.0, "fog_scale": 0.35})
		if not pulled:
			m.set_shader_parameter("glow", Color.WHITE)
	else:
		m = Look.make("surface_tow" if pulled else "surface", {"base": Color.WHITE, "shade": Color("8ba0a8"), "shade_energy": 1.0, "patch_scale": 0.06,
				"patch_amount": 0.10, "blot": 0.08, "edge_jitter": 0.06, "fog_scale": 0.55, "glint": 0.6 if kind == "metal" else 0.0})
	if pulled:
		m.set_shader_parameter("pole", s.pole)
	return m


func _process(_delta: float) -> void:
	show_at(Time.get_unix_time_from_system())


func show_at(time: float) -> void:
	for i in _ships.size():
		var s: Dictionary = SHIPS[i]
		var ship := _ships[i]
		var turn := fposmod(time / LAP + s.at, 1.0) * TAU
		var here := _way(turn, s.height)
		var calm := fposmod(time, 3600.0)
		ship.transform = Transform3D(Basis.looking_at(_way(turn + 0.01, s.height) - here).scaled(Vector3.ONE * BIG), here + Vector3(0, sin(calm * 0.21 + i) * 0.7, 0))
		ship.rotate_object_local(Vector3.BACK, 0.03 * sin(calm * 0.33 + i * 2.0))
		for spin: String in SPINS:
			var node := ship.get_node_or_null(spin) as Node3D
			if node:
				node.rotation.z = fposmod(calm * SPINS[spin], TAU)
		var tow := ship.get_node_or_null("tow") as Node3D
		if tow: # it comes along the way the ship came
			var back := tow.global_position - _way(turn - (s.pole + 24.0) * BIG / ((ROUND.x + ROUND.y) / 2.0), s.height)
			tow.rotation.y = (-ship.basis.z.normalized()).signed_angle_to(Vector3(back.x, 0, back.z).normalized(), Vector3.UP)
		var held := ship.get_node_or_null("sign") as Node3D
		if held:
			held.rotation = Vector3(0.010 * sin(calm * 0.47), 0, 0.035 * sin(calm * 0.62))


static func _way(turn: float, height: float) -> Vector3:
	return Vector3(ROUND.x * cos(turn), height, ROUND.y * sin(turn))
