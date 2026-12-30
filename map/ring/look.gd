extends RefCounted
## How the Ring looks: a ruined city round a drowned basin, an old metro under its south. map/terrain_map.gd calls dress(), never on a headless server.
## The models come from tools/ring (one crew's half; the other is the same turned half round).
const Look := preload("res://desiri_look/look.gd")
const Scenery := preload("res://desiri_look/scenery.gd")
const Blimps := preload("res://map/blimps.gd")
const Sleeper := preload("res://map/ring/sleeper.gd")
const HALF := preload("res://map/ring/look/look.glb")
const AROUND := preload("res://map/ring/look/far.glb")
const PLACE := preload("res://map/ring/look/place.gdshader")
const LEAF := preload("res://map/ring/look/leaf.gdshader")
const FAR_LIGHT := 38.0 # lamps further away than this are not lit
## Clearer air than the city's, so one sees across the basin.
const AIR := {
	"fog_shape": Vector4(10.0, 0.0125, 120.0, 0.95), "mist_shape": Vector4(0.1, 0.0, 14.0, 0.0),
	"fog_near_col": Color("2c6064"), "fog_far_col": Color("86c6b4"), "sky_top_col": Color("2f7078"),
}
## A low sun through the clouds behind the broken dam, as fair to one crew as to the other: pale straw, never the cart's amber.
const SUN := Color("ffdbab")
const SUN_ENERGY := 2.35
const SUN_TURN := Vector3(-43, 206, 0)
const HAZE := Color(0.86, 0.66, 0.42, 0.62) # what the sun lights up in the air on its side
const LAMP := 5.2 # what one of them gives, before what it throws back
const LAMP_LIGHT := Color("e3eef0") # whiter than the city's: more lamps to a room
## Where light falls through the dust: the foot of a beam and how wide it is. Worked out by tools/ring/beams.py so that nothing
## stands in its way; the sun is the same for both halves, so every one is given, not turned.
const SHAFTS: Array[Vector4] = [
	Vector4(-6.0, -2.3, 18.8, 3.1), Vector4(60.8, 3.4, 27.2, 2.1), Vector4(29.9, 0.4, -9.2, 2.4), Vector4(18.6, -2.3, 5.6, 3.1),
	Vector4(14.9, 0.4, 25.8, 2.0), Vector4(-5.5, -2.3, -11.0, 2.2), Vector4(-26.4, 0.4, 16.1, 3.1), Vector4(71.7, 0.4, 11.4, 3.1),
	Vector4(47.7, 3.4, 26.9, 3.0), Vector4(34.7, 3.9, 8.5, 2.0), Vector4(-18.1, -2.3, 3.0, 1.8), Vector4(-52.3, 3.4, -18.4, 3.0),
	Vector4(-76.0, 0.4, 7.4, 3.1), Vector4(-27.9, 0.4, -16.9, 2.9),
]
## What tells the two halves apart, west and east: the crews' cloths, some of the trees, the roofs. Change the pair here
## and nowhere else. The models carry grey there, so these colours are nearly twice as bright as what one sees.
const HALVES := [
	{"crew": Color("7d353a"), "plasterA": Color("cdb698"), "plasterB": Color("bd9a8f"), "plasterC": Color("cfc9b4")},
	{"crew": Color("cfc7b2"), "plasterA": Color("9fb8b3"), "plasterB": Color("9fb0bf"), "plasterC": Color("b8c0a8")},
]
const PLASTER := {"flake": 1.0, "grime": 1.0, "under": Color("5d463d"), "moss": 0.55}
const PAINTS := {
	"stucco": {"course": Vector2(1.35, 0.62), "joint": 0.03, "joint_dark": 0.7, "each": 0.07, "grime": 1.0, "moss": 0.5, "edge": 0.3, "course_far": 60.0},
	"plasterA": PLASTER, "plasterB": PLASTER, "plasterC": PLASTER,
	"road": {"growth": 0.55, "damp": 1.0, "patch_scale": 0.05, "patch_amount": 0.14, "blot": 0.16},
	"paving": {"course": Vector2(0.9, 0.6), "joint": 0.018, "each": 0.12, "damp": 0.7, "growth": 0.85},
	"indoor": {"grime": 0.8, "damp": 0.8, "edge": 0.3, "patch_scale": 0.05}, "concrete": {"growth": 0.6, "grime": 0.8, "damp": 0.5, "edge": 0.3, "moss": 0.35}, "stone": {"moss": 0.5, "edge": 0.3, "grime": 0.6},
	"wet": {"growth": 0.8, "damp": 1.0, "glint": 0.25, "moss": 0.5}, "gravel": {"growth": 0.7, "patch_scale": 0.16, "patch_amount": 0.2, "damp": 0.6},
	"floortile": {"growth": 0.35, "course": Vector2(0.45, 0.45), "bond": 0.0, "joint": 0.012, "each": 0.2, "lost": 0.05, "damp": 0.8, "course_far": 24.0},
	"walltile": {"course": Vector2(0.30, 0.15), "joint": 0.008, "each": 0.09, "lost": 0.04, "grime": 1.0, "course_far": 16.0},
	"brick": {"course": Vector2(0.30, 0.11), "joint": 0.012, "joint_dark": 0.62, "each": 0.24, "grime": 0.6, "course_far": 22.0},
	"quay": {"course": Vector2(1.2, 0.5), "joint": 0.03, "each": 0.14, "grime": 1.0, "moss": 1.0, "course_far": 48.0},
	"roofing": {"growth": 1.6, "moss": 0.4, "damp": 0.6}, "wood": {"grain": 1.0, "edge": 0.2}, "metal": {"glint": 0.8}, "paint": {"growth": 0.8, "moss": 0.5, "grime": 0.9, "edge": 0.2, "blot": 0.2},
	"wallpaper": {"flake": 0.9, "grime": 0.6, "under": Color("8a7f70")}, "earth": {"patch_scale": 0.2, "patch_amount": 0.2},
	"glass": {"glint": 1.2}, "leaf": {"sway": 0.03, "patch_scale": 0.3, "patch_amount": 0.3}, "cloth": {"sway": 0.03}, "crew": {"sway": 0.02, "patch_scale": 0.2},
}
const BOTH := ["leaf", "cloth", "crew"] # thin: seen from both sides
const FAR := {"fog_scale": 0.92, "patch_scale": 0.016, "patch_amount": 0.10, "blot": 0.10, "moss": 0.0, "grime": 0.0}
const WATER := {"cart_on": 0.0, "streaks": 0.6, "deep": Color("123c40"), "sheen": Color("2f6a66"), "map_rect": Vector4(9999, 9999, 1, 1)}
const HIDDEN := ["amber", "frame", "door"] # the plain panels of doors

