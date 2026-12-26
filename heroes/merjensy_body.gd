extends "res://motion/actor.gd"
## Merjensy's body: the modelled robot for others, both hands in her own view, the lanterns on her rack and
## the one she is about to throw. heroes/merjensy_look.gd owns it and adds what the abilities show.
## How she moves: MOTION.md

const Springs := preload("res://motion/springs.gd")
const M := Mover
const LANTERN := "res://art/merjensy_lamp.glb" # 33 cm, standing on its foot
const ENDS := {Kit.ONE: 1.25, Kit.ULTIMATE: 2.5}
const REST := [Vector3(0.34, -0.36, -0.60), Vector3(-0.44, -0.13, -0.66)] # right and left wrist in her own view, from the eyes
const HANG := [Vector3(0.42, -0.62, -0.42), Vector3(-0.44, -0.58, -0.38)] # and for others, from the neck: held out like a tray
const HOLD := Vector3(0.135, 0.045, 0.0) # the handle in the hand: along the fingers, into the palm, to the little finger
const PALM := Vector3(0.10, 0.05, 0.0) # and the middle of the right palm, just off it
const THROW := 0.85 # seconds of the whole throw; the lamp is gone at its start

static var _seen_moves := {}
static var _own_moves := {}

var racked := 3 ## Lanterns on the rack.

var _held: Node3D # in the left hand
var _palm: Node3D # of the right hand, where the beam comes out
var _ring: Node3D # where the lantern's handle goes through that hand
var _glow := 1.0
var _had := 3
var _thrown := 9.0
var _beam := 0.0
var _beaming := 0.0
var _tilt := Springs.Spring.new(1.5, 0.16) # of the lantern in her hand
var _hand_was := Vector3.INF
var _hand_v := Vector3.ZERO


