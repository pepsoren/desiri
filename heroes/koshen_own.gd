extends RefCounted
## What Koshen's claws do in his own view: they rake, each in its turn, dig a rock out and sling it, take the warning
## sign off his back and lean on it, tear at the ground and bring it down. heroes/koshen_body.gd says what he does and
## draws the sign and the rock where this file has them. Places in metres from the eyes (right, up, back).

const Kit := preload("res://abilities/kit.gd")
const Arms := preload("res://motion/arms.gd")
const Acting := preload("res://motion/acting.gd")

# Fingers, in degrees more than the model has them (see motion/arms.gd). Three claws and a thumb; the fourth finger's
# numbers move nothing.
const LOOSE := [4, 12, 7, 16, 10, 20, 10, 20, 4, 0, 4, -8]
const RAKE := [-16, 12, -14, 14, -12, 16, -12, 16, 14, -14, -8, -4] # spread, and hooked at the ends
const DRAWN := [14, 34, 17, 38, 20, 42, 20, 42, 3, 8, 6, -20]
const HOOKED := [2, 22, 4, 24, 6, 26, 6, 26, 9, -4, 0, -12]
const ROUND := [2, 14, 2, 14, 4, 16, 4, 16, 10, 6, -10, 0] # about the rock
const LETGO := [-16, 0, -14, 0, -12, 0, -12, 0, 14, -14, -10, 6]
const OVER := [10, 26, 11, 28, 12, 30, 12, 30, 8, 6, 8, -16] # over the edge of the sign
const FELT := [-6, 8, -6, 8, -6, 8, -6, 8, 14, -10, -8, 0] # flat and wide: he feels the ground with it

# For the right hand: [wrist, knuckles, thumb's side, fingers, elbow out]. The left one's are the same the other way round.
const REST := [Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6]
const UNDER := [Vector3(0.34, -0.86, -0.36), Vector3(-0.06, 0.5, -0.86), Vector3(-0.98, 0, 0), DRAWN, 0.3] # where they come from out of a hole
const FEELS := [Vector3(0.38, -0.44, -0.50), Vector3(-0.56, -0.06, -0.82), Vector3(-0.80, 0.05, 0.58), FELT, 0.7]

# Up beside his head and across, low under the middle of the picture, out under it and up again
const CLAW := [[0.06, 0.46, 0.84], 0.36, [
	[0.0, Vector3(0.45, -0.30, -0.41), Vector3(-0.45, 0.36, -0.82), Vector3(-0.86, 0.10, 0.50), LOOSE, 0.6],
	[0.07, Vector3(0.47, -0.17, -0.40), Vector3(-0.06, 0.80, -0.58), Vector3(-0.96, 0.02, 0.26), RAKE, 0.8],
	[0.115, Vector3(0.48, -0.12, -0.42), Vector3(-0.02, 0.84, -0.54), Vector3(-0.96, 0.06, 0.22), RAKE, 0.9],
	[0.165, Vector3(0.32, -0.17, -0.55), Vector3(-0.22, 0.34, -0.91), Vector3(-0.60, 0.72, 0.34), RAKE, 0.9],
	[0.215, Vector3(0.10, -0.31, -0.58), Vector3(-0.58, 0.00, -0.80), Vector3(-0.30, 0.92, 0.26), RAKE, 0.8],
	[0.275, Vector3(-0.05, -0.45, -0.50), Vector3(-0.78, -0.26, -0.56), Vector3(-0.30, 0.94, 0.10), DRAWN, 0.7],
	[0.37, Vector3(-0.03, -0.60, -0.42), Vector3(-0.70, -0.34, -0.62), Vector3(-0.50, 0.84, 0.20), DRAWN, 0.6],
	[0.54, Vector3(0.20, -0.57, -0.38), Vector3(-0.62, -0.04, -0.78), Vector3(-0.70, 0.46, 0.54), LOOSE, 0.6],
	[0.84, Vector3(0.42, -0.35, -0.42), Vector3(-0.60, 0.18, -0.77), Vector3(-0.76, 0.14, 0.63), LOOSE, 0.6]]]
