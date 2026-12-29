extends "res://motion/acts.gd"
## What Sella's own hands do in her own view: the right one carries a seed and throws it overhand, the left one is
## curious. This says only where they should be, motion/arms.gd takes them there. heroes/sella_body.gd tells it what
## she does and lays the seed in her hand. The times are those of the rules in abilities/sella_*.gd.

const RELEASE := 0.133 # seconds into a throw at which the seed leaves: Pod.LEAVES
const CUT := {Kit.ONE: 0.69, Kit.ULTIMATE: 0.92} # ended before this, it was called off

# Fingers, see motion/acts.gd
const CUP := [16, 26, 12, 24, 14, 26, 22, 30, 11, -14, 4, 8] # round the seed on her palm
const KEEP := [30, 34, 26, 32, 28, 34, 36, 40, 7, 2, 16, 14] # and holding on to it
const FLUNG := [-10, 6, -6, 8, -2, 12, 6, 16, 12, -20, -4, 0] # it has just gone
const LIMP := [18, 26, 24, 32, 30, 38, 36, 42, 5, 0, 12, 12]
const OPEN := [4, 14, 2, 12, 4, 14, 8, 18, 12, -20, -2, 2] # an empty palm
const EASY := [12, 24, 16, 28, 22, 34, 28, 38, 7, -6, 10, 12]
const WIDE := [-14, 6, -10, 6, -8, 8, -10, 8, 15, -26, -8, 0]
const SHUT := [76, 80, 76, 84, 78, 86, 80, 84, -1, 30, 46, 70]
const FLAT := [-10, 8, -8, 8, -8, 10, -8, 12, 12, -16, -6, 4] # patting the air
const PINCH := [34, 44, 38, 46, 46, 50, 52, 52, 4, 14, 30, 20] # something tiny between them
const SPRINKLE := [30, 34, 34, 38, 40, 42, 46, 46, 6, 8, 26, 14]
const FIST := [58, 70, 60, 72, 62, 74, 66, 76, 1, 28, 48, 36] # round the strands, whirling them
const POINT := [6, 14, 44, 58, 54, 66, 60, 70, 3, 6, 26, 28] # one finger out
const STALK := [66, 76, 68, 78, 70, 80, 72, 80, 0, 34, 56, 40] # round something thin

const REST := [
	[Vector3(0.168, -0.158, -0.350), Vector3(-0.50, 0.24, -0.83), Vector3(0.80, 0.32, -0.42), CUP, 0.15],
	[Vector3(-0.172, -0.166, -0.345), Vector3(0.44, 0.20, -0.88), Vector3(0.80, 0.52, 0.10), EASY, 0.15]]
const FILL := [ # one hand cupped, the other shakes seeds out of its sleeve into it
	[Vector3(0.120, -0.190, -0.352), Vector3(-0.56, 0.26, -0.78), Vector3(0.74, 0.40, -0.44), CUP, 0.20],
	[Vector3(-0.078, -0.098, -0.386), Vector3(0.82, -0.18, -0.54), Vector3(0.24, 0.94, 0.06), SPRINKLE, 0.25]]
const HANG := [ # under the seed head, a stalk of it in each hand
	[Vector3(0.204, 0.040, -0.372), Vector3(-0.60, 0.34, -0.72), Vector3(0.22, 0.94, 0.26), STALK, 0.20],
	[Vector3(-0.204, 0.044, -0.372), Vector3(0.60, 0.34, -0.72), Vector3(-0.22, 0.94, 0.26), STALK, 0.20]]

