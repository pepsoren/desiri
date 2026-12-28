extends Node3D
## Takes the loading picture of one place, from a set made by work/places (outside the game: only the picture goes in).
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/look/place.tscn -- --set=<folder and name> --out=<file.png> [--wide=1920]
## <name>.glb is the set, <name>.json says where the eye is, the sun, the air, the lamps and the water (work/places/kit2.py, scene())
const Look := preload("res://desiri_look/look.gd")
const Hill := preload("res://map/hill/look.gd")
const TIDE := """
	float tide_ = smoothstep(tide_at + 0.10, tide_at - 0.10, wpos.y - water_at + (fine - 0.5) * 1.3);
	float weed_ = smoothstep(tide_at * 0.45 + 0.08, tide_at * 0.45 - 0.08, wpos.y - water_at + (b - 0.5) * 1.6);
	col = mix(col, col * vec3(0.50, 0.56, 0.50), tide_);
	col = mix(col, vec3(0.040, 0.058, 0.044) * (0.7 + fine * 0.9), weed_ * 0.72);
	col *= mix(0.55, 1.0, smoothstep(0.02, 0.16, wpos.y - water_at + (fine - 0.5) * 0.1));
"""
var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args.set + ".json"))
	var wide := int(args.get("wide", "1920"))
	var world := World3D.new()
	var view := _view(wide, world)
	var under := _view(wide, world)
	get_viewport().disable_3d = true
	Look.setup()
	for k: String in p.air:
		Look.set_air(k, Vector4(p.air[k][0], p.air[k][1], p.air[k][2], p.air[k][3]) if p.air[k] is Array else Color(p.air[k]))
	var env := Look.environment()
	env.adjustment_contrast = p.get("contrast", 1.10)
	if p.has("behind"): # a room: no sky
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(p.behind)
	var sun := Look.tune_sun(DirectionalLight3D.new())
	sun.light_color = Color(p.colour)
	sun.light_energy = p.energy
	sun.rotation_degrees = _v(p.sun)
	sun.directional_shadow_max_distance = p.get("shadows", 110.0)
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("sun_dir", sun.basis.z)
	var air := WorldEnvironment.new()
	air.environment = env
	view.add_child(air)
	view.add_child(sun)
	var haze := Color(p.haze[0], p.haze[1], p.haze[2], p.haze[3])
	RenderingServer.global_shader_parameter_set("haze_col", Color(haze.srgb_to_linear(), haze.a))
	RenderingServer.global_shader_parameter_set("haze_dir", Vector4(sun.basis.z.x, sun.basis.z.y, sun.basis.z.z, 0.0))
	var feet: Array[Vector4] = []
	for f: Array in p.get("shafts", []):
		feet.append(Vector4(f[0], f[1], f[2], f[3]))
	view.add_child(Look.shafts(sun.basis, feet))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(args.set + ".glb", state)
	var place: Node3D = doc.generate_scene(state)
	view.add_child(place)
	_paint(place, p)
	for l: Array in p.get("lamps", []): # x y z, how strong, how far, what colour, 1: with its glow in the air
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(l[0], l[1], l[2])
		lamp.light_energy = l[3]
		lamp.omni_range = l[4]
		lamp.light_color = Color(l[5])
		lamp.omni_attenuation = 1.3
		lamp.light_specular = 0.0
		lamp.shadow_enabled = l.size() > 7
		view.add_child(lamp)
		if l.size() > 6 and l[6] > 0:
			var halo := Look.halo(l[6])
			halo.position = lamp.position
			view.add_child(halo)
	var cam := _camera(view, p.fov)
	var eye := _v(p.eye)
	var at := _v(p.at)
	cam.look_at_from_position(eye, at)
	if p.has("water"):
		var low := _camera(under, p.fov) # the same eye, turned over at the water
		var y: float = p.water
		low.look_at_from_position(Vector3(eye.x, 2 * y - eye.y, eye.z), Vector3(at.x, 2 * y - at.y, at.z))
		low.cull_mask = 1
		view.add_child(_water(y, under.get_texture(), p))
	else:
		under.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in 24:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	image.save_png(args.out)
	print("written ", args.out)
	get_tree().quit()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _view(wide: int, world: World3D) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(wide, wide * 9 / 16)
	v.msaa_3d = Viewport.MSAA_4X
	v.world_3d = world
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	return v