# and the other one goes back for its own turn
const DRAWS_BACK := [[0.10, 0.34, 0.74], 0.24, [
	[0.0, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6],
	[0.20, Vector3(0.48, -0.35, -0.34), Vector3(-0.44, 0.34, -0.83), Vector3(-0.88, 0.06, 0.48), DRAWN, 0.7],
	[0.36, Vector3(0.48, -0.34, -0.34), Vector3(-0.44, 0.34, -0.83), Vector3(-0.88, 0.06, 0.48), DRAWN, 0.7],
	[0.74, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6]]]
# Down into the ground, round, up beside his head with the rock in it, and slung
const SLING := [[0.075, 0.66, 1.10], 0.50, [
	[0.0, Vector3(0.42, -0.38, -0.44), Vector3(-0.50, -0.20, -0.84), Vector3(-0.80, 0.10, 0.60), RAKE, 0.6],
	[0.092, Vector3(0.39, -0.66, -0.42), Vector3(-0.30, -0.46, -0.84), Vector3(-0.80, 0.56, -0.02), RAKE, 0.5],
	[0.135, Vector3(0.39, -0.65, -0.38), Vector3(-0.16, 0.10, -0.98), Vector3(-0.20, 0.96, 0.10), ROUND, 0.5],
	[0.20, Vector3(0.44, -0.32, -0.34), Vector3(-0.10, 0.50, -0.86), Vector3(0.10, 0.86, 0.50), ROUND, 0.8],
	[0.255, Vector3(0.47, -0.17, -0.31), Vector3(0.02, 0.66, -0.75), Vector3(-0.10, 0.75, 0.65), ROUND, 0.9],
	[0.305, Vector3(0.36, -0.15, -0.45), Vector3(-0.10, 0.44, -0.89), Vector3(-0.30, 0.86, 0.40), LETGO, 0.9],
	[0.355, Vector3(0.14, -0.23, -0.59), Vector3(-0.48, 0.08, -0.87), Vector3(-0.40, 0.88, 0.26), LETGO, 0.8],
	[0.43, Vector3(-0.03, -0.42, -0.54), Vector3(-0.74, -0.26, -0.62), Vector3(-0.36, 0.92, 0.14), LETGO, 0.7],
	[0.54, Vector3(0.00, -0.59, -0.44), Vector3(-0.70, -0.30, -0.65), Vector3(-0.54, 0.80, 0.20), LOOSE, 0.6],
	[0.74, Vector3(0.22, -0.55, -0.40), Vector3(-0.62, -0.04, -0.78), Vector3(-0.70, 0.44, 0.54), LOOSE, 0.6],
	[1.10, Vector3(0.42, -0.35, -0.42), Vector3(-0.60, 0.18, -0.77), Vector3(-0.76, 0.14, 0.63), LOOSE, 0.6]]]
const AIMS := [[0.12, 0.40, 0.97], 0.40, [ # the other one points where it is to go, and is pulled in for it
	[0.0, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6],
	[0.23, Vector3(0.38, -0.27, -0.54), Vector3(-0.40, 0.30, -0.87), Vector3(-0.86, 0.16, 0.48), FELT, 0.7],
	[0.38, Vector3(0.49, -0.40, -0.34), Vector3(-0.48, 0.16, -0.86), Vector3(-0.84, 0.12, 0.50), DRAWN, 0.7],
	[0.97, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6]]]
# Over his shoulder for the sign, and down with it: from there on the hand is where the sign is, see _leans
const FETCH := [[0.10, 9.0, 9.5], 0.52, [
	[0.0, Vector3(0.45, -0.30, -0.41), Vector3(-0.44, 0.40, -0.80), Vector3(-0.86, 0.06, 0.50), LOOSE, 0.6],
	[0.10, Vector3(0.50, -0.02, -0.29), Vector3(-0.04, 0.92, -0.40), Vector3(-0.97, 0.04, 0.20), RAKE, 0.8],
	[0.165, Vector3(0.50, 0.055, -0.195), Vector3(0.04, 0.97, 0.10), Vector3(-0.98, 0.04, 0.10), DRAWN, 0.9],
	[0.205, Vector3(0.50, 0.045, -0.27), Vector3(0.03, 0.95, -0.24), Vector3(-0.98, 0.04, 0.10), DRAWN, 0.9],
	[0.29, Vector3(0.49, -0.02, -0.50), Vector3(-0.04, 0.54, -0.84), Vector3(-0.97, 0.06, 0.12), DRAWN, 0.8],
	[0.40, Vector3(0.48, -0.17, -0.76), Vector3(-0.10, -0.06, -0.99), Vector3(-0.97, 0.06, 0.12), OVER, 0.7]]]
