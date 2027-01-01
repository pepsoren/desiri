extends Node3D
## What Bali sees of himself: his own two arms and the spear in them. It hangs under his head; heroes/bali_look.gd owns it
## and hands it `seen` (abilities/bali_state.gd). This says only where the spear is and what a hand does that is off it;
## motion/shaft_arms.gd puts the hands on it. The left hand leads: a ring the shaft runs through. The right one is behind
## and drives. Both thumbs look to the blade, but in the throw. Rows from kits/BALI-MOVES.md, chapter 8, tried in the game.

const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Keys := preload("res://motion/curve.gd")
const Arms := preload("res://motion/shaft_arms.gd")
const Rig := preload("res://motion/rig.gd")
const Haft := preload("res://motion/haft.gd")
const Body := preload("res://heroes/bali_body.gd")
const State := preload("res://abilities/bali_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Elbows := preload("res://heroes/bali_own_elbows.gd")
const Grips := preload("res://heroes/bali_own_grips.gd")
const LEG := "res://art/bali_leg.res" # his right leg, cut out of the body by tests/motion/bali_leg.gd

const LONG := State.LONG
const FLESH := 80.0 # 1/s: an arm has its weight, no turn of a curve is sharper than this lets it be ...
const HEAVY := 50.0 # elbows and shoulders, while one move cuts into another
const LEAD := 2.0 / FLESH # ... and as far as that lags behind, the curves are read ahead
const BESIDE := 1.0 # metres, level, from his eyes to the butt of a spear that he still draws himself
const REACHES := 1.2 # metres a second a hand goes to the shaft at least that long
const TAKES := 0.13 # seconds a hand needs to the shaft or off it, where no move says
const AHEAD := 1.0 / 240.0
const STUCK := Vector2(0.052, -0.244) # radians to the left and up from his eyes: where the point is that he pulls out in "grip"
const TURNED := 0.46 # seconds until he has turned to it and back
const THROWS := State.THROW / 60.0 # seconds until it leaves him
const W := 1 # Ability.Phase
const A := 2
const R := 3

# The parts of a pose, all from the eyes: metres right, up, back; degrees.
enum { SPOT, ## the middle of the shaft in the right hand
	AIM, ## the point looks so many degrees to the right, up; the shaft rolled on
	ON, ## metres from the butt to the right hand, from there to the left one; z: how far the shaft is bowed up, metres
	HOLD, ## how much the right and the left hand are on it; z 1: the right one has it with its thumb to the butt
	FR, KR, TR, ## the right hand when it is off: the middle of it, its knuckles, its thumb's side
	FL, KL, TL, ## and the left one
	FI, ## the fingers of a free hand, right and left: 1 a fist, 0 at ease, -1 open; z: how loose the ring round the shaft is
	ER, EL, ## the elbows
	SR, SL, ## the shoulders
	HIP, SOLE, KNEE, TOES, ## his right leg: where it begins, the ball of the foot, where the knee points, where the toes do
	COUNT }

const BLOWS := ["right", "left", "kick", "jumpkick", "jumpkick_ends"] ## without the spear

const REST := {
	SPOT: [0.215, -0.262, -0.400], AIM: [-14.6, 4.7, 0], ON: [0.36, 0.31, 0], HOLD: [1, 1, 0],
	FR: [0.241, -0.214, -0.393], KR: [0.41, -0.46, -0.78], TR: [-0.64, 0.47, -0.61], # beside the shaft as they have it
	FL: [0.162, -0.266, -0.705], KL: [0.60, 0.74, -0.31], TL: [-0.39, -0.07, -0.92],
	FI: [0, 0, 0], ER: [0.20, -0.40, -0.15], EL: [-0.17, -0.42, -0.35],
	SR: [0.240, -0.275, 0.020], SL: [-0.150, -0.290, -0.070],
	HIP: [0.10, -0.72, 0.0], SOLE: [0.14, -1.45, -0.10], KNEE: [0.1, 0.3, -1.0], TOES: [0.1, 0.2, -1.0]}
const RUN := {SPOT: [0.175, -0.250, -0.340], AIM: [-36, 9, -10], ON: [0.60, 0.31, 0]}
const BARE := {
	FR: [0.150, -0.165, -0.330], KR: [-0.22, 0.76, -0.60], TR: [-0.10, 0.62, 0.77], FL: [-0.135, -0.146, -0.425], KL: [0.22, 0.74, -0.64], TL: [0.10, 0.64, 0.76],
	HOLD: [0, 0, 0], FI: [1, 1, 0], ER: [0.20, -0.40, -0.15], EL: [-0.17, -0.42, -0.35], SL: [-0.195, -0.290, 0.0]}
const BARE_RUN := {HOLD: [0, 0, 0], FI: [0.55, 0.1, 0], FR: [0.18, -0.27, -0.36], FL: [-0.18, -0.26, -0.40], KR: [-0.25, 0.30, -0.90], TR: [-0.25, 0.92, 0.25],
	KL: [0.25, 0.30, -0.90], TL: [0.25, 0.92, 0.25], ER: [0.20, -0.40, -0.15], EL: [-0.17, -0.42, -0.35], SL: [-0.205, -0.290, 0.0]}

# move -> [seconds from which he may stand again, by which he does, part -> [[seconds, x, y, z], ...]]. A part it says nothing
# of is as he stands. `begins`: seconds in which it takes over.
const MOVES := {
	# the right hand comes from behind his hip, up into the picture and out as far as the arm goes, and drives the shaft through
	# the left one along its own line: the blade shrinks away from him. Back it goes past where he stands, drawn for the next
	"thrust": [0.56, 0.84, {
		SPOT: [[0.0, 0.215, -0.262, -0.400], [0.046, 0.206, -0.286, -0.294], [0.128, 0.125, -0.308, -0.602], [0.150, 0.124, -0.307, -0.608], [0.195, 0.127, -0.309, -0.594], [0.340, 0.190, -0.322, -0.190], [0.440, 0.212, -0.335, -0.030], [0.560, 0.214, -0.332, -0.030], [0.840, 0.215, -0.262, -0.400]],
		AIM: [[0.0, -14.6, 4.7, 0], [0.046, -8.5, 3.6, 0], [0.128, -3.6, 6.3, 8], [0.195, -3.6, 6.3, 8], [0.340, -5.0, 3.7, 4], [0.440, -5.4, 3.4, 0], [0.560, -5.6, 3.4, 0], [0.840, -14.6, 4.7, 0]],
		ON: [[0.0, 0.36, 0.31, 0], [0.046, 0.38, 0.40, 0], [0.128, 0.16, 0.19, 0], [0.195, 0.16, 0.19, 0], [0.340, 0.36, 0.44, 0], [0.440, 0.44, 0.56, 0], [0.560, 0.44, 0.56, 0], [0.840, 0.36, 0.31, 0]]}],
	# he sinks, the blade comes back to him, and out into one long line that is held
	"leap": [9.0, 9.0, {
		SPOT: [[0.0, 0.215, -0.262, -0.400], [0.100, 0.222, -0.284, -0.345], [0.170, 0.196, -0.290, -0.430], [0.260, 0.126, -0.309, -0.598], [0.600, 0.125, -0.308, -0.604]],
		AIM: [[0.0, -14.6, 4.7, 0], [0.100, -10.5, 4.8, 0], [0.170, -7, 5.6, 3], [0.260, -3.6, 6.4, 8], [0.700, -3.6, 6.3, 9]],
		ON: [[0.0, 0.36, 0.31, 0], [0.100, 0.31, 0.34, 0], [0.170, 0.22, 0.28, 0], [0.260, 0.16, 0.19, 0]]}],
	# it meets somebody: the arms take it up, the shaft runs back through the left hand
	"leap_hit": [0.22, 0.48, {
		SPOT: [[0.0, 0.125, -0.308, -0.604], [0.062, 0.200, -0.275, -0.405], [0.095, 0.211, -0.263, -0.366], [0.160, 0.200, -0.280, -0.420], [0.260, 0.211, -0.268, -0.396], [0.480, 0.215, -0.262, -0.400]],
		AIM: [[0.0, -3.6, 6.3, 8], [0.055, -8.5, 4.2, 4], [0.085, -10, 3.7, 2], [0.160, -10.5, 5.0, 2], [0.260, -13.0, 4.7, 0], [0.480, -14.6, 4.7, 0]],
		ON: [[0.0, 0.16, 0.19, 0], [0.030, 0.18, 0.26, 0.034], [0.070, 0.25, 0.33, 0.020], [0.110, 0.29, 0.335, -0.010], [0.160, 0.30, 0.32, 0.004], [0.220, 0.33, 0.32, 0.0], [0.480, 0.36, 0.31, 0]]}],
	# nobody there: his feet come down under him, the hands sink with it and draw the spear in
	"leap_land": [0.20, 0.44, {
		SPOT: [[0.0, 0.125, -0.308, -0.604], [0.125, 0.186, -0.306, -0.460], [0.280, 0.208, -0.274, -0.408], [0.440, 0.215, -0.262, -0.400]],
		AIM: [[0.0, -3.6, 6.3, 8], [0.110, -8, 6.0, 5], [0.260, -12.8, 4.9, 1], [0.440, -14.6, 4.7, 0]],
		ON: [[0.0, 0.16, 0.19, 0], [0.100, 0.24, 0.27, 0], [0.230, 0.33, 0.31, 0], [0.440, 0.36, 0.31, 0]]}],
	# until he sees himself from behind: the spear goes up on his right, the butt swings down before him
	"plant": [9.0, 9.0, {
		SPOT: [[0.0, 0.215, -0.262, -0.400], [0.070, 0.225, -0.215, -0.360], [0.150, 0.270, -0.140, -0.400], [0.250, 0.250, -0.120, -0.430]],
		AIM: [[0.0, -14.6, 4.7, 0], [0.045, -14, 9, 0], [0.090, -11, 24, 0], [0.160, -4, 58, 0], [0.250, -5, 74, 0]],
		ON: [[0.0, 0.36, 0.31, 0], [0.070, 0.44, 0.33, 0], [0.160, 0.72, 0.40, 0], [0.250, 0.92, 0.45, 0]]}],
	# up to his ear, round goes the right hand while the left one has it, and out from behind his ear
	"throw": [9.0, 9.0, {
		SPOT: [[0.0, 0.215, -0.262, -0.400], [0.055, 0.205, -0.200, -0.330], [0.100, 0.222, -0.118, -0.290], [0.185, 0.262, -0.050, -0.330], [0.270, 0.300, 0.020, -0.130], [0.320, 0.300, 0.040, -0.090], [0.385, 0.272, 0.030, -0.265], [0.450, 0.165, -0.080, -0.585]],
		AIM: [[0.0, -14.6, 4.7, 0], [0.060, -13, 9.5, 0], [0.110, -9, 12, 0], [0.185, -5, 4, 0], [0.260, -5, 1.5, 0], [0.390, -4, -0.5, 0], [0.450, -1.5, 1.0, 0]],
		ON: [[0.0, 0.36, 0.31, 0], [0.060, 0.58, 0.30, 0], [0.100, 0.70, 0.27, 0], [0.185, 1.14, 0.20, 0], [0.250, 1.14, 0.36, 0]],
		HOLD: [[0.0, 1, 1, 0], [0.015, 1, 1, 0], [0.100, 0, 1, 0], [0.101, 0, 1, 1], [0.106, 0, 1, 1], [0.180, 1, 1, 1], [0.195, 1, 1, 1], [0.300, 1, 0, 1]],
		FR: [[0.0, 0.195, -0.150, -0.310], [0.060, 0.215, -0.135, -0.299], [0.105, 0.262, -0.118, -0.292], [0.140, 0.292, -0.082, -0.305], [0.185, 0.308, -0.048, -0.332]],
		KR: [[0.0, 0.60, 0.20, -0.70], [0.050, 0.50, 0.35, -0.70], [0.100, 0.10, 0.80, -0.50], [0.145, -0.28, 0.92, -0.27], [0.185, -0.35, 0.93, -0.03]],
		TR: [[0.0, -0.70, 0.02, -0.70], [0.050, -0.75, 0.40, -0.45], [0.100, -0.75, 0.45, 0.35], [0.145, -0.10, 0.28, 0.96], [0.185, 0.04, 0.05, 1.0]],
		FL: [[0.0, 0.280, -0.052, -0.498], [0.190, 0.270, -0.070, -0.505], [0.270, 0.170, -0.130, -0.540], [0.330, 0.030, -0.165, -0.550], [0.390, -0.110, -0.200, -0.490], [0.450, -0.185, -0.225, -0.420]],
		KL: [[0.0, 0.66, 0.66, -0.35], [0.215, 0.66, 0.66, -0.35], [0.275, 0.38, 0.55, -0.74], [0.335, 0.15, 0.42, -0.90], [0.390, 0.06, 0.08, -1.0], [0.450, 0.10, -0.25, -0.96]],
		TL: [[0.0, -0.32, -0.17, -0.93], [0.215, -0.32, -0.17, -0.93], [0.275, -0.20, 0.72, -0.65], [0.335, 0.10, 0.96, 0.25], [0.390, 0.25, 0.97, 0.0], [0.450, 0.30, 0.92, -0.25]],
		FI: [[0.0, -0.4, -0.6, 0], [0.300, -0.4, -0.7, 0], [0.450, -0.4, 0.5, 0]]}],
	# it has left him: the arm goes on across, and both come up into the guard
	"thrown": [0.24, 0.44, {
		HOLD: [[0.0, 1, 0, 1], [0.090, 0, 0, 1], [0.091, 0, 0, 0]],
		SPOT: [[0.0, 0.165, -0.080, -0.585], [0.055, 0.084, -0.160, -0.655], [0.120, 0.000, -0.255, -0.600]],
		AIM: [[0.0, -1.5, 1.0, 0], [0.100, -20, -16, 0]], ON: [[0.0, 1.14, 0.23, 0]],
		FR: [[0.0, 0.180, -0.080, -0.590], [0.070, 0.060, -0.185, -0.620], [0.170, -0.060, -0.330, -0.460], [0.280, 0.080, -0.280, -0.380], [0.440, 0.150, -0.165, -0.330]],
		KR: [[0.0, -0.15, 0.05, -0.98], [0.060, -0.45, -0.18, -0.87], [0.160, -0.66, -0.35, -0.66], [0.280, -0.45, 0.30, -0.80], [0.440, -0.22, 0.76, -0.60]],
		TR: [[0.0, -0.75, 0.62, 0.15], [0.060, -0.65, 0.65, 0.05], [0.160, -0.35, 0.80, 0.25], [0.280, -0.30, 0.85, 0.40], [0.440, -0.10, 0.62, 0.77]],
		FL: [[0.0, -0.185, -0.225, -0.420], [0.090, -0.218, -0.252, -0.378], [0.300, -0.172, -0.214, -0.420], [0.440, -0.135, -0.146, -0.425]],
		KL: [[0.0, 0.10, -0.25, -0.96], [0.120, 0.15, -0.20, -0.96], [0.300, 0.15, 0.50, -0.84], [0.440, 0.22, 0.74, -0.64]],
		TL: [[0.0, 0.30, 0.92, -0.25], [0.120, 0.40, 0.88, -0.10], [0.300, 0.80, 0.50, 0.22], [0.440, 0.10, 0.64, 0.76]],
		FI: [[0.0, -0.6, 0.5, 0], [0.080, -0.9, 0.4, 0], [0.200, -0.2, 0.0, 0], [0.440, 1.0, 1.0, 0]]}],
	# fists: the right one straight out from the jaw, shoulder, elbow and knuckles in one line, the back of the hand turning up in
	# the last third; the left one round from its side across him, the forearm level. The other stays at the jaw
	"right": [0.26, 0.50, {
		FR: [[0.0, 0.150, -0.165, -0.330], [0.028, 0.172, -0.176, -0.262], [0.116, 0.022, -0.088, -0.560], [0.150, 0.018, -0.086, -0.564], [0.270, 0.110, -0.150, -0.380], [0.500, 0.150, -0.165, -0.330]],
		KR: [[0.0, -0.22, 0.76, -0.60], [0.028, -0.20, 0.62, -0.76], [0.070, -0.25, 0.50, -0.83], [0.112, -0.28, 0.40, -0.87], [0.150, -0.28, 0.40, -0.87], [0.270, -0.20, 0.45, -0.87], [0.500, -0.22, 0.76, -0.60]],
		TR: [[0.0, -0.10, 0.62, 0.77], [0.028, -0.20, 0.70, 0.68], [0.075, -0.60, 0.74, 0.32], [0.112, -0.76, 0.50, 0.42], [0.150, -0.76, 0.50, 0.42], [0.270, -0.50, 0.75, 0.42], [0.500, -0.10, 0.62, 0.77]],
		FL: [[0.0, -0.135, -0.146, -0.425], [0.028, -0.138, -0.148, -0.440], [0.120, -0.165, -0.142, -0.318], [0.190, -0.170, -0.143, -0.312], [0.500, -0.135, -0.146, -0.425]],
		FI: [[0.0, 1, 1, 0], [0.500, 1, 1, 0]]}],
	"left": [0.28, 0.50, {
		FL: [[0.0, -0.135, -0.146, -0.425], [0.030, -0.205, -0.160, -0.350], [0.070, -0.215, -0.108, -0.445], [0.112, -0.050, -0.082, -0.540], [0.150, 0.055, -0.088, -0.500], [0.200, 0.060, -0.128, -0.410], [0.300, -0.080, -0.170, -0.360], [0.500, -0.135, -0.146, -0.425]],
		KL: [[0.0, 0.22, 0.74, -0.64], [0.030, 0.12, 0.50, -0.86], [0.070, 0.40, 0.24, -0.88], [0.112, 0.80, 0.12, -0.58], [0.150, 0.94, 0.06, -0.33], [0.200, 0.88, 0.22, -0.42], [0.300, 0.40, 0.66, -0.64], [0.500, 0.22, 0.74, -0.64]],
		TL: [[0.0, 0.10, 0.64, 0.76], [0.030, 0.30, 0.70, 0.64], [0.070, 0.55, 0.70, 0.46], [0.112, 0.40, 0.55, 0.73], [0.150, 0.25, 0.55, 0.80], [0.200, 0.28, 0.62, 0.74], [0.300, 0.18, 0.66, 0.73], [0.500, 0.10, 0.64, 0.76]],
		FR: [[0.0, 0.150, -0.165, -0.330], [0.030, 0.146, -0.164, -0.346], [0.120, 0.185, -0.158, -0.285], [0.190, 0.188, -0.158, -0.282], [0.500, 0.150, -0.165, -0.330]],
		FI: [[0.0, 1, 1, 0], [0.500, 1, 1, 0]]}],
	# the knee comes up first, then the foot goes out straight and back the way it came; his arms balance
	"kick": [0.28, 0.54, {
		HIP: [[0.0, 0.10, -0.82, 0.05], [0.045, 0.10, -0.76, -0.02], [0.105, 0.09, -0.64, -0.12], [0.155, 0.09, -0.64, -0.12], [0.300, 0.10, -0.76, 0.0], [0.420, 0.10, -0.82, 0.05]],
		SOLE: [[0.0, 0.14, -1.25, -0.10], [0.045, 0.09, -0.66, -0.46], [0.070, 0.06, -0.40, -0.66], [0.106, 0.030, -0.215, -0.955], [0.155, 0.030, -0.215, -0.950], [0.225, 0.07, -0.46, -0.60], [0.310, 0.12, -0.95, -0.42], [0.420, 0.14, -1.45, -0.15]],
		KNEE: [[0.0, 0.12, 0.95, -0.4], [0.400, 0.12, 0.95, -0.4]],
		TOES: [[0.0, 0.05, -0.3, -1.0], [0.045, 0.05, 0.60, -0.8], [0.105, 0.05, 1.0, -0.22], [0.155, 0.05, 1.0, -0.22], [0.310, 0.05, 0.3, -1.0]],
		FR: [[0.0, 0.150, -0.165, -0.330], [0.105, 0.265, -0.225, -0.300], [0.165, 0.272, -0.235, -0.300], [0.540, 0.150, -0.165, -0.330]],
		KR: [[0.0, -0.22, 0.76, -0.60], [0.105, 0.02, 0.55, -0.83], [0.165, 0.02, 0.55, -0.83], [0.540, -0.22, 0.76, -0.60]],
		TR: [[0.0, -0.10, 0.62, 0.77], [0.105, -0.25, 0.75, 0.55], [0.540, -0.10, 0.62, 0.77]],
		FL: [[0.0, -0.135, -0.146, -0.425], [0.105, -0.205, -0.125, -0.380], [0.165, -0.208, -0.125, -0.380], [0.540, -0.135, -0.146, -0.425]],
		FI: [[0.0, 1, 1, 0], [0.540, 1, 1, 0]]}],
	"jumpkick": [9.0, 9.0, {
		HIP: [[0.0, 0.10, -0.82, 0.05], [0.180, 0.11, -0.78, 0.0], [0.280, 0.09, -0.64, -0.12]],
		SOLE: [[0.0, 0.14, -1.45, -0.05], [0.120, 0.14, -1.25, -0.20], [0.190, 0.10, -0.76, -0.56], [0.280, 0.030, -0.225, -0.945], [0.700, 0.030, -0.215, -0.955]],
		KNEE: [[0.0, 0.12, 0.95, -0.4]], TOES: [[0.0, 0.05, 0.3, -1.0], [0.190, 0.05, 0.60, -0.8], [0.280, 0.05, 1.0, -0.30]],
		FR: [[0.0, 0.150, -0.165, -0.330], [0.110, 0.170, -0.240, -0.330], [0.280, 0.275, -0.265, -0.340]],
		KR: [[0.0, -0.22, 0.76, -0.60], [0.280, 0.02, 0.45, -0.88]],
		TR: [[0.0, -0.10, 0.62, 0.77], [0.280, -0.30, 0.80, 0.45]],
		FL: [[0.0, -0.135, -0.146, -0.425], [0.110, -0.140, -0.210, -0.430], [0.280, -0.215, -0.140, -0.440]]}],
	"jumpkick_ends": [0.16, 0.44, {
		HIP: [[0.0, 0.09, -0.64, -0.12], [0.250, 0.10, -0.82, 0.05]],
		SOLE: [[0.0, 0.030, -0.215, -0.955], [0.060, 0.08, -0.50, -0.76], [0.140, 0.11, -0.90, -0.50], [0.250, 0.14, -1.45, -0.15]],
		KNEE: [[0.0, 0.12, 0.95, -0.4]], TOES: [[0.0, 0.05, 1.0, -0.30], [0.140, 0.05, 0.3, -1.0]],
		FR: [[0.0, 0.275, -0.265, -0.340], [0.110, 0.200, -0.265, -0.340], [0.440, 0.150, -0.165, -0.330]],
		KR: [[0.0, 0.02, 0.45, -0.88], [0.440, -0.22, 0.76, -0.60]],
		TR: [[0.0, -0.30, 0.80, 0.45], [0.440, -0.10, 0.62, 0.77]],
		FL: [[0.0, -0.215, -0.140, -0.440], [0.110, -0.170, -0.230, -0.430], [0.440, -0.135, -0.146, -0.425]]}],
	# by hand: both take hold of the shaft where it is, lean on it, and out with it
	"grip": [0.24, 0.46, {
		SPOT: [[0.0, 0.180, -0.215, -0.420], [0.130, 0.180, -0.225, -0.420], [0.190, 0.205, -0.245, -0.310], [0.250, 0.205, -0.252, -0.350], [0.460, 0.215, -0.262, -0.400]],
		AIM: [[0.0, -4, 0, 0], [0.170, -5, 0, 0], [0.460, -14.6, 4.7, 0]],
		ON: [[0.0, 0.66, 0.22, 0], [0.090, 0.66, 0.20, 0], [0.170, 0.66, 0.24, 0], [0.460, 0.36, 0.31, 0]],
		HOLD: [[0.0, 0, 0, 0], [0.015, 0, 0, 0], [0.190, 1, 1, 0]],
		FR: [[0.0, 0.150, -0.165, -0.330], [0.160, 0.170, -0.225, -0.420]], KR: [[0.0, -0.22, 0.76, -0.60], [0.130, 0.20, -0.40, -0.85]], TR: [[0.0, -0.10, 0.62, 0.77], [0.130, -0.45, 0.70, -0.50]],
		FL: [[0.0, -0.135, -0.146, -0.425], [0.150, 0.080, -0.240, -0.600]], KL: [[0.0, 0.22, 0.74, -0.64], [0.050, 0.31, 0.57, -0.76], [0.080, 0.41, 0.50, -0.76], [0.110, 0.51, 0.46, -0.72], [0.155, 0.65, 0.50, -0.55]], TL: [[0.0, 0.10, 0.64, 0.76], [0.050, -0.63, 0.72, 0.29], [0.080, -0.84, 0.54, -0.09], [0.110, -0.86, 0.25, -0.45], [0.155, 0.20, 0.10, -0.85]],
		FI: [[0.0, 1, 1, 0], [0.060, -0.6, -0.6, 0], [0.110, -0.1, -0.1, 0]]}],
	# by the cord: the left arm whips back with it, the right hand opens and waits, takes it and gives with it
	"cord": [0.42, 0.66, {
		SPOT: [[0.0, 0.200, -0.215, -0.440], [0.350, 0.200, -0.218, -0.445], [0.450, 0.202, -0.265, -0.345], [0.660, 0.215, -0.262, -0.400]],
		AIM: [[0.0, -12, 3.9, 0], [0.350, -12, 3.9, 0], [0.450, -14, 4.5, 0], [0.660, -14.6, 4.7, 0]],
		HOLD: [[0.0, 0, 0, 0], [0.160, 0, 0, 0], [0.290, 1, 0, 0], [0.400, 1, 0, 0], [0.500, 1, 1, 0]],
		FR: [[0.0, 0.150, -0.165, -0.330], [0.130, 0.190, -0.175, -0.430], [0.220, 0.195, -0.175, -0.440]],
		KR: [[0.0, -0.22, 0.76, -0.60], [0.130, -0.20, 0.75, -0.62], [0.220, -0.25, 0.72, -0.65]],
		TR: [[0.0, -0.10, 0.62, 0.77], [0.065, -0.60, 0.50, 0.60], [0.130, -0.90, 0.10, 0.25], [0.220, -0.90, 0.10, 0.22]],
		FL: [[0.0, -0.135, -0.146, -0.425], [0.100, -0.235, -0.215, -0.275], [0.150, -0.245, -0.220, -0.265], [0.280, -0.180, -0.215, -0.400], [0.360, -0.060, -0.255, -0.500], [0.490, 0.110, -0.285, -0.620]],
		KL: [[0.0, 0.22, 0.74, -0.64], [0.100, 0.22, 0.45, -0.87], [0.280, 0.35, 0.25, -0.90], [0.490, 0.75, 0.36, -0.55]],
		TL: [[0.0, 0.10, 0.64, 0.76], [0.100, 0.60, 0.70, 0.40], [0.280, 0.35, 0.90, 0.30], [0.490, 0.20, 0.60, -0.50]],
		FI: [[0.0, 0.8, 0.8, 0], [0.060, 0.2, 1, 0], [0.140, -0.8, 0.7, 0], [0.270, -0.8, 0, 0], [0.350, 0, -0.2, 0], [0.480, 0, -0.2, 0]]}],
}

var player: Node
var seen: State.Watch
var figure: Figure
var arms: Arms
var spear: Node3D ## the one in his hands
var move := "" ## the one that plays
var at := 0.0 ## seconds into it

var _curves := {}
var _stands := {}
var _pose: PackedVector3Array
var _shown := PackedVector3Array() # the pose with the weight of his arms in it, and what that needs to know
var _half := PackedVector3Array()
var _target := PackedVector3Array()
var _off := PackedVector3Array() # what is left of the pose before, and how fast it goes
var _off_v := PackedVector3Array()
var _speed := PackedVector3Array()
var _off_rate := 40.0
var _cut := false
var _lets_go := false
var _on_x := 1.0
var _late := false # the hands are not where the move has them yet
var _on := Vector3(1, 1, 0)
var _fingers := {}
var _held := [] # per hand, per slant: its fingers round the shaft
var _clock := 0.0
var _was_phase := 0
var _was_since := 0.0
var _odd := false
var _turn := Basis.IDENTITY # to the spear he pulls out, and how long ago he began to
var _turned := TURNED
var _jerks := false # it is where two hands cannot take it: he jerks it out by the cord, into his right hand
var _fresh := true
var _quiet := 0.0
var _runs := 0.0
var _rough := 0.0
var _daze := 0.0
var _stuck := 0.0
var _met := 0.0 # what a blow has just met, dying away
var _let_go := Transform3D(Basis.IDENTITY, Vector3.ZERO)
var _there := Transform3D(Basis.IDENTITY, Vector3.INF) # the spear he takes hold of, in the world
var _drawn := false # the spear in his hands, in the last frame
var _lay_so := Transform3D.IDENTITY # and how it lay in them
var _leg: Array = []
var _thigh: MeshInstance3D
var _bars: Array[MeshInstance3D] = []
var _was_grounded := true
var _drops := 0.0


func _ready() -> void:
	name = "BaliOwn"
	figure = Figure.make("bali", true)
	figure.player = player
	add_child(figure)
	arms = Arms.new(figure, "bali")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	arms.pump = 0.012
	spear = Node3D.new()
	spear.name = "Spear"
	Body.make_spear(spear, player, true)
	for mi: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 4.0
		mi.set_instance_shader_parameter("figure", 0.0)
		_bars.append(mi)
	Figure.rim_thing("bali", spear, Desiri.FRIEND, true)
	add_child(spear)
	_grow_leg()
	for s: Array in [["rest", REST], ["run", RUN], ["bare", BARE], ["bare_run", BARE_RUN]]:
		_stands[s[0]] = _stand((s[1] as Dictionary).merged(Elbows.STANDS.get(s[0], {}), true))
	for m: String in MOVES:
		_curves[m] = Keys.table(_rows(m))
	_pose = (_stands.rest as PackedVector3Array).duplicate()
	for a: PackedVector3Array in [_off, _off_v, _speed]:
		a.resize(COUNT)
	for a: PackedVector3Array in [_target, _half, _shown]:
		a.resize(COUNT)
	for i in 2:
		_held.append((Grips.HELD[i] as Array).map(func(row: Array) -> Array: return row.map(func(q: Array) -> Quaternion: return Quaternion(q[0], q[1], q[2], q[3]).normalized())))
		_fingers[["fist", i]] = arms.fingers_of(i, "fist")
		_fingers[["open", i]] = arms.fingers_of(i, "open_guard", i == 0)
		_fingers[["ease", i]] = arms.fingers_of(i, "idle", i == 0)
	if player.has_signal("hurt"):
		player.connect("hurt", _on_hurt)


## The keys of a move. The arm is at its fastest when the spear leaves it, so the throw and what comes after are one line.
static func _rows(m: String) -> Dictionary:
	var its: Dictionary = (MOVES[m][2] as Dictionary).merged(Elbows.AT.get(m, {}), true)
	if m in BLOWS: # by himself he pumps with his steps, but a fist that waits at the jaw stays there
		for part: int in [FR, KR, TR, FL, KL, TL]:
			if not its.has(part):
				its[part] = [[0.0] + (BARE[part] as Array)]
	if not m in ["throw", "thrown"]:
		return its
	var other := "thrown" if m == "throw" else "throw"
	var more: Dictionary = (MOVES[other][2] as Dictionary).merged(Elbows.AT.get(other, {}), true)
	var out := {}
	for part: int in its:
		var rows: Array = (its[part] as Array).duplicate()
		var theirs: Array = more.get(part, [])
		if m == "throw":
			rows = rows.filter(func(a: Array) -> bool: return a[0] < THROWS - 0.004) if theirs else rows
			for a: Array in theirs:
				rows.append([a[0] + THROWS] + a.slice(1))
		else:
			var first := theirs.filter(func(a: Array) -> bool: return a[0] < THROWS - 0.004).map(func(a: Array) -> Array: return [a[0] - THROWS] + a.slice(1))
			rows = first + rows
		out[part] = rows
	return out


static func _stand(of: Dictionary) -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(COUNT)
	for part in COUNT:
		var v: Array = of.get(part, REST[part])
		p[part] = Vector3(v[0], v[1], v[2])
	return p


## The arms have the bones of all of him, so his leg hangs on them as it is.
func _grow_leg() -> void:
	if not ResourceLoader.exists(LEG):
		return
	_thigh = MeshInstance3D.new()
	_thigh.name = "Leg"
	_thigh.mesh = load(Figure.worn(LEG, player, Figure.Skins.OUTFIT))
	_thigh.skin = _thigh.mesh.get_meta("skin")
	_thigh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thigh.extra_cull_margin = 4.0
	figure.skeleton.add_child(_thigh)
	_thigh.skeleton = NodePath("..")
	for s in _thigh.mesh.get_surface_count():
		_thigh.set_surface_override_material(s, Figure.paint("bali", Color.WHITE, Desiri.FRIEND, true))
	_thigh.hide()
	_leg = arms.rig.joint("thighR", "shinR", "footR")


# ---- where things are, in the world, as drawn

func point() -> Vector3:
	return spear.global_transform * (Vector3(0, LONG, 0) + _bow_shape() * LONG * LONG)


func butt() -> Vector3:
	return spear.global_position


func _bow_shape() -> Vector3:
	return Vector3(_bars[0].get_blend_shape_value(0), 0, _bars[0].get_blend_shape_value(1)) if _bars else Vector3.ZERO


## Where the cord comes out of the bracer: the back of his left forearm, near the wrist.
func bracer() -> Vector3:
	var rig: Rig = arms.rig
	var fore: int = rig.id["forearmL"]
	var way: Vector3 = rig.at[rig.id["handL"]] - rig.at[fore]
	var out: Vector3 = (rig.bent[fore] as Quaternion) * Vector3(-0.85, 0.35, 0.40).normalized()
	out = (out - way.normalized() * out.dot(way.normalized())).normalized()
	return figure.global_transform * ((rig.at[fore] as Vector3) + way * 0.62 + out * 0.045)


## The knuckles.
func fist(right: bool) -> Vector3:
	var i := 0 if right else 1
	var hand: int = arms.rig.id["hand" + "RL"[i]]
	return figure.global_transform * ((arms.rig.at[hand] as Vector3) + (arms.rig.bent[hand] as Quaternion) * ((arms.haft._stands[i] as Basis) * Vector3(0.085, 0.012, 0.0)))


## The ball of the foot.
func foot(right: bool) -> Vector3:
	if right and _thigh and _thigh.visible:
		return global_transform * _shown[SOLE]
	return player.view.global_transform * Vector3(0.1 if right else -0.1, 0, 0)


func holds() -> bool:
	return not seen.empty or spear.visible


## The spear as it was drawn when it left his hand, and where the hand waits for it: its point, y the way it looks.
func let_go() -> Transform3D:
	return _let_go


func catches() -> Transform3D:
	return _lies(global_transform * arms.spear)


func _lies(of: Transform3D) -> Transform3D:
	var tip := of * Vector3(0, LONG, 0)
	return Transform3D(Basis(Quaternion(Vector3.UP, (tip - of.origin).normalized())), tip)


# ---- every frame

## The first frame after he was seen from outside, or was dead.
func wake() -> void:
	_fresh = true


func show_act(act: int, dt: float) -> void:
	if dt <= 0.0:
		return
	_clock += dt
	if _fresh:
		_begin_again()
	_choose(dt)
	var want := _wanted(dt)
	if _fresh:
		_pose = want.duplicate()
		_comes_up()
	_ease_off(want, dt)
	_soften(dt)
	_suffer(act, dt)
	_lay(dt)
	if _fresh: # the fingers close round it as it lies in the palm, and that is known only now
		arms.settle()
		_lay(dt)
	_fresh = false


## From outside he comes back into his hands from below: they are there within a blink, and never just there.
func _begin_again() -> void:
	arms.settle()
	move = ""
	at = 0.0
	_was_phase = 0
	_quiet = 0.0
	_cut = false
	_turned = TURNED
	for n in COUNT:
		_off[n] = Vector3.ZERO
		_off_v[n] = Vector3.ZERO
		_speed[n] = Vector3.ZERO


func _comes_up() -> void:
	_off_rate = 20.0
	for n in [SPOT, FR, FL]:
		_off[n] = Vector3(0.03, -0.34, 0.06)
	for n in [SR, SL, ER, EL]:
		_off[n] = Vector3(0, -0.25, 0.04)
	_off[AIM] = Vector3(0, 16, 0)


func _begins(what: String, t: float, over: float) -> void:
	_rough = 1.0 if move != "" else 0.0
	move = what
	at = t
	_off_rate = 5.8 / maxf(over, 0.02)
	_cut = true


func _pace() -> float:
	return player.kit.pace_shown(Kit.WEAPON) if player.get("kit") and player.kit.get("hero") else 1.0


## Which move plays and how far it is, from what is told.
func _choose(dt: float) -> void:
	at += dt * (_pace() if move in ["thrust", "right", "left", "kick"] and _was_phase == R else 1.0)
	var s := seen
	var fresh := s.phase == W and (_was_phase != W or s.since < _was_since - 0.001)
	_was_phase = s.phase
	_was_since = s.since
	var t := s.since
	if s.vault != "":
		if s.vault == "plant" and move != "plant":
			_begins("plant", t, 0.18)
		elif s.vault != "plant" and move == "plant":
			at = maxf(at, 0.25)
	elif s.leap == "sink":
		if move != _leaps():
			_begins(_leaps(), t, 0.12)
		at = t
	elif s.leap == "fly":
		if move != _leaps():
			_begins(_leaps(), 0.18, 0.08)
		at = State.SINK / 60.0 + t
	elif s.landed and move in ["leap", "jumpkick"]:
		_begins("jumpkick_ends" if move == "jumpkick" else "leap_hit" if s.hit else "leap_land", 0.0, 0.07)
		if s.hit:
			_met = 1.0
	elif s.what == "thrust" and s.phase != 0:
		var name_: String = "thrust" if not s.empty else s.blow if s.blow != "thrust" else "right"
		if fresh or move != name_:
			_begins(name_, t + (0.0 if s.phase == W else 0.117 if name_ == "thrust" else 0.1), 0.11 if s.phase == W else 0.10)
			_odd = not _odd
		elif s.phase == W:
			at = t
		if s.struck:
			at = maxf(at, 0.1167 if name_ == "thrust" else 0.10)
	elif s.what == "throw" and s.phase == W:
		if move != "throw":
			_begins("throw", t, 0.20)
		at = t
	elif s.empty and s.thrown:
		_begins("thrown", clampf(at - THROWS, 0.0, dt) if move == "throw" else 0.0, 0.07)
	elif s.spear == State.Spear.GRIP and s.empty and (jerks() or move != "grip" and not _within_hands()):
		if not jerks():
			_begins("cord", s.spear_since, 0.08)
			_jerks = true
		at = minf(s.spear_since / (State.GRIP / 60.0), 1.0) * 0.349
	elif s.spear == State.Spear.GRIP and s.empty:
		if move != "grip":
			_begins("grip", s.spear_since, 0.12)
			_there.origin = Vector3.INF
		at = s.spear_since
	elif s.spear == State.Spear.CORD and s.empty:
		if move != "cord":
			_begins("cord", s.spear_since, 0.08)
			_jerks = false
		at = minf(s.spear_since, 0.349)
	elif s.home:
		if move == "cord":
			at = maxf(at, 0.35)
			arms.strike(Vector3(0.0, -0.25, 0.9), Vector3(0.5, 0, 0))
		elif move == "grip":
			at = 0.25
		else: # nobody saw it come
			_begins("cord", 0.35, 0.2)
	elif s.cut and move != "":
		_begins("", 0.0, 0.30)
	elif move in ["leap", "jumpkick", "plant"] and s.what == "" and not s.landed or move == "throw" and s.what != "throw":
		_begins("", 0.0, 0.30)
	if move != "" and at >= float(MOVES[move][1]):
		_begins("", 0.0, 0.10)


## Can both hands hold it where it is stuck? Everybody else sees him do the same, so his body answers.
func _within_hands() -> bool:
	if not seen.spear_at.is_finite():
		return true
	var there := Transform3D(Haft.swept(seen.spear_way), seen.spear_at)
	var tip := global_transform.affine_inverse() * there.origin
	if tip.distance_to(Vector3(0.18, -0.22, -0.42)) > LONG - 0.35: # there is only the end of it to take hold of
		return false
	var by := _aside(tip) # and he has to look at it, near enough
	return by.x > -0.07 and by.x < 0.30 and by.y > -0.60 and by.y < 0.40 and Body.within_hands((player.view as Node3D).global_transform.affine_inverse() * there)


## True while the spear comes out into his hand by the cord, though the rules call it pulled by hand.
func jerks() -> bool:
	return _jerks and move == "cord"


func _leaps() -> String:
	return "jumpkick" if seen.empty else "leap"


static func _mix(a: PackedVector3Array, b: PackedVector3Array, k: float) -> PackedVector3Array:
	var out := a.duplicate()
	if k > 0.0:
		for n in COUNT:
			out[n] = a[n].lerp(b[n], k)
	return out


## The pose this moment asks for.
func _wanted(dt: float, on := 0.0) -> PackedVector3Array:
	_runs += (smoothstep(0.15, 1.0, arms.going) - _runs) * (1.0 - exp(-dt * 11.0))
	var g := smoothstep(0.0, 1.0, _runs)
	var bare := seen.empty and not move in ["grip"] or move == "cord" and at < 0.35
	var out := _mix(_stands["bare" if bare else "rest"], _stands["bare_run" if bare else "run"], g)
	if bare and g > 0.0: # empty hands pump with the steps
		var c := cos(TAU * arms.clock) * g
		out[FR] += Vector3(-0.02 * c, 0.024 * absf(c), 0.048 * c)
		out[FL] += Vector3(-0.02 * c, 0.024 * absf(c), -0.048 * c)
	_small(out, dt)
	if move == "":
		return out
	var t := at + on + LEAD
	if move == "cord" and at < 0.35:
		t = minf(t, 0.349) # until it is there
	var k := _in_move(out, move, t)
	if _curves[move].has(HOLD): # that has no weight
		out[HOLD] = (_curves[move][HOLD] as Keys).at(minf(t, at + on))
	if move == "thrust" and _odd: # not twice the same: a little lower, to the same spot
		var low := smoothstep(0.0, 0.10, at + on) * k
		out[SPOT] += Vector3(0.012, -0.018, 0) * low
		out[AIM] += Vector3(-0.35, 0.52, 0) * low
	return out


## Lays a move over how he stands; how much of it there still is.
func _in_move(out: PackedVector3Array, what: String, t: float) -> float:
	var its: Array = MOVES[what]
	var k := 1.0 - smoothstep(float(its[0]), float(its[1]), t)
	var curves: Dictionary = _curves[what]
	for part: int in curves:
		var v: Vector3 = (curves[part] as Keys).at(t)
		out[part] = v if part in [HOLD, HIP, SOLE, KNEE, TOES] else out[part].lerp(v, k)
	return k


## A small thing now and then: the fingers of the front hand open round the shaft and close again, one after the other.
func _small(out: PackedVector3Array, dt: float) -> void:
	var still: bool = move == "" and arms.going < 0.05 and player.grounded and not seen.empty
	_quiet = _quiet + dt if still else 0.0
	if _quiet > 6.0:
		var t := fmod(_quiet - 6.0, 11.0)
		out[FI].z = smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(0.55, 0.85, t)) + 0.6 * smoothstep(0.95, 1.15, t) * (1.0 - smoothstep(1.25, 1.6, t))


