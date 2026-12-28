extends "res://motion/acts.gd"
## What Reva's own hands do in his own view: a right hand that throws, waits and catches, and a left one that weighs
## against it. This says only where they should be, motion/arms.gd takes them there. heroes/reva_body.gd tells it
## what he does and hangs the blade in the hand. The times are those of the rules in abilities/reva_*.gd.

const RELEASE := 0.12 # seconds into a throw at which the blade leaves
const MEETS := 0.26 # seconds before it is home that the hand goes to meet it

const CLOSES := 0.06 # and that its fingers begin to close

# Fingers, see motion/acts.gd
const GRIP := [76, 62, 78, 64, 80, 64, 80, 62, -2, 34, 74, 14] # round the bound handle
const TIGHT := [80, 66, 82, 68, 84, 68, 84, 66, -3, 38, 78, 20]
const FLUNG := [6, 10, 10, 14, 16, 20, 20, 24, 8, -8, 6, 4] # it has just gone
const WIDE := [-14, 6, -10, 6, -8, 8, -12, 8, 15, -20, -8, 0]
const READY := [10, 18, 8, 20, 10, 24, 14, 28, 10, -22, 0, 6] # open for it, a little hollow
const MEET := [-10, 14, -8, 14, -6, 14, -8, 16, 15, -24, -2, 4]
const EASY := [10, 24, 14, 28, 20, 34, 26, 38, 6, -4, 12, 14] # claws at ease
const CLAWS := [14, 58, 12, 56, 14, 56, 20, 56, 13, -10, 16, 34] # and out
const REACH := [-12, 26, -14, 22, -12, 24, -10, 30, 15, -22, -4, 18]
const SHUT := [78, 80, 78, 84, 80, 86, 82, 84, -2, 30, 46, 74]
const FLAT := [-16, 8, -16, 8, -14, 10, -14, 12, 13, -18, -10, 6] # against a wall

const REST := [
	[Vector3(0.254, -0.190, -0.472), Vector3(-0.30, 0.12, -0.92), Vector3(0.12, 0.76, -0.64), GRIP, 0.25],
	[Vector3(-0.246, -0.194, -0.420), Vector3(0.36, 0.24, -0.92), Vector3(0.92, 0.40, 0.22), EASY, 0.22]]
const WAIT := [ # the blade is away: an open hand held out for it, the other one lower
	[Vector3(0.244, -0.198, -0.462), Vector3(-0.36, 0.32, -0.88), Vector3(0.48, 0.82, 0.10), READY, 0.30],
	[Vector3(-0.262, -0.214, -0.400), Vector3(0.32, 0.22, -0.94), Vector3(0.86, 0.44, 0.22), EASY, 0.26]]
const MEETING := [Vector3(0.214, -0.166, -0.540), Vector3(-0.28, 0.26, -0.92), Vector3(0.62, 0.74, 0.02), MEET, 0.35]
const RUSHED := [ # low and forward, everything in him wants to go
	[Vector3(0.262, -0.190, -0.452), Vector3(-0.26, 0.20, -0.94), Vector3(0.26, 0.74, -0.62), TIGHT, 0.45],
	[Vector3(-0.244, -0.184, -0.435), Vector3(0.28, 0.36, -0.92), Vector3(0.82, 0.44, 0.34), CLAWS, 0.45]]
const HIDING := [ # unseen: drawn in, close and careful
	[Vector3(0.216, -0.212, -0.420), Vector3(-0.42, 0.10, -0.90), Vector3(0.10, 0.70, -0.70), GRIP, 0.10],
	[Vector3(-0.178, -0.188, -0.425), Vector3(0.48, 0.38, -0.82), Vector3(0.76, 0.50, 0.34), EASY, 0.10]]

