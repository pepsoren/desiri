extends Node3D
## Draws Lejen: his body and his pistols are heroes/lejen_body.gd. What his abilities show besides is vfx/show_lejen.gd.
## The walk he sees from behind his own shoulder (motion/shoulder.gd), also with a gun in every hand.

const Kit := preload("res://abilities/kit.gd")
const Body := preload("res://heroes/lejen_body.gd")
const Desiri := preload("res://desiri_look/look.gd")
const State := preload("res://abilities/lejen_state.gd")
const Shoulder := preload("res://motion/shoulder.gd")

const STANDS := Vector3(1.02, 0.20, 1.95) # the view in the walk: past his right side, where the white arm and the pistol are
const LEVEL := 0.35
const CLEAR := 0.75 # metres from his eyes at which all of him is there

var player: Node

var _body := Body.new()
var _whole: Body # all of him, for his own eyes, while the view stands behind him
var _shoulder := Shoulder.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0


func _ready() -> void:
	_body.player = player
	add_child(_body)
	if player.is_local:
		_shoulder.stands = STANDS
		_shoulder.level = LEVEL
		_shoulder.back = 0.26
		_whole = Body.new()
		_whole.player = player
		_whole.stand_in = true
		add_child(_whole)
		_whole.figure.hide()


func _exit_tree() -> void:
	if _whole and is_instance_valid(player):
		player.outside = false
		Shoulder.leave(player.camera)


func set_crew(_color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
	if _whole:
		_whole.set_rim(Desiri.rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot != _slot or phase != _phase:
		_slot = slot
		_phase = phase
		_since = now
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	_body.show_act(slot, phase, (now - _since) / 60.0, dt)
	if _whole:
		_step_out(slot, phase, (now - _since) / 60.0, dt)


## In the walk his own arms go, and all of him is there instead.
func _step_out(slot: int, phase: int, t: float, dt: float) -> void:
	var was: bool = player.outside
	player.outside = _shoulder.step(player, player.alive and State.walking(player.kit), dt)
	if player.outside:
		if not was:
			_whole.wake()
		_whole.show_act(slot, phase, t, dt)
		var clear: bool = player.camera.position.length() > CLEAR # not from inside his head
		_whole.figure.visible = _whole.figure.visible and clear
		if clear:
			_body.figure.hide()
			_body.third.hide()
		_body.keep_before(player.camera.transform)
	elif was:
		_whole.figure.hide()
		_body.keep_before(Transform3D.IDENTITY)


## Where a shot leaves the third hand's barrel.
func muzzle() -> Vector3:
	return _seen().muzzle()


## And every barrel that fires: one, or in All hands three.
func muzzles() -> Array[Vector3]:
	return _seen().muzzles()


## All of him, for his own eyes.
func whole() -> Node3D:
	return _whole.figure if _whole else null


func _seen() -> Body:
	return _whole if _whole and player.outside and _whole.figure.visible else _body