const MOVES := {
	# overhand: up and back past her ear, over, and all of her small arm goes after it, down across her
	"toss": [
		[[0.035, 0.42, 0.68], 0.30, [
			[0.0, Vector3(0.186, -0.134, -0.338), Vector3(-0.36, 0.44, -0.82), Vector3(0.84, 0.32, -0.22), KEEP, 0.3],
			[0.054, Vector3(0.262, -0.006, -0.284), Vector3(0.40, 0.86, -0.28), Vector3(0.42, -0.10, 0.80), KEEP, 0.7],
			[0.091, Vector3(0.236, 0.068, -0.298), Vector3(0.28, 0.92, 0.26), Vector3(-0.86, 0.16, 0.42), KEEP, 1.0],
			[0.133, Vector3(0.170, 0.036, -0.392), Vector3(0.02, 0.76, -0.64), Vector3(-0.98, 0.06, 0.10), FLUNG, 0.9],
			[0.175, Vector3(0.100, -0.078, -0.428), Vector3(-0.16, -0.14, -0.96), Vector3(-0.90, 0.38, 0.12), FLUNG, 0.7],
			[0.240, Vector3(0.012, -0.176, -0.384), Vector3(-0.42, -0.56, -0.71), Vector3(-0.62, 0.74, -0.12), LIMP, 0.5],
			[0.340, Vector3(0.022, -0.206, -0.340), Vector3(-0.60, -0.26, -0.75), Vector3(-0.10, 0.94, -0.30), LIMP, 0.3],
			[0.500, Vector3(0.142, -0.186, -0.342), Vector3(-0.56, 0.14, -0.82), Vector3(0.62, 0.62, -0.36), OPEN, 0.2]]],
		[[0.040, 0.40, 0.72], 0.26, [
			[0.0, Vector3(-0.166, -0.154, -0.356), Vector3(0.40, 0.28, -0.87), Vector3(0.80, 0.52, 0.16), EASY, 0.2],
			[0.070, Vector3(-0.136, -0.096, -0.424), Vector3(0.26, 0.40, -0.88), Vector3(0.70, 0.60, 0.30), WIDE, 0.4],
			[0.130, Vector3(-0.166, -0.124, -0.368), Vector3(0.34, 0.30, -0.89), Vector3(0.74, 0.60, 0.22), EASY, 0.5],
			[0.210, Vector3(-0.232, -0.196, -0.262), Vector3(0.36, 0.22, -0.90), Vector3(0.78, 0.54, 0.16), LIMP, 0.6],
			[0.360, Vector3(-0.206, -0.190, -0.300), Vector3(0.42, 0.20, -0.88), Vector3(0.80, 0.52, 0.10), EASY, 0.3]]]],
	# every seed of hers: both hands out to them, lifting, and shut and drawn in as they go
	Kit.ALT: [
		[[0.10, 0.66, 1.06], 0.54, [
			[0.0, Vector3(0.166, -0.176, -0.350), Vector3(-0.42, 0.20, -0.88), Vector3(0.84, 0.34, -0.32), EASY, 0.2],
			[0.150, Vector3(0.158, -0.118, -0.420), Vector3(-0.22, 0.26, -0.94), Vector3(0.94, 0.20, -0.18), OPEN, 0.4],
			[0.400, Vector3(0.148, -0.074, -0.432), Vector3(-0.18, 0.50, -0.85), Vector3(0.95, 0.16, -0.10), WIDE, 0.5],
			[0.475, Vector3(0.144, -0.092, -0.412), Vector3(-0.28, 0.46, -0.84), Vector3(0.88, 0.34, -0.10), SHUT, 0.5],
			[0.560, Vector3(0.108, -0.158, -0.336), Vector3(-0.52, 0.38, -0.76), Vector3(0.60, 0.72, -0.06), SHUT, 0.5],
			[0.720, Vector3(0.124, -0.164, -0.342), Vector3(-0.52, 0.32, -0.79), Vector3(0.66, 0.62, -0.18), LIMP, 0.3],
			[0.900, Vector3(0.162, -0.156, -0.350), Vector3(-0.50, 0.26, -0.82), Vector3(0.78, 0.38, -0.36), OPEN, 0.2]]],
		[[0.12, 0.68, 1.10], 0.56, [
			[0.0, Vector3(-0.166, -0.172, -0.350), Vector3(0.42, 0.22, -0.88), Vector3(-0.10, 0.90, 0.20), EASY, 0.2],
			[0.165, Vector3(-0.158, -0.112, -0.416), Vector3(0.22, 0.28, -0.94), Vector3(-0.94, 0.24, -0.16), OPEN, 0.4],
			[0.415, Vector3(-0.148, -0.066, -0.428), Vector3(0.18, 0.52, -0.84), Vector3(-0.95, 0.18, -0.08), WIDE, 0.5],
			[0.490, Vector3(-0.144, -0.086, -0.408), Vector3(0.28, 0.48, -0.83), Vector3(-0.88, 0.36, -0.08), SHUT, 0.5],
			[0.580, Vector3(-0.112, -0.150, -0.334), Vector3(0.52, 0.40, -0.75), Vector3(-0.50, 0.80, 0.02), SHUT, 0.5],
			[0.760, Vector3(-0.146, -0.166, -0.338), Vector3(0.48, 0.28, -0.83), Vector3(0.30, 0.90, 0.10), LIMP, 0.3],
			[0.940, Vector3(-0.170, -0.166, -0.345), Vector3(0.44, 0.20, -0.88), Vector3(0.76, 0.58, 0.10), EASY, 0.2]]]],
	# both hands together, and drawn apart with the strands and the big pod swelling between them; the left one lets go
	# and is held out for balance, the right one whirls it past her side, faster and faster, and over the top it goes
	Kit.ONE: [
		[[0.05, 0.94, 1.26], 0.86, [
			[0.0, Vector3(0.140, -0.150, -0.350), Vector3(-0.56, 0.20, -0.80), Vector3(0.40, 0.86, -0.20), PINCH, 0.2],
			[0.090, Vector3(0.092, -0.122, -0.372), Vector3(-0.70, 0.20, -0.68), Vector3(0.10, 0.98, 0.10), PINCH, 0.4],
			[0.200, Vector3(0.196, -0.100, -0.362), Vector3(-0.52, 0.22, -0.82), Vector3(0.06, 0.98, 0.16), STALK, 0.5],
			[0.300, Vector3(0.226, -0.140, -0.338), Vector3(-0.24, 0.02, -0.97), Vector3(-0.06, 0.99, 0.08), FIST, 0.6],
			[0.400, Vector3(0.236, -0.072, -0.304), Vector3(-0.10, 0.50, -0.86), Vector3(-0.10, 0.84, 0.52), FIST, 0.7],
			[0.480, Vector3(0.212, -0.052, -0.366), Vector3(-0.14, 0.18, -0.97), Vector3(-0.12, 0.98, 0.14), FIST, 0.7],
			[0.560, Vector3(0.216, -0.126, -0.350), Vector3(-0.14, -0.20, -0.97), Vector3(-0.10, 0.97, -0.22), FIST, 0.7],
			[0.630, Vector3(0.236, -0.030, -0.290), Vector3(0.06, 0.66, -0.75), Vector3(-0.24, 0.72, 0.62), FIST, 0.9],
			[0.700, Vector3(0.184, 0.040, -0.392), Vector3(0.02, 0.70, -0.71), Vector3(-0.70, 0.50, 0.46), FLUNG, 0.9],
			[0.755, Vector3(0.104, -0.070, -0.436), Vector3(-0.16, -0.14, -0.97), Vector3(-0.90, 0.38, 0.12), FLUNG, 0.7],
			[0.840, Vector3(0.014, -0.180, -0.388), Vector3(-0.42, -0.56, -0.71), Vector3(-0.62, 0.74, -0.12), LIMP, 0.5],
			[0.960, Vector3(0.030, -0.206, -0.342), Vector3(-0.60, -0.26, -0.75), Vector3(-0.10, 0.94, -0.30), LIMP, 0.3],
			[1.160, Vector3(0.146, -0.184, -0.342), Vector3(-0.56, 0.14, -0.82), Vector3(0.62, 0.62, -0.36), OPEN, 0.2]]],
		[[0.05, 0.96, 1.30], 0.80, [
			[0.0, Vector3(-0.140, -0.150, -0.350), Vector3(0.56, 0.20, -0.80), Vector3(-0.20, 0.94, 0.10), PINCH, 0.2],
			[0.100, Vector3(-0.090, -0.120, -0.376), Vector3(0.70, 0.20, -0.68), Vector3(-0.10, 0.98, 0.10), PINCH, 0.4],
			[0.200, Vector3(-0.190, -0.104, -0.366), Vector3(0.52, 0.22, -0.82), Vector3(-0.06, 0.98, 0.16), STALK, 0.5],
			[0.275, Vector3(-0.224, -0.092, -0.372), Vector3(0.24, 0.34, -0.91), Vector3(0.40, 0.88, 0.22), WIDE, 0.6],
			[0.450, Vector3(-0.226, -0.128, -0.356), Vector3(0.26, 0.24, -0.93), Vector3(0.66, 0.72, 0.18), WIDE, 0.6],
			[0.580, Vector3(-0.196, -0.108, -0.396), Vector3(0.22, 0.30, -0.93), Vector3(0.70, 0.66, 0.24), EASY, 0.5],
			[0.670, Vector3(-0.146, -0.080, -0.430), Vector3(0.22, 0.38, -0.90), Vector3(0.70, 0.62, 0.30), WIDE, 0.5],
			[0.780, Vector3(-0.232, -0.194, -0.268), Vector3(0.36, 0.22, -0.90), Vector3(0.78, 0.54, 0.16), LIMP, 0.6],
			[1.000, Vector3(-0.204, -0.188, -0.302), Vector3(0.42, 0.20, -0.88), Vector3(0.80, 0.52, 0.10), EASY, 0.3]]]],
	# gathers both hands in small round something nobody sees yet, dips, and opens them to the sky
	Kit.ULTIMATE: [
		[[0.16, 1.04, 1.34], 1.10, [
			[0.0, Vector3(0.160, -0.164, -0.346), Vector3(-0.52, 0.26, -0.81), Vector3(0.74, 0.46, -0.30), EASY, 0.2],
			[0.300, Vector3(0.094, -0.150, -0.340), Vector3(-0.50, 0.56, -0.66), Vector3(0.40, 0.70, 0.50), PINCH, 0.4],
			[0.560, Vector3(0.080, -0.136, -0.332), Vector3(-0.46, 0.64, -0.62), Vector3(0.40, 0.66, 0.60), PINCH, 0.5],
			[0.760, Vector3(0.086, -0.188, -0.324), Vector3(-0.48, 0.56, -0.68), Vector3(0.44, 0.70, 0.46), SHUT, 0.5],
			[0.930, Vector3(0.160, -0.014, -0.382), Vector3(-0.12, 0.88, -0.46), Vector3(0.84, 0.24, 0.40), OPEN, 0.5],
			[1.060, Vector3(0.196, 0.050, -0.376), Vector3(-0.22, 0.86, -0.46), Vector3(0.70, 0.40, 0.50), WIDE, 0.4]]],
		[[0.18, 1.06, 1.36], 1.10, [
			[0.0, Vector3(-0.164, -0.164, -0.346), Vector3(0.50, 0.26, -0.82), Vector3(0.50, 0.80, 0.10), EASY, 0.2],
			[0.320, Vector3(-0.094, -0.142, -0.342), Vector3(0.50, 0.58, -0.64), Vector3(-0.36, 0.72, 0.52), PINCH, 0.4],
			[0.580, Vector3(-0.080, -0.128, -0.334), Vector3(0.46, 0.66, -0.60), Vector3(-0.38, 0.66, 0.62), PINCH, 0.5],
			[0.780, Vector3(-0.086, -0.180, -0.326), Vector3(0.48, 0.58, -0.66), Vector3(-0.42, 0.70, 0.48), SHUT, 0.5],
			[0.955, Vector3(-0.160, -0.004, -0.382), Vector3(0.12, 0.88, -0.46), Vector3(-0.84, 0.24, 0.40), OPEN, 0.5],
			[1.080, Vector3(-0.196, 0.062, -0.376), Vector3(0.22, 0.86, -0.46), Vector3(-0.70, 0.40, 0.50), WIDE, 0.4]]]],
	# when nothing happens: she holds the seed up to look at it, and touches it with one finger, twice
	"idle": [
		[[0.9, 3.4, 4.4], 0.0, [
			[0.0, Vector3(0.166, -0.154, -0.350), Vector3(-0.50, 0.24, -0.83), Vector3(0.80, 0.32, -0.42), CUP, 0.2],
			[1.1, Vector3(0.124, -0.140, -0.352), Vector3(-0.56, 0.28, -0.78), Vector3(0.74, 0.36, -0.44), CUP, 0.3],
			[2.1, Vector3(0.120, -0.136, -0.350), Vector3(-0.58, 0.26, -0.77), Vector3(0.76, 0.28, -0.46), CUP, 0.3],
			[3.0, Vector3(0.132, -0.128, -0.350), Vector3(-0.50, 0.32, -0.80), Vector3(0.80, 0.36, -0.36), CUP, 0.3],
			[3.8, Vector3(0.166, -0.154, -0.350), Vector3(-0.50, 0.24, -0.83), Vector3(0.80, 0.32, -0.42), CUP, 0.2]]],
		[[0.7, 3.2, 4.3], 0.0, [
			[0.0, Vector3(-0.172, -0.164, -0.345), Vector3(0.44, 0.22, -0.87), Vector3(0.80, 0.52, 0.10), EASY, 0.2],
			[1.0, Vector3(-0.096, -0.100, -0.345), Vector3(0.84, 0.02, -0.54), Vector3(0.20, 0.96, 0.18), POINT, 0.5],
			[1.45, Vector3(-0.060, -0.094, -0.340), Vector3(0.86, -0.10, -0.50), Vector3(0.10, 0.98, 0.14), POINT, 0.6],
			[1.80, Vector3(-0.092, -0.092, -0.342), Vector3(0.84, 0.04, -0.54), Vector3(0.16, 0.96, 0.20), POINT, 0.5],
			[2.20, Vector3(-0.060, -0.092, -0.340), Vector3(0.86, -0.12, -0.50), Vector3(0.10, 0.98, 0.12), POINT, 0.6],
			[2.70, Vector3(-0.124, -0.104, -0.356), Vector3(0.66, 0.16, -0.73), Vector3(0.40, 0.88, 0.22), WIDE, 0.4],
			[3.60, Vector3(-0.170, -0.162, -0.345), Vector3(0.44, 0.22, -0.87), Vector3(0.80, 0.52, 0.10), EASY, 0.2]]]],
}
const TOUCHES := [1.50, 2.25] # seconds into the idle at which her finger is on the seed

