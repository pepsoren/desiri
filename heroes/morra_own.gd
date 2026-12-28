extends RefCounted
## What Morra's hands do in her own view: the machine in both, the left one free for the line: it fetches a peg and
## drives it into the ground, takes the line and hangs on it, and hauls until the whole cloth comes out.
## This says only where hands, fingers and machine should be; motion/gun_arms.gd takes them there on springs.
## heroes/morra_body.gd says what she does. Places in metres from the eyes (right, up, back), or, where it says so, in
## the machine's own axes from its grip.

const Kit := preload("res://abilities/kit.gd")
const Keys := preload("res://motion/curve.gd")
const Arms := preload("res://motion/gun_arms.gd")
const Acting := preload("res://motion/acting.gd")
const Mover := preload("res://motion/mover.gd")

const REST := Vector3(0.19, -0.285, -0.43) # where her own view wants the machine

# Fingers, in degrees more than the model has them, see motion/arms.gd.
const STOCK := [6, 18, 56, 58, 60, 60, 64, 58, 1, 14, 40, 40] # round the grip, one along the trigger
const PULL := [10, 42, 58, 59, 62, 61, 66, 59, 1, 14, 41, 41]
const FORE := [46, 46, 48, 48, 52, 50, 56, 50, 2, 6, 24, 20] # under the wood lashed on in front
const LIFTED := [20, 26, 26, 30, 34, 34, 42, 38, 5, -2, 14, -14] # and off it
const OPEN := [2, 12, 5, 14, 9, 18, 12, 24, 7, -8, 8, -12]
const WIDE := [-14, 4, -10, 4, -8, 6, -12, 8, 13, -18, -6, 0]
const GRAB := [66, 80, 66, 80, 68, 80, 70, 78, 0, 30, 34, -48] # through the ring of a peg
const FIST := [72, 86, 74, 88, 76, 88, 78, 86, 0, 36, 32, -60] # about the line
const HALF := [38, 46, 40, 48, 43, 50, 47, 52, 3, 10, 18, -26]
const LOOSE := [12, 24, 18, 30, 24, 36, 30, 40, 3, 2, 10, -18]

# How each hand holds the machine: [wrist, knuckles, thumb's side, fingers, elbow out], in its axes.
const GRIP := [
	[Vector3(0.046, -0.014, 0.088), Vector3(-0.20, -0.20, -0.96), Vector3(-0.05, 0.96, -0.24), STOCK, 0.45],
	[Vector3(-0.052, -0.058, -0.325), Vector3(0.67, 0.28, -0.69), Vector3(-0.62, 0.30, -0.72), FORE, 0.15]]

