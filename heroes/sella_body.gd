extends "res://motion/actor.gd"
## Sella's body: the modelled figure for others, both hands in her own view. A child in a coat too big for
## her, to whom everything is new: she tilts her head at things, looks slowly about, holds out an open hand
## for a drifting spore, and watches a pod she has planted for a moment. Never a threat in how she stands.
## heroes/sella_look.gd owns it and tells it what she does. How she moves: MOTION.md

const Vfx := preload("res://vfx/vfx.gd")
const Springs := preload("res://motion/springs.gd")
const M := Mover
const ENDS := {Kit.ULTIMATE: 0.6, Kit.ONE: 0.5, Kit.ALT: 0.5}
const Pod := preload("res://abilities/sella_pod.gd")
const TOSSED := 0.62 # seconds of a throw with its settling
# Overhand, in her own view: her right hand comes up past her ear, over, and follows through down to her left.
# It lets go at Pod.LEAVES. [seconds, along her fingers, to the little finger]
const THROW := [
	[0.00, Vector3(-0.38, 0.20, -0.90), Vector3(-0.90, -0.22, 0.30)],
	[0.045, Vector3(-0.05, 0.92, -0.10), Vector3(0.10, 0.05, 1.0)],
	[0.075, Vector3(0.10, 0.82, 0.56), Vector3(0.98, -0.10, 0.0)],
	[0.133, Vector3(-0.02, 0.62, -0.78), Vector3(0.98, 0.12, 0.10)],
	[0.185, Vector3(-0.30, -0.42, -0.86), Vector3(0.90, -0.30, -0.12)],
	[0.27, Vector3(-0.48, -0.72, -0.50), Vector3(0.72, -0.68, 0.10)],
	[0.40, Vector3(-0.50, -0.30, -0.80), Vector3(0.10, -0.98, 0.10)],
	[0.62, Vector3(-0.38, 0.20, -0.90), Vector3(-0.90, -0.22, 0.30)]]
const WATCH := 1.3 # and of looking after what she has planted
# Her own view, from the eyes: where the wrists are, and [along the fingers, to the little finger] of each hand.
const REST := Vector3(0.170, -0.155, -0.33)
const LEFT := Vector3(-0.170, -0.165, -0.33)
const CUPPED := [Vector3(-0.38, 0.20, -0.90), Vector3(-0.90, -0.22, 0.30)] # the right: open to the sky, a pod on it
const EASY := [Vector3(0.42, 0.20, -0.88), Vector3(-0.72, -0.68, 0.10)] # the left: hanging loose, its back up
const FLAT := [Vector3(-0.32, 0.34, -0.88), Vector3(0.92, -0.25, -0.20)] # the right, patting the air: palm down
const OPEN := [Vector3(0.38, 0.20, -0.90), Vector3(0.90, -0.22, 0.30)] # the left as the right
const RAISED := [Vector3(-0.22, 0.90, -0.38), Vector3(0.55, -0.15, -0.80)] # up at the stem, palms to each other
const SHOULDER := Vector3(0.20, -0.33, -0.06)
const RAISED_SHOULDER := Vector3(0.275, -0.165, -0.030)
const LOOSE := [Vector4(16, 26, -4, 4), Vector4(12, 12, -6, 0)] # fingers, tips, thumb across, thumb down: degrees, see rig.gd; right, left
const SHUT := Vector4(82, 98, 74, 74)
const PALM := Vector3(0.058, 0.015, 0.003) # where the pod sits, on her hand
const POD_SCALE := 0.21
const POD_TURN := Basis(Vector3(0, 0, 1), 0.22) # its pink top a little towards her
const POD := "res://art/sella_pod.glb"

static var _seen_moves := {}
static var _own_moves := {}
static var _fall := {}

var floating := false ## Under the seed head.
var filling := false
var hangs := 0.0 ## Radians she hangs over to a side, for her own eyes.

var _toss := 9.0
var _winding := false
var _threw := false
var _float := 0.0
var _fill := 0.0
var _watch := 9.0
var _watched := Vector3.ZERO
var _spore := -1.0 # seconds into reaching for one
var _pod: Node3D # the one in her hand, in her own view
var _pod_as := Transform3D.IDENTITY
var _pod_size := 0.0
var _throw := [] # the turns of THROW
var _swing := Springs.Spring.new(0.62, 0.30) # how she hangs under the seed head: sideways, up, forward
var _went := Vector3.ZERO
var _held := [[], []] # how each hand is turned: at rest, the other way up, up at the stem