var filling := false
var floating := false
var by := Vector3.ZERO ## radians she hangs over, under the seed head
var pace := 1.0 ## attack speed: back for the next one sooner
var touched := false ## her finger is on the seed, this very picture

var _fill := 0.0
var _float := 0.0


func _init(body: Node3D, figure: Node3D, player: Node) -> void:
	super(body, figure, player, "sella")
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	hold("rest", REST)
	hold("fill", FILL)
	hold("hang", HANG)
	teach(MOVES)


func _new_life() -> void:
	_fill = 0.0
	_float = 0.0


func show(dt: float) -> void:
	if playing("toss") and since.toss > RELEASE:
		since.toss += dt * (pace - 1.0)
	tick(dt)
	_fill = move_toward(_fill, 1.0 if filling else 0.0, dt * (4.0 if filling else 3.4))
	_float = move_toward(_float, 1.0 if floating else 0.0, dt * (3.6 if floating else 2.6))
	arms.loose = 0.38
	swing_by(0.030 * (1.0 - 0.6 * _fill))
	if filling or floating:
		rest_t = 0.0
	var was := fmod(rest_t - dt, 12.0) - 4.0
	var idle := fmod(rest_t, 12.0) - 4.0
	touched = TOUCHES.any(func(at: float) -> bool: return was < at and idle >= at)
	var fill := smoothstep(0.0, 1.0, _fill)
	var float_ := smoothstep(0.0, 1.0, _float)
	for i in 2:
		var held: Array = between(_said[["rest", i]], _said[["fill", i]], fill)
		held = between(held, _said[["hang", i]], float_)
		arms.middle[i] = _said[["rest", i]][0].lerp(held[0], maxf(fill, float_) * 0.5)
		held = breathing(i, held, 1.0 - 0.3 * fill, (0.45 if i == 0 else 1.0) * (1.0 - 0.8 * float_))
		if _fill > 0.0:
			held = _shaking(i, held, fill)
		if _float > 0.0:
			held = _hanging(i, held, float_)
		if idle > 0.0:
			held = in_move("idle", i, idle, held)
		give(i, acted(i, held))
	arms.step(_player, dt)


