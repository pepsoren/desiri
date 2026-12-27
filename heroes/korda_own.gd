extends RefCounted
## What Korda's own hands do in their own view: one performer with a length of tape between two hands. This says only
## where hands, elbows and fingers should be; korda_arms.gd takes them there on springs, shoulder first and fingers
## last, and korda_strand.gd is the tape. First side: exact and even. Far side: thrown, swinging past, never still.
## heroes/korda_body.gd tells it what they do. All places in metres from the eyes (right, up, back).

const Kit := preload("res://abilities/kit.gd")
const Keys := preload("res://motion/curve.gd")
const Turns := preload("res://motion/turns.gd")
const Springs := preload("res://motion/springs.gd")
const Rig := preload("res://motion/rig.gd")
const Arms := preload("res://heroes/korda_arms.gd")
const Strand := preload("res://heroes/korda_strand.gd")

const AIMING := 0.45 # seconds the hands stay up after a needle
const AHEAD := 0.043 # seconds a wrist is told early, so that it is there in time
const TURNED := 0.012 # and a hand's turn, so that it comes a little after
const CLOSED := -0.004 # and its fingers: later still
const BREAKS := 0.85 # seconds what is left of a broken thread is seen
const FAR_AGAIN := 1.15 # seconds: within this of the last, a Lash comes back the other way

# Fingers, in degrees more than the model has them. For index, middle, ring and little finger: the knuckle and the
# middle joint; then how far they are spread; and the thumb: to the index finger, under the palm, bent.
const HOLD := [30, 44, 22, 34, 24, 34, 28, 36, 3, 8, 32, 22] # the tape between finger and thumb, at ease
const HOLD_TOO := [34, 48, 26, 38, 30, 40, 36, 44, 2, 8, 34, 24]
const COCK := [46, 58, 40, 56, 44, 58, 48, 60, 0, 12, 40, 34] # wound up against the thumb
const FLICK := [-10, 0, -6, 4, 26, 34, 34, 42, 5, -6, 12, 8] # two fingers snapped out
const LOOSE := [10, 26, 4, 20, 14, 34, 20, 40, 7, 0, 18, 24] # the far side: open, restless
const LOOSE_TOO := [2, 14, 8, 22, 6, 20, 12, 26, 8, -6, 10, 16]
const HOOK := [30, 66, 28, 64, 30, 62, 32, 58, 3, 6, 22, 28] # drawn, about to strike
const WIDE := [-14, 4, -12, 4, -10, 6, -12, 6, 12, -18, -6, 0] # flung open
const OPEN := [0, 10, 3, 12, 6, 16, 8, 20, 7, -8, 8, 12] # let go of something, at ease
const GRASP := [24, 36, 24, 36, 26, 38, 28, 40, 3, 2, 22, 22] # round the side of a case
const PINCH := [42, 46, 36, 48, 42, 54, 48, 56, 1, 10, 36, 28] # a strip between finger and thumb
const CUP := [20, 26, 22, 28, 24, 30, 28, 34, 4, -2, 14, 14]
const CLAW := [34, 72, 32, 70, 34, 68, 38, 66, 9, 2, 26, 34]

# At rest: [wrist, knuckles, thumb's side, fingers, elbow out], right and left.
const REST := [
	[[Vector3(0.208, -0.150, -0.425), Vector3(-0.32, 0.30, -0.90), Vector3(-0.42, 0.84, 0.34), HOLD, 0.12],
	[Vector3(-0.218, -0.166, -0.410), Vector3(0.33, 0.28, -0.90), Vector3(0.44, 0.83, 0.34), HOLD_TOO, 0.10]],
	[[Vector3(0.240, -0.128, -0.420), Vector3(-0.42, 0.02, -0.90), Vector3(-0.66, 0.66, 0.36), LOOSE, 0.55],
	[Vector3(-0.258, -0.176, -0.395), Vector3(0.32, 0.22, -0.92), Vector3(-0.10, 0.93, 0.32), LOOSE_TOO, 0.15]]]
const FIRING := [ # needles: both up
	[Vector3(0.205, -0.140, -0.425), Vector3(-0.22, 0.14, -0.96), Vector3(-0.50, 0.78, 0.36), HOLD, 0.25],
	[Vector3(-0.212, -0.146, -0.415), Vector3(0.23, 0.14, -0.96), Vector3(0.50, 0.78, 0.36), HOLD, 0.25]]
const WINDS := [ # the first side: the left holds the reel's end, the right winds about it
	[Vector3(0.085, -0.125, -0.450), Vector3(-0.62, 0.22, -0.75), Vector3(-0.34, 0.86, 0.38), PINCH, 0.45],
	[Vector3(-0.150, -0.160, -0.430), Vector3(0.56, 0.34, -0.76), Vector3(0.40, 0.82, 0.40), PINCH, 0.20]]
const HAULS := [ # the far one: pulled in hand over hand
	[Vector3(0.145, -0.174, -0.440), Vector3(-0.36, 0.08, -0.93), Vector3(-0.56, 0.74, 0.36), GRASP, 0.55],
	[Vector3(-0.155, -0.179, -0.440), Vector3(0.36, 0.08, -0.93), Vector3(0.56, 0.74, 0.36), GRASP, 0.55]]

## A hand's round from one needle to its next, by the share of the time between them: out, over, back low, wound up.
## [share, right, up, back, (tilted up, rolled in)] added to FIRING; x and the roll are the right hand's.
const ROUND := [
	[0.0, Vector3(-0.042, 0.018, -0.105), Vector3(-0.30, 0.10, 0.0)],
	[0.10, Vector3(-0.052, 0.040, -0.125), Vector3(-0.42, 0.14, 0.06)],
	[0.28, Vector3(-0.010, 0.012, -0.045), Vector3(0.05, 0.05, 0.0)],
	[0.52, Vector3(0.030, -0.024, 0.045), Vector3(0.20, -0.08, -0.10)],
	[0.78, Vector3(0.034, 0.018, 0.092), Vector3(0.52, -0.16, -0.16)],
	[0.90, Vector3(0.026, 0.030, 0.082), Vector3(0.56, -0.16, -0.12)],
	[1.0, Vector3(-0.030, 0.022, -0.075), Vector3(-0.10, 0.06, 0.0)]]