func _ready() -> void:
	_make("sella")
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
		h.fist(0, 0, 0, 0, 0) # her hands are held as said below, not as in the clip
		h.fist(1, 0, 0, 0, 0)
		for i in 2:
			for held: Array in [[CUPPED, EASY], [FLAT, OPEN], [RAISED, _other(RAISED)]]:
				h.grip(i, held[i][0], held[i][1])
				_held[i].append(h.grips[i])
		for k: Array in THROW:
			_throw.append(h.rig.turned(0, k[1], k[2]))
		h.firm = [1.0, 1.0]
		_pod = Figure.thing("sella", POD, Desiri.FRIEND, true)
		figure.mark("handR").add_child(_pod)
		var palm: Basis = h.rig.palm(0)
		var hand_rest: Basis = h.rig.rest[h.rig.id["handR"]]
		_pod.transform = Transform3D(hand_rest.inverse() * Basis(palm.x, palm.y, palm.x.cross(palm.y)) * POD_TURN, h.rig.on_hand(0, PALM))
		_pod_as = _pod.transform
		h.shoulders = [SHOULDER, Vector3(-0.20, -0.33, -0.06)]
		h.elbows = [Vector3(0.8, -0.7, 0.3), Vector3(-0.8, -0.7, 0.3)]
	else:
		var m := figure.mover
		if m.rig.id.has("coral"): # the coral sways a little late
			m.links.add(m.rig, "coral", Vector3(0, 0.24, 0), 3.4, 0.0, 2.2, 3.0, 0.30)
	_learn()


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# up past her ear in both fists' worth of child, and let go with all of her behind it
		"toss": Keys.table({
			M.WT: [[0, 0.6, 0, 0], [0.04, 1, 0.8, 0], [0.36, 1, 0.8, 0], [0.62, 0, 0, 0]],
			M.HR: [[0, 0.25, -0.18, -0.02], [0.045, 0.27, 0.10, 0.12], [0.075, 0.25, 0.20, 0.14], [0.133, 0.17, 0.24, -0.24], [0.185, 0.04, -0.02, -0.38], [0.27, -0.08, -0.26, -0.26], [0.40, 0.04, -0.30, -0.18], [0.62, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.075, -0.16, 0.02, -0.36], [0.133, -0.20, -0.06, -0.26], [0.22, -0.30, -0.24, 0.06], [0.62, -0.27, -0.33, -0.04]],
			M.TW: [[0, 0, 0, 0], [0.075, 0.14, -0.58, 0.08], [0.133, -0.12, 0.16, 0], [0.22, -0.38, 0.52, -0.06], [0.36, -0.22, 0.30, 0], [0.62, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.075, 0, 0.02, 0.05], [0.20, 0, -0.07, -0.08], [0.62, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.075, 0.10, 0.30, 0], [0.22, 0.22, -0.24, 0.10], [0.45, 0.10, 0, 0.18], [0.62, 0, 0, 0]]}),
		# both hands out to all of them, then clutched in as they go
		Kit.ALT: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 1, 1, 0], [0.55, 1, 1, 0], [0.85, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.16, 0.26, -0.04, -0.28], [0.42, 0.24, 0.02, -0.30], [0.52, 0.06, -0.06, -0.20], [0.85, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.16, -0.26, -0.04, -0.28], [0.42, -0.24, 0.02, -0.30], [0.52, -0.06, -0.06, -0.20], [0.85, -0.27, -0.33, -0.04]],
			M.HD: [[0, 0, 0, 0], [0.2, 0.10, 0, 0], [0.5, -0.06, 0, 0], [0.7, 0.18, 0, 0.14], [0.85, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.45, 0, 0.01, 0], [0.55, 0, -0.06, 0], [0.85, 0, 0, 0]]}),
		# stoops, pats the air over the spot and lifts it out of the ground with her open hand
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.08, 1, 0.6, 0], [0.55, 1, 0.6, 0], [0.85, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.14, 0.16, -0.38, -0.24], [0.26, 0.14, -0.40, -0.26], [0.42, 0.20, -0.08, -0.32], [0.6, 0.22, 0.02, -0.26], [0.85, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.26, -0.30, -0.24, -0.08], [0.6, -0.30, -0.22, -0.06], [0.85, -0.27, -0.33, -0.04]],
			M.HIP: [[0, 0, 0, 0], [0.22, 0, -0.14, -0.04], [0.55, 0, 0.02, 0], [0.85, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.22, -0.34, 0, 0], [0.55, 0.06, 0, 0], [0.85, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.24, -0.34, 0, 0.10], [0.6, -0.10, 0, 0.18], [0.85, 0, 0, 0]]}),
		# gathers herself small, then up on her toes with both hands to the sky for it
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.15, 1, 1, 0], [1.3, 1, 1, 0], [1.6, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.35, 0.10, -0.18, -0.20], [0.62, 0.10, -0.16, -0.20], [0.92, 0.22, 0.30, -0.08], [1.3, 0.24, 0.32, -0.04], [1.6, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.35, -0.10, -0.18, -0.20], [0.62, -0.10, -0.16, -0.20], [0.92, -0.22, 0.30, -0.08], [1.3, -0.24, 0.32, -0.04], [1.6, -0.27, -0.33, -0.04]],
			M.HIP: [[0, 0, 0, 0], [0.45, 0, -0.12, 0], [0.95, 0, 0.04, 0], [1.6, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.45, -0.20, 0, 0], [0.95, 0.14, 0, 0], [1.6, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, -0.22, 0, 0], [0.95, 0.50, 0, 0.08], [1.6, 0, 0, 0]]}),
		# tilts her head at something, looks slowly about, and holds out her hand for a spore
		"idle": Keys.table({
			M.WT: [[0, 0, 0, 0], [2.3, 0, 0, 0], [2.7, 1, 0, 0], [4.0, 1, 0, 0], [4.5, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, 0.04, 0.04, 0.34], [1.0, 0.06, 0.06, 0.34], [1.6, 0.22, 0.62, 0.10], [2.2, 0.16, -0.52, -0.12], [2.8, -0.02, -0.34, 0.20], [3.3, -0.16, -0.30, 0.30], [4.0, -0.14, -0.28, 0.28], [4.5, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [2.3, 0.27, -0.33, -0.04], [2.9, 0.22, -0.08, -0.30], [3.4, 0.20, -0.05, -0.31], [4.0, 0.20, -0.07, -0.30], [4.5, 0.27, -0.33, -0.04]],
			M.TW: [[0, 0, 0, 0], [1.6, 0.04, 0.16, 0], [2.3, 0.02, -0.14, 0], [4.5, 0, 0, 0]]}),
	}
	# HR, HL: added to where the hands rest. RR, RL: turns on top of how they are held. WT: how far the right hand
	# is turned palm down, how far the left is opened up like the right, how far both are up at the stem. FI: closed
	_own_moves = {
		# over her shoulder with all of her behind it: how the hand is turned is THROW
		"toss": Keys.table({
			M.HR: [[0, 0, 0, 0], [0.045, 0.030, 0.110, 0.060], [0.075, 0.050, 0.235, 0.120], [0.133, 0.030, 0.195, 0.055], [0.185, -0.050, 0.055, -0.010], [0.27, -0.080, -0.095, 0.020], [0.40, -0.050, -0.145, 0.030], [0.62, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.05, 0.45, 0, 0], [0.12, 0.45, 0, 0], [0.145, -0.25, 0, 0], [0.27, 0.05, 0, 0], [0.62, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.07, 0.030, 0.075, -0.070], [0.133, 0.0, 0.030, -0.020], [0.24, -0.050, -0.060, 0.060], [0.62, 0, 0, 0]]}),
		# both hands out, open, lifting; then closed and drawn in as they go
		Kit.ALT: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.16, 0.005, 0.045, -0.050], [0.42, -0.005, 0.075, -0.055], [0.52, -0.050, 0.020, 0.020], [0.85, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.16, -0.005, 0.065, -0.050], [0.42, 0.005, 0.095, -0.055], [0.52, 0.050, 0.040, 0.020], [0.85, 0, 0, 0]],
			M.WT: [[0, 0, 0, 0], [0.16, 0, 1, 0], [0.56, 0, 1, 0], [0.85, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.16, -0.15, -0.15, 0], [0.42, 0, 0, 0], [0.51, 0.95, 0.95, 0], [0.60, 0.90, 0.90, 0], [0.85, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.42, 0.22, 0, 0], [0.55, 0.30, 0.15, 0], [0.85, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.42, 0.22, 0, 0], [0.55, 0.30, -0.15, 0], [0.85, 0, 0, 0]]}),
		# pats the air over the spot, turns her hand over and lifts it out of the ground
		Kit.ONE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.13, -0.035, 0.010, -0.040], [0.22, -0.040, -0.028, -0.050], [0.29, -0.040, -0.020, -0.050], [0.46, -0.050, 0.060, -0.060], [0.62, -0.040, 0.085, -0.045], [0.85, 0, 0, 0]],
			M.WT: [[0, 0, 0, 0], [0.12, 1, 0, 0], [0.28, 1, 0, 0], [0.44, 0, 0, 0], [0.85, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.13, 0.18, 0, 0], [0.22, -0.12, 0, 0], [0.46, 0.20, 0, 0], [0.62, 0.32, 0, 0], [0.85, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.13, -0.35, 0, 0], [0.26, -0.35, 0, 0], [0.36, 0.25, 0, 0], [0.55, -0.10, 0, 0], [0.85, 0, 0, 0]]}),
		# gathers both hands in small, then opens them to the sky
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.35, -0.075, -0.020, 0.030], [0.62, -0.080, -0.012, 0.030], [0.95, -0.020, 0.100, 0.020], [1.3, -0.020, 0.100, 0.020], [1.6, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.35, 0.075, 0.000, 0.030], [0.62, 0.080, 0.008, 0.030], [0.95, 0.020, 0.120, 0.020], [1.3, 0.020, 0.120, 0.020], [1.6, 0, 0, 0]],
			M.WT: [[0, 0, 0, 0], [0.30, 0, 1, 0], [0.70, 0, 1, 0], [0.95, 0, 1, 1], [1.3, 0, 1, 1], [1.6, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.35, 0.30, 0.30, 0], [0.62, 0.40, 0.40, 0], [0.90, -0.10, -0.10, 0], [1.6, 0, 0, 0]]}),
	}


