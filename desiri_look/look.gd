extends RefCounted
## Desiri's look: fog, materials, rim, water, glow, sky and lights. See README.md.
## Use:  const DesiriLook := preload("res://desiri_look/look.gd")
## (res://ui/look.gd in the game is something else: the menu theme.)

# ---- settings -----------------------------------------------------------------------------

const FOG := {
	"fog_near_col": Color("2a5c60"), # air close by
	"fog_far_col": Color("78b9aa"), # air at distance and at the horizon
	"sky_top_col": Color("2f7078"), # sky overhead
	"mist_col": Color("3d7a74"), # low mist on the water
}
## x: clear distance (m), y: density, z: distance where the colour is fully "far", w: most it can hide
const FOG_SHAPE := Vector4(12.0, 0.0135, 85.0, 0.94)
## x: mist height (m), y: strength, z: distance it starts
const MIST_SHAPE := Vector4(2.6, 0.45, 14.0, 0.0)

const FRIEND := Color("62ccff") # rim of your own crew, as the viewer sees it
const ENEMY := Color("ff3a4c") # rim of the other crew

const MenuLook := preload("res://ui/look.gd")


## The rim for one's own crew or the other, in the enemy colour this player chose.
static func rim(friend: bool) -> Color:
	return FRIEND if friend else ENEMY if MenuLook.foe == MenuLook.RED else MenuLook.foe


## A low sun through one break in the cloud: pale straw, never the cart's amber.
const SUN_COLOUR := Color("ffdcb0")
const SUN_ENERGY := 2.0
const SUN_ANGLE := Vector3(-38, -52, 0)
const TINT := Vector3(1.12, 1.16, 1.36) # shade is cooler than the world would make it
const HUES := 1.45 # and its colours are stronger
const CLOUDS := 0.7 # how much of the sun a passing cloud takes
const SUN_SHADOW_DISTANCE := 70.0
const LAMP := Color("8ff0c8") # a lantern and its glow
const LAMP_LIGHT := Color("d8f0e8") # what it throws on the stone
const CART_COLOUR := Color("ffad45")
const CART_ENERGY := 8.5
const CART_RANGE := 8.0

## Shadow colour and strength of the map materials: raise MAP_SHADE_ENERGY if indoor fights are too
## dark, lower it for a grimmer picture. (The look pictures used a deeper shadow, about half this.)
const MAP_SHADE := Color("66809a")
const MAP_SHADE_ENERGY := 1.08
## the same for other characters, so a hero's colour survives under a roof
const BODY_SHADE := Color("8c88b4")
const BODY_SHADE_ENERGY := 0.72

