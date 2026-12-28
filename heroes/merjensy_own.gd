extends RefCounted
## What Merjensy's hands do in his own view: the left one carries a lantern by its handle, throws it and fetches the
## next from behind his back; the right one is where the beam comes out, and closes about a lamp far off until it
## bursts. Every finger is hinges, so they come one after another. heroes/merjensy_body.gd says what he does and hangs
## the lantern where this file has it. Places in metres from the eyes (right, up, back).

const Kit := preload("res://abilities/kit.gd")
const Arms := preload("res://motion/arms.gd")
const Acting := preload("res://motion/acting.gd")

# Fingers, in degrees more than the model has them: see motion/arms.gd.
const LOOSE := [8, 16, 12, 22, 17, 27, 22, 32, 3, 2, 4, -12]
const HOOK := [50, 64, 52, 66, 54, 66, 56, 64, -1, 26, 20, -44] # about the handle
const HALF := [30, 40, 33, 44, 37, 48, 42, 52, 1, 16, 12, -28]
const WIDE := [-12, 4, -8, 6, -7, 8, -10, 8, 15, -20, -8, 4]
const CUP := [6, 22, 6, 24, 8, 26, 10, 28, 9, -2, 10, -14] # a lamp would fit
const ONE_ := [66, 78, 8, 26, 9, 27, 10, 28, 6, 0, 10, -16] # and now they close, from the index finger on
const TWO_ := [72, 84, 70, 82, 14, 32, 13, 32, 3, 4, 12, -20]
const THREE := [74, 86, 74, 86, 72, 84, 24, 44, 1, 10, 16, -28]
const FIST := [78, 90, 79, 92, 80, 92, 81, 90, -1, 40, 31, -66]

# [wrist, knuckles, thumb's side, fingers, elbow out]
const RIGHT := [Vector3(0.33, -0.32, -0.55), Vector3(-0.22, 0.34, -0.91), Vector3(-0.72, 0.62, 0.32), LOOSE, 0.35]
const LEFT := [Vector3(-0.40, -0.145, -0.58), Vector3(0.36, 0.08, -0.93), Vector3(0.92, 0.04, 0.38), HOOK, 0.35]
const EMPTY := [Vector3(-0.36, -0.32, -0.55), Vector3(0.22, 0.30, -0.93), Vector3(0.74, 0.60, 0.30), LOOSE, 0.35]
const BEAM := [Vector3(0.265, -0.215, -0.60), Vector3(-0.12, 0.86, -0.49), Vector3(-0.97, -0.04, 0.16), WIDE, 0.55] # the palm to them
const HELPS := [Vector3(-0.36, -0.115, -0.53), Vector3(0.36, 0.14, -0.92), Vector3(0.92, 0.02, 0.38), HOOK, 0.45] # the light goes out of the lantern into the beam

