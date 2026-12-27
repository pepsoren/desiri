extends Node3D
## One of Azza's balls on its way: black inside a white-hot edge, a ring in the crew's colour, and what it
## sheds behind it. -z is the way it flies. The orb of the drain has a cold white heart. See vfx/bolt.gd.

const Ink := preload("res://abilities/azza_ink.gd")
const Parts := preload("res://abilities/parts.gd")
const Vfx := preload("res://vfx/vfx.gd")

const SHED := 0.03 # seconds between bits of the trail

var charge := 0.0

var _side := Color.WHITE
var _radius := 0.2
var _cold := false
var _ring: Node3D
var _core: MeshInstance3D
var _clock := 0.0
var _shed := 0.0
var _last := Vector3.INF


func _init(side := Color.WHITE, radius := 0.2, cold := false) -> void:
	_side = side
	_radius = radius
	_cold = cold


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = _radius
	ball.height = _radius * 2.0
	_core = Parts.add(self, ball, Vector3.ZERO, Ink.burning(0.42, _radius * 0.16))
	if _cold:
		Parts.ball(self, _radius * 0.3, Vector3(0, 0, _radius * 0.95), Parts.light(Ink.FROST))
	_ring = Node3D.new()
	add_child(_ring)
	var hoop := Parts.torus(_ring, _radius * 1.35, maxf(0.008, _radius * 0.035), Vector3.ZERO, Parts.light(_side))
	hoop.rotation.x = PI / 2.0
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	_clock += dt
	_core.rotate_y(dt * 3.0)
	_core.rotate_x(dt * 1.7)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(global_position) > 0.2:
		_ring.look_at(camera.global_position)
		_ring.rotate_object_local(Vector3.BACK, _clock * 2.0)
	_shed += dt
	if _shed < SHED or has_meta("stopped"):
		return
	_shed = 0.0
	if _last != Vector3.INF:
		Vfx.play("azza_trail", global_position, {"from": _last, "radius": _radius, "side": _side, "cold": _cold})
	_last = global_position