const MOVES := {
	# Stake: down to her belt for a peg, up with it by its ring, and driven down at the ground before her
	Kit.ONE: [null,
		[[0.13, 0.82, 1.18], 0.74, [
			[0.0, Vector3(0.050, -0.390, -0.660), Vector3(0.50, 0.10, -0.86), Vector3(0.10, 0.90, 0.10), LIFTED, 0.2],
			[0.13, Vector3(-0.180, -0.480, -0.430), Vector3(0.05, -0.40, -0.91), Vector3(0.86, 0.40, -0.10), OPEN, 0.4],
			[0.195, Vector3(-0.310, -0.500, -0.330), Vector3(0.00, -0.50, -0.86), Vector3(0.98, 0.05, 0.10), OPEN, 0.6],
			[0.305, Vector3(-0.328, -0.445, -0.330), Vector3(0.02, -0.36, -0.93), Vector3(0.98, 0.04, 0.10), GRAB, 0.6],
			[0.42, Vector3(-0.295, -0.070, -0.450), Vector3(0.10, 0.24, -0.96), Vector3(0.98, 0.04, 0.14), GRAB, 0.7],
			[0.50, Vector3(-0.262, 0.034, -0.420), Vector3(0.10, 0.62, -0.78), Vector3(0.98, 0.00, 0.16), GRAB, 0.8],
			[0.532, Vector3(-0.255, 0.032, -0.430), Vector3(0.10, 0.60, -0.79), Vector3(0.98, 0.00, 0.16), GRAB, 0.8],
			[0.61, Vector3(-0.190, -0.230, -0.650), Vector3(0.10, 0.06, -0.99), Vector3(0.98, 0.02, 0.12), HALF, 0.5],
			[0.69, Vector3(-0.150, -0.450, -0.630), Vector3(0.08, -0.46, -0.88), Vector3(0.98, 0.06, 0.08), OPEN, 0.4],
			[0.80, Vector3(-0.150, -0.500, -0.560), Vector3(0.14, -0.38, -0.91), Vector3(0.94, 0.26, 0.10), OPEN, 0.4],
			[0.95, Vector3(-0.060, -0.440, -0.560), Vector3(0.36, 0.00, -0.93), Vector3(0.50, 0.80, 0.10), LOOSE, 0.3],
			[1.18, Vector3(0.050, -0.390, -0.660), Vector3(0.50, 0.10, -0.86), Vector3(0.10, 0.90, 0.10), LIFTED, 0.2]]]],
	# Ride: up for the line, a fist about it, her weight on it, and it takes her along
	Kit.TWO: [null,
		[[0.13, 90.0, 91.0], 0.78, [
			[0.0, Vector3(0.050, -0.390, -0.660), Vector3(0.50, 0.10, -0.86), Vector3(0.10, 0.90, 0.10), LIFTED, 0.2],
			[0.14, Vector3(-0.120, -0.330, -0.500), Vector3(0.20, 0.46, -0.86), Vector3(0.50, 0.66, 0.40), OPEN, 0.5],
			[0.29, Vector3(-0.268, 0.085, -0.500), Vector3(0.24, 0.70, -0.67), Vector3(0.10, 0.70, 0.70), WIDE, 0.6],
			[0.345, Vector3(-0.268, 0.112, -0.505), Vector3(0.40, 0.52, -0.76), Vector3(-0.06, 0.84, 0.54), OPEN, 0.0],
			[0.43, Vector3(-0.262, 0.100, -0.495), Vector3(0.52, 0.34, -0.78), Vector3(-0.12, 0.92, 0.36), FIST, 0.0],
			[0.50, Vector3(-0.268, 0.030, -0.445), Vector3(0.56, 0.26, -0.79), Vector3(-0.14, 0.94, 0.30), FIST, 0.0],
			[0.63, Vector3(-0.285, 0.165, -0.485), Vector3(0.50, 0.44, -0.75), Vector3(-0.14, 0.88, 0.44), FIST, 0.0],
			[0.80, Vector3(-0.290, 0.125, -0.470), Vector3(0.52, 0.38, -0.76), Vector3(-0.14, 0.90, 0.40), FIST, 0.0],
			[1.20, Vector3(-0.290, 0.135, -0.475), Vector3(0.52, 0.38, -0.76), Vector3(-0.14, 0.90, 0.40), FIST, 0.0]]]],
	# Full cloth: the slack in, a turn of the line round her hand, all her weight on it, and down with it
	Kit.ULTIMATE: [null,
		[[0.13, 1.98, 2.42], 1.72, [
			[0.0, Vector3(0.050, -0.390, -0.660), Vector3(0.50, 0.10, -0.86), Vector3(0.10, 0.90, 0.10), LIFTED, 0.2],
			[0.135, Vector3(-0.120, -0.330, -0.500), Vector3(0.20, 0.46, -0.86), Vector3(0.50, 0.66, 0.40), OPEN, 0.5],
			[0.29, Vector3(-0.258, 0.080, -0.500), Vector3(0.24, 0.70, -0.67), Vector3(0.10, 0.70, 0.70), WIDE, 0.6],
			[0.35, Vector3(-0.256, 0.112, -0.505), Vector3(0.40, 0.54, -0.76), Vector3(-0.05, 0.82, 0.55), OPEN, 0.1],
			[0.45, Vector3(-0.250, 0.092, -0.490), Vector3(0.50, 0.40, -0.77), Vector3(-0.10, 0.90, 0.40), FIST, 0.1],
			[0.595, Vector3(-0.292, -0.180, -0.405), Vector3(0.62, 0.10, -0.78), Vector3(-0.10, 0.98, 0.10), FIST, 0.9],
			[0.71, Vector3(-0.370, -0.165, -0.400), Vector3(0.40, 0.46, -0.79), Vector3(-0.50, 0.80, 0.30), FIST, 0.9],
			[0.81, Vector3(-0.340, -0.010, -0.460), Vector3(0.24, 0.84, -0.49), Vector3(0.00, 0.50, 0.86), FIST, 0.8],
			[0.91, Vector3(-0.265, 0.040, -0.500), Vector3(0.56, 0.44, -0.70), Vector3(-0.10, 0.88, 0.46), FIST, 0.1],
			[1.08, Vector3(-0.258, 0.090, -0.500), Vector3(0.52, 0.46, -0.72), Vector3(-0.12, 0.86, 0.48), FIST, 0.1],
			[1.32, Vector3(-0.270, 0.050, -0.475), Vector3(0.56, 0.36, -0.75), Vector3(-0.14, 0.90, 0.40), FIST, 0.1],
			[1.43, Vector3(-0.268, 0.060, -0.475), Vector3(0.56, 0.36, -0.75), Vector3(-0.14, 0.90, 0.40), FIST, 0.1],
			[1.57, Vector3(-0.390, -0.330, -0.330), Vector3(0.40, -0.30, -0.87), Vector3(0.10, 0.94, -0.20), FIST, 1.0],
			[1.67, Vector3(-0.420, -0.350, -0.330), Vector3(0.20, -0.10, -0.97), Vector3(0.00, 0.98, -0.10), OPEN, 0.9],
			[1.85, Vector3(-0.380, -0.120, -0.480), Vector3(-0.02, 0.62, -0.78), Vector3(-0.80, 0.46, 0.38), WIDE, 0.7],
			[1.99, Vector3(-0.350, -0.090, -0.490), Vector3(0.02, 0.62, -0.78), Vector3(-0.80, 0.46, 0.38), WIDE, 0.7],
			[2.42, Vector3(0.050, -0.390, -0.660), Vector3(0.50, 0.10, -0.86), Vector3(0.00, 0.90, 0.10), LIFTED, 0.2]]]],
}

