extends Node3D
## Draws Ines: her body and rifle are ines_body.gd, everything else of hers is ines_effects.gd.

const Kit := preload("res://abilities/kit.gd")
const Effects := preload("res://heroes/ines_effects.gd")
const Body := preload("res://heroes/ines_body.gd")
const Desiri := preload("res://desiri_look/look.gd")

var player: Node

var _body := Body.new()
var _effects := Effects.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0


func _ready() -> void:
	_body.player = player
	add_child(_body)
	_effects.player = player
	player.add_child(_effects)


func _exit_tree() -> void:
	if is_queued_for_deletion():
		_effects.queue_free()


func set_crew(color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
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