func _camera(view: SubViewport, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.far = 1200
	cam.fov = fov
	view.add_child(cam)
	cam.current = true
	return cam


## The hill's own paints; where there is water, with its marks on the walls, and nothing under it.
func _paint(root: Node, p: Dictionary) -> void:
	var made := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := mi.mesh.surface_get_material(0).resource_name
		if not made.has(kind):
			var m := Hill.paint(kind).duplicate() as ShaderMaterial
			m.set_shader_parameter("dye", Color.WHITE)
			if kind.begins_with("glow"):
				var g: Array = p.get("glows", {}).get(kind, ["7ff0c4", 3.2])
				m = Look.make("glow", {"glow": Color(g[0]), "energy": g[1]})
			elif p.has("shade_energy"):
				m.set_shader_parameter("shade_energy", p.shade_energy)
				m.set_shader_parameter("shade", Color(p.get("shade", "667a94")))
			var more: Dictionary = p.get("paints", {}).get(kind, {})
			for k: String in more:
				m.set_shader_parameter(k, Color(more[k]) if more[k] is String else more[k])
			if p.has("water") and not kind.begins_with("glow"):
				var text := FileAccess.get_file_as_string("res://map/hill/look/place.gdshaderinc")
				text = text.replace("varying vec3 wpos;", "uniform float water_at;\nuniform float tide_at;\nvarying vec3 wpos;")
				text = text.replace("	vec3 n = normalize(wnrm);\n", "	if (wpos.y < water_at) {\n		discard;\n	}\n	vec3 n = normalize(wnrm);\n")
				text = text.replace("	open = COLOR.a;\n", TIDE + "	open = COLOR.a;\n")
				var shader := Shader.new()
				shader.code = "shader_type spatial;\nrender_mode ambient_light_disabled, specular_disabled, cull_disabled;\n" + ("#define LEAF\n" if kind.ends_with("leaf") else "") + text
				m.shader = shader
				m.set_shader_parameter("water_at", p.water)
				m.set_shader_parameter("tide_at", p.get("tide", 0.3))
			made[kind] = m
		mi.set_surface_override_material(0, made[kind])


## The game's water, and in it what stands over it.
func _water(y: float, seen: Texture2D, p: Dictionary) -> MeshInstance3D:
	var text := FileAccess.get_file_as_string("res://desiri_look/shaders/water.gdshader").replace("#include \"common", "#include \"res://desiri_look/shaders/common")
	text = text.replace("uniform vec4 rings[8];", "uniform sampler2D seen : filter_linear, repeat_disable;\nuniform vec4 rings[8];")
	text = text.replace("	float d = texture(dist_map", """	vec2 wob_ = vec2(n1 * 0.9 + n2 * 0.6, n2 * 1.6 + n1) * vec2(0.012, 0.055) * smoothstep(0.5, 9.0, length(CAMERA_POSITION_WORLD - wpos));
	vec3 there = texture(seen, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + wob_).rgb;
	there = pow(there, vec3(2.2));
	col = mix(col, there * vec3(0.72, 0.80, 0.80), 0.24 + 0.60 * fres);
	float d = texture(dist_map""")
	var shader := Shader.new()
	shader.code = text
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: Array in [["cart_on", 0.0], ["streaks", 0.55], ["deep", Color(p.get("deep", "0f2c31"))], ["sheen", Color(p.get("sheen", "3f6e6c"))], ["map_rect", Vector4(9999, 9999, 1, 1)], ["seen", seen]]:
		m.set_shader_parameter(k[0], k[1])
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	sea.mesh = plane
	sea.material_override = m
	sea.position.y = y
	sea.layers = 2
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sea
