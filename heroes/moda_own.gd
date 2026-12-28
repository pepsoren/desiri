extends RefCounted
## What Moda's left hand does in his own view: it slams his shield into the ground and it makes the fist of his war
## cry. The rest of the time it is under the picture; it never comes or goes but by moving. His right arm is the gun,
## heroes/moda_body.gd lays that over these arms. Places in metres from the eyes (right, up, back).

const Kit := preload("res://abilities/kit.gd")
const Arms := preload("res://motion/arms.gd")
const Acting := preload("res://motion/acting.gd")
const Mover := preload("res://motion/mover.gd")

# Fingers, in degrees more than the model has them: see heroes/ines_own.gd.
const SLACK := [16, 26, 20, 32, 26, 36, 32, 42, 2, 2, 8, -14]
const OPEN := [0, 12, 2, 14, 5, 18, 8, 24, 9, -8, 4, -8]
const SPREAD := [-16, 6, -14, 6, -14, 8, -16, 10, 15, -20, -8, 0] # bent back by what it leans on
const HALF := [40, 46, 48, 54, 56, 62, 62, 68, 4, 12, 20, -36]
const FIST := [80, 90, 81, 92, 82, 92, 83, 90, -1, 40, 32, -68]

# [wrist, knuckles, thumb's side, fingers, elbow out]
const AWAY := [Vector3(-0.42, -0.84, -0.40), Vector3(0.10, 0.10, -1.0), Vector3(0.60, 0.70, 0.20), SLACK, 0.2]
const BEHIND := [Vector3(0.45, -0.80, -0.20), Vector3(0, -0.3, -1), Vector3(-0.6, 0.7, 0), SLACK, 0.2] # the right one, under the gun

const MOVES := {
	# The shield: the hand comes up open, is drawn back over it, and comes down on it flat with his weight behind
	Kit.ONE: [null,
		[[0.10, 0.84, 1.22], 0.50, [
			[0.0, Vector3(-0.42, -0.64, -0.46), Vector3(0.10, 0.50, -0.86), Vector3(0.80, 0.40, 0.40), SLACK, 0.3],
			[0.13, Vector3(-0.38, -0.27, -0.49), Vector3(0.10, 0.80, -0.60), Vector3(0.94, 0.02, 0.18), OPEN, 0.4],
			[0.22, Vector3(-0.36, -0.10, -0.44), Vector3(0.12, 0.90, -0.42), Vector3(0.94, -0.06, 0.20), OPEN, 0.9],
			[0.285, Vector3(-0.34, -0.11, -0.50), Vector3(0.12, 0.76, -0.64), Vector3(0.94, 0.02, 0.24), SPREAD, 0.9],
			[0.355, Vector3(-0.24, -0.395, -0.70), Vector3(0.16, 0.16, -0.97), Vector3(0.97, -0.06, 0.16), SPREAD, 0.7],
			[0.41, Vector3(-0.235, -0.430, -0.695), Vector3(0.16, 0.30, -0.94), Vector3(0.97, -0.04, 0.16), SPREAD, 0.6],
			[0.53, Vector3(-0.240, -0.395, -0.685), Vector3(0.18, 0.20, -0.96), Vector3(0.96, 0.00, 0.18), OPEN, 0.6],
			[0.68, Vector3(-0.255, -0.385, -0.660), Vector3(0.18, 0.06, -0.98), Vector3(0.94, 0.12, 0.20), OPEN, 0.6],
			[0.84, Vector3(-0.310, -0.470, -0.540), Vector3(0.20, -0.30, -0.93), Vector3(0.84, 0.40, 0.20), SLACK, 0.4],
			[1.10, Vector3(-0.400, -0.760, -0.320), Vector3(0.14, -0.10, -0.98), Vector3(0.66, 0.66, 0.20), SLACK, 0.2]]]],
	# The war cry: a fist is made low and drawn back, goes up, is pulled down again and goes up for good as he calls
	Kit.ULTIMATE: [null,
		[[0.12, 1.50, 1.88], 1.36, [
			[0.0, Vector3(-0.42, -0.66, -0.34), Vector3(0.14, 0.40, -0.90), Vector3(0.10, 0.90, 0.40), SLACK, 0.2],
			[0.17, Vector3(-0.35, -0.42, -0.40), Vector3(0.14, 0.76, -0.63), Vector3(-0.44, 0.60, 0.60), HALF, 0.1],
			[0.31, Vector3(-0.33, -0.40, -0.36), Vector3(0.12, 0.90, -0.42), Vector3(-0.74, 0.34, 0.56), FIST, 0.1],
			[0.52, Vector3(-0.265, -0.165, -0.450), Vector3(0.12, 0.98, -0.14), Vector3(-0.84, 0.14, 0.52), FIST, 0.0],
			[0.64, Vector3(-0.268, -0.182, -0.445), Vector3(0.12, 0.98, -0.18), Vector3(-0.84, 0.14, 0.52), FIST, 0.0],
			[0.90, Vector3(-0.310, -0.345, -0.360), Vector3(0.14, 0.93, -0.34), Vector3(-0.76, 0.30, 0.56), FIST, 0.1],
			[0.99, Vector3(-0.308, -0.350, -0.355), Vector3(0.14, 0.92, -0.38), Vector3(-0.76, 0.30, 0.56), FIST, 0.1],
			[1.15, Vector3(-0.240, -0.080, -0.475), Vector3(0.12, 0.99, -0.04), Vector3(-0.87, 0.10, 0.48), FIST, 0.0],
			[1.26, Vector3(-0.244, -0.106, -0.466), Vector3(0.12, 0.99, -0.10), Vector3(-0.87, 0.10, 0.48), FIST, 0.0],
			[1.42, Vector3(-0.252, -0.130, -0.455), Vector3(0.12, 0.98, -0.16), Vector3(-0.85, 0.14, 0.50), FIST, 0.0],
			[1.58, Vector3(-0.325, -0.370, -0.400), Vector3(0.14, 0.80, -0.58), Vector3(-0.56, 0.56, 0.60), HALF, 0.1],
			[1.78, Vector3(-0.410, -0.740, -0.320), Vector3(0.14, 0.20, -0.96), Vector3(0.10, 0.90, 0.40), SLACK, 0.2]]]],
}

