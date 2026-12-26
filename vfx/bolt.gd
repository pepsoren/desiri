extends Node3D
## Morra's charge on its way: a short hard spark with a bent tail. abilities/flight.gd moves it.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Kit := preload("res://vfx/kit.gd")

const LONG := 1.5 # metres of tail

var side := Color.WHITE
var charge := 0.0
var _path: Array[Vector3] = []


func _init(color := Color.WHITE) -> void:
	side = color


func _process(_dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage or not visible or get_meta("stopped", false):
		return
	var at := global_position
	if _path.is_empty() or _path[-1].distance_to(at) > 0.05:
		_path.append(at)
	var far := 0.0
	for i in range(_path.size() - 1, 0, -1): # as much of its way as the tail is long
		far += _path[i].distance_to(_path[i - 1])
		if far > LONG * 1.6:
			_path = _path.slice(i - 1)
			break
	var way := -global_basis.z
	var tail := _path[0] if _path.size() > 1 else at
	if tail.distance_to(at) > LONG:
		tail = at.move_toward(tail, LONG)
	var big := 1.0 + 0.3 * charge
	var eye: Vector3 = Vfx.stage.eye()
	if tail.distance_to(at) > 0.1:
		stage.cord(tail, at, Vector2(0.03, 0.28) * big, side, 0.2, Kit.TORN)
		stage.cord(tail.lerp(at, 0.45).move_toward(eye, 0.04), at.move_toward(eye, 0.04), Vector2(0.04, 0.19) * big, Ink.MORRA, 1.0, Kit.SOLID)
		stage.cord(tail.move_toward(eye, 0.06), at.move_toward(eye, 0.06), Vector2(0.02, 0.04), Ink.MORRA, 1.0, Kit.TORN, 0.0, 0.16)
	stage.still(Kit.DROP, (at + way * 0.05).move_toward(eye, 0.07), 0.30 * big, Ink.MORRA, 1.0, 0.0, 0.0, false, way, 1.7)
	stage.still(Kit.BURST, at.move_toward(eye, 0.05), 0.50 * big, side, 0.5, fmod(floorf(stage.clock * 24.0) * 0.37, 1.0), 0.32)