# A move, for each hand: how much of it [in by, out from, gone by], until when it is quick, and
# [[seconds, wrist, knuckles, thumb's side, fingers, elbow out], ...]
const MOVES := {
	# the Lash: drawn across them to the left shoulder, elbow up, and whipped out past the right one
	"lash": [
		[[0.075, 0.40, 0.66], 0.30, [
			[0.0, Vector3(0.140, -0.110, -0.390), Vector3(-0.66, 0.24, -0.71), Vector3(-0.30, 0.86, 0.40), HOOK, 0.6],
			[0.075, Vector3(-0.030, -0.145, -0.345), Vector3(-0.90, 0.16, -0.40), Vector3(-0.05, 0.86, 0.50), CLAW, 1.0],
			[0.117, Vector3(0.105, -0.142, -0.470), Vector3(-0.34, 0.08, -0.94), Vector3(-0.30, 0.88, 0.36), HOOK, 0.9],
			[0.165, Vector3(0.330, -0.085, -0.500), Vector3(0.52, 0.34, -0.78), Vector3(-0.36, 0.90, 0.24), WIDE, 0.6],
			[0.250, Vector3(0.425, -0.120, -0.420), Vector3(0.66, 0.16, -0.72), Vector3(-0.20, 0.96, 0.10), WIDE, 0.4],
			[0.420, Vector3(0.350, -0.185, -0.380), Vector3(0.14, 0.24, -0.96), Vector3(-0.40, 0.86, 0.30), LOOSE, 0.3]]],
		[[0.05, 0.36, 0.62], 0.28, [
			[0.0, Vector3(-0.230, -0.180, -0.420), Vector3(0.44, 0.30, -0.85), Vector3(0.40, 0.86, 0.30), PINCH, 0.2],
			[0.085, Vector3(-0.170, -0.195, -0.475), Vector3(0.54, 0.26, -0.80), Vector3(0.30, 0.90, 0.30), PINCH, 0.3],
			[0.180, Vector3(-0.320, -0.215, -0.320), Vector3(0.20, 0.34, -0.92), Vector3(0.30, 0.88, 0.36), CLAW, 0.7],
			[0.300, Vector3(-0.300, -0.190, -0.350), Vector3(0.24, 0.42, -0.88), Vector3(0.20, 0.88, 0.40), LOOSE_TOO, 0.4]]]],
	# and back: from high on the right down across them
	"lash_back": [
		[[0.075, 0.38, 0.66], 0.30, [
			[0.0, Vector3(0.330, -0.060, -0.390), Vector3(0.10, 0.60, -0.79), Vector3(-0.40, 0.76, 0.50), HOOK, 0.5],
			[0.075, Vector3(0.345, 0.020, -0.320), Vector3(0.30, 0.86, -0.41), Vector3(-0.56, 0.52, 0.64), CLAW, 0.9],
			[0.117, Vector3(0.215, -0.105, -0.490), Vector3(-0.06, 0.12, -0.99), Vector3(-0.66, 0.70, 0.30), HOOK, 0.9],
			[0.165, Vector3(-0.010, -0.170, -0.500), Vector3(-0.66, -0.06, -0.75), Vector3(-0.56, 0.72, 0.40), WIDE, 0.8],
			[0.250, Vector3(-0.085, -0.215, -0.420), Vector3(-0.84, -0.16, -0.52), Vector3(-0.42, 0.78, 0.46), WIDE, 0.7],
			[0.420, Vector3(0.090, -0.200, -0.390), Vector3(-0.60, 0.12, -0.79), Vector3(-0.44, 0.80, 0.40), LOOSE, 0.5]]],
		[[0.05, 0.36, 0.64], 0.28, [
			[0.0, Vector3(-0.250, -0.170, -0.400), Vector3(0.40, 0.34, -0.85), Vector3(0.40, 0.86, 0.30), PINCH, 0.2],
			[0.085, Vector3(-0.215, -0.150, -0.455), Vector3(0.46, 0.34, -0.82), Vector3(0.36, 0.86, 0.34), PINCH, 0.3],
			[0.180, Vector3(-0.365, -0.110, -0.330), Vector3(0.10, 0.56, -0.82), Vector3(0.36, 0.76, 0.54), CLAW, 0.8],
			[0.300, Vector3(-0.335, -0.140, -0.350), Vector3(0.18, 0.50, -0.85), Vector3(0.30, 0.80, 0.50), LOOSE_TOO, 0.5]]]],
	# the Loop: the machine lies in the palm, swung back low and tossed up and away; the left hand pays the tape out
	Kit.ONE: [
		[[0.065, 0.44, 0.72], 0.30, [
			[0.0, Vector3(0.200, -0.165, -0.390), Vector3(-0.24, 0.10, -0.96), Vector3(0.40, 0.90, 0.10), GRASP, 0.2],
			[0.048, Vector3(0.232, -0.205, -0.330), Vector3(-0.16, -0.16, -0.97), Vector3(0.62, 0.78, 0.00), GRASP, 0.1],
			[0.126, Vector3(0.175, -0.125, -0.500), Vector3(-0.14, 0.28, -0.95), Vector3(0.70, 0.70, 0.20), CUP, 0.2],
			[0.215, Vector3(0.175, -0.030, -0.530), Vector3(0.00, 0.72, -0.69), Vector3(0.50, 0.62, 0.60), WIDE, 0.3],
			[0.320, Vector3(0.200, -0.045, -0.480), Vector3(-0.10, 0.70, -0.70), Vector3(0.10, 0.76, 0.64), OPEN, 0.3],
			[0.500, Vector3(0.205, -0.130, -0.430), Vector3(-0.34, 0.44, -0.83), Vector3(-0.30, 0.84, 0.44), OPEN, 0.2]]],
		[[0.05, 0.40, 0.68], 0.26, [
			[0.0, Vector3(-0.180, -0.165, -0.415), Vector3(0.50, 0.26, -0.82), Vector3(0.44, 0.84, 0.30), PINCH, 0.2],
			[0.060, Vector3(-0.150, -0.150, -0.450), Vector3(0.56, 0.26, -0.79), Vector3(0.40, 0.84, 0.36), PINCH, 0.3],
			[0.190, Vector3(-0.255, -0.200, -0.350), Vector3(0.34, 0.20, -0.92), Vector3(0.50, 0.84, 0.20), CUP, 0.3],
			[0.400, Vector3(-0.220, -0.175, -0.390), Vector3(0.40, 0.30, -0.86), Vector3(0.46, 0.82, 0.32), HOLD, 0.2]]]],
	# Playback: the strip drawn off the left hand like a bow, back past the ear, and cast after them with the whole arm
	Kit.TWO: [
		[[0.09, 0.52, 0.86], 0.44, [
			[0.0, Vector3(0.090, -0.110, -0.430), Vector3(-0.66, 0.20, -0.72), Vector3(-0.40, 0.82, 0.40), PINCH, 0.6],
			[0.075, Vector3(0.020, -0.142, -0.475), Vector3(-0.72, 0.18, -0.67), Vector3(-0.40, 0.80, 0.44), PINCH, 0.8],
			[0.170, Vector3(0.200, -0.115, -0.350), Vector3(-0.60, 0.26, -0.75), Vector3(-0.52, 0.66, 0.54), PINCH, 1.0],
			[0.250, Vector3(0.320, -0.010, -0.280), Vector3(-0.40, 0.58, -0.71), Vector3(-0.60, 0.44, 0.67), PINCH, 1.0],
			[0.300, Vector3(0.225, -0.075, -0.430), Vector3(-0.18, 0.30, -0.94), Vector3(-0.64, 0.66, 0.40), HOOK, 0.9],
			[0.350, Vector3(0.150, -0.135, -0.575), Vector3(-0.12, -0.02, -0.99), Vector3(-0.74, 0.66, 0.08), WIDE, 0.5],
			[0.440, Vector3(0.110, -0.150, -0.560), Vector3(-0.22, -0.22, -0.95), Vector3(-0.72, 0.68, 0.00), OPEN, 0.4],
			[0.600, Vector3(0.190, -0.150, -0.460), Vector3(-0.36, 0.02, -0.93), Vector3(-0.66, 0.70, 0.26), LOOSE, 0.4]]],
		[[0.05, 0.50, 0.84], 0.44, [
			[0.0, Vector3(-0.170, -0.150, -0.430), Vector3(0.56, 0.30, -0.77), Vector3(0.36, 0.84, 0.40), PINCH, 0.3],
			[0.075, Vector3(-0.145, -0.168, -0.470), Vector3(0.48, 0.18, -0.86), Vector3(0.30, 0.84, 0.44), PINCH, 0.4],
			[0.250, Vector3(-0.180, -0.140, -0.540), Vector3(0.28, 0.24, -0.93), Vector3(0.30, 0.82, 0.48), PINCH, 0.5],
			[0.300, Vector3(-0.180, -0.140, -0.535), Vector3(0.32, 0.28, -0.90), Vector3(0.30, 0.82, 0.48), OPEN, 0.5],
			[0.390, Vector3(-0.330, -0.195, -0.340), Vector3(0.14, 0.36, -0.92), Vector3(0.40, 0.84, 0.36), WIDE, 0.7],
			[0.560, Vector3(-0.290, -0.185, -0.370), Vector3(0.26, 0.36, -0.90), Vector3(0.20, 0.90, 0.36), LOOSE_TOO, 0.3]]]],
	# Last reel: gathered low, drawn up and apart against the threads, clenched together, and flung wide
	Kit.ULTIMATE: [
		[[0.26, 2.05, 2.65], 1.72, [
			[0.0, Vector3(0.130, -0.170, -0.410), Vector3(-0.56, 0.36, -0.75), Vector3(-0.34, 0.84, 0.42), CUP, 0.3],
			[0.38, Vector3(0.095, -0.205, -0.400), Vector3(-0.66, 0.36, -0.66), Vector3(-0.26, 0.82, 0.50), CLAW, 0.5],
			[0.80, Vector3(0.170, -0.175, -0.430), Vector3(-0.46, 0.38, -0.80), Vector3(-0.26, 0.62, 0.74), CUP, 0.7],
			[1.18, Vector3(0.262, -0.150, -0.430), Vector3(-0.34, 0.40, -0.85), Vector3(-0.30, 0.42, 0.86), OPEN, 0.9],
			[1.33, Vector3(0.285, -0.146, -0.420), Vector3(-0.32, 0.42, -0.85), Vector3(-0.32, 0.38, 0.87), OPEN, 1.0],
			[1.445, Vector3(0.130, -0.190, -0.360), Vector3(-0.60, 0.34, -0.72), Vector3(-0.30, 0.66, 0.69), CLAW, 1.0],
			[1.500, Vector3(0.230, -0.120, -0.450), Vector3(-0.10, 0.50, -0.86), Vector3(-0.50, 0.60, 0.62), HOOK, 0.9],
			[1.570, Vector3(0.400, -0.005, -0.500), Vector3(0.50, 0.66, -0.56), Vector3(-0.68, 0.70, 0.24), WIDE, 0.7],
			[1.72, Vector3(0.470, -0.030, -0.440), Vector3(0.60, 0.58, -0.55), Vector3(-0.60, 0.76, 0.20), WIDE, 0.6],
			[2.05, Vector3(0.420, -0.090, -0.420), Vector3(0.34, 0.42, -0.84), Vector3(-0.60, 0.74, 0.30), OPEN, 0.5]]],
		[[0.26, 2.08, 2.70], 1.74, [
			[0.0, Vector3(-0.140, -0.180, -0.400), Vector3(0.56, 0.36, -0.75), Vector3(0.34, 0.84, 0.42), CUP, 0.3],
			[0.40, Vector3(-0.105, -0.215, -0.395), Vector3(0.66, 0.34, -0.67), Vector3(0.26, 0.82, 0.50), CLAW, 0.5],
			[0.84, Vector3(-0.175, -0.185, -0.425), Vector3(0.46, 0.36, -0.81), Vector3(0.26, 0.62, 0.74), CUP, 0.7],
			[1.20, Vector3(-0.268, -0.162, -0.425), Vector3(0.34, 0.38, -0.86), Vector3(0.30, 0.42, 0.86), OPEN, 0.9],
			[1.34, Vector3(-0.292, -0.158, -0.415), Vector3(0.32, 0.40, -0.86), Vector3(0.32, 0.38, 0.87), OPEN, 1.0],
			[1.450, Vector3(-0.140, -0.200, -0.355), Vector3(0.60, 0.33, -0.73), Vector3(0.30, 0.66, 0.69), CLAW, 1.0],
			[1.505, Vector3(-0.235, -0.130, -0.440), Vector3(0.10, 0.50, -0.86), Vector3(0.50, 0.60, 0.62), HOOK, 0.9],
			[1.580, Vector3(-0.410, -0.025, -0.490), Vector3(-0.50, 0.62, -0.60), Vector3(0.68, 0.70, 0.24), WIDE, 0.7],
			[1.74, Vector3(-0.480, -0.050, -0.430), Vector3(-0.60, 0.54, -0.59), Vector3(0.60, 0.76, 0.20), WIDE, 0.6],
			[2.08, Vector3(-0.430, -0.120, -0.410), Vector3(-0.34, 0.40, -0.85), Vector3(0.60, 0.74, 0.30), OPEN, 0.5]]]],
	# at rest, first side: a hand turned over to look at what runs through its fingers
	"idle": [
		[[0.9, 3.9, 5.0], 0.0, [
			[0.0, Vector3(0.205, -0.145, -0.410), Vector3(-0.30, 0.34, -0.89), Vector3(-0.40, 0.84, 0.36), HOLD, 0.2],
			[1.1, Vector3(0.200, -0.150, -0.400), Vector3(-0.30, 0.50, -0.81), Vector3(0.36, 0.72, 0.60), CUP, 0.2],
			[2.4, Vector3(0.185, -0.142, -0.410), Vector3(-0.34, 0.48, -0.81), Vector3(0.44, 0.70, 0.56), CUP, 0.3],
			[3.9, Vector3(0.195, -0.150, -0.405), Vector3(-0.30, 0.50, -0.81), Vector3(0.30, 0.74, 0.60), CUP, 0.2]]],
		[[1.0, 3.9, 5.0], 0.0, [
			[0.0, Vector3(-0.215, -0.165, -0.405), Vector3(0.36, 0.28, -0.89), Vector3(0.44, 0.83, 0.34), HOLD_TOO, 0.1],
			[2.0, Vector3(-0.150, -0.150, -0.430), Vector3(0.56, 0.36, -0.74), Vector3(0.38, 0.82, 0.42), PINCH, 0.2],
			[3.9, Vector3(-0.170, -0.160, -0.415), Vector3(0.52, 0.34, -0.78), Vector3(0.40, 0.83, 0.38), HOLD, 0.1]]]],
	# and on the far one: both stretch open, shiver, and let go
	"idle_far": [
		[[0.35, 2.4, 3.3], 0.0, [
			[0.0, Vector3(0.240, -0.130, -0.410), Vector3(-0.36, 0.20, -0.91), Vector3(-0.60, 0.70, 0.38), LOOSE, 0.6],
			[0.6, Vector3(0.255, -0.135, -0.420), Vector3(-0.16, 0.44, -0.88), Vector3(-0.66, 0.44, 0.60), WIDE, 0.9],
			[2.0, Vector3(0.272, -0.130, -0.415), Vector3(-0.08, 0.50, -0.86), Vector3(-0.70, 0.38, 0.60), WIDE, 1.0],
			[2.4, Vector3(0.245, -0.130, -0.410), Vector3(-0.40, 0.20, -0.89), Vector3(-0.60, 0.70, 0.38), CLAW, 0.7]]],
		[[0.45, 2.3, 3.3], 0.0, [
			[0.0, Vector3(-0.255, -0.165, -0.390), Vector3(0.34, 0.34, -0.88), Vector3(0.10, 0.93, 0.32), LOOSE_TOO, 0.2],
			[0.9, Vector3(-0.255, -0.160, -0.405), Vector3(0.22, 0.42, -0.88), Vector3(0.56, 0.60, 0.56), CLAW, 0.6],
			[2.0, Vector3(-0.262, -0.160, -0.400), Vector3(0.18, 0.42, -0.89), Vector3(0.50, 0.64, 0.56), WIDE, 0.5]]]],
}
## Flip: both hands on one wheel, one over the other, that is held a moment, wound back a little and turned right over.
## [seconds, degrees round it of the right hand, how far out the right and the left one is] about HUB.
const HUB := Vector3(0.0, -0.195, -0.445)
const WHEEL := {
	true: [[0.0, 20, 0.150], [0.085, 78, 0.082], [0.170, 104, 0.080], [0.200, 92, 0.090], [0.300, -10, 0.205], [0.400, -24, 0.240], [0.560, -12, 0.238]],
	false: [[0.0, -20, 0.170], [0.085, -78, 0.082], [0.170, -104, 0.080], [0.200, -92, 0.090], [0.300, 8, 0.185], [0.390, 18, 0.200], [0.520, 8, 0.200]]}
