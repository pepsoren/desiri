extends Node3D
## Draws Jubal and Pinto: the body, the hands and Pinto on him are mender_body.gd, Pinto alone in the world is
## mender_buddy.gd. All it knows of what they do comes from abilities/mender_state.gd and what is told, for his own
## screen and for others alike. The leap he sees from behind himself, see motion/shoulder.gd.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const State := preload("res://abilities/mender_state.gd")
const Body := preload("res://heroes/mender_body.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Eyes := preload("res://motion/eyes.gd")
const Shoulder := preload("res://motion/shoulder.gd")
const Vfx := preload("res://vfx/vfx.gd")

const BACK := 0.24 # seconds the view takes back into his eyes
const BEFORE := 0.31 # and so long before they are down it sets out, to be in them as his feet meet the ground
const KICKS := Body.SENDS - 0.13 # seconds into the ultimate, when Pinto's feet leave the hand

var player: Node

var _body := Body.new()
var _whole: Body # all of him, for his own eyes, while the view stands behind him
var _shoulder := Shoulder.new()
var _eyes := Eyes.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0
var _comes_in := false # on its way back into his eyes, whatever becomes of the leap


func _ready() -> void:
	_shoulder.back = BACK
	_shoulder.stands = Vector3(-0.95, 0.42, 2.9) # far enough off to have the two of them in the picture, over and over
	name = "ShowMender"
	_body.player = player
	add_child(_body)
	if player.is_local:
		_whole = Body.new()
		_whole.player = player
		_whole.stand_in = true
		add_child(_whole)
		_whole.figure.hide()


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local:
		player.outside = false
		Shoulder.leave(player.camera)
		_eyes.leave(player.camera)


func set_crew(_color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))
	if _whole:
		_whole.set_rim(Desiri.rim(player.friendly))


## Where a spit leaves that is seen, in the world.
func mouth() -> Vector3:
	return _seen().mouth()


## His right hand, and in his own view where the quill in it is.
func hand() -> Vector3:
	return _seen().hand()


func let_go() -> Transform3D:
	if _body.own and not player.outside:
		return _body.own.let_go()
	return Transform3D(Basis.IDENTITY, hand())


func _seen() -> Body:
	return _whole if _whole and player.outside and _whole.figure.visible else _body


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
	var bits: int = State.shown_of(player)
	var t := (now - _since) / 60.0
	for b: Body in [_body, _whole]:
		if b:
			b.away = bits & State.AWAY != 0
			b.jumped = bits & State.JUMPED != 0
	var was: bool = _whole != null and player.outside
	if _whole: # before the hands are drawn: they have to know in this very frame whether they are looked at from inside
		_step(slot, phase, bits, dt)
	var sent := _body._sent
	_body.show_act(slot, phase, t, dt)
	if player.is_local and sent < KICKS and _body._sent >= KICKS and _body._sent < 1.0:
		_kicked()
	if _whole:
		_step_out(was, slot, phase, t, dt)


## Pinto pushes off his hand, in his own view: at the very kick, before the server's Pinto is in the world.
func _kicked() -> void:
	var way := (-player.head.global_basis.z * Vector3(1, 0, 1) as Vector3).normalized()
	Vfx.play("mender_off", player.camera.global_transform * Vector3(-0.20, -0.14, -1.15), {"way": way, "own": true, "side": Desiri.rim(player.friendly), "floor": player.view.global_position.y})


func _step(slot: int, phase: int, bits: int, dt: float) -> void:
	var over := slot == Kit.ONE and phase in [Ability.Phase.WINDUP, Ability.Phase.ACTIVE] or bits & State.JUMPED != 0
	_comes_in = over and (_comes_in or player.outside and _whole.down_in() < BEFORE)
	player.outside = _shoulder.step(player, player.alive and over and not _comes_in, dt)
	_body.out = player.outside and player.camera.position.length() > 0.75


func _step_out(was: bool, slot: int, phase: int, t: float, dt: float) -> void:
	if player.outside:
		if not was:
			_whole.wake()
		_whole.show_act(slot, phase, t, dt)
		var clear := _body.out
		_whole.figure.visible = _whole.figure.visible and clear
		_body.figure.visible = _body.figure.visible and not clear
		_body.pinto.visible = _body.pinto.visible and not clear
		_body.pinto.transform = player.camera.transform * _body.pinto.transform
		_body.own.quill.transform = player.camera.transform * _body.own.quill.transform
		_body.figure.transform = player.camera.transform * (_body.figure.hands.base as Transform3D)
		return
	if was:
		_whole.figure.hide()
		_body.figure.transform = _body.figure.hands.base
	var goal := 0.0
	if slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP:
		goal = -3.0
	_eyes.step(player.camera, goal, 6.0, dt)
