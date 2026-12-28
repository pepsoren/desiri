extends Node3D
## Draws Ines: her body and rifle are ines_body.gd, everything else of hers is ines_effects.gd.

const Kit := preload("res://abilities/kit.gd")
const Effects := preload("res://heroes/ines_effects.gd")
const Body := preload("res://heroes/ines_body.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Ability := preload("res://abilities/ability.gd")
const Shoulder := preload("res://motion/shoulder.gd")

var player: Node

var _body := Body.new()
var _whole: Body # all of her, for her own eyes, while the view stands behind her in her ultimate
var _shoulder := Shoulder.new()
var _effects := Effects.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0


func _ready() -> void:
	_body.player = player
	add_child(_body)
	if player.is_local:
		_whole = Body.new()
		_whole.player = player
		_whole.stand_in = true
		add_child(_whole)
		_whole.figure.hide()
	_effects.player = player
	player.add_child(_effects)


func _exit_tree() -> void:
	if _whole and is_instance_valid(player):
		player.outside = false
		Shoulder.leave(player.camera)
	if is_queued_for_deletion():
		_effects.queue_free()


func set_crew(color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
	if _whole:
		_whole.set_rim(Desiri.rim(player.friendly))
	_effects.set_crew(color)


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


## Her ultimate is seen from behind her shoulder: her own arms go, and all of her is there instead.
func _step_out(slot: int, phase: int, t: float, dt: float) -> void:
	var boring: bool = player.alive and slot == Kit.ULTIMATE and phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE]
	var was: bool = player.outside
	player.outside = _shoulder.step(player, boring, dt)
	_body.own.lower(boring and player.outside) # her rifle leaves her view downwards, and comes up in it again
	if player.outside:
		if not was:
			_whole.wake()
		_whole.show_act(slot, phase, t, dt)
		var clear: bool = player.camera.position.length() > 0.75 # not from inside her head
		_whole.figure.visible = _whole.figure.visible and clear
		if clear:
			_body.figure.hide()
		_body.figure.transform = player.camera.transform * (_body.figure.hands.base as Transform3D) # her arms stay with the eye until they are out of the picture
	elif was:
		_whole.figure.hide()
		_body.figure.transform = _body.figure.hands.base


## Where a shot leaves the barrel that is seen.
func muzzle() -> Vector3:
	return _whole.muzzle() if player.outside and _whole.figure.visible else _body.muzzle()