const MOVES := {
	# the hand goes up to a lamp far off, closes about it, finger by finger, crushes it, and springs open as it bursts
	Kit.ONE: [
		[[0.10, 1.04, 1.40], 0.98, [
			[0.0, Vector3(0.34, -0.35, -0.53), Vector3(-0.18, 0.24, -0.95), Vector3(-0.60, 0.75, 0.30), HALF, 0.4],
			[0.09, Vector3(0.36, -0.37, -0.48), Vector3(-0.14, 0.30, -0.94), Vector3(-0.40, 0.86, 0.30), HALF, 0.5],
			[0.25, Vector3(0.265, -0.150, -0.66), Vector3(-0.08, 0.52, -0.85), Vector3(0.10, 0.85, 0.52), WIDE, 0.5],
			[0.335, Vector3(0.262, -0.158, -0.67), Vector3(-0.10, 0.44, -0.89), Vector3(0.16, 0.88, 0.44), CUP, 0.5],
			[0.445, Vector3(0.258, -0.165, -0.66), Vector3(-0.12, 0.42, -0.90), Vector3(0.18, 0.88, 0.42), ONE_, 0.5],
			[0.55, Vector3(0.257, -0.160, -0.65), Vector3(-0.12, 0.45, -0.88), Vector3(0.16, 0.87, 0.46), TWO_, 0.5],
			[0.65, Vector3(0.260, -0.162, -0.63), Vector3(-0.12, 0.48, -0.87), Vector3(0.12, 0.86, 0.48), THREE, 0.5],
			[0.735, Vector3(0.266, -0.172, -0.61), Vector3(-0.12, 0.50, -0.86), Vector3(0.06, 0.86, 0.50), FIST, 0.5],
			[0.79, Vector3(0.274, -0.185, -0.58), Vector3(-0.12, 0.52, -0.84), Vector3(-0.02, 0.86, 0.52), FIST, 0.5],
			[0.955, Vector3(0.285, -0.120, -0.60), Vector3(-0.02, 0.82, -0.57), Vector3(-0.50, 0.46, 0.72), WIDE, 0.6],
			[1.07, Vector3(0.300, -0.140, -0.56), Vector3(-0.02, 0.80, -0.60), Vector3(-0.56, 0.46, 0.68), WIDE, 0.6],
			[1.23, Vector3(0.330, -0.300, -0.53), Vector3(-0.16, 0.46, -0.87), Vector3(-0.68, 0.62, 0.38), LOOSE, 0.45],
			[1.40, Vector3(0.330, -0.320, -0.55), Vector3(-0.22, 0.34, -0.91), Vector3(-0.72, 0.62, 0.32), LOOSE, 0.35]]],
		null],
	# at once: the lantern swings forward out of his hand. The hand goes on after it, open, down and behind him for the next
	"throw": [null,
		[[0.04, 0.80, 1.16], 0.60, [
			[0.0, Vector3(-0.40, -0.150, -0.57), Vector3(0.36, 0.06, -0.93), Vector3(0.92, 0.04, 0.38), HOOK, 0.4],
			[0.055, Vector3(-0.35, -0.085, -0.66), Vector3(0.30, 0.34, -0.89), Vector3(0.94, -0.06, 0.30), HOOK, 0.5],
			[0.105, Vector3(-0.27, -0.030, -0.75), Vector3(0.22, 0.58, -0.78), Vector3(0.96, -0.12, 0.20), HALF, 0.6],
			[0.165, Vector3(-0.225, 0.000, -0.76), Vector3(0.12, 0.80, -0.59), Vector3(0.97, -0.10, 0.14), WIDE, 0.6],
			[0.25, Vector3(-0.24, -0.015, -0.71), Vector3(0.08, 0.84, -0.53), Vector3(0.97, -0.06, 0.14), WIDE, 0.6],
			[0.37, Vector3(-0.36, -0.230, -0.52), Vector3(0.10, 0.50, -0.86), Vector3(0.90, 0.32, 0.20), LOOSE, 0.6],
			[0.51, Vector3(-0.46, -0.640, -0.30), Vector3(0.10, -0.20, -0.97), Vector3(0.90, 0.36, 0.10), HALF, 0.5],
			[0.61, Vector3(-0.47, -0.690, -0.28), Vector3(0.16, -0.20, -0.96), Vector3(0.92, 0.20, 0.20), HOOK, 0.4],
			[0.86, Vector3(-0.42, -0.260, -0.52), Vector3(0.32, -0.02, -0.95), Vector3(0.92, 0.10, 0.34), HOOK, 0.35],
			[1.16, Vector3(-0.40, -0.145, -0.58), Vector3(0.36, 0.08, -0.93), Vector3(0.92, 0.04, 0.38), HOOK, 0.35]]]],
	# with an empty hand: a lantern has been made on the rack, he takes it
	"fetch": [null,
		[[0.16, 0.76, 1.12], 0.42, [
			[0.0, Vector3(-0.37, -0.360, -0.53), Vector3(0.20, 0.22, -0.95), Vector3(0.78, 0.56, 0.28), LOOSE, 0.4],
			[0.34, Vector3(-0.46, -0.660, -0.30), Vector3(0.10, -0.20, -0.97), Vector3(0.90, 0.36, 0.10), HALF, 0.5],
			[0.46, Vector3(-0.47, -0.690, -0.28), Vector3(0.16, -0.20, -0.96), Vector3(0.92, 0.20, 0.20), HOOK, 0.4],
			[0.76, Vector3(-0.42, -0.260, -0.52), Vector3(0.32, -0.02, -0.95), Vector3(0.92, 0.10, 0.34), HOOK, 0.35],
			[1.12, Vector3(-0.40, -0.145, -0.58), Vector3(0.36, 0.08, -0.93), Vector3(0.92, 0.04, 0.38), HOOK, 0.35]]]],
	# every lamp he has: the lantern is lifted, the other hand draws the light up after it, and at the stroke both are flung wide
	Kit.ULTIMATE: [
		[[0.14, 1.98, 2.42], 1.80, [
			[0.0, Vector3(0.33, -0.34, -0.54), Vector3(-0.22, 0.26, -0.94), Vector3(-0.60, 0.75, 0.30), HALF, 0.35],
			[0.20, Vector3(0.31, -0.40, -0.52), Vector3(-0.30, 0.10, -0.95), Vector3(0.40, 0.88, 0.05), CUP, 0.4],
			[0.50, Vector3(0.30, -0.27, -0.58), Vector3(-0.26, 0.26, -0.93), Vector3(0.82, 0.55, -0.05), CUP, 0.5],
			[0.80, Vector3(0.30, -0.19, -0.59), Vector3(-0.20, 0.36, -0.91), Vector3(0.88, 0.46, 0.00), LOOSE, 0.6],
			[1.10, Vector3(0.31, -0.115, -0.59), Vector3(-0.16, 0.46, -0.87), Vector3(0.88, 0.46, 0.10), CUP, 0.6],
			[1.32, Vector3(0.31, -0.080, -0.585), Vector3(-0.14, 0.52, -0.84), Vector3(0.86, 0.48, 0.16), HALF, 0.6],
			[1.46, Vector3(0.27, -0.165, -0.55), Vector3(-0.22, 0.40, -0.89), Vector3(0.50, 0.82, 0.26), FIST, 0.5],
			[1.645, Vector3(0.43, -0.010, -0.61), Vector3(0.22, 0.78, -0.58), Vector3(-0.72, 0.52, 0.42), WIDE, 0.8],
			[1.76, Vector3(0.47, -0.010, -0.57), Vector3(0.26, 0.80, -0.54), Vector3(-0.74, 0.50, 0.40), WIDE, 0.8],
			[1.94, Vector3(0.43, -0.090, -0.55), Vector3(0.12, 0.66, -0.74), Vector3(-0.76, 0.54, 0.36), LOOSE, 0.7],
			[2.42, Vector3(0.33, -0.320, -0.55), Vector3(-0.22, 0.34, -0.91), Vector3(-0.72, 0.62, 0.32), LOOSE, 0.35]]],
		[[0.14, 1.98, 2.42], 1.80, [
			[0.0, Vector3(-0.40, -0.17, -0.57), Vector3(0.36, 0.04, -0.93), Vector3(0.92, 0.06, 0.38), HOOK, 0.35],
			[0.24, Vector3(-0.38, -0.23, -0.53), Vector3(0.34, 0.00, -0.94), Vector3(0.93, 0.08, 0.34), HOOK, 0.4],
			[0.58, Vector3(-0.35, -0.08, -0.60), Vector3(0.32, 0.16, -0.93), Vector3(0.94, 0.02, 0.32), HOOK, 0.5],
			[0.90, Vector3(-0.34, 0.010, -0.62), Vector3(0.30, 0.24, -0.92), Vector3(0.95, 0.00, 0.30), HOOK, 0.6],
			[1.32, Vector3(-0.33, 0.070, -0.61), Vector3(0.30, 0.30, -0.90), Vector3(0.95, -0.02, 0.30), HOOK, 0.6],
			[1.46, Vector3(-0.31, -0.010, -0.57), Vector3(0.32, 0.18, -0.93), Vector3(0.94, 0.02, 0.32), HOOK, 0.6],
			[1.645, Vector3(-0.43, 0.140, -0.62), Vector3(0.16, 0.42, -0.89), Vector3(0.97, 0.00, 0.18), HOOK, 0.8],
			[1.76, Vector3(-0.46, 0.140, -0.59), Vector3(0.14, 0.44, -0.88), Vector3(0.97, 0.00, 0.18), HOOK, 0.8],
			[1.94, Vector3(-0.44, 0.060, -0.57), Vector3(0.22, 0.30, -0.93), Vector3(0.95, 0.02, 0.26), HOOK, 0.7],
			[2.42, Vector3(-0.40, -0.145, -0.58), Vector3(0.36, 0.08, -0.93), Vector3(0.92, 0.04, 0.38), HOOK, 0.35]]]],
}