## Whatever cut something off, he goes on from where he was and the way he was going.
func _ease_off(want: PackedVector3Array, dt: float) -> void:
	if _cut:
		_cut = false
		if not _late: # its share of the way, for what comes to it from a curve
			_on = Vector3(_share(_on.x), _share(_on.y), _on.z)
			_lets_go = _on.x < 0.9 and _on.x < _on_x # half off it already: all the way, and then back
		_late = true
		var next := _wanted(0.0, AHEAD) # how fast the new one goes already
		for n in COUNT:
			var goes := (next[n] - want[n]) / AHEAD
			_off[n] = _pose[n] - (want[n] - goes * dt) # against where the new one was a moment ago
			_off_v[n] = (_speed[n] - goes).limit_length(300.0 if n == AIM else 6.0)
	var w := _off_rate
	var e := exp(-w * dt)
	for n in COUNT:
		var j := _off_v[n] + _off[n] * w
		_off[n] = (_off[n] + j * dt) * e
		_off_v[n] = (_off_v[n] - j * w * dt) * e
		var now := want[n] + _off[n]
		_speed[n] = (now - _pose[n]) / dt if not _fresh else Vector3.ZERO
		_pose[n] = now
	_off[HOLD] = Vector3.ZERO
	_off_v[HOLD] = Vector3.ZERO
	_pose[HOLD] = _takes_hold(want[HOLD], dt)