## name -> [shader, parameters]. "base" is the lit colour; the shadow is base * shade * shade_energy.
## On the present map floors and cover are kept lighter than walls so you can read where to walk.
const RECIPES := {
	"floor": ["surface", {"base": Color("565f59"), "moss": 0.1, "patch_amount": 0.1, "blot": 0.08, "joints": 0.3, "joint_size": Vector2(1.3, 0.9)}],
	"wall": ["surface", {"base": Color("334e51"), "joints": 0.3, "patch_amount": 0.14, "blot": 0.09, "joint_size": Vector2(2.0, 0.8), "wet": 0.4}],
	"inner": ["surface", {"base": Color("394d53"), "patch_amount": 0.14, "blot": 0.09}],
	"trail": ["surface", {"base": Color("7f8e8c")}],
	"block": ["surface", {"base": Color("364a4f"), "joints": 0.3, "patch_amount": 0.14, "blot": 0.09, "joint_size": Vector2(1.6, 0.7), "wet": 0.4}],
	"pillar": ["surface", {"base": Color("585f56"), "patch_amount": 0.12, "blot": 0.08}],
	"cover": ["surface", {"base": Color("71786f"), "patch_amount": 0.1, "blot": 0.07, "wet": 0.3}],
	"raised": ["surface", {"base": Color("616156"), "patch_amount": 0.1, "blot": 0.08, "joints": 0.25}],
	"ramp": ["surface", {"base": Color("5b635b"), "patch_amount": 0.1, "blot": 0.08}],
	"parapet": ["surface", {"base": Color("4d6765"), "patch_amount": 0.12, "blot": 0.08}],
	"roof": ["surface", {"base": Color("57524a"), "patch_amount": 0.16, "blot": 0.1}],
	"point": ["surface", {"base": Color("686a5e"), "patch_amount": 0.1, "blot": 0.08, "joints": 0.3, "joint_size": Vector2(1.0, 1.0)}],
	"room_floor": ["surface", {"base": Color("606a72"), "joints": 0.3, "blot": 0.08}],
	"door": ["surface", {"base": Color("5a4434")}],
	"post": ["surface", {"base": Color("333c3e")}],
	"frame": ["surface", {"base": Color("2a3038")}],
	# pale markings (door lintels, the point's edge): never amber
	"mark": ["surface", {"base": Color("72766b"), "patch_amount": 0.1, "blot": 0.06}],
	# the cart, the only amber thing: its "shadow" stays warm and bright so it reads from anywhere
	"cart_brass": ["surface", {"base": Color("c4822a"), "shade": Color("b08060"), "shade_energy": 0.9, "patch_amount": 0.35, "blot": 0.2, "patch_scale": 0.35}],
	"cart_iron": ["surface", {"base": Color("2e2a2e"), "shade": Color("47496a"), "shade_energy": 0.6, "patch_amount": 0.8}],
	"cart_wood": ["surface", {"base": Color("5a3418"), "shade": Color("52363f"), "shade_energy": 0.6}],
	"cart_glow": ["glow", {"glow": Color("ffb03a"), "energy": 2.4}],
}
## water settings on the present map (the shader's defaults are the painted pictures' values)
const MAP_WATER := {"streaks": 0.55}

# ---- code ---------------------------------------------------------------------------------

static var _ready := false
static var _cache := {}
static var _extra := {}
static var _dir := ""