# and back with it
const STOW := [[0.10, 0.62, 0.98], 0.50, [
	[0.0, Vector3(0.48, -0.17, -0.70), Vector3(-0.10, -0.06, -0.99), Vector3(-0.97, 0.06, 0.12), OVER, 0.7],
	[0.10, Vector3(0.48, -0.19, -0.68), Vector3(-0.08, -0.10, -0.99), Vector3(-0.98, 0.04, 0.10), DRAWN, 0.7],
	[0.27, Vector3(0.50, 0.02, -0.38), Vector3(0.02, 0.62, -0.78), Vector3(-0.98, 0.04, 0.10), DRAWN, 0.9],
	[0.40, Vector3(0.50, 0.14, -0.10), Vector3(0.04, 0.96, 0.10), Vector3(-0.98, 0.04, 0.10), DRAWN, 1.0],
	[0.52, Vector3(0.52, 0.08, -0.12), Vector3(0.10, 0.90, -0.30), Vector3(-0.97, 0.06, 0.10), LOOSE, 0.9],
	[0.96, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6]]]
# Gathers, up over his head, down with all of him; what they do in the ground is in _holds_on; and up with it torn open
const CAVE := [[0.10, 2.40, 2.94], 2.30, [
	[0.0, Vector3(0.43, -0.35, -0.42), Vector3(-0.58, 0.06, -0.81), Vector3(-0.78, 0.12, 0.60), LOOSE, 0.6],
	[0.16, Vector3(0.40, -0.48, -0.42), Vector3(-0.50, -0.08, -0.86), Vector3(-0.84, 0.10, 0.52), DRAWN, 0.6],
	[0.40, Vector3(0.40, -0.03, -0.42), Vector3(-0.22, 0.86, -0.46), Vector3(-0.95, -0.10, 0.28), RAKE, 0.8],
	[0.49, Vector3(0.40, 0.00, -0.39), Vector3(-0.20, 0.92, -0.34), Vector3(-0.96, -0.12, 0.26), RAKE, 0.8],
	[0.57, Vector3(0.36, -0.13, -0.49), Vector3(-0.32, 0.52, -0.79), Vector3(-0.90, 0.06, 0.42), RAKE, 0.8],
	[0.665, Vector3(0.31, -0.39, -0.59), Vector3(-0.54, -0.20, -0.81), Vector3(-0.82, 0.08, 0.54), RAKE, 0.8],
	[0.73, Vector3(0.305, -0.415, -0.585), Vector3(-0.55, -0.14, -0.82), Vector3(-0.82, 0.08, 0.54), RAKE, 0.8],
	[0.89, Vector3(0.315, -0.350, -0.57), Vector3(-0.60, -0.08, -0.79), Vector3(-0.82, 0.08, 0.54), HOOKED, 0.8],
	[1.30, Vector3(0.335, -0.355, -0.56), Vector3(-0.58, -0.09, -0.81), Vector3(-0.84, 0.08, 0.52), HOOKED, 0.8],
	[1.76, Vector3(0.360, -0.360, -0.54), Vector3(-0.55, -0.10, -0.83), Vector3(-0.86, 0.08, 0.50), HOOKED, 0.8],
	[1.93, Vector3(0.30, -0.455, -0.51), Vector3(-0.56, -0.12, -0.82), Vector3(-0.84, 0.08, 0.52), DRAWN, 0.8],
	[2.04, Vector3(0.43, -0.18, -0.54), Vector3(-0.10, 0.40, -0.91), Vector3(-0.90, 0.36, 0.26), RAKE, 0.9],
	[2.15, Vector3(0.53, -0.05, -0.46), Vector3(0.10, 0.74, -0.66), Vector3(-0.90, 0.40, 0.16), RAKE, 0.9],
	[2.32, Vector3(0.54, -0.09, -0.44), Vector3(0.02, 0.66, -0.75), Vector3(-0.92, 0.34, 0.20), LOOSE, 0.8],
	[2.62, Vector3(0.48, -0.33, -0.41), Vector3(-0.44, 0.22, -0.87), Vector3(-0.86, 0.18, 0.48), LOOSE, 0.6],
	[2.94, Vector3(0.43, -0.33, -0.42), Vector3(-0.60, 0.20, -0.77), Vector3(-0.76, 0.12, 0.63), LOOSE, 0.6]]]

