extends Node3D
## Draws Moda: the body is moda_body.gd; here the red of his barrels, the steam off his gun and, for himself, the heat by the
## crosshair. show_act() is told what he does (Kit.act) and when it is now, for himself and others alike.

const Kit := preload("res://abilities/kit.gd")
const Body := preload("res://heroes/moda_body.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Look := preload("res://ui/look.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")

const PUFF := 7.0 # ticks between puffs of steam
const ARC := 52.0 # pixels from the crosshair, the heat under it
const FROM := 0.78 # of PI: its left end
const TO := 0.22

var player: Node

var _body := Body.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0
var _puffed := 0.0


func _ready() -> void:
	_body.player = player
	add_child(_body)
	player.shot.connect(func(_from: Vector3, _to: Vector3) -> void: _body.kick(0.4))


func set_crew(_color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_crew(player.friendly)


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
	var shown: int = player.kit.shown() if player.is_local else player.track.shown
	if not player.alive:
		shown = 0
	_body.show_act(slot, phase, maxf(0.0, (now - _since) / 60.0), dt, shown)
	_body.set_heat(Minigun.glow(player.kit) if player.is_local else Minigun.glow_shown(shown), dt)
	if _body.steaming and absf(now - _puffed) >= PUFF:
		_puffed = now
		Vfx.play("moda_steam", _body.muzzle(), {"own": player.is_local})


## The minigun's heat, a short arc under the crosshair: it fills, and drains as the steam goes.
func hud(on: Control) -> void:
	var m: PackedInt32Array = player.kit.memory
	var steaming: bool = m[Minigun.STEAM] > 0
	var full := Minigun.glow(player.kit)
	if full <= 0.0:
		return
	on.draw_set_transform(on.size / 2.0, 0.0, Vector2.ONE * on.settings.hud_size)
	var mid := Vector2.ZERO
	var color := Look.pale(Look.RED) if steaming else Ink.MODA if full >= 0.7 else Look.BONE
	on.draw_arc(mid, ARC, FROM * PI, TO * PI, 24, Color(Look.TEAL, 0.75), 11.0, true)
	on.draw_arc(mid, ARC, FROM * PI, lerpf(FROM, TO, minf(1.0, full)) * PI, 24, color, 6.0, true)
	on.draw_set_transform(Vector2.ZERO)
