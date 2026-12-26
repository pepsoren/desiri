extends Node3D
## The shape of somebody who has just died: a second figure in the pose the real one had, eaten away from
## where they were hit. Made once for each player and kept; it costs nothing while hidden.

const Vfx := preload("res://vfx/vfx.gd")
const Figure := preload("res://desiri_look/figure.gd")
const SECONDS := 1.15

var _key := ""
var _bones: Skeleton3D
var _body: Node3D
var _paints: Array[ShaderMaterial] = []
var _age := SECONDS
var _way := Vector3.ZERO


func _init() -> void:
	top_level = true


func fits(key: String) -> bool:
	return key == _key


## Has one ready for this hero, so that the first death does not make one.
func fit(key: String) -> void:
	if key == _key:
		return
	_key = key
	if _body:
		_body.queue_free()
	_paints.clear()
	_body = load(Figure.BODY[key]).instantiate()
	add_child(_body)
	_bones = _body.find_children("*", "Skeleton3D", true, false)[0]
	for a: AnimationPlayer in _body.find_children("*", "AnimationPlayer", true, false):
		a.queue_free()
	var made := {}
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var color: Color = (mi.mesh.surface_get_material(s) as BaseMaterial3D).albedo_color
			if not made.has(color):
				made[color] = Vfx.stage.material("husk")
				made[color].set_shader_parameter("base", color)
				_paints.append(made[color])
			mi.set_surface_override_material(s, made[color])
	hide()


func fall(key: String, from: Node3D, hit: Vector3, burn: Color, way: Vector3) -> void:
	fit(key)
	var theirs: Skeleton3D = from.skeleton
	var copy := func() -> void:
		for i in mini(_bones.get_bone_count(), theirs.get_bone_count()):
			_bones.set_bone_pose(i, theirs.get_bone_pose(i))
	copy.call()
	if not theirs.skeleton_updated.is_connected(copy): # with what bends their arms, which is only known at the end of a frame
		theirs.skeleton_updated.connect(copy, CONNECT_ONE_SHOT)
	global_transform = Transform3D.IDENTITY
	_body.position = Vector3.ZERO
	_bones.global_transform = theirs.global_transform
	_way = way * Vector3(1, 0, 1)
	_age = 0.0
	for m in _paints:
		m.set_shader_parameter("burn", burn)
		m.set_shader_parameter("hit", hit)
		m.set_shader_parameter("age", 0.0)
	show()


func _process(dt: float) -> void:
	if not visible:
		return
	_age += dt
	if _age >= SECONDS:
		hide()
		return
	var f := _age / SECONDS
	_body.position = _way * 0.55 * (1.0 - (1.0 - f) ** 3) + Vector3(0, 0.25 * f * f, 0)
	for m in _paints:
		m.set_shader_parameter("age", f)