const STANDING := 0.38 # seconds into listening the sign is in the ground
const TAKEN := 0.165 # and he has it in his hand
const PALM := Vector2(0.155, 0.085) # from the wrist: along the hand and out of the palm, where he leans on a thing
const HOLDS := Vector2(0.150, 0.150) # and the middle of a rock he holds
const PICKED := 0.115 # seconds into the throw the rock is in his hand
const THROWN := 0.30

var arms: Arms
var acting: Acting
var sign := Transform3D() ## The top of the sign, from the eyes, while he carries it.
var carries := 0.0 ## 1: the sign goes where his hand goes, 0: it stands.
var rock := Transform3D() ## The rock in his left hand, from the eyes.

var _player: Node
var _clock := 0.0
var _alive := false
var _under := false
var _stow := -1.0 # seconds since he stopped listening
var _was := -1
var _struck := {}


static func _both(right: Variant, left: Variant) -> Array:
	return [right, null if left == null else [left[0], left[1], left[2].map(func(k: Array) -> Array: return [k[0]] + Acting.mirrored(k.slice(1)))]]


func _init(figure: Node3D, player: Node) -> void:
	_player = player
	arms = Arms.new(figure, "koshen")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -1.52, 0.02))
	arms.stands = Vector3(0.37, -0.50, 0.03)
	arms.soften = 0.045
	arms.pump = 0.034
	acting = Acting.new(arms, {
		"right": _both(CLAW, DRAWS_BACK), "left": _both(DRAWS_BACK, CLAW), Kit.ALT: _both(AIMS, SLING),
		Kit.ONE: _both(FETCH, null), "stow": _both(STOW, null), Kit.ULTIMATE: _both(CAVE, CAVE)})
	for i in 2:
		arms.middle[i] = _of(i, REST)[0]


func _of(i: int, how: Array) -> Array:
	return acting.pose(i, how if i == 0 else Acting.mirrored(how))


## `slot`: what he does, `into`: seconds into it, -1 for nothing. `left`: this blow is the left claw's. `winding`: before
## the ability itself. `top`: the sign's upper end from the eyes, where it stands. `under`: he is in a hole.
func show(slot: int, into: float, left: bool, winding: bool, top: Vector3, under: bool, dt: float) -> void:
	_clock += dt
	if not _alive:
		_alive = true
		_stow = -1.0
		acting.forget()
	var move: Variant = null if into < 0.0 else ("left" if left else "right") if slot == Kit.WEAPON else slot
	if _was == Kit.ONE and slot != Kit.ONE or _was == Kit.ONE and into < 0.0:
		_stow = 0.0
	elif _stow >= 0.0:
		_stow += dt
	_was = slot if into >= 0.0 else -1
	if _stow >= 0.0 and (_stow > 0.98 or move != null or under):
		_stow = -1.0
	var digs := slot == Kit.TWO and into >= 0.0 and winding
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var held := _breathes(i)
		var doing: Variant = "rest"
		var at := 0.0
		if under:
			held = _of(i, UNDER)
			doing = "under"
		elif digs:
			held = _digs(i, held, into)
			doing = slot
			at = into
		elif move != null and (acting.has(move, i) or slot == Kit.ONE):
			doing = move
			at = into
			held = acting.in_move(move, i, into, held) if acting.has(move, i) else held
			if slot == Kit.ONE:
				held = _leans(held, into, top) if i == 0 else _feels(held, into)
			elif slot == Kit.ULTIMATE:
				held = _holds_on(i, held, into)
		elif _stow >= 0.0 and i == 0:
			doing = "stow"
			at = _stow
			held = acting.in_move("stow", 0, _stow, held)
		arms.quick[i] = minf(arms.quick[i], haste + dt * 16.0)
		acting.go(i, held, doing, at, dt, 0.34 if _under else 0.42)
	_under = under
	_strikes(slot, into, left)
	arms.step(_player, dt)
	carries = 1.0 - smoothstep(STANDING - 0.07, STANDING, into) if slot == Kit.ONE and into >= TAKEN else smoothstep(0.08, 0.16, _stow) if _stow >= 0.0 else 0.0
	var tilt := smoothstep(0.19, STANDING, into) if slot == Kit.ONE and into >= 0.0 else 1.0 - smoothstep(0.12, 0.40, _stow)
	sign = Transform3D(Basis.from_euler(Vector3(lerpf(1.25, 0.0, tilt), 0.0, lerpf(-0.10, 0.0, tilt))), _on_hand(0, PALM))
	var hand := _hand(1)
	rock = Transform3D(hand.basis, _on_hand(1, HOLDS))