const OVER := [Vector3(-0.78, 0.10, -0.62), Vector3(-0.52, 0.40, 0.75), GRASP] # how the upper right hand is turned, how the lower
const UNDER := [Vector3(-0.66, 0.06, -0.75), Vector3(0.36, 0.86, -0.26), GRASP]
const FLIP_ENDS := {true: [0.36, 0.72], false: [0.34, 0.66]}
const FLIP_QUICK := 0.36

var arms: Arms
var tape: Strand
var rest_t := 0.0 ## Seconds of nothing at all.
var flick := [9.0, 9.0] ## Seconds since a needle left each hand.
var needle := 9.0 ## And since the last one.
var next := 0 ## The hand it leaves from next.

var _body: Node3D
var _player: Node
var _threads: Array[Strand] = []
var _said := {}
var _round: RefCounted
var _round_turn: RefCounted
var _round_fingers := [[0.0, FLICK], [0.13, FLICK], [0.36, OPEN], [0.66, COCK], [0.92, COCK], [1.0, FLICK]]
var _wheel := {}
var _clock := 0.0
var _aim := 0.0
var _wound := 0.0
var _side := 0.0
var _beat := 1.0 / 6.0 # seconds between two needles
var _shots := 0
var _spent := [1.0, 1.0] # how far a hand has given up waiting for its next needle
var _from := [Vector3.ZERO, Vector3.ZERO] # where a hand was told to be as its needle left
var _off := [Vector3.ZERO, Vector3.ZERO] # what is different about this one
var _turn := 0.0 # of the winding
var lash := "lash" ## which way the last Lash went
var _lashed := 9.0
var _was_slot := -1
var _was_into := -1.0
var _to_far := true
var _was_winding := false
var _was_far := false
var _alive := false
var _was_grounded := true
var _fell := 0.0
var _slack := 1.1 # the tape's length by how far the hands are apart
var _let := 9.0 # seconds since the right hand let go of it
var _twitch := 0.0
var _twitch_at := 2.0
var _twitch_of := 0
var _eyes := Transform3D()
var _strung := false # the threads of Last reel hold
var _broke := -1.0 # seconds since they broke
var _crossed := 0.0
var _tails := [[], []]
var _over := [Vector3.ZERO, Vector3.ZERO] # what is left of where a hand was as one thing was cut off by the next
var _over_turn := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _over_t := 9.0
var _over_for := 0.1
var _doing := -2
var _sway := [Springs.Spring.new(1.5, 0.22), Springs.Spring.new(1.7, 0.22)]
var _went := [Vector3.INF, Vector3.INF]