func _soften(dt: float) -> void:
	if _fresh:
		for a: PackedVector3Array in [_target, _half, _shown]:
			for n in COUNT:
				a[n] = _pose[n]
		return
	_rough = move_toward(_rough, 0.0, dt / 0.25)
	for n in COUNT: # twice over, and exact while the target goes straight on
		var rate := lerpf(FLESH, HEAVY, _rough) if n in [ER, EL, SR, SL] else FLESH
		var e := exp(-rate * dt)
		var late := (_pose[n] - _target[n]) / dt / rate
		var half := _half[n] - (_target[n] - late)
		_shown[n] = _pose[n] - late * 2.0 + (_shown[n] - (_target[n] - late * 2.0) + half * rate * dt) * e
		_half[n] = _pose[n] - late + half * e
		_target[n] = _pose[n]
	_shown[HOLD] = _pose[HOLD]


static func _share(k: float) -> float: # smoothstep() the other way round
	return 0.5 - sin(asin(clampf(1.0 - 2.0 * k, -1.0, 1.0)) / 3.0)


## Which hand is on it. A move says so itself; where one was cut off the hands come back to it one after the other: never
## both off it while it is in them, and the one that has it the wrong way round lets go first.
func _takes_hold(want: Vector3, dt: float) -> Vector3:
	if _fresh or not _late:
		_on_x = _on.x
		_on = want
		return want
	var goal := want
	if absf(want.z - _on.z) > 0.5 or _lets_go:
		goal.x = 0.0
		_lets_go = _lets_go and _on.x > 0.02
		if _on.x < 0.02:
			_on.z = want.z
	if goal.x < _on.x and want.y > 0.5 and _on.y < 0.98:
		goal.x = _on.x
	if goal.y < _on.y and want.x > 0.5 and _on.x < 0.98:
		goal.y = _on.y
	var way := _way(_shown[AIM])
	for i in 2: # the further it has to go, the longer it takes
		var far := (_shown[FR + i * 3] - _shown[SPOT] - way * _shown[ON].y * i).length()
		_on[i] = move_toward(_on[i], goal[i], dt / (clampf(far / REACHES, TAKES, 0.24) * (1.5 if i == 0 and absf(want.z - _on.z) > 0.5 else 1.0)))
	_late = not _on.is_equal_approx(want)
	return Vector3(smoothstep(0.0, 1.0, _on.x), smoothstep(0.0, 1.0, _on.y), _on.z)