## What a blow does to all of him, once.
func _strikes(slot: int, into: float, left: bool) -> void:
	var side := -1.0 if left else 1.0
	for blow: Array in [[Kit.WEAPON, 0.19, Vector3(-0.10 * side, -0.16, -0.10), Vector3(-0.2, 0.5 * side, 0.5 * side)],
			[Kit.ALT, 0.31, Vector3(0.10, -0.18, -0.16), Vector3(-0.4, -0.5, -0.4)],
			[Kit.ONE, STANDING, Vector3(0.05, -0.42, 0.05), Vector3(-0.6, 0.0, -0.3)],
			[Kit.ULTIMATE, 0.665, Vector3(0, -0.72, 0.10), Vector3(-1.2, 0, 0)],
			[Kit.ULTIMATE, 2.03, Vector3(0, 0.50, 0.12), Vector3(1.0, 0, 0)]]:
		var now: bool = slot == blow[0] and into >= blow[1]
		var key := str(blow[0], blow[1])
		if now and not _struck.get(key, true):
			arms.kick(blow[2], blow[3])
		_struck[key] = now


## A mole's hands are never quite still: a claw feels about now and then, one and then the other.
func _breathes(i: int) -> Array:
	var held := _of(i, REST)
	var ph := _clock * 1.35 + i * 2.1
	held[0] += Vector3(0.004 * sin(ph * 0.61), 0.007 * sin(ph), 0.004 * sin(ph * 0.83 + 1.0))
	var feels := smoothstep(0.55, 1.0, sin(_clock * 0.71 + i * PI)) * (1.0 - arms.going)
	var bent: Array = held[2].duplicate()
	for f in 3:
		bent[f * 2] += feels * 11.0 * sin(_clock * 7.0 - f * 1.1)
		bent[f * 2 + 1] += feels * 8.0 * sin(_clock * 7.0 - f * 1.1 - 0.5)
	held[2] = bent
	held[0] += Vector3(0, 0.010, -0.014) * feels
	return held


static func _palm_of(k: Vector3, t: Vector3, i: int) -> Vector3:
	return (t.cross(k) if i == 0 else k.cross(t)).normalized()


## His hand on the sign: it stands where it stands, so the hand turns about it as he leans on it and lets off again.
func _leans(held: Array, into: float, top: Vector3) -> Array:
	var on := smoothstep(0.23, STANDING + 0.05, into)
	if on <= 0.0:
		return held
	var set_down := smoothstep(STANDING, STANDING + 0.5, into)
	var lean := (0.5 + 0.5 * sin((into - 0.3) * 1.9 - 1.2)) * set_down
	var k := Vector3(-0.10, -0.06 - 0.17 * lean, -1.0).normalized()
	var t := Vector3(-0.98, 0.05 + 0.05 * sin(into * 1.3), 0.10)
	var spot := top + (Vector3(0, 0.030 - 0.012 * lean, 0) if into > STANDING else Vector3.ZERO)
	var wrist := spot - k * PALM.x - _palm_of(k, t, 0) * PALM.y
	var far := wrist - arms.stands
	wrist = arms.stands + far.limit_length(0.74) # no further than he reaches, wherever he looks
	var bent: Array = OVER.duplicate()
	for f in 3:
		var taps := maxf(0.0, sin(into * 2.4 - f * 0.45)) ** 6 * 12.0 * set_down
		bent[f * 2] -= taps
		bent[f * 2 + 1] += 6.0 * lean
	var there := acting.pose(0, [wrist, k, t, bent, 0.7])
	return Acting.between(held, there, on)