func _init(body: Node3D, figure: Node3D, player: Node) -> void:
	_body = body
	_player = player
	arms = Arms.new(figure, "korda")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	tape = Strand.new(figure.skeleton, 12)
	for f in 4:
		var t := Strand.new(figure.skeleton, 7, f % 2 == 0, f % 2 == 1)
		t.wide = 0.0034 if f % 2 else 0.0
		t.line = 0.0026
		t.weight = 1.2
		t.shown = false
		_threads.append(t)
	var rig := arms.rig
	for i in 2:
		for part in 4:
			_tails[i].append(rig.id["tail%s%d" % ["RL"[i], part + 1]])
		for side in 2:
			_said[["rest", side, i]] = _learn(i, REST[side][i])
		_said[["firing", i]] = _learn(i, FIRING[i])
		_said[["winds", i]] = _learn(i, WINDS[i])
		_said[["hauls", i]] = _learn(i, HAULS[i])
		_said[["over", i]] = _learn(i, [Vector3.ZERO, _mirror(i, OVER[0]), _mirror(i, OVER[1]), OVER[2], 0.9])
		_said[["under", i]] = _learn(i, [Vector3.ZERO, _mirror(i, UNDER[0]), _mirror(i, UNDER[1]), UNDER[2], 0.3])
		for move: Variant in MOVES:
			var keys: Array = MOVES[move][i][2]
			_said[[move, i]] = {"w": MOVES[move][i][0], "quick": MOVES[move][i][1], "keys": keys,
					"at": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z])),
					"lift": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[5], 0, 0])),
					"turn": Turns.through(rig, i, keys.map(func(k: Array) -> Array: return [k[0], k[2], k[3]]))}
	for far: bool in WHEEL:
		_wheel[far] = Keys.through(WHEEL[far].map(func(k: Array) -> Array: return [k[0], k[1], k[2], 0]))
	_round = Keys.through(ROUND.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z]))
	_round_turn = Keys.through(ROUND.map(func(k: Array) -> Array: return [k[0], k[2].x, k[2].y, k[2].z]))