# ---- what is done to him

func _on_hurt(damage: int) -> void:
	if arms and player.alive:
		var hard := clampf(damage / 60.0, 0.25, 1.0)
		var side := -1.0 if fmod(_clock * 7.0, 2.0) < 1.0 else 1.0
		arms.strike(Vector3(0.22 * side, -0.35, 0.45) * hard, Vector3(0.5, 0.35 * side, 0.4 * side) * hard)


func _suffer(act: int, dt: float) -> void:
	_daze = move_toward(_daze, 1.0 if act & Kit.ACT_SILENCE else 0.0, dt * 5.0)
	_stuck = move_toward(_stuck, 1.0 if act & Kit.ACT_WHAT == Kit.ACT_HELD else 0.0, dt * 6.0)


# ---- the pose laid on arms and spear

static func _way(aim: Vector3) -> Vector3:
	var yaw := deg_to_rad(aim.x)
	var up := deg_to_rad(aim.y)
	return Vector3(sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))


func _lay(dt: float) -> void:
	var p := _shown
	var spot := p[SPOT]
	var aim := p[AIM]
	var low := Vector3.ZERO
	if _daze > 0.0: # it sags, and sways
		var k := smoothstep(0.0, 1.0, _daze)
		low = Vector3(0.020 * sin(_clock * 2.9), -0.055 + 0.012 * sin(_clock * 2.1), 0.02) * k
		aim += Vector3(5.0 * sin(_clock * 2.3), -7.0 + 2.5 * sin(_clock * 3.1), 6.0) * k
	if _stuck > 0.0: # he pulls against it
		low += Vector3(0.0035 * sin(_clock * 47.0), 0.003 * sin(_clock * 39.0) - 0.012, 0.018 * sin(_clock * 6.0)) * _stuck
	arms.spot = spot + low
	arms.way = _way(aim)
	arms.roll = deg_to_rad(aim.z)
	arms.on = [p[ON].x, p[ON].x + p[ON].y]
	arms.hold = [clampf(p[HOLD].x, 0.0, 1.0), clampf(p[HOLD].y, 0.0, 1.0)]
	arms.turned_round = p[HOLD].z > 0.5
	arms.off_at = [p[FR] + low, p[FL] + low]
	arms.knuckles = [p[KR], p[KL]]
	arms.thumbs = [p[TR], p[TL]]
	arms.elbow_at = [p[ER] + low * 0.7, p[EL] + low * 0.7]
	arms.roots = [p[SR] + low * 0.5, p[SL] + low * 0.5]
	arms.bow = p[ON].z
	arms.sway = 0.85 # two metres of ash do not hop with every step
	for i in 2:
		var free: float = p[FI][i]
		var hand: Array = Arms.blend(_fingers[["ease", i]], _fingers[["fist" if free > 0.0 else "open", i]], absf(free))
		var held: Array = _round(i)
		if i == 1 and p[FI].z > 0.0:
			held = Arms.blend(held, _fingers[["ease", i]], p[FI].z * 0.45)
		var closed := smoothstep(0.10, 0.60, arms.hold[i]) if not seen.empty or move != "cord" else 0.0
		if move == "thrown": # it opens as it lets go
			closed = 0.0
		arms.bent[i] = Arms.blend(hand, held, closed)
	_take_from_world(dt)
	_kick()
	arms.step(player, dt)
	_show_spear()