const PICKED := 0.26 # seconds into a Stake the peg is in her hand
const DRIVEN := 0.575 # and leaves it: it goes on by itself, into the ground
const RING := Vector2(0.066, 0.026) # where the line, or the ring of a peg, goes through her fist
const PEG_RING := 0.782 # metres up a peg its ring is held

var arms: Arms
var acting: Acting
var line := 0.0 ## 1: the kite's line runs into her left fist.
var peg := Transform3D() ## The peg in her hand, from the eyes.
var fist := Vector3.ZERO ## and what goes through her left fist.

var _player: Node
var _grips := []
var _guns := {}
var _clock := 0.0
var _shot := 9.0
var _alive := false
var _heaved := false
var _drove := false
var _went_up := false


func _init(figure: Node3D, player: Node) -> void:
	_player = player
	arms = Arms.new(figure, "morra")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	arms.stands = Vector3(0.175, -0.33, -0.04)
	arms.soften = 0.072
	acting = Acting.new(arms, MOVES)
	for i in 2:
		_grips.append(acting.pose(i, GRIP[i]))
		arms.hold_at(i, GRIP[i][0], GRIP[i][1], GRIP[i][2])
		arms.middle[i] = REST + (GRIP[i][0] as Vector3)
	# what the machine does meanwhile: moved, and turned
	_guns = {
		Kit.ONE: Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.20, 0.030, -0.030, 0.050], [0.42, 0.045, 0.016, 0.060], [0.48, 0.045, 0.018, 0.060], [0.60, 0.060, -0.095, 0.045], [0.74, 0.045, -0.050, 0.040], [1.0, 0.008, 0.004, 0], [1.2, 0, 0, 0]],
			Mover.GR: [[0, 0, 0, 0], [0.20, 0.08, -0.12, -0.14], [0.42, 0.20, -0.16, -0.06], [0.48, 0.20, -0.16, -0.06], [0.60, -0.14, -0.14, -0.26], [0.76, 0.0, -0.10, -0.14], [1.0, 0.02, 0, 0], [1.2, 0, 0, 0]]}),
		Kit.TWO: Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.26, 0.030, -0.010, 0.050], [0.46, 0.035, -0.065, 0.050], [0.62, 0.050, 0.030, 0.030], [0.85, 0.040, -0.020, 0.030]],
			Mover.GR: [[0, 0, 0, 0], [0.26, 0.06, -0.06, -0.12], [0.46, -0.06, -0.08, -0.16], [0.62, 0.14, -0.06, -0.10], [0.85, 0.0, -0.05, -0.12]]}),
		Kit.ULTIMATE: Keys.table({
			Mover.GP: [[0, 0, 0, 0], [0.28, 0.030, 0.000, 0.040], [0.55, 0.045, -0.050, 0.060], [0.80, 0.040, -0.030, 0.050], [1.08, 0.030, 0.014, 0.040], [1.38, 0.035, 0.002, 0.045], [1.54, 0.075, -0.120, 0.080], [1.80, 0.055, -0.040, 0.050], [2.10, 0.010, 0.006, 0.010], [2.4, 0, 0, 0]],
			Mover.GR: [[0, 0, 0, 0], [0.28, 0.08, -0.06, -0.12], [0.55, -0.04, -0.12, -0.22], [0.80, 0.00, -0.08, -0.12], [1.08, 0.10, -0.08, -0.12], [1.38, 0.08, -0.08, -0.14], [1.54, -0.16, -0.20, -0.32], [1.80, 0.08, -0.12, -0.18], [2.10, 0.02, -0.02, -0.02], [2.4, 0, 0, 0]]}),
	}