## A pod of hers has taken hold at `point`: she watches it for a moment.
func watch(point: Vector3) -> void:
	_watched = point
	_watch = 0.0


## Where her right hand is, for what leaves it.
func hand() -> Vector3:
	return figure.mark("handR").global_position


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	var throwing := slot == Kit.WEAPON and phase != 0
	if throwing and phase == W and not _winding:
		_toss = -dt
	elif throwing and phase != W and not _threw: # the start of it was missed
		_toss = Pod.LEAVES / 60.0
	_winding = throwing and phase == W
	_threw = throwing
	# attack speed: she lets go as ever, and is back for the next one sooner
	_toss += dt * (player.kit.pace_shown(Kit.WEAPON) if _toss > Pod.LEAVES / 60.0 and player.get("kit") else 1.0)
	_watch += dt
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	_float = move_toward(_float, 1.0 if floating else 0.0, dt * 3.0)
	_fill = move_toward(_fill, 1.0 if filling else 0.0, dt * 6.0)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	if _own:
		_draw_own(c, into, dt)
	else:
		_seen(c, into, dt)


func _draw_own(c: PackedVector3Array, into: float, dt: float) -> void:
	if into >= 0.0 and _own_moves.has(_clip):
		_play(c, _own_moves[_clip], into)
	elif _toss < TOSSED:
		_play(c, _own_moves.toss, _toss)
	var h := figure.hands
	# filling the bag: the left hand shakes them out of her sleeve, the right waits for them, cupped
	c[M.HR] += REST + Vector3(-0.055, -0.010, 0.010) * _fill
	c[M.HL] += LEFT + Vector3(0.085, 0.055 + 0.012 * sin(_clock * 11.0), -0.005) * _fill
	c[M.RL] += Vector3(-0.45, 0, 0) * _fill
	# under the seed head her hands are up, holding on, and she swings from them
	var by := swing(player.view.global_basis.inverse() * (player.velocity as Vector3), dt)
	hangs = by.x * 0.40
	for i in 2:
		c[M.HR + i] += Vector3(-by.x * 0.30, 0.0, -by.z * 0.22)
	var turned := c[M.WT]
	turned.z = maxf(turned.z, _float)
	c[M.HR] += Vector3(-0.020, 0.100, 0.020) * maxf(0.0, _float - c[M.WT].z)
	c[M.HL] += Vector3(0.020, 0.120, 0.020) * maxf(0.0, _float - c[M.WT].z)
	h.grips = [_turned(0, turned.x, turned.z), _turned(1, turned.y, turned.z)]
	var tossing := _toss < TOSSED and not (into >= 0.0 and _own_moves.has(_clip))
	# her shoulder goes up with the arm: a child's arm is 34 cm, and must not end in sight
	var reach := smoothstep(0.0, 0.06, _toss) * (1.0 - smoothstep(0.20, 0.45, _toss)) if tossing else 0.0
	h.shoulders[0] = SHOULDER.lerp(RAISED_SHOULDER, reach)
	if tossing:
		h.grips[0] = (h.grips[0] as Quaternion).slerp(_thrown(_toss), 1.0 - _float)
	for i in 2:
		var shut := clampf(c[M.FI][i] + 0.12 * _fill + 0.30 * _float, -0.4, 1.0)
		var f := (LOOSE[i] as Vector4).lerp(SHUT, shut)
		h.fist(i, f.x, f.y, f.z, f.w)
	c[M.WT] = Vector3.ZERO
	c[M.FI] = Vector3(1, 1, 0)
	h.step(player, dt)
	# the next one grows in her palm once her hand is back and empty
	var there := into < 0.0 and _toss > 0.42 and not filling and not floating or _winding
	_pod_size = move_toward(_pod_size, 1.0, dt * 5.0) if there else 0.0
	var k := _pod_size * (1.0 + 0.35 * sin(_pod_size * PI))
	_pod.visible = k > 0.01
	_pod.transform = _pod_as.scaled_local(Vector3.ONE * maxf(0.01, k) * POD_SCALE)