## Her left hand shakes its sleeve out over the right one, the fingers rub, the cup takes it.
func _shaking(i: int, held: Array, k: float) -> Array:
	arms.quick[i] = maxf(arms.quick[i], 0.45 * k)
	var beat := clock * TAU * 2.5
	if i == 0:
		held[0] += Vector3(0, 0.0045 * sin(beat - 1.3), 0) * k
		return held
	held[0] += Vector3(0.004 * sin(beat * 0.5), 0.013 * sin(beat), 0) * k
	held[1] = Quaternion.from_euler(Vector3(0, 0, 0.20 * sin(beat - 0.5)) * k) * (held[1] as Quaternion)
	for f in 4:
		held[2][f * 2] += 11.0 * sin(beat - f * 0.8) * k
		held[2][f * 2 + 1] += 9.0 * sin(beat - f * 0.8 - 0.6) * k
	return held


## Under the seed head her hands are behind as it goes and swing on past as it stops, and each pulls in its turn.
func _hanging(i: int, held: Array, k: float) -> Array:
	var turn := sin(clock * 1.55 + PI * i)
	held[0] += Vector3(-by.x * 0.22, 0.016 * turn + absf(by.x) * (0.03 if (by.x > 0.0) == (i == 0) else -0.03), -by.z * 0.16 - 0.006 * turn) * k
	held[1] = Quaternion.from_euler(Vector3(by.z * 0.5 + 0.05 * turn, 0, -by.x * 0.6 + 0.05 * sin(clock * 1.1 + i)) * k) * (held[1] as Quaternion)
	for f in 4: # a finger at a time takes hold anew
		var again := maxf(0.0, sin(clock * 1.55 + PI * i - 1.2 - f * 0.35))
		held[2][f * 2] -= 9.0 * again * again * k
		held[2][f * 2 + 1] -= 7.0 * again * again * k
	return held


## Her hands are still up at the stalks, or on their way down from there.
func hangs() -> bool:
	return _float > 0.25


# ---- what she does

func threw() -> void:
	start("toss", 0.0, 0.065)


func does(slot: int, t: float) -> void:
	start(slot, t, 0.09, 0.10 if playing("toss") and since.toss < 0.3 else 0.0)


## What was only begun has ended: nothing came of it.
func ended(slot: int) -> void:
	if CUT.has(slot) and playing(slot) and since[slot] < CUT[slot]:
		stop(slot)