## Registers the global shader values. Called by everything below; call it yourself only if you
## load one of the shaders directly.
static func setup() -> void:
	if _ready:
		return
	_ready = true
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise.seed = 7
	var a := noise.get_seamless_image(512, 512)
	noise.frequency = 0.035
	noise.seed = 31
	var b := noise.get_seamless_image(512, 512)
	a.convert(Image.FORMAT_L8)
	b.convert(Image.FORMAT_L8)
	var da := a.get_data()
	var db := b.get_data()
	var rg := PackedByteArray()
	rg.resize(da.size() * 2)
	for i in da.size():
		rg[i * 2] = da[i]
		rg[i * 2 + 1] = db[i]
	var img := Image.create_from_data(512, 512, false, Image.FORMAT_RG8, rg)
	img.generate_mipmaps()
	RenderingServer.global_shader_parameter_add("brush_tex", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(img))
	for k: String in FOG:
		RenderingServer.global_shader_parameter_add(k, RenderingServer.GLOBAL_VAR_TYPE_COLOR, (FOG[k] as Color).srgb_to_linear())
	RenderingServer.global_shader_parameter_add("fog_shape", RenderingServer.GLOBAL_VAR_TYPE_VEC4, FOG_SHAPE)
	RenderingServer.global_shader_parameter_add("mist_shape", RenderingServer.GLOBAL_VAR_TYPE_VEC4, MIST_SHAPE)
	RenderingServer.global_shader_parameter_add("haze_col", RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color(0, 0, 0, 0))
	RenderingServer.global_shader_parameter_add("haze_dir", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 1, 0, 0))
	RenderingServer.global_shader_parameter_add("light_much", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, null)
	RenderingServer.global_shader_parameter_add("light_way", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, null)
	RenderingServer.global_shader_parameter_add("light_from", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	RenderingServer.global_shader_parameter_add("light_size", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ONE)
	RenderingServer.global_shader_parameter_add("light_tint", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ONE)


## Change the air at run time (per map): a key of FOG with a Color, or "fog_shape"/"mist_shape".
static func set_air(key: String, value: Variant) -> void:
	setup()
	RenderingServer.global_shader_parameter_set(key, (value as Color).srgb_to_linear() if value is Color else value)


## The light that goes round a map while it is in the tree: map/light/<key>.res. `haze`: what its sun lights up in the air.
static func light(map: Node3D, key: String, sun: DirectionalLight3D, haze: Color, tint := TINT) -> void:
	setup()
	var file := "res://map/light/%s.res" % key
	var grid: Resource = load(file) if ResourceLoader.exists(file) else null
	var much: Texture3D = grid.texture(grid.much) if grid else null
	var way: Texture3D = grid.texture(grid.way) if grid else null
	var on := func() -> void:
		RenderingServer.global_shader_parameter_set("haze_col", Color(haze.srgb_to_linear(), haze.a))
		var d := sun.basis.z
		RenderingServer.global_shader_parameter_set("haze_dir", Vector4(d.x, d.y, d.z, CLOUDS))
		if grid:
			RenderingServer.global_shader_parameter_set("light_much", much)
			RenderingServer.global_shader_parameter_set("light_way", way)
			RenderingServer.global_shader_parameter_set("light_from", Vector4(grid.from.x, grid.from.y, grid.from.z, 1))
			RenderingServer.global_shader_parameter_set("light_size", Vector4(1.0 / grid.size.x, 1.0 / grid.size.y, 1.0 / grid.size.z, sun.directional_shadow_max_distance if sun.shadow_enabled else 0.0))
			RenderingServer.global_shader_parameter_set("light_tint", Vector4(tint.x, tint.y, tint.z, HUES))
	on.call()
	sun.set_meta("light", on) # ui/apply.gd calls it when the settings change how far the shadows go
	map.tree_entered.connect(on)
	map.tree_exiting.connect(func() -> void:
		RenderingServer.global_shader_parameter_set("haze_col", Color(0, 0, 0, 0))
		RenderingServer.global_shader_parameter_set("haze_dir", Vector4(0, 1, 0, 0))
		RenderingServer.global_shader_parameter_set("light_from", Vector4.ZERO))


static func make(shader: String, params: Dictionary) -> ShaderMaterial:
	setup()
	if _dir == "":
		_dir = (new() as RefCounted).get_script().resource_path.get_base_dir()
	var m := ShaderMaterial.new()
	m.shader = load("%s/shaders/%s.gdshader" % [_dir, shader])
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Add your own named material next to RECIPES.
static func register(name: String, shader: String, params: Dictionary) -> void:
	_extra[name] = [shader, params]
	_cache.erase(name)


## A shared material by name.
static func mat(name: String) -> ShaderMaterial:
	if not _cache.has(name):
		var r: Array = _extra.get(name, RECIPES.get(name, []))
		if r.is_empty():
			push_error("DesiriLook: no material " + name)
			r = RECIPES.wall
		var params: Dictionary = r[1].duplicate()
		if r[0] == "surface":
			params.merge({"shade": MAP_SHADE, "shade_energy": MAP_SHADE_ENERGY})
		_cache[name] = make(r[0], params)
	return _cache[name]


## A material for ANOTHER character: flat colour plus the rim.
static func other(base: Color, rim: Color, shade := BODY_SHADE, shade_energy := BODY_SHADE_ENERGY) -> ShaderMaterial:
	var m := make("surface_other", {"base": base, "shade": shade, "shade_energy": shade_energy,
		"fog_scale": 0.5, "patch_scale": 0.22, "patch_amount": 0.22, "blot": 0.1, "edge_jitter": 0.14})
	var r := make("rim", {"rim": rim})
	r.render_priority = 1
	m.next_pass = r
	return m


## The player's own hands and gun: same surface, no rim, no fog.
static func own(base: Color, shade := Color("3a3d68")) -> ShaderMaterial:
	return make("surface_own", {"base": base, "shade": shade, "shade_energy": 0.6, "fog_scale": 0.0,
		"patch_scale": 0.9, "patch_amount": 0.55, "edge_jitter": 0.12})


## Working old tech. Never amber unless it is the cart.
static func glow(colour: Color, energy := 2.2) -> ShaderMaterial:
	return make("glow", {"glow": colour, "energy": energy})


## Gives every mesh under `root` the rim and this viewer's crew colour, keeping each surface's
## own albedo colour (textures are not carried over). Glow materials are left alone.
## Call again when the viewer changes crew.
static func dress(root: Node, friend: bool) -> void:
	var rim := FRIEND if friend else ENEMY
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null or mi.has_meta("desiri_no_rim"):
			continue
		if not mi.has_meta("desiri_bases"):
			var bases: Array = []
			for s in mi.mesh.get_surface_count():
				var old := mi.get_active_material(s)
				if old is BaseMaterial3D:
					bases.append(old.albedo_color)
				elif old is ShaderMaterial and old.shader.resource_path.ends_with("glow.gdshader"):
					bases.append(null)
				else:
					bases.append(Color("6a7a80"))
			mi.set_meta("desiri_bases", bases)
		mi.material_override = null
		var list: Array = mi.get_meta("desiri_bases")
		for s in list.size():
			if list[s] != null:
				mi.set_surface_override_material(s, other(list[s], rim))


## Colour-blind cue for allies only: a small chevron that keeps its size on screen.
static func ally_mark(height := 2.35) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	for p: Vector2 in [Vector2(-1, 1), Vector2(0, 0), Vector2(0, 0.45), Vector2(-1, 1), Vector2(0, 0.45), Vector2(-0.62, 1),
			Vector2(1, 1), Vector2(0, 0.45), Vector2(0, 0), Vector2(1, 1), Vector2(0.62, 1), Vector2(0, 0.45)]:
		v.append(Vector3(p.x, p.y, 0) * 0.011)
	arr[Mesh.ARRAY_VERTEX] = v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = FRIEND
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.fixed_size = true
	var mi := MeshInstance3D.new()
	mi.name = "AllyMark"
	mi.mesh = mesh
	mi.material_override = m
	mi.position.y = height
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("desiri_no_rim", true)
	return mi


## Water material with foam round the given footprints (seen from above, x/z in metres).
static func water(rect: Rect2, boxes: Array[Rect2], discs: Array[Vector3] = [], texel := 0.25) -> ShaderMaterial:
	var m := make("water", {})
	m.set_shader_parameter("dist_map", foam_map(rect, boxes, discs, texel))
	m.set_shader_parameter("map_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	return m


## Distance-to-solid texture for the foam. discs are (x, z, radius). Costs CPU once per map.
static func foam_map(rect: Rect2, boxes: Array[Rect2], discs: Array[Vector3], texel := 0.12) -> ImageTexture:
	var w := int(rect.size.x / texel)
	var h := int(rect.size.y / texel)
	var d := PackedFloat32Array()
	d.resize(w * h)
	d.fill(4.0)
	var shapes: Array = []
	for b in boxes:
		shapes.append([b.grow(4.0), b.get_center(), b.size * 0.5, 0.0])
	for c in discs:
		var centre := Vector2(c.x, c.y)
		shapes.append([Rect2(centre, Vector2.ZERO).grow(c.z + 4.0), centre, Vector2.ZERO, c.z])
	for s: Array in shapes:
		var area: Rect2 = s[0]
		var i0 := clampi(int((area.position.x - rect.position.x) / texel), 0, w)
		var i1 := clampi(int((area.end.x - rect.position.x) / texel) + 1, 0, w)
		var j0 := clampi(int((area.position.y - rect.position.y) / texel), 0, h)
		var j1 := clampi(int((area.end.y - rect.position.y) / texel) + 1, 0, h)
		var c: Vector2 = s[1]
		var half: Vector2 = s[2]
		var radius: float = s[3]
		for j in range(j0, j1):
			var y := rect.position.y + (j + 0.5) * texel
			for i in range(i0, i1):
				var x := rect.position.x + (i + 0.5) * texel
				var qx := maxf(absf(x - c.x) - half.x, 0.0)
				var qy := maxf(absf(y - c.y) - half.y, 0.0)
				var v := sqrt(qx * qx + qy * qy) - radius
				if v < d[j * w + i]:
					d[j * w + i] = maxf(v, 0.0)
	var bytes := PackedByteArray()
	bytes.resize(w * h)
	for i in d.size():
		bytes[i] = int(d[i] / 4.0 * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_L8, bytes))


## Where light falls through the dust, as sheets along the sun: the middle of each one's foot, and how wide it is.
static func shafts(sun: Basis, feet: Array[Vector4], strong := 0.16, streaks := 0.9) -> Node3D:
	var root := Node3D.new()
	root.name = "Shafts"
	var paint := make("shaft", {"strength": strong, "streaks": streaks})
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 1.2, 2))
	var tall := 17.0
	for s in feet:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = paint
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(sun.x * s.w, sun.z * tall, sun.y * s.w), Vector3(s.x, s.y, s.z) + sun.z * tall * 0.42)
		root.add_child(mi)
	return root