static var _made := {}


static func dress(map: Node3D) -> void:
	Look.setup()
	air(map, AIR)
	var world := WorldEnvironment.new()
	var env := Look.environment()
	var sun := Look.tune_sun(DirectionalLight3D.new())
	sun.name = "Sun"
	sun.light_color = SUN
	sun.light_energy = SUN_ENERGY
	sun.rotation_degrees = SUN_TURN
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_dir", sun.basis.z)
	env.adjustment_contrast = 1.10
	world.environment = env
	map.add_child(world)
	map.add_child(sun)
	map.add_child(Look.shafts(sun.basis, SHAFTS, 0.085, 0.4))
	map.add_child(halves("Ring", HALF, map.terrain.plan.get("lamps", []), paint, LAMP, LAMP_LIGHT, FAR_LIGHT))
	map.add_child(_around())
	map.add_child(Blimps.new())
	map.add_child(Sleeper.new())
	Look.light(map, "ring", sun, HAZE, Look.TINT * 1.4) # narrow and deep: more of it must get down there
	doors(map)


## The air of a map, for as long as that map is up.
static func air(map: Node3D, its: Dictionary) -> void:
	var breathe := func() -> void:
		for k: String in its:
			Look.set_air(k, its[k])
	breathe.call()
	map.tree_entered.connect(breathe) # it is kept while another map is up, and put back as it was
	map.tree_exiting.connect(func() -> void: # the city's air again
		for k: String in Look.FOG:
			Look.set_air(k, Look.FOG[k])
		Look.set_air("fog_shape", Look.FOG_SHAPE)
		Look.set_air("mist_shape", Look.MIST_SHAPE))