func _ready() -> void:
	_make("merjensy")
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.IDENTITY, Vector3(0, -2.05, 0.10))
		h.fist(1, 72, 92, 22, 32)
		h.grip(1, Vector3(0.40, 0.10, -0.90), Vector3(-1.0, 0.0, -0.45))
		_ring = Node3D.new()
		h.rig.mark("handL").add_child(_ring)
		_ring.position = h.rig.on_hand(1, HOLD)
	else:
		var m := figure.mover
		m.elbows = [Vector3(0.9, -0.5, 0.4), Vector3(-0.9, -0.5, 0.4)]
		var i := 0
		for b: String in ["lamp_a", "lamp_b", "lamp_c"]: # each its own length, so no two swing alike
			m.links.add(m.rig, b, Vector3(0, -0.20 - 0.09 * i, 0), 0.45 + 0.14 * i, 1.0, 0.7, 0.8, 0.78)
			i += 1
	_palm = Node3D.new()
	(figure.hands.rig if _own else figure.mover.rig).mark("handR").add_child(_palm)
	_palm.position = (figure.hands.rig if _own else figure.mover.rig).on_hand(0, PALM)
	_held = Figure.thing("merjensy", LANTERN, Desiri.FRIEND, _own)
	add_child(_held)
	_held.hide()
	_learn()


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# lifts the hand to a lamp far off and closes it, finger by finger, until it bursts
		Kit.ONE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.10, 0.04, -0.08, 0.10], [0.24, -0.02, 0.94, -0.18], [0.32, -0.02, 0.86, -0.20], [0.70, -0.04, 0.90, -0.24], [0.80, -0.04, 0.96, -0.12], [0.86, -0.02, 0.48, -0.36], [0.95, -0.02, 0.56, -0.30], [1.05, 0, -0.06, 0], [1.25, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.24, 1.7, 0, 0], [0.8, 1.6, 0, 0], [0.88, 0.4, 0, 0], [1.2, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.10, -0.06, 0.08, 0], [0.25, 0.18, -0.24, 0.05], [0.78, 0.22, -0.28, 0.06], [0.87, -0.26, 0.12, 0], [0.98, -0.10, 0.02, 0], [1.25, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.2, 0.18, 0, 0.12], [0.8, 0.2, 0, 0.12], [0.88, -0.2, 0, 0], [1.2, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.25, 0, 0.04, 0.03], [0.8, 0, 0.05, 0.04], [0.88, 0, -0.10, -0.04], [1.25, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.24, -0.6, 0, 0], [0.44, -0.4, 0, 0], [0.50, 0.6, 0, 0], [0.62, 0.7, 0, 0], [0.68, 1.5, 0, 0], [0.76, 1.6, 0, 0], [0.82, 2.4, 0, 0], [1.0, 2.0, 0, 0], [1.25, 0, 0, 0]]}),
		# the arm has already swung: over the top and long through
		"throw": Keys.table({
			M.HL: [[0, -0.04, 0.20, 0.52], [0.06, 0.04, 0.96, 0.10], [0.13, 0.20, 0.72, -0.46], [0.22, 0.44, -0.02, -0.38], [0.40, 0.46, -0.10, -0.24], [0.62, -0.04, -0.06, 0.06], [0.85, 0, 0, 0]],
			M.RL: [[0, -0.4, 0, 0], [0.06, 1.8, 0, 0], [0.14, 0.4, 0, 0], [0.25, -0.5, 0, 0], [0.7, 0, 0, 0]],
			M.TW: [[0, 0.16, 0.46, 0.10], [0.07, 0.10, 0.10, 0], [0.15, -0.28, -0.52, -0.10], [0.26, -0.32, -0.62, -0.12], [0.42, -0.12, -0.25, 0], [0.60, 0.05, 0.05, 0], [0.85, 0, 0, 0]],
			M.HIP: [[0, -0.03, 0.02, 0.10], [0.16, 0.02, -0.09, -0.14], [0.30, 0.02, -0.08, -0.12], [0.85, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.12, 0.16, 0.06, 0.36], [0.4, 0.06, 0, 0.12], [0.85, 0, 0, 0]],
			M.FI: [[0, 0, 0.6, 0], [0.08, 0, -1, 0], [0.4, 0, -0.8, 0], [0.85, 0, 0, 0]]}),
		# every lamp she has: arms up joint by joint, and at the stroke flung wide
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.16, -0.10, 0.20, -0.10], [0.28, -0.08, 0.22, -0.10], [0.44, 0.10, 0.62, -0.10], [0.62, 0.12, 0.66, -0.08], [0.80, -0.06, 1.14, 0.20], [1.36, -0.08, 1.18, 0.20], [1.46, -0.16, 0.92, 0.10], [1.56, 0.54, 0.98, 0.32], [1.72, 0.48, 0.90, 0.30], [2.1, 0.12, 0.10, 0], [2.5, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.20, 0.10, 0.18, -0.10], [0.36, 0.08, 0.20, -0.10], [0.54, -0.10, 0.58, -0.10], [0.70, -0.12, 0.62, -0.08], [0.90, 0.06, 1.10, 0.20], [1.36, 0.08, 1.14, 0.20], [1.46, 0.16, 0.88, 0.10], [1.56, -0.54, 0.94, 0.32], [1.72, -0.48, 0.86, 0.30], [2.1, -0.12, 0.10, 0], [2.5, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.5, 1.6, 0, 0], [1.5, 2.2, 0, 0], [2.3, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.5, 1.6, 0, 0], [1.5, 2.2, 0, 0], [2.3, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.3, -0.12, 0, 0], [0.8, 0.16, 0, 0], [1.36, 0.20, 0, 0], [1.46, -0.16, 0, 0], [1.57, 0.34, 0, 0], [1.8, 0.24, 0, 0], [2.5, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.3, -0.35, 0, 0], [0.8, 0.30, 0, 0], [1.44, -0.1, 0, 0], [1.56, 0.50, 0, 0], [1.9, 0.40, 0, 0], [2.4, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.3, 0, -0.10, 0], [0.9, 0, 0.03, 0.02], [1.45, 0, -0.10, 0], [1.57, 0, 0.07, 0.04], [1.9, 0, 0.0, 0], [2.5, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.5, -0.5, -1, 0], [1.46, 1.2, 0.4, 0], [1.55, -0.6, -1, 0], [2.4, 0, 0, 0]]}),
		# taps the lamp of her own head, listens, and counts her lanterns
		"idle": Keys.table({
			M.HR: [[0, 0, 0, 0], [0.35, -0.20, 0.72, 0.18], [0.45, -0.18, 0.70, 0.16], [0.52, -0.22, 0.73, 0.19], [0.62, -0.18, 0.70, 0.16], [0.70, -0.22, 0.73, 0.19], [1.0, 0, 0.1, 0], [1.3, 0, 0, 0], [3.2, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.35, 2.0, 0.4, 0], [0.75, 2.0, 0.4, 0], [1.2, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.3, -0.06, 0, -0.14], [0.8, 0, 0, -0.14], [1.4, 0.22, -0.8, 0], [2.0, 0.22, -0.8, 0.1], [2.1, 0.2, 0.75, 0], [2.7, 0.2, 0.75, -0.1], [3.2, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [1.4, 0.03, -0.12, 0], [2.1, 0.03, 0.12, 0], [2.7, 0.03, 0.12, 0], [3.2, 0, 0, 0]]}),
	}
	_own_moves = {
		Kit.ONE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.10, 0.02, -0.06, 0.05], [0.24, -0.08, 0.30, -0.08], [0.32, -0.08, 0.26, -0.06], [0.72, -0.08, 0.27, -0.06], [0.79, -0.08, 0.31, 0.02], [0.86, -0.05, 0.06, -0.12], [0.96, -0.05, 0.10, -0.08], [1.08, 0, -0.03, 0], [1.25, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.24, 1.0, 0, 0], [0.8, 0.95, 0, 0], [0.88, -0.1, 0, 0], [1.2, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.42, 0, 0, 0], [0.48, 1.0, 0, 0], [0.60, 1.1, 0, 0], [0.66, 2.1, 0, 0], [0.74, 2.2, 0, 0], [0.80, 3.2, 0, 0], [0.95, 2.6, 0, 0], [1.25, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.24, 0, -0.05, 0.03], [0.87, 0.02, -0.08, 0.06], [1.2, 0, 0, 0]]}),
		"throw": Keys.table({
			M.HL: [[0, -0.02, 0.0, 0.20], [0.05, 0.02, 0.34, 0.0], [0.12, 0.20, 0.24, -0.26], [0.22, 0.38, -0.14, -0.10], [0.36, 0.30, -0.26, 0.05], [0.46, 0.02, -0.42, 0.14], [0.68, 0, 0.03, 0], [0.85, 0, 0, 0]],
			M.RL: [[0, -0.3, 0, 0], [0.06, 0.9, 0, 0], [0.13, -0.2, 0, 0], [0.25, -0.7, 0, 0], [0.6, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.12, 0.05, -0.05, 0.12], [0.4, 0, 0, 0]]}),
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.16, -0.04, 0.10, 0], [0.28, -0.03, 0.09, 0], [0.44, 0.03, 0.26, -0.02], [0.62, 0.03, 0.25, -0.02], [0.80, 0.03, 0.34, -0.02], [1.36, 0.03, 0.35, -0.02], [1.46, -0.10, 0.16, 0.02], [1.56, 0.30, 0.32, -0.04], [1.75, 0.26, 0.28, -0.02], [2.1, 0.02, -0.03, 0], [2.4, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.20, 0.04, 0.10, 0], [0.36, 0.03, 0.09, 0], [0.54, -0.03, 0.24, -0.02], [0.70, -0.03, 0.23, -0.02], [0.90, -0.03, 0.30, -0.02], [1.36, -0.03, 0.31, -0.02], [1.46, 0.10, 0.14, 0.02], [1.56, -0.30, 0.28, -0.04], [1.75, -0.26, 0.24, -0.02], [2.1, -0.02, -0.03, 0], [2.4, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.5, 0.7, 0, 0], [1.6, 1.0, -0.3, 0], [2.3, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.5, 0.7, 0, 0], [1.6, 1.0, 0.3, 0], [2.3, 0, 0, 0]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	Figure.rim_thing("merjensy", _held, rim, _own)


