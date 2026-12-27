extends RefCounted
## How the hill looks: its models, light, air and the valley round it. map/terrain_map.gd calls dress(), never on a headless server.
## The models come from work/hill/build (one crew's half; the other is the same turned half round).
const Look := preload("res://desiri_look/look.gd")
const Scenery := preload("res://desiri_look/scenery.gd")
const Blimps := preload("res://map/blimps.gd")
const HALF := preload("res://map/hill/look/look.glb")
const VALLEY := preload("res://map/hill/look/valley.glb")
const PLACE := preload("res://map/hill/look/place.gdshader")
const LEAF := preload("res://map/hill/look/leaf.gdshader")
const LOW := -22.6 # the water
const FAR_LIGHT := 38.0 # lamps further away than this are not lit
## Clearer air than the city's, so the valley shows.
const AIR := {
	"fog_shape": Vector4(22.0, 0.0048, 190.0, 0.95), "mist_shape": Vector4(0.1, 0.0, 14.0, 0.0),
	"fog_near_col": Color("1b464b"), "fog_far_col": Color("55958a"), "sky_top_col": Color("235158"),
}
## A low sun through the clouds behind the broken dam, as fair to one crew as to the other: pale straw, never the cart's amber.
const SUN := Color("ffe6c4")
const SUN_ENERGY := 1.25
const SUN_TURN := Vector3(-43, 206, 0)
const LAMP_LIGHT := Color("d4f0da") # whiter than the city's: more lamps to a room
## Where light falls through the dust: the middle of the shaft's foot, how wide, how long.
const SHAFTS: Array[Vector4] = [
	Vector4(-3, 0.4, -4, 3.4), Vector4(4.5, 0.4, 2, 2.4), Vector4(-36, -4.6, -29, 3.0), Vector4(-52, -5.4, -23, 3.4), Vector4(-62, -6.6, -10, 2.8), Vector4(-26, -2.6, 12, 3.2),
	Vector4(-41, -5.6, 17, 3.6), Vector4(-57, -8.4, 17, 4.0), Vector4(-32, -9.0, 35, 3.6), Vector4(-47, -8.8, 37, 3.0), Vector4(-76, -8.6, 28, 4.0), Vector4(-17, -1.0, -20, 3.0),
]
## What tells the two halves apart, west and east: the crews' cloths, some of the trees, the roofs. Change the pair here
## and nowhere else. The models carry grey there, so these colours are nearly twice as bright as what one sees.
const HALVES := [
	{"crew": Color("8c3f30"), "crewleaf": Color("9d343f"), "roof": Color("b56f51")},
	{"crew": Color("cfc7b2"), "crewleaf": Color("f3f0e4"), "roof": Color("71868f")},
]
const PAINTS := {
	"stone": {"moss": 0.7, "edge": 0.3}, "rock": {"moss": 0.7, "edge": 0.25, "patch_scale": 0.06, "patch_amount": 0.2},
	"soft": {"two_tone": 0.8, "patch_scale": 0.045, "patch_amount": 0.22}, "plaster": {"flake": 1.0}, "roof": {"moss": 0.4},
	"wood": {"grain": 1.0, "edge": 0.25}, "metal": {"glint": 1.0}, "leaf": {"sway": 0.03, "patch_scale": 0.3, "patch_amount": 0.3}, "cloth": {"sway": 0.02}, "crew": {"sway": 0.004, "patch_scale": 0.2},
}
const FAR := {"fog_scale": 0.92, "patch_scale": 0.016, "patch_amount": 0.10, "blot": 0.10, "moss": 0.0}
const HIDDEN := ["amber", "frame", "door"] # the plain panels of doors

static var _made := {}


static func dress(map: Node3D) -> void:
	Look.setup()
	var breathe := func() -> void:
		for k: String in AIR:
			Look.set_air(k, AIR[k])
	breathe.call()
	map.tree_entered.connect(breathe) # it is kept while another map is up, and put back as it was
	map.tree_exiting.connect(func() -> void: # the city's air again
		for k: String in Look.FOG:
			Look.set_air(k, Look.FOG[k])
		Look.set_air("fog_shape", Look.FOG_SHAPE)
		Look.set_air("mist_shape", Look.MIST_SHAPE))
	var air := WorldEnvironment.new()
	var env := Look.environment()
	var sun := Look.tune_sun(DirectionalLight3D.new())
	sun.name = "Sun"
	sun.light_color = SUN
	sun.light_energy = SUN_ENERGY
	sun.rotation_degrees = SUN_TURN
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_dir", sun.basis.z)
	env.adjustment_contrast = 1.06
	air.environment = env
	map.add_child(air)
	map.add_child(sun)
	map.add_child(_shafts(sun.basis))
	map.add_child(_hill(map.terrain.plan.get("lamps", [])))
	map.add_child(_valley())
	map.add_child(Blimps.new())
	_doors(map)