## How her right hand is turned `t` seconds into a throw.
func _thrown(t: float) -> Quaternion:
	for i in range(1, THROW.size()):
		if t < THROW[i][0]:
			var from: float = THROW[i - 1][0]
			return (_throw[i - 1] as Quaternion).slerp(_throw[i], smoothstep(0.0, 1.0, (t - from) / (THROW[i][0] - from)))
	return _throw[-1]


## Hanging under the seed head she swings after it: behind as it gathers way, on past it as it stops. `v` is how
## fast she goes, in her own axes; so is what comes back, in radians.
func swing(v: Vector3, dt: float) -> Vector3:
	v = player.view.global_basis * Vector3(v.x, 0, v.z)
	if floating:
		_swing.v += (_went - v).limit_length(3.0) * 0.19
	_went = v
	_swing.step(Vector3.ZERO, dt)
	return player.view.global_basis.inverse() * _swing.x * _float


## Hand `i` between how it rests, the other way up, and up at the stem.
func _turned(i: int, over: float, up: float) -> Quaternion:
	return (_held[i][0] as Quaternion).slerp(_held[i][1], clampf(over, 0.0, 1.0)).slerp(_held[i][2], clampf(up, 0.0, 1.0))


static func _other(held: Array) -> Array:
	return held.map(func(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, v.z))


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var busy := into >= 0.0 or _toss < TOSSED or floating
	var idle := -1.0
	if into >= 0.0 and _seen_moves.has(_clip):
		_play(c, _seen_moves[_clip], into)
	elif _toss < TOSSED:
		_play(c, _seen_moves.toss, _toss)
	elif not floating:
		idle = _fidget(dt, _calm() and _watch > WATCH, 4.5)
		if idle >= 0.0:
			_play(c, _seen_moves.idle, idle)
	if idle > 2.4 and idle < 3.9 and Engine.get_frames_drawn() % 6 == 0: # the spore she reaches for
		var to: Vector3 = hand() + Vector3(0, 0.05, 0)
		var from: Vector3 = to + Vector3(sin(idle * 3.0) * 0.12, 0.28 * (3.9 - idle), cos(idle * 3.0) * 0.12)
		Vfx.play("sella_spore", from, {"way": (to - from) * 0.8, "life": 0.3})
	# looking after what she has just planted: a turn of the head and a tilt
	if _watch < WATCH and not busy and m.gait.going < 0.6:
		var k := smoothstep(0.0, 0.25, _watch) * (1.0 - smoothstep(WATCH - 0.3, WATCH, _watch))
		var to: Vector3 = _watched - (player.view.global_position + Vector3(0, player.hero.eye, 0))
		var yaw := clampf(angle_difference(player.view.global_rotation.y, atan2(-to.x, -to.z)), -1.3, 1.3)
		var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.5)
		c[M.HD] += Vector3(pitch, yaw * 0.75, 0.30) * k
		c[M.TW] += Vector3(0, yaw * 0.25, 0) * k
	# at a run her arms flap out to the sides, as a child's do in sleeves too long for them
	var run := 0.0 if busy else m.gait.going
	if run > 0.0:
		var ph: float = TAU * m.gait.clock
		_hand(c, 0, Vector3(0.40, -0.22 + 0.07 * sin(ph), 0.04 + 0.08 * cos(ph)), run * 0.75)
		_hand(c, 1, Vector3(-0.40, -0.22 - 0.07 * sin(ph), 0.04 - 0.08 * cos(ph)), run * 0.75)
		c[M.HD] += Vector3(0.05 * run, 0, 0.08 * sin(ph * 0.5) * run)
	if _float > 0.0: # hanging under it: hands up to the stem, looking down at what she is doing
		_hand(c, 0, Vector3(0.18, 0.28, -0.08), _float)
		_hand(c, 1, Vector3(-0.18, 0.28, -0.08), _float)
		c[M.HD] += Vector3(-0.20, 0, 0.12 * sin(_clock * 1.7)) * _float
		c[M.TW] += Vector3(0.10, 0, 0.05 * sin(_clock * 1.3)) * _float
		var by := swing(m.speed, dt)
		var stem := Vector3(0, 1.40, 0) # what she swings about
		var turn := Basis.from_euler(Vector3(-by.z, 0, by.x))
		figure.global_transform = figure.global_transform * Transform3D(turn, stem - turn * stem)
	c[M.FI] = Vector3(0.2 + 0.6 * _float, 0.2 + 0.6 * _float, 0)
	m.step(player.head.rotation.x, dt)


