extends Node3D
## What is in a crate: the game's own models in the crate's paint. An outfit stands there worn by its hero; a weapon
## lies on two forks if it is long and stands by itself, larger than life, if it is small.

const Kit := preload("res://ui/crate/kit.gd")
const Sheet := preload("res://ui/crate/sheet.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Look := preload("res://desiri_look/look.gd")
const Skins := preload("res://main/skins.gd")
enum Form { TALL, SMALL, LONG }
const LONG := 0.9 ## metres: a weapon from here on lies
const SHOWN := 0.91 ## how tall a small one is made
const LIGHTS := {"glow_wick": Color("8dffb0"), "glow_green": Color("7ff0c4"), "glow_core": Color("dffff0"), "glow_pane": Color("4fbf93")}
const LAMP := Color("8dffb0")
const WARM := Color("3a2a18")
const GREEN := Color("12382c")

var hero := ""
var part := ""
var skin := ""
var form := Form.TALL
var sheet: Sheet ## its tarp, or null
var tall := 1.0
var crate := Vector3.ONE ## what it needs: width, height, depth
var tarp: Image ## the sheet's picture
var prepared := false

var _paths: Array[String] = []
var _who := Wearer.new()
var _smooth := {} # a model's mesh -> the same with a way out at every corner
var _late: Array[MeshInstance3D] = []
var paints: Array[ShaderMaterial] = []
var _glows: Array = [] # [material, colour]
var _wood: ShaderMaterial
var _clips: AnimationPlayer
var _t := 0.0
var _flame: MeshInstance3D
var _halo: MeshInstance3D


## Stands in for the player whose figure it would be.
class Wearer extends Node:
	var skins := {}
	var grounded := true


func _init(prize: Array) -> void:
	hero = prize[0]
	part = prize[1]
	skin = prize[2]
	_who.skins = {Skins.OUTFIT: skin if part == Skins.OUTFIT else "", Skins.WEAPON: skin if part == Skins.WEAPON else ""}
	add_child(_who)
	_paths = models(hero, part, skin)
	if _paths.is_empty() or part == Skins.OUTFIT and Figure.CARRIED.has(hero): # something of it hangs on the body
		_paths.append(Figure.BODY[hero])
	var its := sheet_path(hero, part, skin)
	if ResourceLoader.exists(its):
		_paths.append(its)
	for p in _paths:
		ResourceLoader.load_threaded_request(p)


static func sheet_path(of: String, its_part: String, its_skin: String) -> String:
	return "res://ui/crate/tarps/%s_%s_%s.res" % [of, its_skin, its_part]


## The models a skin has for that part: its figure, or its weapon.
static func models(of: String, its_part: String, its_skin: String) -> Array[String]:
	return Skins.scenes(of, {its_part: its_skin}).filter(func(path: String) -> bool:
		return path.ends_with("_rigged.glb") if its_part == Skins.OUTFIT else not path.ends_with("_rigged.glb") and not path.ends_with("_arms.glb"))


func loaded() -> bool:
	return _paths.all(func(p: String) -> bool: return ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS)


## The slow part, away from the main thread, once it is loaded. Nothing in the tree is touched.
func prepare() -> void:
	for p in _paths:
		var it: Resource = ResourceLoader.load_threaded_get(p)
		if it is Sheet:
			sheet = it
			tarp = sheet.picture()
		elif it is PackedScene:
			var node: Node = it.instantiate()
			for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				_smooth[mi.mesh] = _smoothed(mi.mesh)
			node.free()
	prepared = true


## What only came to light in stand(), also away from the main thread,
func prepare_late() -> void:
	for mi in _late:
		_smooth[mi.mesh] = _smoothed(mi.mesh)


## and put on once that is done.
func settle() -> void:
	for mi in _late:
		mi.mesh = _smooth[mi.mesh]
	_late.clear()


static func _smoothed(from: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in from.get_surface_count():
		var arrays := from.surface_get_arrays(s)
		arrays[Mesh.ARRAY_TANGENT] = Kit.outward(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL])
		arrays[Mesh.ARRAY_TEX_UV] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				(from as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, from.surface_get_material(s))
	return out


## Puts it there. In the tree: a figure only comes together in one.
func stand() -> void:
	if part == Skins.WEAPON and models(hero, part, skin):
		_lay()
	else:
		_wear()
	if sheet:
		tall = sheet.tall
		crate = sheet.crate
	else:
		crate = room()
	light(0.0)


## The crate for what stands here.
func room() -> Vector3:
	var box := AABB()
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.visible and mi != _flame and mi != _halo:
			var its := (global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			box = its if box.size == Vector3.ZERO else box.merge(its)
	tall = box.end.y
	return crate_for(form, tall, maxf(-box.position.x, box.end.x))


static func crate_for(its_form: Form, its_tall: float, wide: float) -> Vector3:
	match its_form:
		Form.SMALL: return Vector3(1.2, 1.28, 1.05)
		Form.LONG: return Vector3(maxf(1.6, wide * 2.0 + 0.24), 1.0, 1.0)
	return Vector3(clampf(wide * 2.0 + 0.3, 1.42, 2.0), clampf(its_tall + 0.21, 1.5, 2.8), 1.16)


func _wear() -> void:
	form = Form.TALL
	var f := Figure.make(hero)
	f.player = _who
	f.rotation.y = PI + 0.3
	add_child(f)
	for c in f.get_children():
		if c is GeometryInstance3D: # the soft dark under its feet
			c.hide()
	_dress(f)
	_clips = f.find_children("*", "AnimationPlayer", true, false)[0]
	_clips.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clips.active = true
	_clips.play("idle")
	_t = 0.4
	step(0.0)


func _lay() -> void:
	var on := Node3D.new()
	add_child(on)
	var box := AABB()
	# the first of its models: what else belongs to it goes unseen
	var usual := models(hero, part, skin)[0].replace("/%s_%s_" % [hero, skin], "/%s_" % hero)
	var node := Figure.thing(hero, usual, Look.FRIEND, false, _who)
	on.add_child(node)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var its := (on.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = its if box.size == Vector3.ZERO else box.merge(its)
	_dress(on, 0.25)
	var mid := box.get_center()
	if box.size.z >= LONG:
		form = Form.LONG
		const TILT := 0.13
		var turn := Basis(Vector3.BACK, TILT) * Basis(Vector3.UP, -PI / 2.0) # its muzzle to the right, and a little up
		on.transform = Transform3D(turn, Vector3(0, 0.50, 0) - turn * mid)
		var wood := Kit.paint({"grain": 1.0, "wear": 0.5, "patches": 0.2, "size": 0.5})
		_wood = wood
		paints.append(wood)
		var dice := Kit.Dice.new(5)
		var stand: Array = []
		for side: float in [-1.0, 1.0]:
			var x := side * box.size.z * 0.24
			var y := 0.50 + x * TILT - box.size.y * 0.30
			stand.append(Kit.board(dice, 0.09, y, 0.05, "7c5f42").put(x, y / 2.0, 0))
			stand.append(Kit.board(dice, 0.09, 0.42, 0.045, "6f5a45").put(x, 0.025, 0, PI / 2.0))
			for z: float in [-1.0, 1.0]: # the fork it lies in
				stand.append(Kit.board(dice, 0.06, 0.17, 0.03, "8a6b4a").put(x, y + 0.03, z * (box.size.x / 2.0 + 0.025), z * 0.16))
		stand.append(Kit.board(dice, 0.08, box.size.z * 0.48, 0.04, "85694e").put(0, 0.12, 0, 0, 0, PI / 2.0))
		add_child(Kit.part(stand, wood))
	else:
		form = Form.SMALL
		var by := minf(SHOWN / box.size.y, 0.95 / maxf(box.size.x, box.size.z))
		on.transform = Transform3D(Basis(Vector3.UP, 0.62).scaled(Vector3.ONE * by), Vector3.ZERO)
		on.position = on.basis * -Vector3(mid.x, box.position.y, mid.z)
		for m in paints:
			m.set_shader_parameter("tint", (m.get_shader_parameter("tint") as Color) * Color("a8aaa6")) # so near they would glare
		if not _glows.is_empty():
			_light_up(mid.y * by)


func _light_up(y: float) -> void:
	_flame = _card(Vector2(0.17, 0.30), preload("res://ui/crate/flame.gdshader"), 9)
	_flame.position.y = maxf(0.1, y - 0.08)
	_halo = _card(Vector2(1.15, 1.15), preload("res://ui/crate/halo.gdshader"), 10)
	_halo.position.y = _flame.position.y + 0.01


func _card(size: Vector2, shader: Shader, order: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = order
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	add_child(mi)
	return mi


## The models in the crate's own paint and ink.
func _dress(node: Node, shine := 0.0) -> void:
	var by_colour := {}
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not mi.mesh or not mi.visible:
			continue
		if _smooth.has(mi.mesh):
			mi.mesh = _smooth[mi.mesh]
		else: # cut for this figure, see Figure.CARRIED
			_late.append(mi)
		mi.extra_cull_margin = 1.0
		for s in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(s)
			var called := was.resource_name.get_slice(".", 0) if was else ""
			if called.begins_with("glow"):
				var g := StandardMaterial3D.new()
				g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				g.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, g)
				_glows.append([g, LIGHTS.get(called, (was as BaseMaterial3D).albedo_color)])
			else:
				var c: Color = (was as BaseMaterial3D).albedo_color if was is BaseMaterial3D else Color.WHITE
				if not by_colour.has(c):
					by_colour[c] = Kit.paint({"srgb": 0.0, "patches": 0.06, "size": 0.5, "shade_much": 1.1, "glint": shine, "tint": c}, 2.3, part == Skins.WEAPON)
					paints.append(by_colour[c])
				mi.set_surface_override_material(s, by_colour[c])


## Its lights, 0..1.
func light(much: float) -> void:
	for g: Array in _glows:
		(g[0] as StandardMaterial3D).albedo_color = Color((g[1] as Color).srgb_to_linear() * much, 1.0).linear_to_srgb()
	if _flame:
		(_flame.material_override as ShaderMaterial).set_shader_parameter("much", much)
		(_halo.material_override as ShaderMaterial).set_shader_parameter("much", much * 0.13)
		_flame.visible = much > 0.0
		_halo.visible = much > 0.0


## The tarp is off in `wait` seconds.
func wake(stage: Node, wait: float) -> void:
	var clock: Kit.Clock = stage.clock
	var rim := func(c: Color) -> void:
		for m in paints:
			if m != _wood:
				m.set_shader_parameter("rim", c)
	match form:
		Form.TALL:
			clock.after(wait, func() -> void:
				stage.sound.emit("coat")
				if _glows.is_empty():
					rim.call(WARM))
			if not _glows.is_empty():
				clock.after(wait + 0.1, func() -> void:
					stage.sound.emit("lamp")
					rim.call(GREEN))
				clock.tween(0.5, light, Kit.out, wait + 0.1)
		Form.LONG:
			clock.after(wait + 0.02, func() -> void:
				stage.sound.emit("gun")
				rim.call(WARM))
			clock.tween(0.9, func(u: float) -> void: # light runs over the steel once
				for m in paints:
					if m != _wood:
						m.set_shader_parameter("glint", 0.25 + 0.75 * sin(u * PI)), Callable(), wait)
		Form.SMALL:
			if _glows.is_empty():
				clock.after(wait + 0.1, func() -> void:
					stage.sound.emit("gun")
					rim.call(WARM))
				return
			var at := wait + 0.28
			var lit := func(k: float) -> void:
				light(k)
				stage.lamp(global_position + Vector3(0.05, _flame.position.y + 0.25, 0.5), LAMP, k * 0.22, 2.8)
			clock.after(at, func() -> void:
				stage.sound.emit("lamp")
				lit.call(0.9))
			clock.after(at + 0.07, lit.bind(0.2))
			clock.tween(0.5, func(u: float) -> void: lit.call(lerpf(0.5, 1.0, u)), Kit.out, at + 0.15)


func step(dt: float) -> void:
	if _clips:
		_t += dt
		_clips.seek(fmod(_t, _clips.get_animation("idle").length), true)