## The fingers of hand `i` round the shaft as it lies in the palm.
func _round(i: int) -> Array:
	var lies: float = arms.haft.lies[i]
	var n := 1
	while n < Grips.SLANTS.size() - 1 and lies > Grips.SLANTS[n]:
		n += 1
	return Arms.blend(_held[i][n - 1], _held[i][n], clampf(inverse_lerp(Grips.SLANTS[n - 1], Grips.SLANTS[n], lies), 0.0, 1.0))


## The one he pulls out sticks where it sticks: his hands go to it there, and take it along from there.
func _take_from_world(dt: float) -> void:
	arms.from_world = 0.0
	if move != "grip" and _turned < TURNED: # whatever he does next, he comes back out of it as he would have
		_turned += dt
		_turn_arms()
	if move != "grip" or not seen.empty and at >= 0.25 and _there.origin == Vector3.INF:
		return
	if seen.spear_at.is_finite():
		_there = Transform3D(Basis(Quaternion(Vector3.UP, seen.spear_way)) if seen.spear_way.y > -0.99 else Basis.IDENTITY, seen.spear_at)
	if not _there.origin.is_finite():
		return
	var into := global_transform.affine_inverse()
	var tip := into * _there.origin
	var end := into * (_there.origin - _there.basis.y * LONG)
	arms.from_world = 1.0 - smoothstep(0.11, 0.24, at)
	# the point stays where it is; he turns to it, and swings the shaft onto the line his hands are on
	_turn = _turn_to(tip)
	_turned = at
	_turn_arms()
	var stood := (tip - end).normalized()
	var his := (tip - arms.spot).normalized()
	arms.there_way = stood.slerp(his, _gently(0.0, 0.12, at)).normalized() if stood.dot(his) > -0.9 else his
	arms.there_butt = tip - arms.there_way * LONG