## Where his beam starts, in the world: the open palm of his right hand.
func beam_start() -> Vector3:
	return _palm.global_position


## How bright her lights are, 1 as painted.
func set_glow(times: float) -> void:
	_glow = times


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var beaming := slot == Kit.WEAPON and (phase == A or phase == R)
	var into := _follow_act(-1 if slot == Kit.WEAPON else slot, 0 if slot == Kit.WEAPON else phase, t, dt, ENDS)
	if beaming and _beam <= 0.0:
		if _own:
			figure.hands.kick(Vector3(0.1, 0.5, 1.5), Vector3(2.0, 0, 0))
		else:
			figure.mover.shove(Vector3(2.2, 0, 0), 0.2)
	_beam = move_toward(_beam, 1.0 if beaming else 0.0, dt * (9.0 if beaming else 3.5))
	_beaming += dt * _beam
	_thrown += dt
	if racked < _had and _alive:
		_thrown = 0.0
		if _own:
			figure.hands.kick(Vector3(-0.2, 0.3, -0.8), Vector3(-1.2, -1.0, 0))
	_had = racked
	if not _live(dt, _falls()):
		_held.hide()
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	figure.set_glow(_glow)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	var moves := _own_moves if _own else _seen_moves
	c[M.FI] = Vector3(0, 1, 0)
	if into >= 0.0 and moves.has(_clip):
		_play(c, moves[_clip], into)
	elif _thrown < THROW:
		_play(c, moves["throw"], _thrown)
	var b := smoothstep(0.0, 1.0, _beam)
	var hum := Vector3(sin(_beaming * 47.0), sin(_beaming * 61.0 + 1.0), sin(_beaming * 53.0 + 2.0)) * b
	if _own:
		_held.visible = racked > 0 and not (_clip == Kit.ULTIMATE and into > 0.2 and into < 1.9) and (_thrown > 0.46) and figure.visible
		c[M.FI].y = maxf(0.0, c[M.FI].y)
		figure.hands.firm[1] = move_toward(figure.hands.firm[1], 1.0 if _held.visible else 0.0, dt * 9.0)
		c[M.HR] += REST[0] + Vector3(-0.06, 0.10, -0.10) * b + hum * 0.004
		c[M.HL] += REST[1] + Vector3(-0.02, -0.03, 0.05) * b
		c[M.RR] += Vector3(1.0, 0, 0) * b # the palm to them
		figure.hands.step(player, dt)
	else:
		_seen(c, into, b, hum, dt)
	_hang(dt)