const MOVES := {
	# sidearm: a short pull back out to his right, and the arm goes round and across him with it
	"throw": [
		[[0.045, 0.44, 0.74], 0.30, [
			[0.0, Vector3(0.290, -0.176, -0.430), Vector3(-0.06, 0.26, -0.96), Vector3(0.36, 0.80, -0.48), GRIP, 0.4],
			[0.052, Vector3(0.368, -0.142, -0.330), Vector3(0.44, 0.36, -0.82), Vector3(0.72, 0.62, -0.10), TIGHT, 0.9],
			[0.092, Vector3(0.296, -0.162, -0.450), Vector3(0.10, 0.14, -0.98), Vector3(0.76, 0.54, -0.36), TIGHT, 0.9],
			[0.122, Vector3(0.204, -0.176, -0.535), Vector3(-0.32, -0.04, -0.94), Vector3(0.52, 0.70, -0.48), FLUNG, 0.8],
			[0.165, Vector3(0.086, -0.196, -0.520), Vector3(-0.76, -0.12, -0.64), Vector3(-0.14, 0.88, 0.10), WIDE, 0.8],
			[0.230, Vector3(0.024, -0.216, -0.455), Vector3(-0.90, -0.14, -0.42), Vector3(-0.22, 0.88, 0.34), WIDE, 0.7],
			[0.360, Vector3(0.092, -0.222, -0.425), Vector3(-0.74, 0.06, -0.67), Vector3(0.04, 0.90, 0.30), EASY, 0.5],
			[0.560, Vector3(0.206, -0.208, -0.448), Vector3(-0.44, 0.26, -0.86), Vector3(0.36, 0.86, 0.14), READY, 0.35]]],
		[[0.045, 0.40, 0.76], 0.28, [
			[0.0, Vector3(-0.232, -0.184, -0.435), Vector3(0.36, 0.30, -0.90), Vector3(0.88, 0.42, 0.28), EASY, 0.2],
			[0.060, Vector3(-0.186, -0.156, -0.490), Vector3(0.30, 0.38, -0.90), Vector3(0.82, 0.42, 0.38), REACH, 0.4],
			[0.120, Vector3(-0.270, -0.186, -0.405), Vector3(0.24, 0.36, -0.93), Vector3(0.84, 0.44, 0.30), EASY, 0.6],
			[0.190, Vector3(-0.372, -0.226, -0.300), Vector3(0.04, 0.38, -0.95), Vector3(0.80, 0.48, 0.28), CLAWS, 0.7],
			[0.340, Vector3(-0.340, -0.222, -0.330), Vector3(0.16, 0.30, -0.96), Vector3(0.84, 0.46, 0.26), EASY, 0.4]]]],
	# it is home: the fingers snap round it, the arm gives with it, and brings it up again
	"catch": [
		[[0.0, 0.26, 0.56], 0.22, [
			[0.0, Vector3(0.214, -0.166, -0.530), Vector3(-0.28, 0.24, -0.93), Vector3(0.50, 0.80, -0.10), GRIP, 0.4],
			[0.055, Vector3(0.272, -0.180, -0.440), Vector3(0.02, 0.44, -0.90), Vector3(0.24, 0.86, -0.20), TIGHT, 0.6],
			[0.110, Vector3(0.302, -0.212, -0.405), Vector3(0.06, 0.34, -0.94), Vector3(0.36, 0.82, -0.36), TIGHT, 0.5],
			[0.230, Vector3(0.262, -0.176, -0.452), Vector3(-0.30, 0.10, -0.95), Vector3(0.18, 0.76, -0.60), TIGHT, 0.3],
			[0.400, Vector3(0.254, -0.190, -0.472), Vector3(-0.30, 0.12, -0.92), Vector3(0.12, 0.76, -0.64), GRIP, 0.25]]],
		[[0.05, 0.22, 0.52], 0.20, [
			[0.0, Vector3(-0.256, -0.206, -0.408), Vector3(0.34, 0.24, -0.93), Vector3(0.88, 0.42, 0.24), EASY, 0.2],
			[0.080, Vector3(-0.290, -0.184, -0.385), Vector3(0.22, 0.42, -0.91), Vector3(0.80, 0.44, 0.36), WIDE, 0.5],
			[0.260, Vector3(-0.252, -0.198, -0.415), Vector3(0.36, 0.24, -0.92), Vector3(0.90, 0.41, 0.22), EASY, 0.2]]]],
	# asked to throw while it is away: the hand closes on nothing
	"empty": [
		[[0.05, 0.14, 0.40], 0.16, [
			[0.0, Vector3(0.244, -0.198, -0.462), Vector3(-0.36, 0.32, -0.88), Vector3(0.48, 0.82, 0.10), READY, 0.3],
			[0.080, Vector3(0.216, -0.178, -0.500), Vector3(-0.42, 0.14, -0.90), Vector3(0.30, 0.88, 0.02), SHUT, 0.4],
			[0.200, Vector3(0.252, -0.206, -0.448), Vector3(-0.32, 0.30, -0.90), Vector3(0.50, 0.80, 0.12), READY, 0.3]]],
		[]],
	# the claws far ahead of him, the blade swept out behind; then both come up as he digs in
	"dash": [
		[[0.05, 0.36, 0.66], 0.34, [
			[0.0, Vector3(0.280, -0.188, -0.430), Vector3(-0.16, 0.12, -0.98), Vector3(0.30, 0.78, -0.50), TIGHT, 0.4],
			[0.070, Vector3(0.356, -0.206, -0.310), Vector3(0.20, -0.02, -0.98), Vector3(0.66, 0.70, -0.20), TIGHT, 0.8],
			[0.190, Vector3(0.368, -0.200, -0.292), Vector3(0.26, 0.00, -0.96), Vector3(0.72, 0.66, -0.16), TIGHT, 0.9],
			[0.300, Vector3(0.268, -0.150, -0.455), Vector3(-0.22, 0.30, -0.92), Vector3(0.20, 0.84, -0.40), TIGHT, 0.6],
			[0.420, Vector3(0.248, -0.176, -0.472), Vector3(-0.30, 0.10, -0.94), Vector3(0.14, 0.80, -0.54), GRIP, 0.3]]],
		[[0.04, 0.36, 0.68], 0.34, [
			[0.0, Vector3(-0.212, -0.176, -0.460), Vector3(0.32, 0.28, -0.92), Vector3(0.88, 0.42, 0.26), EASY, 0.2],
			[0.075, Vector3(-0.128, -0.138, -0.590), Vector3(0.18, 0.16, -0.97), Vector3(0.80, 0.58, 0.20), REACH, 0.3],
			[0.140, Vector3(-0.140, -0.154, -0.560), Vector3(0.22, -0.02, -0.97), Vector3(0.80, 0.58, 0.16), CLAWS, 0.4],
			[0.235, Vector3(-0.304, -0.204, -0.350), Vector3(0.16, 0.14, -0.98), Vector3(0.90, 0.44, 0.16), CLAWS, 0.7],
			[0.330, Vector3(-0.272, -0.150, -0.430), Vector3(0.18, 0.54, -0.87), Vector3(0.76, 0.44, 0.46), WIDE, 0.6],
			[0.470, Vector3(-0.248, -0.188, -0.422), Vector3(0.34, 0.28, -0.92), Vector3(0.88, 0.42, 0.26), EASY, 0.2]]]],
	# into something: both hands up against it, they give, and it throws him back
	"bump": [
		[[0.035, 0.28, 0.58], 0.24, [
			[0.0, Vector3(0.250, -0.160, -0.470), Vector3(-0.32, 0.30, -0.90), Vector3(0.20, 0.82, -0.36), TIGHT, 0.6],
			[0.055, Vector3(0.216, -0.126, -0.510), Vector3(-0.58, 0.36, -0.73), Vector3(0.26, 0.84, 0.10), TIGHT, 0.9],
			[0.110, Vector3(0.244, -0.146, -0.392), Vector3(-0.54, 0.42, -0.73), Vector3(0.34, 0.80, 0.14), TIGHT, 1.0],
			[0.230, Vector3(0.324, -0.232, -0.345), Vector3(-0.02, 0.12, -0.99), Vector3(0.40, 0.80, -0.30), TIGHT, 0.5],
			[0.400, Vector3(0.254, -0.184, -0.462), Vector3(-0.30, 0.12, -0.92), Vector3(0.12, 0.76, -0.64), GRIP, 0.25]]],
		[[0.035, 0.28, 0.58], 0.24, [
			[0.0, Vector3(-0.220, -0.150, -0.520), Vector3(0.10, 0.60, -0.79), Vector3(0.86, 0.36, 0.36), FLAT, 0.5],
			[0.050, Vector3(-0.214, -0.136, -0.535), Vector3(0.02, 0.86, -0.50), Vector3(0.96, 0.06, 0.24), FLAT, 0.8],
			[0.110, Vector3(-0.228, -0.156, -0.395), Vector3(0.02, 0.92, -0.38), Vector3(0.96, 0.02, 0.24), FLAT, 1.0],
			[0.230, Vector3(-0.312, -0.232, -0.330), Vector3(0.18, 0.36, -0.94), Vector3(0.86, 0.44, 0.28), WIDE, 0.6],
			[0.400, Vector3(-0.248, -0.194, -0.420), Vector3(0.34, 0.26, -0.92), Vector3(0.90, 0.41, 0.24), EASY, 0.2]]]],
	# it takes hold of him: both arms drawn up before him and shut, the veins alight, and torn down and open
	"burst": [
		[[0.06, 0.36, 0.66], 0.36, [
			[0.0, Vector3(0.248, -0.180, -0.460), Vector3(-0.32, 0.20, -0.92), Vector3(0.16, 0.80, -0.44), GRIP, 0.3],
			[0.105, Vector3(0.204, -0.138, -0.420), Vector3(-0.52, 0.32, -0.79), Vector3(0.22, 0.88, 0.00), TIGHT, 0.8],
			[0.175, Vector3(0.196, -0.132, -0.402), Vector3(-0.56, 0.36, -0.75), Vector3(0.24, 0.88, 0.06), TIGHT, 0.9],
			[0.265, Vector3(0.345, -0.232, -0.335), Vector3(0.10, 0.02, -0.99), Vector3(0.58, 0.74, -0.34), TIGHT, 0.7],
			[0.430, Vector3(0.264, -0.188, -0.445), Vector3(-0.26, 0.20, -0.94), Vector3(0.26, 0.76, -0.58), TIGHT, 0.4]]],
		[[0.06, 0.36, 0.66], 0.36, [
			[0.0, Vector3(-0.232, -0.178, -0.435), Vector3(0.36, 0.38, -0.88), Vector3(0.82, 0.44, 0.34), EASY, 0.3],
			[0.110, Vector3(-0.200, -0.146, -0.420), Vector3(0.24, 0.66, -0.71), Vector3(0.10, 0.72, 0.68), CLAWS, 0.8],
			[0.185, Vector3(-0.192, -0.138, -0.402), Vector3(0.24, 0.72, -0.65), Vector3(-0.06, 0.66, 0.75), SHUT, 0.9],
			[0.275, Vector3(-0.338, -0.220, -0.330), Vector3(-0.04, 0.16, -0.99), Vector3(0.78, 0.52, 0.22), WIDE, 0.7],
			[0.440, Vector3(-0.246, -0.186, -0.430), Vector3(0.28, 0.36, -0.92), Vector3(0.82, 0.44, 0.34), CLAWS, 0.4]]]],
	# he draws his arms across himself, folds up small, and is gone; what is left of him opens again
	"unseen": [
		[[0.20, 0.56, 1.00], 0.40, [
			[0.0, Vector3(0.232, -0.186, -0.452), Vector3(-0.38, 0.16, -0.91), Vector3(0.14, 0.80, -0.50), GRIP, 0.3],
			[0.220, Vector3(0.186, -0.190, -0.440), Vector3(-0.68, 0.16, -0.72), Vector3(0.34, 0.86, -0.20), TIGHT, 0.6],
			[0.440, Vector3(0.172, -0.200, -0.420), Vector3(-0.74, 0.14, -0.66), Vector3(0.38, 0.86, -0.14), TIGHT, 0.6],
			[0.560, Vector3(0.240, -0.216, -0.390), Vector3(-0.32, 0.08, -0.94), Vector3(0.20, 0.72, -0.62), GRIP, 0.4],
			[0.900, Vector3(0.216, -0.212, -0.420), Vector3(-0.42, 0.10, -0.90), Vector3(0.10, 0.70, -0.70), GRIP, 0.1]]],
		[[0.18, 0.56, 1.00], 0.40, [
			[0.0, Vector3(-0.212, -0.184, -0.436), Vector3(0.42, 0.32, -0.87), Vector3(0.80, 0.48, 0.30), EASY, 0.2],
			[0.200, Vector3(-0.186, -0.158, -0.372), Vector3(0.70, 0.36, -0.62), Vector3(0.20, 0.86, 0.46), CLAWS, 0.6],
			[0.440, Vector3(-0.174, -0.166, -0.352), Vector3(0.76, 0.32, -0.56), Vector3(0.16, 0.86, 0.48), SHUT, 0.6],
			[0.570, Vector3(-0.232, -0.182, -0.395), Vector3(0.30, 0.40, -0.90), Vector3(0.78, 0.46, 0.38), WIDE, 0.5],
			[0.900, Vector3(-0.178, -0.188, -0.425), Vector3(0.48, 0.38, -0.82), Vector3(0.76, 0.50, 0.34), EASY, 0.1]]]],
	# when nothing happens: he turns the blade over to see its other face, and lets the claws of his left hand run
	"idle": [
		[[0.8, 3.0, 4.0], 0.0, [
			[0.0, Vector3(0.250, -0.182, -0.468), Vector3(-0.30, 0.12, -0.92), Vector3(0.12, 0.76, -0.64), GRIP, 0.2],
			[0.9, Vector3(0.226, -0.174, -0.455), Vector3(-0.50, 0.14, -0.85), Vector3(0.24, 0.80, -0.50), GRIP, 0.3],
			[1.7, Vector3(0.232, -0.168, -0.440), Vector3(-0.76, 0.12, -0.64), Vector3(0.24, 0.80, -0.44), GRIP, 0.5],
			[2.6, Vector3(0.246, -0.176, -0.462), Vector3(-0.08, 0.22, -0.97), Vector3(0.16, 0.80, -0.56), GRIP, 0.2],
			[3.2, Vector3(0.254, -0.190, -0.472), Vector3(-0.30, 0.12, -0.92), Vector3(0.12, 0.76, -0.64), GRIP, 0.2]]],
		[[1.0, 3.6, 4.6], 0.0, [
			[0.0, Vector3(-0.246, -0.192, -0.420), Vector3(0.36, 0.26, -0.91), Vector3(0.90, 0.41, 0.24), EASY, 0.2],
			[1.5, Vector3(-0.236, -0.182, -0.425), Vector3(0.36, 0.54, -0.76), Vector3(-0.10, 0.76, 0.64), EASY, 0.3],
			[2.8, Vector3(-0.230, -0.180, -0.430), Vector3(0.38, 0.54, -0.75), Vector3(-0.18, 0.74, 0.65), EASY, 0.3],
			[3.7, Vector3(-0.234, -0.188, -0.420), Vector3(0.38, 0.30, -0.90), Vector3(0.82, 0.46, 0.28), EASY, 0.2]]]],
}