## Takes hand `i` towards `at` (from the base of the neck) by the share `k`, on top of what a move has it doing.
static func _hand(c: PackedVector3Array, i: int, at: Vector3, k: float) -> void:
	if k <= 0.0:
		return
	var had := c[M.WT].x if i == 0 else c[M.WT].y
	c[M.HR + i] = at if had <= 0.0 else c[M.HR + i].lerp(at, k)
	if i == 0:
		c[M.WT].x = maxf(had, k)
	else:
		c[M.WT].y = maxf(had, k)


## She sits down where she is, surprised, and lies back.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.12, 0, -0.02, 0.02], [0.38, 0, -0.30, 0.10], [0.62, 0, -0.38, 0.18], [0.9, 0, -0.42, 0.24]],
		"hips": [[0, 0, 0, 0], [0.14, -6, 0, 0], [0.38, 8, 0, 4], [0.62, 46, 0, 4], [0.9, 78, 4, 4]],
		"spine": [[0, -4, 0, 0], [0.14, -10, 0, 0], [0.4, 12, 0, 0], [0.7, 10, 0, 4], [0.95, 4, 0, 4]],
		"chest": [[0, 0, 0, 0], [0.14, -12, 0, 0], [0.4, 10, 0, 0], [0.7, 6, 0, -4], [0.95, 0, 0, -4]],
		"neck": [[0, 0, 0, 0], [0.14, 16, 0, 10], [0.5, -8, 0, 14], [0.8, 10, 0, 16], [1.1, 4, 0, 18]],
		"head": [[0, 0, 0, 0], [0.14, 14, 0, 12], [0.5, -10, 0, 18], [0.8, 8, 0, 20], [1.2, 2, 12, 20]],
		"thighR": [[0, 0, 0, 0], [0.38, 78, 0, 8], [0.62, 62, 0, 12], [0.95, 14, 0, 12]],
		"shinR": [[0, 0, 0, 0], [0.38, -40, 0, 0], [0.62, -18, 0, 0], [0.95, -8, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.38, 84, 0, -10], [0.62, 70, 0, -14], [0.95, 22, 0, -14]],
		"shinL": [[0, 0, 0, 0], [0.38, -64, 0, 0], [0.62, -44, 0, 0], [0.95, -30, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.6, -20, 0, 0], [0.95, -28, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.6, -20, 0, 0], [0.95, -28, 0, 0]],
		"upperarmR": [[0, 10, 0, 20], [0.14, 50, 0, 50], [0.4, 30, 0, 46], [0.7, 4, 0, 62], [0.95, 0, 0, 70]],
		"forearmR": [[0, 16, 0, 0], [0.14, 40, 0, 0], [0.5, 30, 0, 0], [0.95, 20, 0, 0]],
		"upperarmL": [[0, 10, 0, -20], [0.14, 50, 0, -50], [0.4, 30, 0, -46], [0.7, 4, 0, -56], [0.95, 0, 0, -62]],
		"forearmL": [[0, 16, 0, 0], [0.14, 40, 0, 0], [0.5, 30, 0, 0], [0.95, 30, 0, 0]],
	})
	return _fall