const GONE := 0.10 # seconds into the throw the lantern leaves his hand
const LOW := -0.56 # a hand under this is out of the picture, with what it carries
const FETCHED := 1.16

var arms: Arms
var acting: Acting
var carries := false ## The lantern is in his left hand.

var _player: Node
var _clock := 0.0
var _alive := false
var _fetch := -1.0
var _empty := 0.0
var _burst := false
var _stroke := false


func _init(figure: Node3D, player: Node) -> void:
	_player = player
	arms = Arms.new(figure, "merjensy")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -2.0, 0.04))
	arms.stands = Vector3(0.27, -0.40, 0.04)
	arms.soften = 0.050
	arms.pump = 0.030
	acting = Acting.new(arms, MOVES)
	arms.middle = [RIGHT[0], LEFT[0]]


## `slot` and `into`: what he does and for how long, -1 for nothing. `thrown`: seconds since he has thrown a lantern.
## `racked`: lanterns he has. `beam`: 0..1, how much of one there is.
func show(slot: int, into: float, thrown: float, racked: int, beam: float, dt: float) -> void:
	_clock += dt
	if not _alive:
		_alive = true
		carries = racked > 0
		_empty = 0.0 if carries else 1.0
		_fetch = -1.0
		acting.forget()
	if racked <= 0 and thrown > GONE:
		carries = false
	var grand := slot == Kit.ULTIMATE and into >= 0.0
	if thrown < 0.60:
		_fetch = -1.0
	elif carries or grand or racked <= 0:
		_fetch = -1.0 if _fetch < 0.42 or grand else _fetch + dt
	else:
		_fetch = 0.0 if _fetch < 0.0 else _fetch + dt
	if _fetch > 1.12:
		_fetch = -1.0
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var held := _rests(i, beam)
		var doing: Variant = "rest"
		var at := 0.0
		if grand:
			doing = slot
			at = into
		elif i == 0 and into >= 0.0 and acting.has(slot, 0):
			doing = slot
			at = into
		elif i == 1 and thrown < FETCHED:
			doing = "throw"
			at = thrown
		elif i == 1 and _fetch >= 0.0:
			doing = "fetch"
			at = _fetch
		if doing is int or doing != "rest":
			held = acting.in_move(doing, i, at, held)
			if doing is int:
				held = _strains(i, held, slot, into)
		if i == 0:
			arms.quick[0] = maxf(arms.quick[0], beam * 0.8)
		else: # nothing in it, nothing to hold
			held[2] = Acting.mix(held[2], LOOSE if held[2][0] > LOOSE[0] else held[2], _empty * (0.0 if thrown < FETCHED and thrown > 0.3 and racked > 0 or _fetch >= 0.3 else 1.0))
		arms.quick[i] = minf(arms.quick[i], haste + dt * (60.0 if doing is String and doing == "throw" else 16.0))
		acting.go(i, held, doing, at, dt, 0.42)
	var bursts := slot == Kit.ONE and into >= 0.80
	if bursts and not _burst:
		arms.kick(Vector3(0.05, 0.30, 0.45), Vector3(1.2, 0.0, -0.4))
	_burst = bursts
	var strokes := grand and into >= 1.50
	if strokes and not _stroke:
		arms.kick(Vector3(0.0, 0.55, 0.30), Vector3(1.4, 0.0, 0.0))
	_stroke = strokes
	arms.step(_player, dt)
	if thrown < 0.45:
		carries = carries and thrown < GONE
	elif not carries and racked > 0 and arms.place[1].x.y < LOW:
		carries = true
	_empty = move_toward(_empty, 0.0 if carries or racked > 0 else 1.0, dt * 3.0)