## A charge has left the rails.
func shoot() -> void:
	_shot = 0.0


## `into`: seconds into the move of `slot`, -1 for none. `pull`: how hard the kite draws at her, 0..1 and in gusts.
func show(slot: int, into: float, pull: float, dt: float) -> void:
	_clock += dt
	_shot += dt
	if not _alive:
		_alive = true
		line = 0.0
		arms.take_hold()
		acting.forget()
	var c := arms.c
	c[Mover.GP] += REST + Vector3(0, 0.010, 0) * pull
	c[Mover.GR] += Vector3(0.05 * pull, 0, 0)
	var acts: bool = into >= 0.0 and acting.has(slot, 1)
	if acts:
		c[Mover.GP] += _guns[slot][Mover.GP].at(into + 0.03)
		c[Mover.GR] += _guns[slot][Mover.GR].at(into + 0.03)
	var hangs := smoothstep(0.55, 1.1, into) if slot == Kit.TWO else 0.0
	var swings := Vector3(sin(_clock * 2.3) + 0.4 * sin(_clock * 3.7), sin(_clock * 3.1 + 1.0) * 0.7, sin(_clock * 1.9 + 0.5)) * hangs
	c[Mover.GP] += swings * Vector3(-0.016, 0.016, 0.012)
	c[Mover.GR] += Vector3(swings.y * 0.03, 0, swings.x * 0.035)
	for i in 2:
		var haste: float = arms.quick[i]
		arms.quick[i] = move_toward(haste, 0.0, dt * 4.0)
		var grip: Array = _grips[i]
		var held := [arms.on_gun(grip[0]), arms.gun_turn.x * (grip[1] as Quaternion), grip[2], grip[3]]
		if arms._fresh:
			held[0] = c[Mover.GP] + (grip[0] as Vector3)
			held[1] = grip[1]
		if i == 0: # one finger is for the trigger
			held[2] = Acting.mix(STOCK, PULL, smoothstep(0.0, 0.02, _shot) * (1.0 - smoothstep(0.09, 0.26, _shot)))
			acting.go(i, held, "rest", 0.0, dt)
			arms.tied[i] = 1.0
			continue
		var on := true
		if acts:
			on = acting.share(slot, i, into) < 0.02
			held = acting.in_move(slot, i, into, held)
			if hangs > 0.0: # it swings her about, and she shifts her fist on it
				held[0] += swings * Vector3(0.026, 0.022, 0.018) + _tremble() * 0.0022 * (0.4 + pull) * hangs
				held[1] = (Quaternion(Vector3.BACK, 0.09 * swings.x) * Quaternion(Vector3.RIGHT, 0.07 * swings.y) * (held[1] as Quaternion)).normalized()
				held[2] = _shifts(held[2], hangs)
			elif slot == Kit.ULTIMATE: # it does not want to come
				held[0] += _tremble() * smoothstep(0.95, 1.36, into) * (1.0 - smoothstep(1.38, 1.46, into)) * 0.0050
		arms.quick[i] = minf(arms.quick[i], haste + dt * 13.0) # cut short, it does not start with a jerk
		arms.let_go(i, on, held, grip[0], LIFTED, Vector3(-0.105, -0.285, 0.050), dt)
		acting.go(i, held, slot if acts else "rest", into if acts else 0.0, dt, 0.42)
	_jolts(slot, into, acts)
	arms.step(_player, dt)
	var has := acts and (slot == Kit.TWO and into > 0.35 or slot == Kit.ULTIMATE and into > 0.35 and into < 1.60)
	line = move_toward(line, float(has), dt * (9.0 if has else 12.0))
	var rig := arms.rig
	var hand := arms.base * Transform3D(Basis(rig.bent[rig.id.handL]) * rig.palm(1), rig.at[rig.id.handL])
	fist = hand * Vector3(RING.x, RING.y, 0)
	var up := -hand.basis.y
	peg = Transform3D(Basis(hand.basis.z, up, (hand.basis.z as Vector3).cross(up)).orthonormalized(), fist)
	peg.origin -= peg.basis.y * PEG_RING


