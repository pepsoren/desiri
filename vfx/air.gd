extends Node3D
## What moves although nobody does anything: dust and ash in the air, rags of mist over the floor, smoke over
## the ruins far off, and what the rolling cart throws up. Two draws, and nothing is worked out here but the cart.

const Vfx := preload("res://vfx/vfx.gd")
const Kit := preload("res://vfx/kit.gd")

const SPECKS := 420
const RAGS := 26
const SMOKES := [Vector3(-34, 4, -92), Vector3(52, 6, -110), Vector3(-150, 5, -40)] ## and the same turned half round

var view: Node3D # abilities/things_view.gd

var _specks: ShaderMaterial
var _last := Vector3.INF
var _rolled := 0.0
var _ember := 0.0
var _speed := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var specks := _many("motes", SPECKS)
	_specks = specks.material_override
	for i in SPECKS:
		specks.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf() ** 2))
		specks.multimesh.set_instance_color(i, Color(1, 1, 1, 1.0 if i % 5 == 0 else 0.0))
	var rags := _many("drift", RAGS + SMOKES.size() * 2)
	for i in RAGS:
		var at := Vector3(rng.randf_range(-90, 90), 0.02, rng.randf_range(-26, 26))
		rags.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		rags.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(6, 13), rng.randf_range(0.9, 2.0), 0.0))
	for i in SMOKES.size() * 2:
		var at: Vector3 = SMOKES[i / 2] * (Vector3.ONE if i % 2 == 0 else Vector3(-1, 1, -1))
		rags.multimesh.set_instance_transform(RAGS + i, Transform3D(Basis.IDENTITY, at))
		rags.multimesh.set_instance_custom_data(RAGS + i, Color(rng.randf(), rng.randf_range(34, 46), rng.randf_range(52, 74), 1.0))


func _many(shader: String, n: int) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.use_colors = true
	node.multimesh.mesh = quad
	node.multimesh.instance_count = n
	for i in n:
		node.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		node.multimesh.set_instance_color(i, Color.WHITE)
	node.material_override = Vfx.stage.material(shader)
	node.material_override.render_priority = -3 if shader == "drift" else 0
	node.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _process(dt: float) -> void:
	visible = not Kit.off
	if Kit.off or not view or not is_instance_valid(view.cart):
		return
	var c: Node3D = view.cart
	var at := c.global_position
	_specks.set_shader_parameter("warm_at", at + Vector3(0, 1.4, 0))
	var moved := at - _last if _last != Vector3.INF else Vector3.ZERO
	_last = at
	if moved.length() > 2.0 or dt <= 0.0:
		return
	_speed = lerpf(_speed, moved.length() / dt, minf(1.0, dt * 8.0))
	if at.distance_to(Vfx.stage.eye()) > 60.0:
		return
	var bed: Vector3 = Tuning.CART_BED
	_ember -= dt * (1.0 + minf(_speed, 3.0) * 0.5)
	if _ember <= 0.0:
		_ember = 0.22 if not Vfx.reduced else 0.7
		Vfx.play("cart_ember", c.global_transform * Vector3(randf_range(-0.4, 0.4) * bed.x, Tuning.CART_LOAD.y * randf_range(0.7, 1.0), randf_range(-0.35, 0.35) * bed.z))
	_rolled += moved.length()
	if _speed > 0.25 and _rolled > 0.32:
		_rolled = 0.0
		for x: float in [-1.0, 1.0]:
			var way := moved.normalized()
			Vfx.play("cart_rolls", c.global_transform * Vector3(x * bed.x * 0.5, 0.08, randf_range(-0.42, 0.42) * bed.z), {"way": way})