static func _mirror(i: int, v: Vector3) -> Vector3:
	return v if i == 0 else Vector3(-v.x, v.y, v.z)


## [place, turn, fingers, elbow out] of hand `i` held as `how` says.
func _learn(i: int, how: Array) -> Array:
	return [how[0], arms.rig.turned(i, how[1], -(how[2] as Vector3)), how[3], how[4]]


static func _mix(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var out := []
	for n in a.size():
		out.append(lerpf(a[n], b[n], k))
	return out


## `a` on the way to `b`.
static func _between(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0:
		return a
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Quaternion).slerp(b[1], k), _mix(a[2], b[2], k), lerpf(a[3], b[3], k)]


static func _fingers_at(keys: Array, t: float, of: int) -> Array:
	if t <= keys[0][0]:
		return keys[0][of]
	for n in range(1, keys.size()):
		if t < keys[n][0]:
			return _mix(keys[n - 1][of], keys[n][of], smoothstep(keys[n - 1][0], keys[n][0], t))
	return keys[-1][of]


static func _weight(w: Array, t: float) -> float:
	return smoothstep(0.0, w[0], t) * (1.0 - smoothstep(w[1], w[2], t))


## Hand `i` at `t` seconds of a move, on top of how it is held otherwise.
func _in_move(move: Variant, i: int, t: float, held: Array) -> Array:
	var its: Dictionary = _said[[move, i]]
	var k := _weight(its.w, t + 0.012)
	if k <= 0.0:
		return held
	arms.quick[i] = maxf(arms.quick[i], 1.0 - smoothstep(its.quick, its.quick + 0.12, t))
	return _between(held, [its.at.at(t + AHEAD), its.turn.at(t + TURNED), _fingers_at(its.keys, t + CLOSED, 4), its.lift.at(t + AHEAD * 2.0).x], k)


## Hand `i` on the wheel of a Flip.
func _on_wheel(i: int, t: float, held: Array) -> Array:
	var ends: Array = FLIP_ENDS[_to_far]
	var k := smoothstep(0.0, 0.085, t + 0.012) * (1.0 - smoothstep(ends[0], ends[1], t))
	if k <= 0.0:
		return held
	arms.quick[i] = maxf(arms.quick[i], 1.0 - smoothstep(FLIP_QUICK, FLIP_QUICK + 0.14, t))
	var on: Vector3 = _wheel[_to_far].at(t + AHEAD)
	var turned: Vector3 = _wheel[_to_far].at(t + TURNED)
	var a := deg_to_rad(on.x + 180.0 * i)
	var up := deg_to_rad(turned.x + 180.0 * i)
	var high := smoothstep(-0.9, 0.9, sin(up)) # 1 over it, 0 under it
	var spot := HUB + Vector3(cos(a) * 1.12, sin(a) * 0.82, 0.030 * cos(a * 2.0)) * Vector3(on.y, on.y, 1.0)
	spot.y += 0.045 * smoothstep(0.10, 0.20, on.y)
	var way: Array = _between(_said[["under", i]], _said[["over", i]], high)
	var apart := smoothstep(0.09, 0.19, turned.y) # let go of it, the hands open outwards
	var out := Quaternion(Vector3.UP, (-0.62 if i == 0 else 0.62) * apart) * Quaternion(Vector3.RIGHT, 0.35 * apart * sin(up))
	return _between(held, [spot, out * (way[1] as Quaternion), _mix(way[2], WIDE, apart), way[3]], k)


## A needle leaves: from which hand.
func shoot() -> int:
	var i := next
	next = 1 - next
	if needle < 0.4:
		_beat = lerpf(_beat, clampf(needle, 0.07, 0.25), 0.5) if _shots > 1 else clampf(needle, 0.07, 0.25)
		_shots += 1
	else:
		_beat = 1.0 / 6.0
		_shots = 0
	needle = 0.0
	flick[i] = 0.0
	_spent[i] = 0.0
	_from[i] = arms.goal[i]
	# never twice the same: a little further, higher, more to the side; every fourth with more of the arm
	var n := _shots + i * 3
	_off[i] = Vector3(0.016 * sin(n * 2.4), 0.012 * sin(n * 4.1 + 1.0), 0.016 * sin(n * 1.7) - (0.022 if n % 4 == 3 else 0.0))
	arms.quick[i] = 1.0
	tape.pluck(Vector3(0, 1.1, -0.7), 0.85 if i == 0 else 0.15)
	return i


