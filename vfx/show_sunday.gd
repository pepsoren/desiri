extends Node3D
## What lasts around Sunday: the ring while it rises, stands and falls, the toll as it winds up, and the
## stroke behind the clapper. heroes/sunday_look.gd says what they do.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Kit := preload("res://vfx/kit.gd")
const Act := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")

const RADIUS := 5.0

var player: Node
var side := Color.WHITE
var iron := Vector3.INF ## Where the clapper is, in the world.

var _dome: MeshInstance3D
var _paint: ShaderMaterial
var _there := 0.0
var _hit := 0
var _rim: Kit.Piece
var _area: Kit.Piece
var _was := [-1, 0]
var _beats := 0
var _up := false
var _last := Vector3.INF


func _ready() -> void:
	name = "ShowSunday"
	if not is_instance_valid(Vfx.stage):
		return
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_paint = Vfx.stage.material("dome")
	_paint.set_shader_parameter("tint", Ink.SUNDAY)
	_paint.set_shader_parameter("from_inside", 1.0 if player.is_local else 0.0)
	_clear_hits()
	_dome = MeshInstance3D.new()
	_dome.mesh = ball
	_dome.material_override = _paint
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.position = Vector3(0, 1, 0)
	add_child(_dome)
	_dome.hide()


func _exit_tree() -> void:
	_drop()


func _drop() -> void:
	if is_instance_valid(Vfx.stage):
		for p: Kit.Piece in [_rim, _area]:
			if p:
				p.let_go(Vfx.stage.clock)
	_rim = null
	_area = null


func set_side(color: Color) -> void:
	side = color
	if _paint:
		_paint.set_shader_parameter("crew", color)


func _clear_hits() -> void:
	_paint.set_shader_parameter("hits", [Vector4(0, 1, 0, -9), Vector4(0, 1, 0, -9), Vector4(0, 1, 0, -9), Vector4(0, 1, 0, -9)])


## A shot has stopped at the ring at `at`.
func struck(at: Vector3) -> void:
	if not _paint:
		return
	var way := (at - _dome.global_position).normalized()
	var hits: Array = _paint.get_shader_parameter("hits")
	hits = hits.duplicate()
	hits[_hit] = Vector4(way.x, way.y, way.z, Vfx.stage.clock)
	_hit = (_hit + 1) % 4
	_paint.set_shader_parameter("hits", hits)
	Vfx.play("ring_hit", at, {"way": way, "side": side})


func follow(slot: int, phase: int, t: float, act: int, dt: float) -> void:
	if not _dome:
		return
	var stage: Kit = Vfx.stage
	var own: bool = player.is_local
	var feet := global_position
	var fresh: bool = _was[0] != slot or _was[1] != phase
	_was = [slot, phase]
	var winding := phase == Ability.Phase.WINDUP
	# the blow
	if slot == Act.WEAPON and phase == Ability.Phase.RECOVER and fresh and t < 0.1:
		Vfx.play("swing", player.head.global_position, {"place": player.head.global_transform, "side": side, "own": own})
	if slot == Act.WEAPON and winding and iron != Vector3.INF and _last != Vector3.INF and _last.distance_to(iron) > 0.04 and _last.distance_to(iron) < 2.5 and not own:
		stage.strip(_last, iron, Vector2(0.10, 0.22), 0.16, Ink.SUNDAY, 0.4, {"style": Kit.SOLID})
	_last = iron
	# the ring
	var up := act & Act.ACT_SHIELD != 0
	var rising := slot == Act.ONE and winding
	if rising and fresh:
		Vfx.play("ring_rise", feet, {"side": side, "own": own})
	if up and not _up:
		Vfx.play("ring_up", feet, {"side": side, "own": own})
	if _up and not up:
		Vfx.play("ring_down", feet, {"side": side, "own": own})
	_up = up
	_there = move_toward(_there, 1.0 if up else (0.55 if rising else 0.0), dt * (9.0 if up else 2.2 if rising else 4.5))
	_dome.visible = _there > 0.02
	if _dome.visible:
		var size := RADIUS if up or not rising else lerpf(0.8, RADIUS, clampf(t / 0.5, 0.0, 1.0) ** 2.0)
		_dome.scale = Vector3.ONE * size * (1.0 + 0.05 * sin(t * 40.0) * exp(-t * 9.0) if up else 1.0)
		_paint.set_shader_parameter("there", _there)
	if up and _rim == null:
		_rim = stage.mark(Kit.AREA, feet, RADIUS, 0.0, {"tint": Ink.SUNDAY, "crew": side, "fill": -1.0})
	elif not up and _rim:
		_rim.let_go(stage.clock)
		_rim = null
	if _rim:
		_rim.at(Kit.flat(feet, RADIUS))
	# the toll
	var tolling := slot == Act.ULTIMATE and winding
	if tolling:
		var far: float = player.hero.abilities[Act.ULTIMATE].reach
		var f := clampf(t / 1.5, 0.0, 1.0)
		if _area == null:
			_area = stage.mark(Kit.AREA, feet, far, 0.0, {"tint": Ink.SUNDAY, "crew": side})
			_beats = 0
		_area.at(Kit.flat(feet, far))
		_area.put("fill", f)
		if int(t * 3.2) >= _beats:
			_beats += 1
			Vfx.play("toll_beat", feet, {"side": side, "own": own, "share": f})
	elif _area:
		_area.let_go(stage.clock)
		_area = null
