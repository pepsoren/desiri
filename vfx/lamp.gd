extends RefCounted
## The light of one of Merjensy's lamps: on the floor, round its flame, and the warning before it bursts.
## heroes/merjensy_look.gd keeps one for each lamp and says how it is.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Kit := preload("res://vfx/kit.gd")

const FLAME := 0.50 # metres over the floor
const FOOT := 0.03

var at := Vector3.ZERO
var side := Color.WHITE
var _node: Node3D
var _pool := MeshInstance3D.new()
var _rim := MeshInstance3D.new()
var _warn := MeshInstance3D.new()
var _fence := MeshInstance3D.new()
var _paints := {}
var _bright := 0.0
var _flared := -1.0
var _was_big := false
var _was_fed := false
var _drip := 0.0
var _trail := Vector3.INF


func _init(node: Node3D, color: Color) -> void:
	_node = node
	side = color
	if not is_instance_valid(Vfx.stage):
		return
	for pair: Array in [[_pool, "pool"], [_rim, "edge"], [_warn, "warn"], [_fence, "edge"]]:
		var m: MeshInstance3D = pair[0]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = Vfx.stage.material(pair[1])
		m.material_override.set_shader_parameter("tint", side)
		m.hide()
		node.add_child(m)
	_pool.name = "Light"
	_rim.name = "LightRim"
	_warn.name = "Warning"
	_fence.name = "WarningRim"
	_pool.material_override.set_shader_parameter("tint", Ink.MERJENSY)
	_pool.material_override.render_priority = -2
	_warn.material_override.set_shader_parameter("fire", Ink.MERJENSY)
	_fence.material_override.set_shader_parameter("rise", 1.0)


## The ground it lights, as points round it (merjensy_look._lit_ground).
func light(rim: PackedVector3Array, radius: float) -> void:
	_pool.mesh = _fan(rim)
	_rim.mesh = _band(rim, 0.17, 0.0)
	_pool.material_override.set_shader_parameter("size", radius)


## The ground its burst reaches.
func threaten(rim: PackedVector3Array) -> void:
	_warn.mesh = _fan(rim)
	_fence.mesh = _band(rim, 0.0, 0.5)


func fly(where: Vector3, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage:
		return
	if _trail != Vector3.INF and _trail.distance_to(where) > 0.01:
		stage.strip(_trail, where, Vector2(0.10, 0.20), 0.30, Ink.MERJENSY, 0.8, {"style": Kit.SOLID})
	_trail = where
	stage.still(Kit.PUFF, where + Vector3(0, 0.2, 0), 0.5, Ink.MERJENSY, 0.7, fmod(stage.clock * 2.0, 1.0))
	if randf() < dt * 30.0:
		stage.bit(Kit.DROP, where, Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 1.2), randf_range(-0.5, 0.5)), Vector2(0.14, 0.04), 0.4, Ink.MERJENSY, 0.8, {"lie": Kit.ALONG, "long": 1.5})


## on: it gives light, how: {big, fed, warn: 0..1 of the wait or -1, radius}
func burn(on: bool, how: Dictionary, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage or Kit.off:
		return
	var warn: float = how.warn
	_bright = move_toward(_bright, 1.0 if on else 0.0, dt * 5.0)
	_pool.visible = _bright > 0.01 and _pool.mesh != null
	_rim.visible = on
	_warn.visible = warn >= 0.0 and _warn.mesh != null
	_fence.visible = _warn.visible
	var big: bool = how.big
	var fed: bool = how.fed
	var flame := _node.global_position + Vector3(0, FLAME, 0)
	var flick := 1.0 + 0.10 * sin(floorf(stage.clock * 12.0) * 2.4)
	_pool.material_override.set_shader_parameter("power", _bright * flick * (0.95 if not big else 1.2) * (1.25 if fed else 1.0))
	if warn >= 0.0:
		var beat := maxf(0.0, sin(stage.clock * (14.0 + 16.0 * warn)))
		_warn.material_override.set_shader_parameter("fill", warn)
		_fence.material_override.set_shader_parameter("beat", beat * 0.5 + warn * 0.5)
		if warn >= _flared + 0.24 or _flared < 0.0:
			_flared = maxf(warn, 0.0)
			Vfx.play("overload_warn", _node.global_position, {"share": warn, "side": side})
	else:
		_flared = -1.0
	if on and big and not _was_big:
		Vfx.play("lamp_grows", _node.global_position, {"side": side, "size": how.radius})
	if on and fed and not _was_fed:
		Vfx.play("lamp_fed", _node.global_position, {"side": side, "size": how.radius})
	_was_big = big and on
	_was_fed = fed and on
	if not on:
		return
	# the flame: two tongues that take turns, a crown of them when it is great
	var tall := (0.78 if not big else 1.25) * (1.3 if fed or warn >= 0.0 else 1.0)
	for i in 2:
		var f := fmod(stage.clock * 1.9 + i * 0.5, 1.0)
		stage.still(Kit.DROP, flame + Vector3(0.05 * sin(stage.clock * 7.0 + i * 3.0), 0.12 + tall * 0.55 * f, 0.05 * cos(stage.clock * 6.0 + i)), tall * (0.62 - 0.30 * f), Ink.MERJENSY, 0.95, 0.0, 0.25 + 0.6 * f, false, Vector3.UP, 1.55)
	if big or fed:
		stage.still(Kit.RING, flame + Vector3(0, 0.05, 0), 1.15 + 0.12 * sin(stage.clock * 6.0), Ink.MERJENSY, 0.5, fmod(stage.clock * 0.6, 1.0), 0.2, false, Vector3.ZERO, 1.0, Kit.FLAT)
	# motes going up through its light
	_drip -= dt
	if _drip <= 0.0 and flame.distance_to(Vfx.stage.eye()) < 35.0:
		_drip = 0.13
		var a := randf() * TAU
		var r: float = sqrt(randf()) * how.radius * 0.85
		stage.bit(Kit.DROP, _node.global_position + Vector3(cos(a) * r, randf_range(0.05, 0.6), sin(a) * r), Vector3(0, randf_range(0.35, 0.8), 0), Vector2(0.03, 0.055), 1.5, Ink.MERJENSY, 0.9, {"spin": 0.4})


# ---- meshes along the edge of its light

static func _fan(rim: PackedVector3Array) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		for p: Array in [[Vector3(0, FOOT, 0), 0.0], [rim[i], 1.0], [rim[(i + 1) % rim.size()], 1.0]]:
			st.set_uv(Vector2(0, p[1]))
			st.add_vertex(p[0])
	return st.commit()


## `width` metres inward along the floor or `height` metres up.
static func _band(rim: PackedVector3Array, width: float, height: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 0.0
	for i in rim.size():
		var a := rim[i] + Vector3(0, 0.015, 0)
		var b := rim[(i + 1) % rim.size()] + Vector3(0, 0.015, 0)
		var next := far + a.distance_to(b)
		var ina := a - Vector3(a.x, 0, a.z).normalized() * width + Vector3(0, height, 0)
		var inb := b - Vector3(b.x, 0, b.z).normalized() * width + Vector3(0, height, 0)
		for v: Array in [[a, far, 0.0], [b, next, 0.0], [inb, next, 1.0], [a, far, 0.0], [inb, next, 1.0], [ina, far, 1.0]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
		far = next
	return st.commit()