static func environment() -> Environment:
	setup()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = make("sky", {"sun_dir": Basis.from_euler(SUN_ANGLE * PI / 180.0).z})
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = false # the shaders do the fog
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.045
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_strength = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.08
	return env


## Sets up the cool key light; its colour is the lit side of every surface.
static func tune_sun(s: DirectionalLight3D) -> DirectionalLight3D:
	s.light_color = SUN_COLOUR
	s.light_energy = SUN_ENERGY
	s.rotation_degrees = SUN_ANGLE
	s.shadow_enabled = true
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	s.directional_shadow_split_1 = 0.09
	s.directional_shadow_split_2 = 0.24
	s.directional_shadow_split_3 = 0.52
	s.directional_shadow_blend_splits = true
	s.directional_shadow_max_distance = SUN_SHADOW_DISTANCE
	s.shadow_bias = 0.04
	s.shadow_normal_bias = 1.2
	s.shadow_blur = 1.6
	return s


## The soft shadow right under someone or something, which says where it stands when no sun falls there.
## Not a MeshInstance3D: what repaints a whole figure looks for those, and must leave this alone.
static func under(wide := 0.75) -> MultiMeshInstance3D:
	if not _cache.has("under"):
		_cache["under"] = make("under", {})
	var mi := MultiMeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(wide * 2.0, 2.0, wide * 2.0)
	mi.multimesh = MultiMesh.new()
	mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mi.multimesh.mesh = box
	mi.multimesh.instance_count = 1
	mi.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	mi.custom_aabb = AABB(Vector3(-wide, -1.0, -wide), box.size)
	mi.material_override = _cache["under"]
	mi.set_instance_shader_parameter("wide", wide)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 52.0
	mi.name = "Under"
	return mi


## The glow in the damp air round a lamp: hang it where the light is.
static func halo(size := 3.4, tint := LAMP) -> MeshInstance3D:
	var key := "halo" + tint.to_html()
	if not _cache.has(key):
		_cache[key] = make("halo", {"tint": tint})
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _cache[key]
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	return mi


static func sun() -> DirectionalLight3D:
	return tune_sun(DirectionalLight3D.new())


## The cart's amber pool. Hang it about 2.9 m above the cart's floor.
static func cart_light() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = CART_COLOUR
	l.light_energy = CART_ENERGY
	l.omni_range = CART_RANGE
	l.omni_attenuation = 1.6
	l.shadow_enabled = true
	l.shadow_bias = 0.05
	return l