var arms: Arms
var acting: Acting

var _player: Node
var _rest := []
var _clock := 0.0
var _alive := false
var _hit := false


func _init(figure: Node3D, player: Node, size: float) -> void:
	_player = player
	arms = Arms.new(figure, "moda")
	figure.hands = arms
	arms.base = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(0, -1.64, -0.02) * size)
	arms.stands = Vector3(0.36, -0.52, -0.02)
	arms.soften = 0.060
	acting = Acting.new(arms, MOVES)
	_rest = [acting.pose(0, BEHIND), acting.pose(1, AWAY)]
	for i in 2:
		arms.middle[i] = _rest[i][0]


## `into`: seconds into the move of `slot`, -1 for none.
func show(slot: int, into: float, dt: float) -> void:
	_clock += dt
	if not _alive:
		_alive = true
		acting.forget()
	var acts := into >= 0.0 and acting.has(slot, 1)
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var held: Array = (_rest[i] as Array).duplicate()
		if i == 1 and acts:
			held = acting.in_move(slot, i, into, held)
			if slot == Kit.ULTIMATE: # all his strength is in it
				var tight := smoothstep(0.40, 0.54, into) * (1.0 - smoothstep(0.62, 0.80, into)) * 0.6 + smoothstep(1.06, 1.18, into) * (1.0 - smoothstep(1.34, 1.52, into))
				held[0] += Vector3(sin(_clock * 57.0), sin(_clock * 71.0 + 1.0), sin(_clock * 49.0 + 2.0)) * 0.0045 * tight
		arms.quick[i] = minf(arms.quick[i], haste + dt * 16.0)
		acting.go(i, held, slot if acts and i == 1 else "rest", into if acts and i == 1 else 0.0, dt, 0.42)
	var struck := acts and slot == Kit.ONE and into >= 0.35
	if struck and not _hit: # it goes through all of him
		arms.kick(Vector3(0.02, -0.55, 0.20), Vector3(-0.9, 0.0, 0.25))
	_hit = struck
	arms.step(_player, dt)


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	arms.step(_player, dt, dying)