var out := false ## the blade is away
var home := 9.0 ## seconds until it is back in the hand
var rushing := false
var hidden := false

var _waiting := 0.0
var _rush := 0.0
var _hiding := 0.0
var _meets := 0.0
var _swung := 0.0


func _init(body: Node3D, figure: Node3D, player: Node) -> void:
	super(body, figure, player, "reva")
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	hold("rest", REST)
	hold("wait", WAIT)
	hold("rushed", RUSHED)
	hold("hiding", HIDING)
	hold("meeting", [MEETING, WAIT[1]])
	teach(MOVES)


func _new_life() -> void:
	_waiting = 0.0
	_rush = 0.0
	_hiding = 0.0
	_meets = 0.0


func show(dt: float) -> void:
	tick(dt)
	_waiting = move_toward(_waiting, 1.0 if out else 0.0, dt * (4.0 if out else 6.0))
	_rush = move_toward(_rush, 1.0 if rushing else 0.0, dt * (5.0 if rushing else 2.6))
	_hiding = move_toward(_hiding, 1.0 if hidden else 0.0, dt * (4.0 if hidden else 2.4))
	_meets = move_toward(_meets, 1.0 if out and home < MEETS else 0.0, dt * (5.5 if out else 9.0))
	_swung += dt
	arms.loose = 0.38
	swing_by(lerpf(0.036, 0.078, _rush) * (1.0 - 0.45 * _hiding))
	if out:
		rest_t = 0.0
	var idle := fmod(rest_t, 12.0) - 5.0
	var wait := smoothstep(0.0, 1.0, _waiting)
	for i in 2:
		var held: Array = _said[["rest", i]]
		held = between(held, _said[["hiding", i]], smoothstep(0.0, 1.0, _hiding))
		held = between(held, _said[["rushed", i]], smoothstep(0.0, 1.0, _rush) * 0.85)
		arms.middle[i] = held[0]
		if i == 0 and out or i == 1:
			held = between(held, _said[["wait", i]], wait)
		held = breathing(i, held, 1.0 + 0.5 * wait, 0.35 if i == 0 and not out else 1.0 + wait)
		if i == 0 and out:
			held = _open_hand(held, wait)
		if _rush > 0.0: # it hums in him
			held[0] += Vector3(sin(clock * 41.0 + i * 2.0), sin(clock * 47.0 + i), 0) * 0.0011 * _rush
		if idle > 0.0 and not out:
			held = in_move("idle", i, idle, held)
			if i == 1:
				held[2] = _claws_run(held[2], idle)
		give(i, acted(i, held))
	arms.step(_player, dt)