## What the hands do when they do nothing: a machine that was built to serve holds things level, and its fingers are
## tried now and then, one after another.
func _rests(i: int, beam: float) -> Array:
	var held: Array
	if i == 0:
		held = acting.pose(0, RIGHT)
		var tries := smoothstep(0.86, 1.0, sin(_clock * 0.55)) * (1.0 - arms.going)
		var bent: Array = held[2].duplicate()
		for f in 4:
			var on := maxf(0.0, sin(_clock * 6.0 - f * 0.8)) * tries
			bent[f * 2] += 26.0 * on
			bent[f * 2 + 1] += 22.0 * on
		held[2] = bent
	else:
		held = acting.pose(1, LEFT)
		if _empty > 0.0:
			held = Acting.between(held, acting.pose(1, EMPTY), smoothstep(0.0, 1.0, _empty))
	var ph := _clock * 1.15 + i * 1.9
	held[0] += Vector3(0.004 * sin(ph * 0.7), 0.006 * sin(ph), 0.004 * sin(ph * 0.9 + 1.0))
	if beam <= 0.0:
		return held
	var there := acting.pose(i, BEAM if i == 0 else HELPS if _empty < 0.5 else EMPTY)
	# it streams out in beats, ten a second, and pushes his arm about
	var beats := sin(_clock * TAU * 5.0)
	var sways := Vector3(sin(_clock * 2.3) * 0.010, sin(_clock * 3.1 + 0.7) * 0.009, sin(_clock * 2.7) * 0.008)
	if i == 0:
		there[0] += sways + Vector3(sin(_clock * 47.0) * 0.0022, sin(_clock * 61.0 + 1.0) * 0.0022, 0.004 * beats)
		there[1] = (Quaternion(Vector3.RIGHT, 0.045 * sin(_clock * 3.7) + 0.012 * beats) * (there[1] as Quaternion)).normalized()
		var bent: Array = there[2].duplicate()
		for f in 4: # the fingers play in it
			bent[f * 2] += 5.0 * sin(_clock * 4.6 - f * 0.9)
			bent[f * 2 + 1] += 6.0 * sin(_clock * 4.6 - f * 0.9 - 0.7)
		there[2] = bent
	else:
		there[0] += Vector3(-sways.x, sways.y, sways.z) * 0.8
	return Acting.between(held, there, beam)


## All its strength is in the hand that crushes, and in both as they draw the light up.
func _strains(i: int, held: Array, slot: int, into: float) -> Array:
	var hard := smoothstep(0.40, 0.76, into) * (1.0 - smoothstep(0.79, 0.84, into)) * 0.0050 if slot == Kit.ONE else \
		smoothstep(0.5, 1.4, into) * (1.0 - smoothstep(1.44, 1.52, into)) * 0.0045
	if hard <= 0.0:
		return held
	var out := held.duplicate()
	out[0] = held[0] + Vector3(sin(_clock * 57.0 + i), sin(_clock * 71.0 + i * 2.0), sin(_clock * 49.0 + 2.0)) * hard
	if slot == Kit.ULTIMATE and i == 0: # the fingers draw at it one after another
		var bent: Array = held[2].duplicate()
		var on := smoothstep(0.2, 0.5, into) * (1.0 - smoothstep(1.30, 1.44, into))
		for f in 4:
			bent[f * 2] += 16.0 * sin(into * 9.0 - f * 0.8) * on
			bent[f * 2 + 1] += 16.0 * sin(into * 9.0 - f * 0.8 - 0.6) * on
		out[2] = bent
	return out


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	arms.step(_player, dt, dying)