func _needles(i: int, held: Array) -> Array:
	var right := 1.0 - 2.0 * i
	var f: float = flick[i]
	var u := minf(f / (_beat * 2.0), 0.93) # wound up, it waits for its needle
	if f <= flick[1 - i]: # out, and its turn comes only after the other's
		u = minf(u, 0.52)
	var most: float = 1.0 - smoothstep(0.0, 1.0, _spent[i])
	var by: Vector3 = (_round.at(u) * Vector3(1.0, 1.15, 1.17) + (_off[i] as Vector3) * (1.0 - smoothstep(0.2, 0.5, u))) * most
	var turn: Vector3 = _round_turn.at(maxf(0.0, u - 0.03)) * most
	var spot: Vector3 = (held[0] as Vector3) + Vector3(by.x * right, by.y, by.z)
	if f < 0.05:
		spot = (_from[i] as Vector3).lerp(spot, smoothstep(-0.012, 0.045, f))
	arms.quick[i] = maxf(arms.quick[i], most if f < _beat * 2.4 else 0.0)
	var turned := Quaternion.from_euler(Vector3(turn.x, turn.y * right, turn.z * right))
	return [spot, turned * (held[1] as Quaternion), _mix(held[2], _fingers_at(_round_fingers, u, 1), most), float(held[3]) + 0.35 * smoothstep(0.4, 0.8, u) * most]


## `into`: seconds into the move of `slot`, -1 for none. `far`: which side plays.
func show(slot: int, into: float, far: bool, winding: bool, dt: float) -> void:
	_clock += dt
	needle += dt
	_let += dt
	_lashed += dt
	for i in 2:
		flick[i] += dt
		_spent[i] = move_toward(_spent[i], 1.0 if needle > _beat * 1.3 else 0.0, dt * (2.6 if needle > _beat * 1.3 else 9.0))
	if not _alive: # a new life begins with empty hands at rest
		_alive = true
		arms.settle()
		_doing = -2
		_over_t = 9.0
		tape.reset()
		_side = float(far)
	_starts(slot, into, far, winding)
	var flipping := slot == Kit.ALT and into >= 0.0
	var acting := into >= 0.0 and (slot != Kit.WEAPON or far)
	arms.fresh()
	_side = move_toward(_side, float(far), dt * (9.0 if flipping else 4.0))
	arms.loose = _side
	arms.pump = lerpf(0.032, 0.062, _side)
	_aim = move_toward(_aim, 1.0 if needle < AIMING and not acting else 0.0, dt * (14.0 if needle < AIMING else 3.0))
	_wound = move_toward(_wound, 1.0 if winding and not acting else 0.0, dt * 6.0)
	_turn += dt * (13.5 + 2.5 * _side * sin(_clock * 9.0)) * smoothstep(0.0, 1.0, _wound)
	var still: bool = not acting and _aim + _wound <= 0.0 and arms.going < 0.05 and _player.grounded
	rest_t = rest_t + dt if still else 0.0
	var idle := fmod(rest_t, 13.0) - 5.0
	_live(dt)
	var doing := slot if acting else -1
	var cut := doing != _doing and _doing != -2 or acting and into < _was_into
	_doing = doing
	_over_t = 0.0 if cut else _over_t + dt
	if cut:
		_over_for = 0.10 if acting else 0.28
	for i in 2:
		arms.quick[i] = move_toward(arms.quick[i], 0.0, dt * 7.0)
		var side := smoothstep(0.0, 1.0, _side)
		var home := _between(_said[["rest", 0, i]], _said[["rest", 1, i]], side)
		arms.middle[i] = home[0]
		var held := _alive_hand(i, home, side)
		if idle > 0.0:
			held = _in_move("idle_far" if far else "idle", i, idle, held)
			if i == 0 and not far: # what it holds goes from one finger to the next
				held[2] = _run_through(held[2], idle)
			elif far:
				var shiver := smoothstep(0.5, 0.9, idle) * (1.0 - smoothstep(1.7, 2.1, idle))
				held[0] += Vector3(sin(_clock * 47.0 + i), sin(_clock * 39.0 + i * 2.0), 0) * 0.0022 * shiver
		if _wound > 0.0:
			held = _between(held, _winding(i, side), smoothstep(0.0, 1.0, _wound))
			arms.quick[i] = maxf(arms.quick[i], _wound * 0.85)
		if _aim > 0.0 or flick[i] < 0.6:
			held = _between(held, _needles(i, _said[["firing", i]]), maxf(smoothstep(0.0, 1.0, _aim), 1.0 - smoothstep(0.1, 0.4, flick[i]) if not acting else 0.0))
		if flipping:
			held = _on_wheel(i, into, held)
		elif acting:
			held = _in_move(lash if slot == Kit.WEAPON else slot, i, into, held)
			if slot == Kit.ULTIMATE and into < 1.5: # it pulls at them, more and more
				var hard := 0.0045 * smoothstep(0.3, 1.45, into)
				held[0] += Vector3(sin(_clock * 53.0 + i * 2.0), sin(_clock * 61.0 + i), sin(_clock * 43.0 + i)) * hard
		if cut:
			_over[i] = (arms.goal[i] as Vector3) - (held[0] as Vector3)
			_over_turn[i] = ((arms.facing[i] as Quaternion) * (held[1] as Quaternion).inverse()).normalized()
		if _over_t < _over_for:
			var left := 1.0 - smoothstep(0.0, _over_for, _over_t)
			held[0] += (_over[i] as Vector3) * left
			held[1] = Quaternion.IDENTITY.slerp(_over_turn[i], left) * (held[1] as Quaternion)
		arms.goal[i] = held[0]
		arms.facing[i] = held[1]
		for n in Arms.FINGERS:
			arms.fingers[i][n] = held[2][n]
		arms.lift[i] = held[3]
		_swing(i, held[0], dt)
	arms.step(_player, dt)
	_hold_tape(slot if acting else -1, into, idle, far, winding, dt)
	_was_slot = slot if acting else -1
	_was_into = into
	_was_far = far
	_was_winding = winding


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	rest_t = 0.0
	arms.step(_player, dt, dying)
	tape.shown = false
	for t in _threads:
		t.shown = false
	tape.step(Vector3.ZERO, Vector3.ZERO, Transform3D(), Vector3.ZERO, dt)
	for t in _threads:
		t.step(Vector3.ZERO, Vector3.ZERO, Transform3D(), Vector3.ZERO, dt)


