extends RefCounted
## How Valla looks: a deep canyon with houses carved into it. map/terrain_map.gd calls dress(), never on a headless server.
## The models come from tools/valla (one crew's half; the other is the same turned half round). Its surfaces are Danton's shaders.
const Look := preload("res://desiri_look/look.gd")
const Danton := preload("res://map/ring/look.gd")
const Blimps := preload("res://map/blimps.gd")
const Warriors := preload("res://map/valla/warriors.gd")
const HALF := preload("res://map/valla/look/look.glb")
const AROUND := preload("res://map/valla/look/far.glb")
const FAR_LIGHT := 38.0 # lamps further away than this are not lit
const AIR := {
	"fog_shape": Vector4(14.0, 0.0105, 130.0, 0.94), "mist_shape": Vector4(0.1, 0.0, 14.0, 0.0),
	"fog_near_col": Color("35686a"), "fog_far_col": Color("93cbb8"), "sky_top_col": Color("2f7078"),
}
## High enough to reach the floor of the canyon, across it, so it favours neither crew: pale straw, never the cart's amber.
const SUN := Color("ffdfb4")
const SUN_ENERGY := 2.30
const SUN_TURN := Vector3(-52, 199, 0)
const HAZE := Color(0.86, 0.68, 0.46, 0.58)
const LAMP := 5.0
const LAMP_LIGHT := Color("e3eef0")
## Where light falls through the dust: the foot of a beam and how wide it is. Worked out by tools/ring/beams.py so that nothing
## stands in its way; the sun is the same for both halves, so every one is given, not turned.
const SHAFTS: Array[Vector4] = [
	Vector4(35.2, 0.9, 14.8, 2.2), Vector4(-21.9, -2.3, 13.2, 2.7), Vector4(8.3, 0.0, -5.5, 2.7), Vector4(-34.7, -2.3, 8.5, 2.9),
	Vector4(-45.2, 2.6, 26.7, 2.7), Vector4(-63.3, 1.1, -5.5, 2.0), Vector4(81.0, 1.5, -4.1, 2.0), Vector4(73.3, 1.5, 8.4, 3.0),
	Vector4(59.2, 2.3, -11.7, 1.9), Vector4(36.7, 2.6, 1.3, 2.3), Vector4(-23.3, 0.0, -7.4, 3.1), Vector4(-63.4, 1.9, 12.1, 1.9),
]
## What tells the halves apart, west and east: rosy rock and grey-violet rock, and the crews' cloths. The models carry pale grey there.
const HALVES := [
	{"crew": Color("7d353a"), "rock": Color("d9b8a2"), "hewn": Color("dcc0ab"), "cap": Color("cdb39c"), "sand": Color("e0c8ae")},
	{"crew": Color("cfc7b2"), "rock": Color("a9adbf"), "hewn": Color("b4b8c6"), "cap": Color("a6abb8"), "sand": Color("bfc2c4")},
]
const PAINTS := {
	"rock": {"strata": 1.0, "grime": 0.35, "moss": 0.55, "edge": 0.25, "patch_scale": 0.05},
	"hewn": {"strata": 0.35, "grime": 0.7, "moss": 0.35, "edge": 0.35, "course": Vector2(0.55, 0.22), "joint": 0.012, "joint_dark": 0.86, "each": 0.045, "course_far": 26.0},
	"cap": {"growth": 1.1, "moss": 0.4, "patch_scale": 0.05, "patch_amount": 0.16},
	"sand": {"growth": 0.62, "damp": 0.35, "patch_scale": 0.06, "patch_amount": 0.14, "blot": 0.14},
	"dirt": {"damp": 0.7, "patch_scale": 0.09, "patch_amount": 0.2, "blot": 0.2},
	"mud": {"damp": 1.0, "glint": 0.35, "patch_scale": 0.2, "patch_amount": 0.2},
	"meadow": {"growth": 1.5, "damp": 0.3, "patch_scale": 0.12, "patch_amount": 0.2, "two_tone": 0.5, "tone": Color("8f8267")},
	"bed": {"damp": 1.0, "glint": 0.2, "growth": 0.4, "patch_scale": 0.10, "patch_amount": 0.2},
	"woven": {"course": Vector2(0.4, 0.09), "joint": 0.02, "each": 0.22, "course_far": 18.0},
}
const FAR := {"fog_scale": 0.92, "patch_scale": 0.016, "patch_amount": 0.10, "blot": 0.10, "moss": 0.0, "grime": 0.0, "growth": 0.0}
const WATER := {"cart_on": 0.0, "streaks": 0.6, "deep": Color("1c4a4a"), "sheen": Color("3f7a72"), "map_rect": Vector4(9999, 9999, 1, 1)}

static var _made := {}


static func dress(map: Node3D) -> void:
	Look.setup()
	Danton.air(map, AIR)
	var env := Look.environment()
	var sun := Look.tune_sun(DirectionalLight3D.new())
	sun.name = "Sun"
	sun.light_color = SUN
	sun.light_energy = SUN_ENERGY
	sun.rotation_degrees = SUN_TURN
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_dir", sun.basis.z)
	env.adjustment_contrast = 1.10
	var world := WorldEnvironment.new()
	world.environment = env
	map.add_child(world)
	map.add_child(sun)
	map.add_child(Look.shafts(sun.basis, SHAFTS, 0.085, 0.4))
	map.add_child(Danton.halves("Valla", HALF, map.terrain.plan.get("lamps", []), paint, LAMP, LAMP_LIGHT, FAR_LIGHT,
			map.terrain.plan.get("lamps_once", [])))
	var around: Node3D = AROUND.instantiate()
	around.name = "Valley" # what tools/light/bake.gd leaves out
	Danton.paint_all(around, paint, true)
	map.add_child(around)
	map.add_child(Blimps.new())
	map.add_child(Warriors.new())
	Look.light(map, "valla", sun, HAZE, Look.TINT * 1.35)
	Danton.doors(map)


static func paint(kind: String, far := false, half := 0) -> ShaderMaterial:
	var own: bool = HALVES[half].has(kind) and not far
	if not PAINTS.has(kind) and not own and kind != "water":
		return Danton.paint(kind, far, half)
	var key := kind + ("+" if far else "") + (str(half) if own else "")
	if not _made.has(key):
		var settings: Dictionary = PAINTS.get(kind, {}).duplicate()
		if far:
			settings.merge(FAR, true)
		if own:
			settings["dye"] = HALVES[half][kind]
			if kind != "crew":
				settings["dye_other"] = HALVES[1 - half][kind]
				settings["meet"] = 9.0
		_made[key] = Look.make("water", WATER) if kind == "water" else Danton.painted(kind, settings)
	return _made[key]