func _jolts(slot: int, into: float, acts: bool) -> void:
	var drove := acts and slot == Kit.ONE and into >= 0.60
	if drove and not _drove:
		arms.kick(Vector3(0.0, -0.45, -0.20), Vector3(-1.4, 0.4, 0.8))
	_drove = drove
	var up := acts and slot == Kit.TWO and into >= 0.50
	if up and not _went_up:
		arms.kick(Vector3(0.0, -0.70, 0.25), Vector3(1.6, 0.0, 0.9))
	_went_up = up
	var heaved := acts and slot == Kit.ULTIMATE and into >= 1.50
	if heaved and not _heaved:
		arms.kick(Vector3(0.10, -0.60, 0.40), Vector3(-1.8, 0.8, 1.2))
	_heaved = heaved


## Hanging by one hand for seconds, she takes a better hold now and then: the fingers let go and close, one by one.
func _shifts(bent: Array, much: float) -> Array:
	var out := bent.duplicate()
	var now := fmod(_clock, 2.6)
	for f in 4:
		var on := smoothstep(0.0, 0.14, now - f * 0.06) * (1.0 - smoothstep(0.15, 0.34, now - f * 0.06)) * much
		out[f * 2] -= 20.0 * on
		out[f * 2 + 1] -= 26.0 * on
	return out


func _tremble() -> Vector3:
	return Vector3(sin(_clock * 53.0), sin(_clock * 61.0 + 1.0), sin(_clock * 43.0 + 2.0))


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	line = 0.0
	arms.c[Mover.GP] = REST if arms.c[Mover.GP] == Vector3.ZERO else arms.c[Mover.GP]
	arms.step(_player, dt, dying)