## What only happens as something begins or passes a moment.
func _starts(slot: int, into: float, far: bool, winding: bool) -> void:
	var acting := into >= 0.0 and (slot != Kit.WEAPON or far)
	var began := acting and (slot != _was_slot or into < _was_into)
	if began and slot == Kit.WEAPON: # there and back, for as long as they follow each other
		lash = "lash_back" if _lashed < FAR_AGAIN and lash == "lash" else "lash"
		_lashed = 0.0
	if began and slot == Kit.ALT:
		_to_far = not far if into < 0.2 else far
	if acting:
		var passed := func(at_: float) -> bool: return into >= at_ and (began or _was_into < at_)
		match slot:
			Kit.WEAPON:
				if passed.call(0.117):
					_let_go(Vector3(2.0, 0.6, -6.0) if lash == "lash" else Vector3(-1.4, -3.0, -2.5))
			Kit.TWO:
				if passed.call(0.3):
					_let_go(Vector3(-0.6, 0.8, -7.5))
			Kit.ALT:
				if passed.call(0.2):
					tape.pluck(Vector3(0, 2.4 if _to_far else -1.6, 1.0), 0.5, 0.6)
					if _to_far:
						_let_go(Vector3(2.0, 2.4, -1.0))
			Kit.ULTIMATE:
				if passed.call(1.5):
					_let_go(Vector3(3.5, 2.0, -3.0))
			Kit.ONE:
				if passed.call(0.126):
					tape.pluck(Vector3(0, 2.6, -2.6), 0.75, 0.5)
	if _was_winding and not winding and not acting: # wound: pulled tight once
		for i in 2:
			arms.shove(i, Vector3(1.1 - 2.2 * i, 0.4, 0.3) * (1.0 + 0.4 * _side), Vector3(0.0, 0.0, -3.0 + 6.0 * i))
		tape.pluck(Vector3(0, 1.8, 0), 0.5, 0.5)


## The right hand lets the tape go, `by` metres a second.
func _let_go(by: Vector3) -> void:
	_let = 0.0
	tape.held[1] = 0.0
	tape.pluck(by, 1.0, 0.75)


## In the air the arms float up and out, landing drives them down; and now and then something in the far side jerks.
func _live(dt: float) -> void:
	var down: bool = _player.grounded
	var v: float = (_player.velocity as Vector3).y
	if down and not _was_grounded:
		var hard := clampf(_fell, 0.0, 14.0)
		for i in 2:
			arms.shove(i, Vector3((0.018 - 0.036 * i) * hard, -0.075 * hard, -0.03 * hard), Vector3(-0.30 * hard, 0, 0))
		tape.pluck(Vector3(0, -0.2 * hard, 0), 0.5, 0.8)
	elif not down and _was_grounded and v > 3.0:
		for i in 2:
			arms.shove(i, Vector3(0, -0.45, 0.10), Vector3(-1.6, 0, 0))
	_was_grounded = down
	_fell = maxf(0.0, -v) if not down else 0.0
	_twitch = maxf(0.0, _twitch - dt)
	if _side > 0.5 and _clock > _twitch_at:
		_twitch_at = _clock + 1.1 + 1.7 * absf(sin(_clock * 12.7))
		_twitch = 0.16
		_twitch_of = int(_clock * 7.0) % 8
		var i := _twitch_of % 2
		arms.shove(i, Vector3(0.10 - 0.2 * i, 0.12, 0.05), Vector3(1.6, -1.2 + 2.4 * i, 1.4 - 2.8 * i))


## A hand that does nothing: breath, the tape that runs through its fingers, and what being off the ground does.
func _alive_hand(i: int, home: Array, side: float) -> Array:
	var right := 1.0 - 2.0 * i
	var t := _clock + i * 1.9
	var small := lerpf(1.0, 2.4, side)
	var by := Vector3(sin(t * 0.83) * 0.0035, sin(t * 1.31 + i) * 0.0045, sin(t * 0.67 + 1.0) * 0.004) * small
	by += Vector3(sin(t * 2.3), sin(t * 3.1 + 2.0), 0) * 0.0022 * side
	var turn := Vector3(sin(t * 1.1) * 0.030, sin(t * 0.71 + 0.6) * 0.034, sin(t * 0.93 + 2.0) * 0.036) * small
	if not _player.grounded:
		var v: float = (_player.velocity as Vector3).y
		var up := clampf(-v * 0.10 + 0.35, 0.0, 1.0)
		by += Vector3(right * 0.040, 0.034, 0.030) * up
		turn += Vector3(0.22, 0, -right * 0.20) * up
	var its: Array = (home[2] as Array).duplicate()
	for f in 4: # one finger after the other gives a little to what runs through them
		var wave := sin(_clock * lerpf(2.1, 3.7, side) - f * 0.85 + i * 2.4)
		its[f * 2] += wave * lerpf(3.4, 6.0, side)
		its[f * 2 + 1] += wave * lerpf(4.4, 8.0, side)
	its[10] += 3.0 * sin(_clock * 2.1 + i)
	if _twitch > 0.0 and _twitch_of % 2 == i:
		var f := _twitch_of / 2
		its[f * 2] += 26.0
		its[f * 2 + 1] += 34.0
	return [(home[0] as Vector3) + by, Quaternion.from_euler(turn) * (home[1] as Quaternion), its, home[3]]


## The tape wound back. First side: one hand goes round the other, even as a reel. Far side: hauled in hand over hand.
func _winding(i: int, side: float) -> Array:
	var right := 1.0 - 2.0 * i
	var a := _turn
	var first: Array = _said[["winds", i]]
	var share := 1.0 if i == 0 else -0.30
	var at_ := (first[0] as Vector3) + Vector3(cos(a) * 0.046, sin(a) * 0.044, cos(a) * 0.026) * share
	var lean := Quaternion.from_euler(Vector3(cos(a - 0.5) * 0.30, sin(a - 0.5) * 0.24, cos(a) * 0.20) * share)
	var one := [at_, lean * (first[1] as Quaternion), first[2], first[3]]
	if side <= 0.0:
		return one
	var b := _turn * 1.15 + PI * i
	var far: Array = _said[["hauls", i]]
	var reach := cos(b) # 1: out for more of it, -1: pulled in
	var pull := smoothstep(-0.85, 0.85, sin(b)) # shut while it comes back
	var two := [(far[0] as Vector3) + Vector3(-right * 0.030 * reach, 0.036 * -sin(b), -0.088 * reach),
			Quaternion.from_euler(Vector3(-0.34 * reach, right * 0.14 * reach, right * 0.20 * sin(b))) * (far[1] as Quaternion),
			_mix(OPEN, CLAW, pull), far[3]]
	return _between(one, two, side)