## The open hand while it is away: it feels for it, and as it comes in goes to meet it and opens wide.
func _open_hand(held: Array, wait: float) -> Array:
	var sway := Vector3(sin(clock * 1.9) * 0.007, sin(clock * 2.6 + 0.8) * 0.006, sin(clock * 1.4) * 0.007) * wait
	held[0] += sway
	held[1] = Quaternion.from_euler(Vector3(sin(clock * 2.2) * 0.05, sin(clock * 1.7 + 1.0) * 0.05, sin(clock * 1.3) * 0.07) * wait) * (held[1] as Quaternion)
	var k := smoothstep(0.0, 1.0, _meets)
	if k > 0.0:
		arms.quick[0] = maxf(arms.quick[0], k * 0.75)
	held = between(held, _said[["meeting", 0]], k)
	if home < CLOSES: # the fingers begin to close before it is there
		held[2] = mix(held[2], GRIP, 0.55 * smoothstep(CLOSES, 0.0, home))
	return held


## One claw after another draws in and stretches.
static func _claws_run(fingers: Array, t: float) -> Array:
	var its := fingers.duplicate()
	for f in 4:
		for again in 2:
			var k := maxf(0.0, 1.0 - absf(t - 1.55 - again * 1.05 - (3 - f) * 0.17) / 0.34)
			k = k * k * (3.0 - 2.0 * k)
			its[f * 2] += 40.0 * k
			its[f * 2 + 1] += 38.0 * k
	return its


# ---- what he does

func threw() -> void:
	start("throw", 0.0, 0.05)


## Out of the end of a throw the arm has to turn round first.
func dashed() -> void:
	start("dash", 0.0, 0.05, 0.13 if playing("throw") else 0.0)


## It is caught: the arm is driven back by it.
func caught() -> void:
	start("catch", 0.0, 0.045)
	arms.quick[0] = 1.0
	arms.shove(0, Vector3(0.55, -0.35, 1.5), Vector3(3.0, -2.0, 1.5))
	arms.shove(1, Vector3(-0.15, 0.10, 0.25), Vector3(0.6, 0.4, 0))


## Asked to throw while it is away, the hand at least closes on nothing.
func grasped() -> void:
	if since.empty > 0.35 and not playing("throw"):
		start("empty", 0.0, 0.05)
