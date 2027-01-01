extends SubViewport
## Where a crate is opened: a dusty floor under a low sun, one of the game's places out of focus behind it. A world of
## its own with its own light. Its time runs by itself through step(), so it can be hurried along.

signal sound(what: String) ## crate_<what> is to be heard
signal finished ## the name can come up

const Kit := preload("res://ui/crate/kit.gd")
const Bits := preload("res://ui/crate/bits.gd")
const Box := preload("res://ui/crate/box.gd")
const Thing := preload("res://ui/crate/thing.gd")
const FOV := 27.0
const NEAR := 0.1
const HURRY := 5.0 ## how much faster somebody who has seen it gets there
const SUN := Color("ffd6a4")
const SHADE := Color("5f7c96")

var box: Box
var clock := Kit.Clock.new()
var puffs := Bits.Puffs.new()
var chips: Bits.Chips
var straw: Bits.Chips
var shafts := 0.1 ## how much of the sun stands in the dust
var hand := Vector2(0.2, 0.2) ## -1..1, up is more
var shakes := 1.0 ## the setting for it, 0..1
var hurried := false
var done := false
var small := 1.0: ## splinters go with the size of the crate
	set(to):
		small = to
		chips.scale_by = to
		straw.scale_by = to

var _cam := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _paints: Array[ShaderMaterial] = []
var _back := ShaderMaterial.new()
var _motes := ShaderMaterial.new()
var _shafts: Array[ShaderMaterial] = []
var _bright := 0.6
var _at := {"pos": Vector3(0, 1.4, 7), "at": Vector3(0, 1, 0), "shift": 0.0, "rate": 3.0}
var _to := _at.duplicate()
var _kx := Kit.Spring.new(330, 17)
var _ky := Kit.Spring.new(330, 15)
var _kz := Kit.Spring.new(200, 15)
var _roll := Kit.Spring.new(300, 15)


func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	use_debanding = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color.BLACK
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	air.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(air)
	_cam.near = NEAR
	_cam.far = 60.0
	add_child(_cam)
	_sun.light_color = SUN
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 13.0
	_sun.directional_shadow_fade_start = 1.0
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.0
	_sun.shadow_blur = 0.8
	_sun.look_at_from_position(Vector3(3.4, 5.6, 4.6), Vector3(0, 0.6, 0.6))
	add_child(_sun)
	_make_back()
	_make_floor()
	_make_light()
	add_child(puffs)
	var dice := Kit.Dice.new(3)
	var wood := Kit.paint({"grain": 1.0, "wear": 0.6, "patches": 0.2}, 1.5)
	chips = Bits.Chips.new(Kit.mesh([Kit.board(dice, 0.03, 0.15, 0.012, "a88a60", [0.03, 0.05])]), wood, 220)
	add_child(chips)
	var dry := Kit.paint({"patches": 0.1}, 0.0)
	straw = Bits.Chips.new(Kit.mesh([Kit.board(dice, 0.0075, 0.17, 0.005, "b9a05e").put(0, -0.08, 0, 0, 0, 0.12),
			Kit.board(dice, 0.0075, 0.17, 0.005, "a88f50").put(0, 0.08, 0, 0, 0, -0.1)]), dry, 460)
	add_child(straw)
	_paints.append_array([wood, dry])


func _plane(mesh: Mesh, m: ShaderMaterial, shader: Shader, order: int) -> MeshInstance3D:
	m.shader = shader
	m.render_priority = order
	m.set_shader_parameter("noise_tex", Kit.NOISE)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)
	add_child(mi)
	return mi


func _make_back() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_plane(q, _back, preload("res://ui/crate/back.gdshader"), -20)
	_back.set_shader_parameter("picture", preload("res://ui/crate/back.jpg"))


func _make_floor() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(24, 24)
	var m := ShaderMaterial.new()
	_plane(p, m, preload("res://ui/crate/floor.gdshader"), -10)
	m.set_shader_parameter("tint", Color("8c6b47"))
	m.set_shader_parameter("patches", 0.30)
	m.set_shader_parameter("size", 0.42)
	_paints.append(m)


func _make_light() -> void:
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(0.5 + i * 0.17, 6)
		var m := ShaderMaterial.new()
		var s := _plane(q, m, preload("res://ui/crate/shaft.gdshader"), 6)
		s.position = Vector3(-0.9 + i * 0.62, 2.1, -0.9 + i * 0.22)
		s.rotation.z = -0.46
		_shafts.append(m)
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var dice := Kit.Dice.new(21)
	for i in 90:
		var p := Vector3(dice.roll(-2.4, 2.4), dice.roll(0.1, 3), dice.roll(-1, 2.6))
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			at.append(p)
			uv.append(c)
		index.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var dust := ArrayMesh.new()
	dust.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_plane(dust, _motes, preload("res://ui/crate/mote.gdshader"), 7)


# ---- a crate comes and goes

var _coming: Thing
var _next: Box
var _task := -1


## Begins to build the crate round `prize`, [hero, part, skin], while whatever is going on goes on.
func order(prize: Array) -> void:
	forget()
	_coming = Thing.new(prize)


## True once what was ordered can be put.
func ready_to_put() -> bool:
	if _next:
		return _task < 0 or _over()
	if not _coming or not _coming.loaded() or not _over():
		return false
	if _coming.is_inside_tree():
		return false
	if not _coming.prepared:
		_task = WorkerThreadPool.add_task(_coming.prepare)
		return false
	_coming.hide()
	add_child(_coming)
	_coming.stand()
	_next = Box.new(_coming)
	_task = WorkerThreadPool.add_task(_next.build.bind(41 if _coming.form == Thing.Form.TALL else 977))
	return false