## half: 0 west, 1 east; it matters only to what is in HALVES.
static func paint(kind: String, far := false, half := 0) -> ShaderMaterial:
	var own: bool = HALVES[half].has(kind) and not far # the towns in the valley keep their own colours
	var key := kind + ("+" if far else "") + (str(half) if own else "")
	if _made.has(key):
		return _made[key]
	var m: ShaderMaterial
	if kind == "glow":
		m = Look.make("glow", {"glow": Color("7ff0c4"), "energy": 3.2})
	elif kind == "caster":
		m = Look.make("caster", {})
	else:
		m = ShaderMaterial.new()
		m.shader = LEAF if kind.ends_with("leaf") else PLACE
		var settings: Dictionary = PAINTS.get(kind.trim_prefix("crew") if kind == "crewleaf" else kind, {}).duplicate()
		if far:
			settings.merge(FAR, true)
		if own:
			settings["dye"] = HALVES[half][kind]
		for k: String in settings:
			m.set_shader_parameter(k, settings[k])
	_made[key] = m
	return m


static func _paint_all(root: Node, far := false, turn := 0) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var name_: PackedStringArray = mi.mesh.surface_get_material(0).resource_name.split("@")
		var kind := name_[0]
		if name_.size() > 1 and name_[1] != ("w" if turn == 0 else "e"): # this stands in the other half only
			mi.visible = false
			continue
		mi.set_surface_override_material(0, paint(kind, far, turn))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if kind == "caster" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind.ends_with("leaf") and not far:
			mi.lod_bias = 2.0


static func _hill(lamps: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Hill"
	for turn in 2:
		var half: Node3D = HALF.instantiate()
		_paint_all(half, false, turn)
		half.rotation.y = PI * turn
		for p: Array in lamps:
			var l := OmniLight3D.new()
			l.position = Vector3(p[0], p[1], p[2])
			l.light_color = LAMP_LIGHT
			var near := 0 # rooms with many lamps get less from each
			for q: Array in lamps:
				near += int(l.position.distance_to(Vector3(q[0], q[1], q[2])) < 9.0)
			l.light_energy = 1.9 / (1.0 + 0.22 * (near - 1))
			l.omni_range = 8.5
			l.omni_attenuation = 1.25
			l.distance_fade_enabled = true
			l.distance_fade_begin = FAR_LIGHT
			l.distance_fade_length = 10.0
			half.add_child(l)
			var halo := Look.halo() # the glow in the damp air round it
			halo.position = l.position
			half.add_child(halo)
		root.add_child(half)
	return root


static func _shafts(sun: Basis) -> Node3D:
	var root := Node3D.new()
	root.name = "Shafts"
	var paint_ := Look.make("shaft", {})
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 1.2, 2))
	for i in SHAFTS.size() * 2:
		var s := SHAFTS[i / 2]
		var foot := Vector3(s.x, s.y, s.z) if i % 2 == 0 else MapData.rotate_point(Vector3(s.x, s.y, s.z))
		var wide := absf(s.w)
		var tall := 17.0
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = paint_
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(sun.x * wide, sun.z * tall, sun.y * wide), foot + sun.z * tall * 0.42)
		root.add_child(mi)
	return root


static func _valley() -> Node3D:
	var root: Node3D = VALLEY.instantiate()
	root.name = "Valley"
	_paint_all(root, true)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	sea.mesh = plane
	sea.material_override = Look.make("water", {"cart_on": 0.0, "streaks": 0.4, "deep": Color("16474a"), "sheen": Color("2f6a66"), "map_rect": Vector4(9999, 9999, 1, 1)})
	sea.position.y = LOW
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea)
	return root


## The heavy red doors in the tunnel doorways and the crew gates, as in the city.
static func _doors(map: Node3D) -> void:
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