func _seen(c: PackedVector3Array, into: float, b: float, hum: Vector3, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	_held.hide()
	var idle := _fidget(dt, _calm() and _beam <= 0.0 and _thrown > THROW, 3.2)
	if idle >= 0.0:
		_play(c, _seen_moves.idle, idle)
	# the forearms are carried level, and each step knocks them: a thing that was built to serve
	var g := m.gait.going
	var ph := TAU * m.gait.clock
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		var jog := Vector3(0.02 * x * sin(ph), 0.05 * absf(sin(ph + 0.6)), 0.16 * cos(ph) * x) * g
		c[M.HR + i] += HANG[i] + jog + Vector3(0, 0.35 * minf(1.0, m.air * 3.0), 0)
	c[M.WT] = Vector3(1, 1, 0)
	c[M.HR] += Vector3(-0.12, 0.36, -0.42) * b + hum * 0.008
	c[M.HL] += Vector3(-0.06, 0.05, 0.26) * b
	c[M.RR] += Vector3(1.6, 0, 0) * b
	c[M.FI].x -= 0.6 * b
	c[M.TW] += Vector3(-0.12, -0.16, 0) * b + Vector3(hum.x, 0, hum.y) * 0.008
	c[M.HD] += Vector3(hum.y, hum.z, 0) * 0.012
	if m.daze > 0.0: # sparks: the servos jump
		c[M.HD] += Vector3(0, 0.5 * signf(sin(_clock * 17.0)) * maxf(0.0, sin(_clock * 5.3)), 0) * m.daze
	if ending != 0:
		var k := smoothstep(0.0, 0.7, _end_t)
		if ending > 0: # a bow, one hand on the chest, the other held out with its light
			var bow := smoothstep(0.7, 1.1, _end_t) * (1.0 - 0.65 * smoothstep(1.9, 2.4, _end_t))
			c[M.HR] = c[M.HR].lerp(Vector3(0.05, -0.34, -0.30), k)
			c[M.RR] = Vector3(0.9, 1.1, 0) * k
			c[M.HL] = c[M.HL].lerp(Vector3(-0.72, -0.12, -0.10), k)
			c[M.TW] += Vector3(-0.62 * bow, 0, 0)
			c[M.HD] += Vector3(-0.35 * bow, 0, 0)
		else: # runs down: everything hangs
			c[M.WT] = Vector3(1.0 - k, 1.0 - k, 0)
			c[M.TW] += Vector3(-0.42, 0, 0.06) * k
			c[M.HD] += Vector3(-0.62, 0, 0.12) * k
			c[M.HIP] += Vector3(0, -0.10, 0) * k
	for i in 3: # the ones she still has
		m.rig.show_bone("lamp_" + "abc"[i], 1.0 if i < racked else 0.0)
	m.step(player.head.rotation.x, dt)


## The lantern hangs from her fingers by its ring, so it swings as the hand moves.
func _hang(dt: float) -> void:
	if not _held.visible or dt <= 0.0:
		_hand_was = Vector3.INF
		return
	var hand := _ring.global_position
	if _hand_was == Vector3.INF or _hand_was.distance_to(hand) > 1.0:
		_hand_was = hand
		_hand_v = Vector3.ZERO
	var v := (hand - _hand_was) / dt
	_hand_was = hand
	var push := (v - _hand_v).limit_length(6.0)
	_hand_v = _hand_v.lerp(v, 1.0 - exp(-30.0 * dt))
	_tilt.v += Vector3(push.z, 0, -push.x) * 0.55
	_tilt.step(Vector3(0.03 * sin(_clock * 2.1), 0, 0.03 * sin(_clock * 1.6)), dt)
	_tilt.x = _tilt.x.limit_length(0.9)
	_held.global_basis = Basis.from_euler(_tilt.x) * Basis(Vector3.UP, global_basis.get_euler().y + 0.4)
	_held.global_position = hand - _held.global_basis.y * 0.325


static var _fall := {}


## A machine that is switched off: it stops, and folds up one joint at a time.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.16, 0, 0.01, 0.02], [0.30, 0, 0.01, 0.02], [0.52, 0, -0.52, 0.04], [0.58, 0, -0.49, 0.04], [0.74, 0, -0.51, 0.04], [0.98, 0, -0.53, 0.06], [1.22, 0.02, -0.92, 0.20], [1.30, 0.02, -0.88, 0.20], [1.42, 0.02, -0.92, 0.20]],
		"hips": [[0, 0, 0, 0], [0.30, 2, 0, 0], [0.52, -10, 0, 0], [0.62, -4, 0, 0], [0.98, -6, 0, 0], [1.22, 14, 4, 4], [1.4, 8, 4, 4]],
		"spine": [[0, 0, 0, 0], [0.52, 0, 0, 0], [0.74, 0, 0, 0], [0.90, -34, 0, 0], [0.98, -28, 0, 0], [1.22, -34, 0, 4], [1.4, -40, 0, 6]],
		"chest": [[0, 0, 0, 0], [0.1, 6, 6, 0], [0.52, 4, 0, 0], [0.78, 0, 0, 0], [0.92, -26, 0, 0], [1.0, -20, 0, 0], [1.4, -26, 0, 6]],
		"neck": [[0, 0, 0, 0], [0.12, 8, 0, 0], [0.9, 4, 0, 0], [1.5, 4, 0, 0], [1.62, -26, 0, 10], [1.70, -20, 0, 8], [1.8, -25, 0, 10]],
		"head": [[0, 0, 0, 0], [0.12, 10, 0, 0], [0.9, 6, 0, 0], [1.5, 6, 0, 0], [1.62, -34, 0, 16], [1.70, -26, 0, 12], [1.8, -32, 0, 16]],
		"thighR": [[0, 0, 0, 0], [0.30, 0, 0, 0], [0.52, 14, 0, 6], [0.98, 16, 0, 6], [1.22, 96, 0, 14], [1.4, 100, 0, 16]],
		"shinR": [[0, 0, 0, 0], [0.30, 0, 0, 0], [0.52, -112, 0, 0], [0.98, -112, 0, 0], [1.22, -136, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.32, 0, 0, 0], [0.55, 10, 0, -6], [0.98, 12, 0, -6], [1.24, 88, 0, -20], [1.4, 92, 0, -22]],
		"shinL": [[0, 0, 0, 0], [0.32, 0, 0, 0], [0.55, -108, 0, 0], [0.98, -108, 0, 0], [1.24, -128, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.52, -50, 0, 0], [0.98, -50, 0, 0], [1.24, 10, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.55, -50, 0, 0], [0.98, -50, 0, 0], [1.24, 10, 0, 0]],
		"upperarmR": [[0, 10, 0, -20], [0.14, 26, 0, 6], [0.60, 24, 0, 4], [0.72, 4, 0, -26], [0.80, 16, 0, -24], [0.88, 10, 0, -26], [1.22, 34, 0, -24], [1.5, 28, 0, -24]],
		"forearmR": [[0, 60, 0, 0], [0.60, 66, 0, 0], [0.74, 4, 0, 0], [0.82, 16, 0, 0], [0.92, 8, 0, 0], [1.4, 20, 0, 0]],
		"upperarmL": [[0, 10, 0, 20], [0.14, 30, 0, -6], [0.74, 26, 0, -4], [0.86, 4, 0, 26], [0.94, 16, 0, 24], [1.02, 10, 0, 26], [1.22, 34, 0, 24], [1.5, 28, 0, 24]],
		"forearmL": [[0, 60, 0, 0], [0.74, 70, 0, 0], [0.88, 4, 0, 0], [0.96, 16, 0, 0], [1.06, 8, 0, 0], [1.4, 24, 0, 0]],
	})
	return _fall
