extends RefCounted
## What Sunday's own hands do: the right one carries the iron on its chain, swings it, throws it up over the shoulder
## at the bell and drives it round over their head; the left one keeps the balance and sends out what the bell says.
## heroes/sunday_body.gd says what they do and has the chain and the iron. Places in metres from the eyes (right, up, back).

const Kit := preload("res://abilities/kit.gd")
const Arms := preload("res://motion/arms.gd")
const Acting := preload("res://motion/acting.gd")

# Fingers, in degrees more than the model has them (see motion/arms.gd)
const FIST := [52, 76, 55, 79, 58, 82, 62, 84, -2, 14, 52, -44] # about a chain
const TIGHT := [55, 80, 58, 83, 61, 86, 66, 88, -3, 17, 52, -50]
const LOOSE := [10, 22, 16, 28, 22, 34, 28, 38, 3, 2, 8, -14]
const WIDE := [-12, 4, -8, 5, -4, 7, 0, 10, 12, -14, 10, 6]
const PUSHES := [-16, 10, -14, 10, -12, 11, -10, 14, 9, -10, 4, -4] # flat against something big
const CUPS := [16, 30, 18, 32, 20, 34, 24, 36, 5, 0, -6, -10] # under the rim of the bell

# [wrist, knuckles, thumb's side, fingers, elbow out]
const REST := [
	[Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35],
	[Vector3(-0.400, -0.760, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.35]]

# Up and back past the shoulder, over and through low under the middle, on round to the left, and home elbow first
const SWING := [[0.05, 0.66, 1.04], 0.42, [
	[0.0, Vector3(0.360, -0.220, -0.560), Vector3(-0.50, 0.34, -0.79), Vector3(-0.40, 0.84, 0.36), FIST, 0.4],
	[0.07, Vector3(0.455, -0.110, -0.450), Vector3(-0.06, 0.78, -0.62), Vector3(-0.40, 0.55, 0.73), TIGHT, 0.7],
	[0.12, Vector3(0.475, -0.070, -0.425), Vector3(0.10, 0.88, -0.46), Vector3(-0.30, 0.52, 0.80), TIGHT, 0.8],
	[0.18, Vector3(0.360, -0.120, -0.560), Vector3(-0.18, 0.56, -0.81), Vector3(-0.44, 0.74, 0.50), TIGHT, 0.8],
	[0.235, Vector3(0.130, -0.275, -0.665), Vector3(-0.62, 0.12, -0.78), Vector3(-0.30, 0.92, 0.24), TIGHT, 0.7],
	[0.30, Vector3(-0.060, -0.300, -0.640), Vector3(-0.86, -0.02, -0.50), Vector3(-0.20, 0.96, 0.18), TIGHT, 0.7],
	[0.39, Vector3(-0.125, -0.325, -0.580), Vector3(-0.92, 0.00, -0.38), Vector3(-0.22, 0.90, 0.36), TIGHT, 0.7],
	[0.56, Vector3(0.010, -0.340, -0.550), Vector3(-0.78, 0.16, -0.60), Vector3(-0.36, 0.82, 0.44), FIST, 0.7],
	[0.78, Vector3(0.225, -0.285, -0.550), Vector3(-0.62, 0.24, -0.75), Vector3(-0.38, 0.86, 0.36), FIST, 0.5],
	[1.04, Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35]]]
# the other arm goes out ahead of it, and is pulled in as the iron comes round
const WEIGHS := [[0.07, 0.40, 0.72], 0.34, [
	[0.0, Vector3(-0.400, -0.660, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.4],
	[0.13, Vector3(-0.370, -0.350, -0.560), Vector3(0.22, 0.30, -0.93), Vector3(0.80, 0.56, 0.20), WIDE, 0.6],
	[0.19, Vector3(-0.400, -0.350, -0.530), Vector3(0.16, 0.28, -0.94), Vector3(0.80, 0.56, 0.20), WIDE, 0.7],
	[0.31, Vector3(-0.480, -0.520, -0.330), Vector3(0.10, 0.10, -0.99), Vector3(0.80, 0.56, 0.10), LOOSE, 0.8],
	[0.44, Vector3(-0.450, -0.720, -0.330), Vector3(0.10, 0.00, -0.99), Vector3(0.80, 0.56, 0.00), LOOSE, 0.6],
	[0.72, Vector3(-0.400, -0.760, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.35]]]

# Lets it swing down and back, takes it up past the ear and over: the arm stays there while the bell rings
const KNOCK := [[0.09, 0.80, 1.16], 0.58, [
	[0.0, Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35],
	[0.15, Vector3(0.350, -0.330, -0.600), Vector3(-0.46, -0.06, -0.88), Vector3(-0.40, 0.88, 0.14), TIGHT, 0.4],
	[0.21, Vector3(0.365, -0.310, -0.600), Vector3(-0.42, 0.04, -0.90), Vector3(-0.40, 0.88, 0.14), TIGHT, 0.4],
	[0.33, Vector3(0.400, -0.010, -0.500), Vector3(-0.22, 0.80, -0.56), Vector3(-0.42, 0.46, 0.78), TIGHT, 0.6],
	[0.42, Vector3(0.420, 0.150, -0.330), Vector3(-0.06, 0.96, -0.10), Vector3(-0.40, 0.10, 0.90), TIGHT, 0.8],
	[0.50, Vector3(0.440, 0.140, -0.190), Vector3(-0.02, 0.80, 0.60), Vector3(-0.40, -0.40, 0.80), TIGHT, 0.9],
	[0.60, Vector3(0.440, 0.110, -0.220), Vector3(-0.04, 0.88, 0.46), Vector3(-0.40, -0.30, 0.84), FIST, 0.9],
	[0.78, Vector3(0.430, 0.030, -0.370), Vector3(-0.20, 0.90, -0.30), Vector3(-0.42, 0.24, 0.86), FIST, 0.7],
	[0.98, Vector3(0.365, -0.200, -0.550), Vector3(-0.50, 0.40, -0.77), Vector3(-0.40, 0.80, 0.42), FIST, 0.4],
	[1.16, Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35]]]
# and the left palm sends it out, before them
const SENDS := [[0.12, 0.86, 1.30], 0.66, [
	[0.0, Vector3(-0.400, -0.660, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.4],
	[0.20, Vector3(-0.350, -0.390, -0.450), Vector3(0.14, 0.62, -0.77), Vector3(0.90, 0.20, 0.36), LOOSE, 0.5],
	[0.40, Vector3(-0.370, -0.280, -0.390), Vector3(0.06, 0.90, -0.42), Vector3(0.97, 0.00, 0.16), LOOSE, 0.6],
	[0.46, Vector3(-0.365, -0.270, -0.395), Vector3(0.05, 0.92, -0.38), Vector3(0.97, 0.00, 0.14), LOOSE, 0.6],
	[0.57, Vector3(-0.295, -0.210, -0.620), Vector3(0.10, 0.97, -0.20), Vector3(0.98, -0.08, 0.10), PUSHES, 0.5],
	[0.68, Vector3(-0.290, -0.215, -0.640), Vector3(0.10, 0.96, -0.24), Vector3(0.98, -0.08, 0.10), PUSHES, 0.5],
	[0.90, Vector3(-0.310, -0.260, -0.610), Vector3(0.12, 0.88, -0.46), Vector3(0.96, 0.00, 0.20), WIDE, 0.5],
	[1.30, Vector3(-0.400, -0.760, -0.400), Vector3(0.20, 0.20, -0.95), Vector3(0.70, 0.66, 0.20), LOOSE, 0.35]]]

# Both hands under the rim behind their shoulders, down in the knees with it, and up and over with all they have
const HEAVE := [[0.10, 1.04, 1.44], 0.86, [
	[0.0, Vector3(0.345, -0.235, -0.570), Vector3(-0.50, 0.30, -0.80), Vector3(-0.38, 0.86, 0.34), FIST, 0.35],
	[0.15, Vector3(0.430, -0.090, -0.480), Vector3(0.00, 0.80, -0.58), Vector3(-0.80, 0.30, 0.50), FIST, 0.7],
	[0.27, Vector3(0.440, 0.060, -0.340), Vector3(0.10, 0.76, 0.62), Vector3(-0.94, 0.10, 0.10), TIGHT, 0.9],
	[0.42, Vector3(0.435, -0.020, -0.360), Vector3(0.10, 0.72, 0.66), Vector3(-0.94, 0.10, 0.10), TIGHT, 0.9],
	[0.51, Vector3(0.435, -0.035, -0.365), Vector3(0.10, 0.72, 0.66), Vector3(-0.94, 0.10, 0.10), TIGHT, 0.9],
	[0.62, Vector3(0.375, 0.150, -0.400), Vector3(0.00, 0.96, 0.10), Vector3(-0.96, 0.00, 0.10), TIGHT, 0.8],
	[0.70, Vector3(0.300, 0.130, -0.590), Vector3(-0.14, 0.60, -0.78), Vector3(-0.90, 0.30, 0.30), FIST, 0.6],
	[0.79, Vector3(0.280, -0.080, -0.670), Vector3(-0.24, -0.02, -0.97), Vector3(-0.80, 0.56, 0.18), FIST, 0.5],
	[0.90, Vector3(0.300, -0.300, -0.610), Vector3(-0.36, -0.16, -0.91), Vector3(-0.66, 0.72, 0.20), FIST, 0.4],
	[1.06, Vector3(0.325, -0.330, -0.560), Vector3(-0.46, 0.06, -0.88), Vector3(-0.50, 0.80, 0.30), FIST, 0.4],
	[1.44, Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35]]]
const HEAVES := [[0.12, 1.06, 1.52], 0.86, [ # the left one, open
	[0.0, Vector3(-0.400, -0.660, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.4],
	[0.17, Vector3(-0.420, -0.180, -0.470), Vector3(0.00, 0.80, -0.58), Vector3(0.84, 0.24, 0.46), WIDE, 0.7],
	[0.29, Vector3(-0.440, 0.050, -0.345), Vector3(-0.10, 0.76, 0.62), Vector3(0.94, 0.10, 0.10), WIDE, 0.9],
	[0.43, Vector3(-0.435, -0.030, -0.365), Vector3(-0.10, 0.70, 0.68), Vector3(0.94, 0.10, 0.10), CUPS, 0.9],
	[0.52, Vector3(-0.435, -0.045, -0.370), Vector3(-0.10, 0.70, 0.68), Vector3(0.94, 0.10, 0.10), CUPS, 0.9],
	[0.63, Vector3(-0.375, 0.140, -0.400), Vector3(0.00, 0.96, 0.10), Vector3(0.96, 0.00, 0.10), CUPS, 0.8],
	[0.71, Vector3(-0.300, 0.120, -0.590), Vector3(0.12, 0.66, -0.74), Vector3(0.94, 0.20, 0.30), PUSHES, 0.6],
	[0.80, Vector3(-0.280, -0.080, -0.670), Vector3(0.20, 0.12, -0.97), Vector3(0.90, 0.40, 0.20), WIDE, 0.5],
	[0.92, Vector3(-0.300, -0.300, -0.610), Vector3(0.24, -0.10, -0.96), Vector3(0.84, 0.50, 0.16), WIDE, 0.4],
	[1.10, Vector3(-0.335, -0.380, -0.540), Vector3(0.24, 0.06, -0.96), Vector3(0.80, 0.56, 0.20), LOOSE, 0.4],
	[1.52, Vector3(-0.400, -0.760, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.35]]]

# Up over their head with it; how it drives the iron round is in _drives; then a last long pull and into the bell
const TOLL := [[0.14, 2.04, 2.52], 1.62, [
	[0.0, Vector3(0.345, -0.235, -0.570), Vector3(-0.50, 0.30, -0.80), Vector3(-0.38, 0.86, 0.34), FIST, 0.35],
	[0.17, Vector3(0.375, -0.070, -0.540), Vector3(-0.30, 0.66, -0.69), Vector3(-0.50, 0.56, 0.66), TIGHT, 0.4],
	[0.34, Vector3(0.360, 0.060, -0.470), Vector3(-0.20, 0.88, -0.42), Vector3(-0.50, 0.30, 0.80), TIGHT, 0.2],
	[1.18, Vector3(0.355, 0.068, -0.475), Vector3(-0.20, 0.88, -0.42), Vector3(-0.50, 0.30, 0.80), TIGHT, 0.2],
	[1.335, Vector3(0.325, 0.045, -0.590), Vector3(-0.28, 0.70, -0.66), Vector3(-0.46, 0.60, 0.66), TIGHT, 0.3],
	[1.445, Vector3(0.390, 0.160, -0.420), Vector3(-0.10, 0.98, -0.16), Vector3(-0.40, 0.10, 0.90), TIGHT, 0.8],
	[1.54, Vector3(0.440, 0.130, -0.200), Vector3(-0.02, 0.78, 0.62), Vector3(-0.40, -0.40, 0.80), TIGHT, 0.9],
	[1.64, Vector3(0.445, 0.090, -0.220), Vector3(-0.04, 0.86, 0.50), Vector3(-0.40, -0.30, 0.84), FIST, 0.9],
	[1.86, Vector3(0.435, 0.050, -0.330), Vector3(-0.14, 0.94, -0.10), Vector3(-0.42, 0.10, 0.88), FIST, 0.8],
	[2.16, Vector3(0.370, -0.180, -0.540), Vector3(-0.48, 0.44, -0.76), Vector3(-0.40, 0.78, 0.46), FIST, 0.4],
	[2.52, Vector3(0.345, -0.235, -0.570), Vector3(-0.56, 0.26, -0.79), Vector3(-0.38, 0.86, 0.34), FIST, 0.35]]]
const BIDS := [[0.16, 2.20, 2.72], 1.74, [ # the left arm out against it, in with the last pull, and flung open as it tolls
	[0.0, Vector3(-0.400, -0.660, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.4],
	[0.24, Vector3(-0.370, -0.350, -0.540), Vector3(0.16, 0.30, -0.94), Vector3(0.80, 0.56, 0.20), LOOSE, 0.6],
	[0.44, Vector3(-0.375, -0.290, -0.570), Vector3(0.10, 0.36, -0.93), Vector3(0.84, 0.50, 0.24), WIDE, 0.7],
	[1.18, Vector3(-0.375, -0.290, -0.570), Vector3(0.10, 0.36, -0.93), Vector3(0.84, 0.50, 0.24), WIDE, 0.7],
	[1.34, Vector3(-0.320, -0.320, -0.500), Vector3(0.36, 0.40, -0.84), Vector3(0.66, 0.60, 0.40), LOOSE, 0.6],
	[1.45, Vector3(-0.320, -0.330, -0.470), Vector3(0.36, 0.44, -0.82), Vector3(0.66, 0.60, 0.40), LOOSE, 0.6],
	[1.60, Vector3(-0.390, -0.130, -0.590), Vector3(0.00, 0.86, -0.50), Vector3(0.96, 0.06, 0.20), WIDE, 0.7],
	[1.72, Vector3(-0.410, -0.100, -0.580), Vector3(-0.04, 0.92, -0.40), Vector3(0.97, 0.04, 0.16), WIDE, 0.7],
	[2.10, Vector3(-0.400, -0.170, -0.560), Vector3(0.00, 0.80, -0.60), Vector3(0.95, 0.10, 0.20), WIDE, 0.6],
	[2.72, Vector3(-0.400, -0.760, -0.400), Vector3(0.20, 0.10, -0.97), Vector3(0.70, 0.66, 0.20), LOOSE, 0.35]]]

const MOVES := {Kit.WEAPON: [SWING, WEIGHS], Kit.ONE: [KNOCK, SENDS], Kit.TWO: [HEAVE, HEAVES], Kit.ULTIMATE: [TOLL, BIDS]}
const HEAVY := 0.34 # of the chain's pull the arm gives way to

var arms: Arms
var acting: Acting
var pull := Vector3.ZERO ## which way the iron draws at the fist, from the eyes, in metres of chain it is ahead or behind

var _player: Node
var _clock := 0.0
var _alive := false
var _struck := {}
var _drawn := Vector3.ZERO


func _init(figure: Node3D, player: Node) -> void:
	_player = player
	arms = Arms.new(figure, "sunday")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	arms.stands = Vector3(0.400, -0.470, 0.050)
	arms.soften = 0.060
	arms.pump = 0.016
	acting = Acting.new(arms, MOVES)
	for i in 2:
		arms.middle[i] = REST[i][0]


## `into`: seconds into the move of `slot`, -1 for none.
func show(slot: int, into: float, dt: float) -> void:
	_clock += dt
	if not _alive:
		_alive = true
		acting.forget()
	var acts: bool = into >= 0.0 and acting.has(slot, 0)
	acting.longest = 0.26 if slot == Kit.WEAPON else 0.60 # a swing out of the ring goes round under the middle, not through it
	_drawn = _drawn.lerp(pull.limit_length(0.16), 1.0 - exp(-dt * 9.0))
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var held := _carries(i)
		if acts:
			held = acting.in_move(slot, i, into, held)
			if slot == Kit.ULTIMATE:
				held = _drives(i, held, into)
			elif slot == Kit.TWO:
				held = _strains(held, into, smoothstep(0.26, 0.48, into) * (1.0 - smoothstep(0.52, 0.60, into)))
		arms.quick[i] = minf(arms.quick[i], haste + dt * 14.0) # cut short, it does not start with a jerk
		acting.go(i, held, slot if acts else "rest", into if acts else 0.0, dt, 0.46)
	_strikes(slot, into)
	arms.step(_player, dt)


## Holding a hundredweight by its chain: the arm breathes, gives way to it as it swings, and now and then the fingers
## take a better hold.
func _carries(i: int) -> Array:
	var how: Array = REST[i]
	var held := acting.pose(i, how)
	var ph := _clock * 1.25 + i * 1.7
	held[0] += Vector3(0.003 * sin(ph * 0.63), 0.006 * sin(ph), 0.003 * sin(ph * 0.8 + 1.0))
	if i == 0:
		held[0] += _drawn * HEAVY
		held[1] = (Quaternion(Vector3.BACK, _drawn.x * 0.9) * Quaternion(Vector3.RIGHT, -_drawn.z * 0.9) * (held[1] as Quaternion)).normalized()
		var bent: Array = held[2].duplicate()
		var now := fmod(_clock, 4.7)
		for f in 4:
			var on := smoothstep(0.0, 0.16, now - f * 0.07) * (1.0 - smoothstep(0.17, 0.40, now - f * 0.07))
			bent[f * 2] -= 15.0 * on
			bent[f * 2 + 1] -= 20.0 * on
		held[2] = bent
	return held


static func round_at(into: float) -> float: ## how far round the iron is, in radians from the right
	return into * into * 7.0 - 1.35


## The hand goes round ahead of the iron, small and hard, and wider the faster it is; the other one leans against it.
func _drives(i: int, held: Array, into: float) -> Array:
	var on := smoothstep(0.16, 0.50, into) * (1.0 - smoothstep(1.10, 1.36, into))
	var rings := smoothstep(1.50, 1.54, into) * exp(-maxf(0.0, into - 1.52) * 3.2)
	var out := held.duplicate()
	if on > 0.0:
		var a := round_at(into) + 0.9
		var hard := 0.6 + 0.4 * into
		if i == 0:
			out[0] = held[0] + Vector3(cos(a) * 0.092, 0.020 * sin(a * 2.0) * 0.5, sin(a) * 0.092) * hard * on
			out[1] = (Quaternion(Vector3.BACK, -0.30 * cos(a) * on) * Quaternion(Vector3.RIGHT, 0.30 * sin(a) * on) * (held[1] as Quaternion)).normalized()
			out[3] = held[3] + 0.12 * sin(a) * on
		else:
			out[0] = held[0] + Vector3(-cos(a - 0.7) * 0.040, 0.022 * sin(a - 0.7), -sin(a - 0.7) * 0.030) * hard * on
			out[1] = (Quaternion(Vector3.BACK, 0.16 * cos(a - 0.7) * on) * (held[1] as Quaternion)).normalized()
	if rings > 0.0: # the bell shakes all of them
		out[0] = out[0] + _tremble(i) * 0.0080 * rings
	return out


## A weight that has not come up yet.
func _strains(held: Array, _into: float, much: float) -> Array:
	if much > 0.0:
		held[0] += _tremble(0) * 0.0040 * much
	return held


func _tremble(i: int) -> Vector3:
	return Vector3(sin(_clock * 57.0 + i), sin(_clock * 69.0 + 1.0 + i * 2.0), sin(_clock * 45.0 + 2.0))


## What a blow does to all of them, once.
func _strikes(slot: int, into: float) -> void:
	for blow: Array in [[Kit.WEAPON, 0.24, Vector3(-0.22, -0.20, -0.16), Vector3(-0.2, 0.7, 0.7)],
			[Kit.ONE, 0.49, Vector3(0.0, -0.50, -0.30), Vector3(-1.0, 0.0, 0.2)],
			[Kit.TWO, 0.70, Vector3(0.0, -0.60, -0.20), Vector3(-1.2, 0.0, 0.0)],
			[Kit.ULTIMATE, 1.50, Vector3(0.0, -0.80, -0.45), Vector3(-1.6, 0.0, 0.3)]]:
		var now: bool = slot == blow[0] and into >= blow[1]
		var key := str(blow[0])
		if now and not _struck.get(key, true):
			arms.kick(blow[2], blow[3])
		_struck[key] = now


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	arms.step(_player, dt, dying)