## half: 0 west, 1 east; it matters only to what is in HALVES.
static func paint(kind: String, far := false, half := 0) -> ShaderMaterial:
	var own: bool = HALVES[half].has(kind) and not far # the rest of the city keeps its own colours
	var key := kind + ("+" if far else "") + (str(half) if own else "")
	if _made.has(key):
		return _made[key]
	var m: ShaderMaterial
	if kind == "water":
		m = Look.make("water", WATER)
	elif kind == "glow":
		m = Look.make("glow", {"glow": Color("7ff0c4"), "energy": 3.2})
	elif kind == "caster":
		m = Look.make("caster", {})
	else:
		var settings: Dictionary = PAINTS.get(kind, {}).duplicate()
		if far:
			settings.merge(FAR, true)
		if own:
			settings["dye"] = HALVES[half][kind]
		m = painted(kind, settings)
	_made[key] = m
	return m


static func painted(kind: String, settings: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LEAF if kind in BOTH else PLACE
	for k: String in settings:
		m.set_shader_parameter(k, settings[k])
	return m


## paint_: a map's own paint()
static func paint_all(root: Node, paint_: Callable, far := false, turn := 0) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var name_: PackedStringArray = mi.mesh.surface_get_material(0).resource_name.split("@")
		var kind := name_[0]
		if name_.size() > 1 and name_[1] != ("w" if turn == 0 else "e"): # this stands in the other half only
			mi.visible = false
			continue
		mi.set_surface_override_material(0, paint_.call(kind, far, turn))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if kind == "caster" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind.ends_with("leaf") and not far:
			mi.lod_bias = 2.0


## One crew's half and the same turned half round, with their lamps.
static func halves(name: String, model: PackedScene, both: Array, paint_: Callable, lamp: float, lamp_light: Color, far_light: float, west: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = name
	for turn in 2:
		var half: Node3D = model.instantiate()
		paint_all(half, paint_, false, turn)
		half.rotation.y = PI * turn
		var lamps := both + west if turn == 0 else both # `west`: what hangs on that side alone
		for p: Array in lamps:
			var l := OmniLight3D.new()
			l.position = Vector3(p[0], p[1], p[2])
			l.light_color = lamp_light
			l.light_specular = 0.0 # tells people and things it is a lamp: surface_body.gdshaderinc
			var near := 0 # rooms with many lamps get less from each
			for q: Array in lamps:
				near += int(l.position.distance_to(Vector3(q[0], q[1], q[2])) < 9.0)
			l.light_energy = lamp / (1.0 + 0.22 * (near - 1))
			l.omni_range = 8.5
			l.omni_attenuation = 1.5
			l.distance_fade_enabled = true
			l.distance_fade_begin = far_light
			l.distance_fade_length = 10.0
			half.add_child(l)
			var halo := Look.halo() # the glow in the damp air round it
			halo.position = l.position
			half.add_child(halo)
		root.add_child(half)
	return root


static func _around() -> Node3D:
	var root: Node3D = AROUND.instantiate()
	root.name = "Valley" # what tools/light/bake.gd leaves out
	paint_all(root, paint, true)
	return root


## The heavy red doors in the tunnel doorways and the crew gates, as in the city.
static func doors(map: Node3D) -> void:
	var plain: Dictionary = map.get("_materials")
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		for k: String in HIDDEN:
			if plain.has(k) and mi.material_override == plain[k]:
				mi.visible = false
	plain["trail"] = Look.mat("trail") # handed out again when a door is marked
	(map.get("_glow") as StandardMaterial3D).albedo_color = Scenery.TRAIL_LIT
	for light: OmniLight3D in map.find_children("*", "OmniLight3D", true, false):
		if light.get_parent() is MeshInstance3D:
			light.light_color = Scenery.TRAIL_LIT
	var leaves: Array[Node3D] = []
	for b: Dictionary in MapData.barriers():
		leaves.append(_leaf(map, b.pose, b.size, 0.0, b.size.x))
	map.set_meta("leaves", leaves)
	var gates := MapData.doors()
	for i in gates.size():
		for side: float in [-0.5, 0.5]:
			var w: float = gates[i].size.x / 2.0
			_leaf(map.get("_doors")[i], gates[i].pose, gates[i].size, side * w, w)


static func _leaf(under: Node3D, pose: Transform3D, size: Vector3, aside: float, wide: float) -> Node3D:
	var leaf := Scenery.piece("door")
	leaf.transform = pose.translated_local(Vector3(aside, 0, 0)).scaled_local(Vector3(wide / 2.0, size.y / MapData.ROOM_DOOR_H, 1))
	under.add_child(leaf)
	return leaf
