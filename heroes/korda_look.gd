extends Node3D
## Draws Korda: the body in korda_body.gd and what their hands and reels give off. show_act() is told what
## they do and when it is now, for their own screen and for others alike; which side of the tape plays comes
## with it (Kit.shown). What they put in the world and leave on people is drawn by abilities/korda_view.gd,
## and what only this screen shows by abilities/korda_world.gd.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/korda_body.gd")
const State := preload("res://abilities/korda_state.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Eyes := preload("res://motion/eyes.gd")
const Ink := preload("res://vfx/ink.gd")

var player: Node

var _body := Body.new()
var _side := Color.WHITE
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0
var _bits := -1 # none seen yet
var _eyes := Eyes.new()
var _wound := 0.0 # ticks since the last turn of the rewinding


func _ready() -> void:
	name = "ShowKorda"
	_body.player = player
	add_child(_body)
	set_crew(_side)


func set_crew(color: Color) -> void:
	_side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var own: bool = player.is_local
	var alive: bool = player.alive if own else player.track.alive
	var bits: int = (player.kit.shown() if own else player.track.shown) if alive else 0
	var gone := act & Kit.ACT_WHAT == Kit.ACT_GONE or act & Kit.ACT_WHAT == Kit.ACT_UNDER
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	var was_slot := _slot
	var was_phase := _phase
	var began := slot != _slot or phase != _phase
	if began:
		_slot = slot
		_phase = phase
		_since = now
	_sides(bits, alive and not gone, own, slot)
	_body.show_act(-1 if gone else slot, 0 if gone else phase, maxf(0.0, (now - _since) / 60.0), dt)
	if gone and not own:
		_body.figure.visible = false
	if alive and not gone:
		if began:
			_starts(slot, phase, was_slot, was_phase, own)
		_tape(bits, now, dt, own)
		if not own and bits & State.SHOWN_FAR and _body.figure.is_visible_in_tree():
			_tails(now)
	if own:
		if alive and not gone:
			_see(slot, phase, maxf(0.0, (now - _since) / 60.0), began, was_phase, dt)
		else:
			_eyes.leave(player.camera)
	_bits = bits if alive else -1


func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_local and is_instance_valid(player.camera):
		_eyes.leave(player.camera)


## Their own eyes go along with the arms: over with a Lash, round with a Flip, drawn in as something is drawn or wound
## up and let go with it. Never off what they aim at (motion/eyes.gd).
func _see(slot: int, phase: int, into: float, began: bool, was_phase: int, dt: float) -> void:
	var goal := 0.0
	var rate := 6.0
	var lean := 0.0
	var winding := phase == Ability.Phase.WINDUP
	var hits := began and was_phase == Ability.Phase.WINDUP and not winding
	match slot:
		Kit.WEAPON:
			if _body.far and winding and began:
				_eyes.knock(-0.22 if _body.own.lash == "lash_back" else 0.22)
			elif _body.far and hits:
				_eyes.knock(0.75 if _body.own.lash == "lash_back" else -0.75)
		Kit.ALT:
			if winding:
				lean = 0.014 * smoothstep(0.0, 0.17, into) * (1.0 if _body.far else -1.0)
			elif hits:
				_eyes.knock(1.0 if _body.far else -1.0)
			goal = 2.5 if not winding and into < 0.10 else 0.0
			rate = 24.0 if goal else 7.0
		Kit.ONE:
			if hits:
				_eyes.knock(0.30)
		Kit.TWO:
			goal = -2.5 if winding else 3.5 if into < 0.09 else 0.0
			rate = 9.0 if winding else 32.0 if goal else 7.0
			if hits:
				_eyes.knock(-0.45)
		Kit.ULTIMATE:
			goal = -5.0 * smoothstep(0.0, 1.45, into) if winding else 8.0 if into < 0.12 else 0.0
			rate = 10.0 if winding else 34.0 if goal else 4.0
			if hits:
				_eyes.knock(1.2)
	_eyes.lean = lerpf(_eyes.lean, lean, 1.0 - exp(-20.0 * dt))
	if absf(_eyes.lean) < 0.0002 and lean == 0.0:
		_eyes.lean = 0.0
	_eyes.step(player.camera, goal, rate, dt)


## The other side plays: the change of body goes on inside a short whirl of tape. A Flip shoves or guards;
## the last reel only turns them over.
func _sides(bits: int, seen: bool, own: bool, slot: int) -> void:
	var far := bits & State.SHOWN_FAR != 0
	var changed := _bits >= 0 and far != (_bits & State.SHOWN_FAR != 0)
	if not seen: # dead or gone: the body stays as it was, and comes back on the first side
		if _bits < 0 and not far:
			_body.turn_to(false)
		return
	_body.turn_to(far)
	if not changed:
		return
	var feet: Vector3 = player.view.global_position
	var more := {"side": _side, "own": own}
	if own:
		more.hands = [_body.tip(0), _body.tip(1)]
	Vfx.play("korda_flip_far" if far and slot == Kit.ALT else "korda_flip_first", feet, more)


## Effects as an ability begins, or as what is thrown leaves.
func _starts(slot: int, phase: int, was_slot: int, was_phase: int, own: bool) -> void:
	var more := {"side": _side, "own": own}
	var winding := phase == Ability.Phase.WINDUP
	if winding and slot == Kit.WEAPON:
		Vfx.play("korda_lash_wind", _body.tip(0), more)
	elif winding and slot == Kit.ALT:
		Vfx.play("korda_flip_wind", _body.reels(), more)
	elif winding and slot == Kit.TWO:
		Vfx.play("korda_playback_wind", _body.tip(0), more)
	elif winding and slot == Kit.ULTIMATE:
		Vfx.play("korda_reel_wind", player.view.global_position, more)
	if was_slot == Kit.ONE and was_phase == Ability.Phase.WINDUP and slot == Kit.ONE:
		Vfx.play("korda_loop_throw", _body.tip(0), more)


## The far side from a long way off: two loose ends of tape stream out wide from the reels.
func _tails(now: float) -> void:
	if not is_instance_valid(Vfx.stage):
		return
	var turn: Basis = _body.figure.global_basis.orthonormalized()
	var root := _body.reels()
	for hand: float in [-1.0, 1.0]:
		var from := root + turn * Vector3(hand * 0.16, 0.1, 0.05)
		for i in 14:
			var f := (i + 1) / 14.0
			var sway := sin(now * 0.07 - f * 5.0 + hand * 1.6) * 0.16 * f
			var to := root + turn * Vector3(hand * (0.16 + 0.85 * f), 0.1 + 0.5 * sin(f * 2.6) - 0.35 * f * f + sway, 0.05 + 0.40 * f)
			Vfx.stage.cord(from, to, Vector2(0.11, 0.09) * (1.15 - f), Ink.KORDA, 0.35)
			from = to


## The tape winding back in their hand.
func _tape(bits: int, _now: float, dt: float, own: bool) -> void:
	var winding := bits & State.SHOWN_WINDING != 0
	var was := _bits >= 0 and _bits & State.SHOWN_WINDING != 0
	_body.winding = winding
	if winding:
		_wound -= dt * 60.0
		if not was or _wound <= 0.0:
			_wound = 15.0
			Vfx.play("korda_rewind", _body.tip(0), {"own": own})
	elif was:
		Vfx.play("korda_rewound", _body.tip(0), {"own": own})
