extends Node3D
## Draws Koshen: body, claws, sign and rubble are koshen_body.gd; here only what he does to the air round him.
## show_act() is told what the player does (Kit.act) and when it is now, for themselves and for others alike.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/koshen_body.gd")
const Desiri := preload("res://desiri_look/look.gd")

const Vfx := preload("res://vfx/vfx.gd")

var player: Node

var _body := Body.new()
var _side := Color.WHITE
var _hand := 1.0
var _pulses := 0
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0


func _ready() -> void:
	_body.player = player
	add_child(_body)


func set_crew(color: Color) -> void:
	_side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot != _slot or phase != _phase:
		_slot = slot
		_phase = phase
		_since = now
		_pulses = 0
		_starts(slot, phase)
	var t := maxf(0.0, (now - _since) / 60.0)
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	_body.show_act(slot, phase, t, dt, act & Kit.ACT_WHAT == Kit.ACT_UNDER)
	var heard := 0.38 if player.is_local else 0.3 # the sign is in the ground
	if slot == Kit.ONE and t >= heard and int((t - heard) / 0.9) >= _pulses: # he hears: rings run out from the sign
		if _pulses == 0:
			Vfx.play("listen", _body.foot(), {"side": _side, "own": player.is_local})
		_pulses += 1
		Vfx.play("listen_pulse", _body.foot(), {"far": 6.0})


func _starts(slot: int, phase: int) -> void:
	var more := {"side": _side, "own": player.is_local}
	if slot == Kit.WEAPON and phase == Ability.Phase.WINDUP:
		_hand = 1.0 if (_body._swings + 1) % 2 == 0 else -1.0
	elif slot == Kit.WEAPON and phase == Ability.Phase.RECOVER:
		more.place = player.head.global_transform
		more.hand = _hand
		Vfx.play("claws", player.head.global_position, more)
	elif slot == Kit.ALT and phase == Ability.Phase.WINDUP:
		Vfx.play("rubble_lift", player.view.global_position + player.view.global_basis * Vector3(-0.4, 0.2, -0.5), more)