static func _gently(from: float, to: float, t: float) -> float:
	var k := clampf((t - from) / (to - from), 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)


func _turn_arms() -> void:
	var by := Basis.IDENTITY.slerp(_turn, _gently(0.0, 0.13, _turned) * (1.0 - _gently(0.12, TURNED, _turned)))
	arms.spot = by * arms.spot
	arms.way = by * arms.way
	for i in 2:
		for of: Array in [arms.off_at, arms.knuckles, arms.thumbs, arms.elbow_at, arms.roots]:
			of[i] = by * (of[i] as Vector3)


## Radians to the left and up from where he looks.
static func _aside(at_: Vector3) -> Vector2:
	return Vector2(atan2(-at_.x, -at_.z), atan2(at_.y, Vector2(at_.x, at_.z).length()))


## How far he turns from where "grip" has the point to where it is.
static func _turn_to(tip: Vector3) -> Basis:
	var by := _aside(tip) - STUCK
	by.x *= 1.3 if by.x < 0.0 else 1.0
	by.y = minf(by.y, 0.0) # up to it the shaft alone will do
	return Basis(Vector3.UP, by.x + STUCK.x) * Basis(Vector3.RIGHT, by.y) * Basis(Vector3.UP, -STUCK.x)


func _kick() -> void:
	if not _thigh:
		return
	_thigh.visible = move in ["kick", "jumpkick", "jumpkick_ends"] and _shown[SOLE].y > -1.40
	arms.leg = [] if not _thigh.visible else [_leg, _shown[HIP], _shown[SOLE], _shown[KNEE], _shown[TOES]]