## The other one flat over the ground: every tremble goes into it.
func _feels(held: Array, into: float) -> Array:
	var on := smoothstep(0.05, 0.45, into)
	var there := _of(1, FEELS)
	var ph := into * 1.7
	there[0] += Vector3(0.030 * sin(ph), 0.016 * sin(ph * 1.3 + 0.6), 0.030 * cos(ph * 0.9))
	var bent: Array = there[2].duplicate()
	for f in 3:
		var feels := sin(into * 5.2 - f * 0.9) * (0.5 + 0.5 * sin(into * 1.1))
		bent[f * 2] += 7.0 * feels
		bent[f * 2 + 1] += 6.0 * feels
	there[2] = bent
	return Acting.between(held, there, on)


## Both claws tear at the ground in turn, faster and faster.
func _digs(i: int, held: Array, into: float) -> Array:
	var a := into * (12.0 + 5.0 * into) + PI * i - 0.6
	var wide := 1.0 - 0.62 * smoothstep(0.62, 0.9, into) # shorter and shorter, the hole swallows him
	var up := sin(a) * wide
	var out := cos(a) * wide
	var side := 1.0 - 2.0 * i
	var wrist := Vector3(side * (0.32 + 0.03 * up), -0.36 + 0.125 * up, -0.50 - 0.11 * out)
	var k := Vector3(-side * 0.55, 0.08 + 0.42 * sin(a + 0.5), -0.85).normalized()
	var t := Vector3(-side * 0.84, 0.10, 0.54)
	var hooks := 0.5 - 0.5 * up
	var bent := Acting.mix(RAKE, DRAWN, hooks)
	arms.quick[i] = maxf(arms.quick[i], smoothstep(0.0, 0.14, into))
	return Acting.between(held, acting.pose(i, [wrist, k, t, bent, 0.7]), smoothstep(0.0, 0.17, into))


## Claws in the ground he works them deeper, one and the other, harder and harder, until it goes.
func _holds_on(i: int, held: Array, into: float) -> Array:
	var on := smoothstep(0.70, 0.90, into) * (1.0 - smoothstep(1.80, 1.94, into))
	if on <= 0.0:
		return held
	var hard := (into - 0.66) / 1.2
	var side := 1.0 - 2.0 * i
	var a := (into - 0.66) * (6.5 + 3.0 * hard) + PI * i
	var press := sin(a)
	var out := held.duplicate()
	out[0] = held[0] + (Vector3(0.012 * side * cos(a), 0.026 * press, 0.026 * cos(a)) * (0.7 + 0.5 * hard)
		+ Vector3(sin(_clock * 59.0 + i), sin(_clock * 71.0 + i * 2.0), sin(_clock * 47.0)) * (0.0012 + 0.0040 * hard)) * on
	out[1] = (Quaternion(Vector3.RIGHT, 0.10 * press * on) * (held[1] as Quaternion)).normalized()
	var bent: Array = held[2].duplicate()
	for f in 3:
		bent[f * 2] += (10.0 * sin(a - 0.6 - f * 0.35)) * on
		bent[f * 2 + 1] += (9.0 * sin(a - 0.9 - f * 0.35)) * on
	out[2] = bent
	return out


func _hand(i: int) -> Transform3D:
	var hand: int = arms._hands[i]
	return arms.base * Transform3D(Basis(arms.rig.bent[hand]), arms.rig.at[hand])


## A place by hand `i` as it is now, from the eyes: so far along it and so far out of its palm.
func _on_hand(i: int, off: Vector2) -> Vector3:
	var palm := arms.rig.palm(i)
	return _hand(i) * (palm.x * off.x + palm.y * off.y)


## Whether the sign is off his back.
func shows_sign(slot: int, into: float) -> bool:
	return slot == Kit.ONE and into >= TAKEN or _stow >= 0.0 and _stow < 0.42


## Whether the rock is in his hand.
static func holds_rock(into: float) -> bool:
	return into >= PICKED and into < THROWN


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	arms.step(_player, dt, dying)
