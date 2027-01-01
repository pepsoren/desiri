extends Node3D
## Draws Sunday: the modelled body with the bell on their back, and the clapper they swing on its chain.
## In their own view: their right arm, the chain and the clapper.
## show_act() is told what the player does (Kit.act) and when it is now, for themselves and for others alike.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/sunday_body.gd")
const Bell := preload("res://desiri_look/bell.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Show := preload("res://vfx/show_sunday.gd")
const TOSS := 0.42 # seconds the bell is seen leaving their back

var player: Node

var _own := false
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0 # when this was last drawn
var _was_home := true
var _body := Body.new() # they, their bell and their clapper
var _tossed: Node3D
var _toss := 1.0
var _show := Show.new() # the ring, the toll and the stroke of the clapper


func _ready() -> void:
	_own = player.is_local
	_body.player = player
	add_child(_body)
	_show.player = player
	add_child(_show)


func set_crew(color: Color) -> void:
	if not is_node_ready():
		await ready
	var rim := Desiri.rim(player.friendly)
	_body.set_rim(rim)
	_show.set_side(color)


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot != _slot or phase != _phase:
		_slot = slot
		_phase = phase
		_since = now
	var t := (now - _since) / 60.0
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	_light_up(act, t)
	_draw_bell(now, dt)
	_body.show_act(slot, phase, t, dt)
	_show.iron = _body.iron()
	_show.follow(slot, phase, t, act, dt)


## Off their back from the throw until it returns: up and away over their head as it goes.
func _draw_bell(now: float, dt: float) -> void:
	var home: bool = Session.things.of(player.slot, Kit.TWO, int(now)) == null
	if _was_home and not home:
		_toss = 0.0
		Vfx.play("bell_throw", global_position + Vector3(0, 1.4, 0), {"side": _show.side, "way": -global_basis.z})
		if _tossed == null:
			_tossed = Bell.make(self, 0.4, 0.86, Desiri.rim(player.friendly), player)
	_was_home = home
	_body.bell_home = home
	_toss = minf(1.0, _toss + dt / TOSS)
	if _tossed:
		_tossed.visible = _toss < 1.0
		var from := Vector3(0, 1.1, 0.6) if not _own else Vector3(0.1, 1.9, -0.4)
		_tossed.position = from + Vector3(0, 11.0 * _toss, -3.0 * _toss)
		_tossed.rotation = Vector3(-2.2 * _toss, 0, 0.3 * _toss)
		_tossed.scale = Vector3.ONE * lerpf(1.0, 2.2, _toss)


# ---- what the abilities show

## Their bell shines with what they do. How it swings: sunday_body.gd. The rest is vfx/show_sunday.gd.
func _light_up(act: int, t: float) -> void:
	var up := act & Kit.ACT_SHIELD != 0
	var rising := _slot == Kit.ONE and _phase == Ability.Phase.WINDUP
	_body.figure.set_glow(3.0 if up else (1.0 + 2.0 * t if rising else 1.0))
	if _slot == Kit.ULTIMATE and _phase == Ability.Phase.WINDUP:
		_body.figure.set_glow(1.2 + 3.0 * clampf(t / 1.5, 0, 1))