## How near a spear comes to his eyes, its butt `end` from them.
static func _past(end: Vector3, way: Vector3) -> float:
	return (end + way * clampf(-end.dot(way), 0.0, LONG)).length()


func _show_spear() -> void:
	var there: bool = not seen.empty or move == "grip" and arms.from_world > 0.0 and _past(arms.spear.origin, arms.spear.basis.y.normalized()) > 0.13
	if seen.thrown or _drawn and not there:
		_let_go = _lies(global_transform * _lay_so)
	_drawn = there
	_lay_so = arms.spear
	spear.visible = there
	spear.transform = arms.spear
	var bow: Vector3 = arms.bowed
	var beside: bool = seen.spear in [State.Spear.AIR, State.Spear.CORD, State.Spear.GRIP] or seen.near and seen.spear != State.Spear.HAND
	if not there and seen.empty and beside and seen.spear_at.is_finite() and player.has_method("look_node"):
		# leaving his hand, on the way into it or where he could take hold of it, with its butt beside him: the one in the world is
		# not drawn so near to his eyes
		var its: Transform3D = player.look_node().flying(seen)
		var end := its * Vector3(0, 0, LONG)
		var off: Vector3 = end - player.head.global_position
		var past := _past(off, -its.basis.z)
		if Vector2(off.x, off.z).length() < BESIDE and (past > 0.22 or not seen.near):
			spear.visible = true
			spear.global_transform = Transform3D(Basis(its.basis.x, -its.basis.z, its.basis.y), end)
			bow = Vector3.ZERO
	for mi in _bars:
		if mi.get_blend_shape_count() == 2:
			mi.set_blend_shape_value(0, bow.x)
			mi.set_blend_shape_value(1, bow.z)