func _over() -> bool:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return true


## What was ordered is not wanted any more.
func forget() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _next:
		_next.free()
		_next = null
	if _coming:
		_coming.free()
		_coming = null


## The one that was ordered. Whatever lay about from the last is swept away.
func put() -> void:
	sweep()
	box = _next
	_next = null
	_coming = null
	add_child(box)
	box.enter(self)
	lamp(Vector3.ZERO, Color.BLACK, 0.0, 1.0)
	step(0.0)
	show_now()


func sweep() -> void:
	if box:
		remove_child(box)
		box.queue_free()
		box = null
	clock = Kit.Clock.new()
	puffs.clear()
	chips.clear()
	straw.clear()
	hurried = false
	done = false
	for s: Kit.Spring in [_kx, _ky, _kz, _roll]:
		s.x = 0.0
		s.v = 0.0


# ---- what the crate asks for

## The sun comes out as it opens, 0..1.
func sun(k: float) -> void:
	_sun.light_energy = lerpf(1.05, 1.5, k)
	_bright = lerpf(0.50, 0.78, k)
	shafts = lerpf(0.10, 0.5, k)
	var c := SHADE.srgb_to_linear() * lerpf(0.72, 0.92, k)
	_on_all("shade", Vector3(c.r, c.g, c.b))


func lamp(at: Vector3, colour: Color, much: float, reach: float) -> void:
	var c := colour.srgb_to_linear() * much
	_on_all("lamp_at", Vector4(at.x, at.y, at.z, reach))
	_on_all("lamp_col", Vector3(c.r, c.g, c.b))


func _on_all(what: String, to: Variant) -> void:
	for m: ShaderMaterial in _paints + (box.paints() if box else []):
		m.set_shader_parameter(what, to)


func look(from: Vector3, at: Vector3, rate: float, shift := 0.0) -> void:
	_to.pos = from
	_to.at = at
	_to.shift = shift
	_to.rate = rate
	if rate > 50.0: # there at once
		_to.rate = 3.0
		_at = _to.duplicate()


func kick(k: float, side := 0.0) -> void:
	k *= shakes
	_kx.hit(side * k * 0.16 + randf_range(-0.1, 0.1) * k)
	_ky.hit(-k * 0.42)
	_roll.hit(-side * k * 0.05 + randf_range(-0.02, 0.02) * k)
	_kz.hit(k * 0.9)


func skip() -> void:
	hurried = not done


func finish(wait: float) -> void:
	clock.after(wait, func() -> void:
		hurried = false
		done = true
		finished.emit())


# ---- time

## As much time as has passed outside.
func run(dt: float) -> void:
	dt = minf(dt, 0.05) * (HURRY if hurried else 1.0)
	var many := ceili(dt / 0.0175)
	for i in many:
		step(dt / many)
	show_now()


func step(dt: float) -> void:
	clock.step(dt)
	if box:
		box.point(_cam.position, _ray())
		box.step(dt)
	chips.step(dt)
	straw.step(dt)
	puffs.step(dt)
	var k: float = Kit.damp(_at.rate, _to.rate, 6.0, dt)
	_at.rate = k
	_at.pos = (_to.pos as Vector3).lerp(_at.pos, exp(-k * dt))
	_at.at = (_to.at as Vector3).lerp(_at.at, exp(-k * dt))
	_at.shift = Kit.damp(_at.shift, _to.shift, k, dt)
	for s: Kit.Spring in [_kx, _ky, _kz, _roll]:
		s.step(dt)


func _shape() -> float:
	return float(size.x) / size.y


## From the eye through the hand.
func _ray() -> Vector3:
	var high := tan(deg_to_rad(FOV) / 2.0)
	return _cam.basis * Vector3((hand.x - _at.shift) * high * _shape(), hand.y * high, -1.0)


## Where something is on the picture, 0..1.
func on_picture(at: Vector3) -> Vector2:
	var p := _cam.transform.affine_inverse() * at
	var high := tan(deg_to_rad(FOV) / 2.0)
	return Vector2((p.x / -p.z / (high * _shape()) + _at.shift) * 0.5 + 0.5, 0.5 - p.y / -p.z / high * 0.5)


func show_now() -> void:
	var t := clock.now
	_cam.position = _at.pos + Vector3(_kx.x + sin(t * 0.6) * 0.012 + hand.x * 0.05, _ky.x * 0.7 + cos(t * 0.47) * 0.012 + hand.y * 0.025, _kz.x * 0.8)
	_cam.basis = Basis.looking_at((_at.at as Vector3) + Vector3(_kx.x * 0.5, _ky.x * 0.35, 0) - _cam.position) * Basis(Vector3.BACK, _roll.x)
	var high := 2.0 * NEAR * tan(deg_to_rad(FOV) / 2.0)
	_cam.set_frustum(high, Vector2(-_at.shift * high * _shape() / 2.0, 0), NEAR, 60.0)
	_back.set_shader_parameter("bright", _bright)
	_back.set_shader_parameter("move", Vector2(-_at.shift * 0.08 + _cam.position.x * 0.012 + _kx.x * 0.05, _ky.x * 0.04))
	_back.set_shader_parameter("zoom", 1.0 + (7.0 - _at.pos.z) * 0.015 - _kz.x * 0.02)
	for m in _shafts:
		m.set_shader_parameter("much", shafts)
	_motes.set_shader_parameter("much", 0.35 + shafts)
	puffs.show_from(_cam.position)