## One finger after another closes on the strand and opens again.
static func _run_through(fingers: Array, t: float) -> Array:
	var out := fingers.duplicate()
	for f in 4:
		for turn_ in 2:
			var k := maxf(0.0, 1.0 - absf(t - 1.4 - turn_ * 1.15 - f * 0.20) / 0.36)
			k = k * k * (3.0 - 2.0 * k)
			out[f * 2] += 30.0 * k
			out[f * 2 + 1] += 26.0 * k
	return out


## Where hand `i` has the tape: between finger and thumb.
func _grip(i: int) -> Vector3:
	return arms.pad(i, 0).lerp(arms.pad(i, 4), 0.42)


## The tape between the hands, and the threads of Last reel.
func _hold_tape(slot: int, into: float, idle: float, far: bool, winding: bool, dt: float) -> void:
	var a := _grip(1)
	var b := _grip(0)
	var apart := a.distance_to(b)
	# slack as they hang, tight when they pull
	var slack := lerpf(1.16, 1.34, _side)
	var fast := 7.0
	match slot:
		Kit.ALT:
			slack = 1.0 if into < 0.2 or not _to_far else 1.4
			fast = 24.0
		Kit.WEAPON:
			slack = 1.0 if into < 0.117 else 1.3
			fast = 30.0
		Kit.TWO:
			slack = 1.0 if into < 0.3 else 1.35
			fast = 20.0
		Kit.ONE:
			slack = 1.05 if into < 0.05 else 1.45 if into < 0.4 else 1.2
			fast = 14.0
		Kit.ULTIMATE:
			slack = 1.12 if into < 0.3 else 1.0
	if slot < 0 and winding:
		slack = 1.06
	elif slot < 0 and _aim > 0.3:
		slack = 1.08
	_slack = lerpf(_slack, slack, 1.0 - exp(-fast * dt))
	tape.length = clampf(apart, 0.07, 0.20 if _let < 0.6 else 0.9) * _slack
	tape.weight = lerpf(3.4, 2.2, _side) + 9.0 * smoothstep(0.03, 0.12, _let) * (1.0 - smoothstep(0.34, 0.5, _let)) # let go, it drops
	tape.air = lerpf(4.5, 2.2, _side) + 9.0 * smoothstep(0.04, 0.14, _let) * (1.0 - smoothstep(0.4, 0.7, _let)) # and does not whirl
	tape.runs = -4.5 if winding else -1.5 - into * 3.0 if slot == Kit.ULTIMATE and into < 1.5 else lerpf(0.45, 1.1, _side)
	# let go, it flies for a while and is caught again
	var away := 0.90 if slot == Kit.ULTIMATE else 0.30 if slot == Kit.ALT else 0.34
	tape.held[1] = 1.0 if _let > away + 0.20 else 0.0 if _let < away else smoothstep(0.0, 0.20, _let - away) * 0.99
	if _side > 0.02: # it is never quite still there
		tape.pluck(Vector3(sin(_clock * 5.1), sin(_clock * 7.3 + 1.0), sin(_clock * 4.3)) * 5.0 * dt * _side, 0.5 + 0.3 * sin(_clock * 1.9), 0.4)
	if slot == Kit.ULTIMATE and into < 1.5:
		tape.pluck(Vector3(0, sin(_clock * 71.0), cos(_clock * 57.0)) * 24.0 * dt * into, 0.5, 0.5)
	var carried := _carried()
	var eye := -arms.base.origin
	tape.step(a, b, carried, eye, dt)
	# the threads from finger to finger: they hold until they are let go, or until it is broken off
	var strung := slot == Kit.ULTIMATE and into > 0.16 and into < 1.5
	if strung and not _strung:
		for t in _threads:
			t.reset()
			t.held = [1.0, 1.0]
		_broke = -1.0
	elif _strung and not strung: # each breaks at one hand or the other
		_broke = 0.0
		for f in 4:
			_threads[f].held = [1.0, 0.0] if f % 2 else [0.0, 1.0]
			_threads[f].pluck(Vector3(-2.5 if f % 2 else 2.5, 1.5 - f * 0.6, -2.0) * (1.0 if into > 1.4 else 0.35), 1.0 if f % 2 else 0.0, 0.8)
	_strung = strung
	if _broke >= 0.0:
		_broke += dt
	for f in 4:
		var t := _threads[f]
		t.shown = strung or _broke >= 0.0 and _broke < BREAKS
		var left := arms.pad(1, f)
		var right := arms.pad(0, f).lerp(arms.pad(0, 3 - f), smoothstep(0.55, 0.85, into) if strung else _crossed) # they cross over
		if strung:
			_crossed = smoothstep(0.55, 0.85, into)
			t.length = left.distance_to(right) * 1.004
			t.runs = -1.0 - into * 3.0
			t.pluck(Vector3(0, sin(_clock * (83.0 + f * 9.0)), sin(_clock * (67.0 + f * 7.0))) * 30.0 * dt * into, 0.5, 0.5)
		else: # what is left of them runs back into the fingers
			t.length = maxf(0.004, 0.26 * (1.0 - smoothstep(0.25, BREAKS, _broke)))
		t.step(left, right, carried, eye, dt)


## What the tape does not know of the eyes' turning and going: it stays behind.
func _carried() -> Transform3D:
	var now: Transform3D = _player.head.global_transform.orthonormalized()
	var was := _eyes
	_eyes = now
	if was == Transform3D() or was.origin.distance_squared_to(now.origin) > 1.0:
		return Transform3D()
	var by := now.affine_inverse() * was
	var turned := Quaternion.IDENTITY.slerp(by.basis.get_rotation_quaternion(), 0.55)
	var about := -arms.base.origin
	return Transform3D(Basis(turned), about - turned * about + by.origin.limit_length(0.3) * 0.10)


## The burning loose end at wrist `i` comes after it.
func _swing(i: int, at: Vector3, dt: float) -> void:
	var world: Vector3 = _player.head.global_transform * at
	var v := (world - (_went[i] as Vector3)) / maxf(dt, 0.001) if _went[i] != Vector3.INF else Vector3.ZERO
	_went[i] = world
	var local: Vector3 = (_player.head.global_basis.orthonormalized().inverse() * v).limit_length(6.0)
	var spring: Springs.Spring = _sway[i]
	var x := spring.step(Vector3(local.y * 0.05, -local.x * 0.06, local.x * 0.05).limit_length(0.30), dt)
	for n in 4:
		var wave := Vector3(sin(_clock * 2.3 - n * 0.9 + i * 2.0), cos(_clock * 1.9 - n * 0.8 + i), sin(_clock * 1.6 - n * 0.7)) * (0.035 + 0.02 * n)
		arms.more[_tails[i][n]] = Rig.euler(x * (0.6 + 0.25 * n) + wave)
