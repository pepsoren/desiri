extends "res://motion/actor.gd"
## Ines's body and rifle: the modelled figure for others, both arms and the rifle in her own view.
## heroes/ines_look.gd owns it and adds what her abilities show. How she moves: MOTION.md

const REST := Vector3(0.17, -0.235, -0.42) # where her own view wants the rifle, from the eyes
const RELOAD := 1.8
const Bore := preload("res://abilities/ines_bore.gd")
const M := Mover
## How long each move lasts with its settling.
const ENDS := {Kit.ONE: 1.15}

static var _seen_moves := {}
static var _own_moves := {}

var gun: Node3D

var _reload := 0.0 # seconds into it, 0 none
var _shot := 9.0 # seconds since the last one
var _blow := 1.0 # how much more than a bullet that was
var _raise := 1.0
var _kick := 0.0
var _brace := 0.0 # how far she has planted herself for the blasts
var _charge := 0.0 # and how far the one in the barrel has come
var _upright := 0.0 # how far the rifle stands on end in her hand before the first


func _ready() -> void:
	_make("ines")
	gun = figure.hold("res://art/ines_gun.glb")
	if _own:
		figure.hands.learn_hold(figure.clip("ready"))
	else:
		var m := figure.mover
		m.learn_hold("ready", figure.clip("ready"))
		m.learn_hold("carry", figure.clip("idle"))
		m.links.add(m.rig, "tail1", Vector3(0, -0.14, 0.03), 1.5, 0.55, 1.6, 2.2, 1.5, 0.25)
		m.links.add(m.rig, "tail2", Vector3(0, -0.24, 0.02), 1.0, 0.7, 1.8, 1.6, 1.2, 0.25)
		for b: String in ["coatFR", "coatFL"]:
			m.links.add(m.rig, b, Vector3(0, -0.5, -0.05), 1.5, 0.6, 1.8, 2.0, 0.9)
		for b: String in ["coatBR", "coatBL"]:
			m.links.add(m.rig, b, Vector3(0, -0.5, 0.05), 1.15, 0.6, 2.2, 1.6, 1.1)
	set_rim(Desiri.FRIEND)
	player.shot.connect(_on_shot)
	flies = {Kit.TWO: [2.1, 9.0]}
	_learn()


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# the bullets that hang in the air come when she closes her hand
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.16, 0, 1, 0], [0.8, 0, 1, 0], [1.15, 0, 0, 0]],
			M.HL: [[0, -0.26, -0.20, -0.34], [0.22, -0.36, 0.06, -0.50], [0.5, -0.38, 0.10, -0.52], [0.62, -0.16, -0.14, -0.28], [0.8, -0.14, -0.20, -0.24], [1.15, -0.2, -0.25, -0.34]],
			M.RL: [[0, 0, 0, 0], [0.22, 0.9, 0, 0], [0.5, 1.0, 0, 0], [0.62, 0.2, 0, 0], [1.15, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.26, 0.10, 0.30, 0.0], [0.5, 0.14, 0.36, 0.0], [0.63, -0.22, -0.30, 0], [0.8, -0.05, -0.10, 0], [1.15, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.24, 0.02, -0.08, 0.06], [0.5, 0.02, -0.08, 0.06], [0.66, 0.0, 0.03, 0.05], [1.0, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.24, 0.35, 0.0, -0.25], [0.5, 0.38, 0.0, -0.28], [0.66, -0.12, 0, 0.05], [0.95, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.45, 0, -0.02, 0.05], [0.63, 0, -0.08, -0.05], [1.1, 0, 0, 0]]}),
		# thrown out after the bullet, then hangs on the arm as it takes her along
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0]],
			M.HL: [[0, -0.26, -0.20, -0.34], [0.17, -0.20, -0.02, -0.16], [0.33, -0.12, 0.22, -0.60], [0.6, -0.10, 0.20, -0.62]],
			M.RL: [[0, 0, 0, 0], [0.33, 0.6, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.17, 0.18, 0.45, 0], [0.33, -0.28, -0.55, 0], [0.7, -0.38, -0.50, 0.1]],
			M.GP: [[0, 0, 0, 0], [0.33, 0.10, -0.20, 0.24]],
			M.GR: [[0, 0, 0, 0], [0.33, -0.55, -0.35, -0.35]],
			M.HIP: [[0, 0, 0, 0], [0.17, 0, -0.10, 0.04], [0.36, 0, 0.0, 0.0]]}),
		"reload": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.22, 0, 1, 0], [1.42, 0, 1, 0], [1.68, 0, 0, 0]],
			M.HL: [[0, -0.2, -0.3, -0.4], [0.32, -0.20, -0.58, -0.06], [0.52, -0.20, -0.60, -0.04], [0.88, 0.0, -0.22, -0.26], [1.04, 0.03, -0.17, -0.30], [1.16, 0.0, -0.10, -0.16], [1.28, 0.02, -0.13, -0.38], [1.68, -0.2, -0.25, -0.4]],
			M.GP: [[0, 0, 0, 0], [0.25, -0.02, -0.13, 0.08], [1.0, -0.02, -0.12, 0.08], [1.06, -0.02, -0.17, 0.08], [1.3, -0.02, -0.11, 0.06], [1.8, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.25, 0.42, 0.25, 0.42], [1.0, 0.40, 0.25, 0.46], [1.06, 0.30, 0.25, 0.46], [1.3, 0.44, 0.2, 0.3], [1.62, -0.10, 0, 0], [1.8, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.3, -0.42, 0.10, 0], [1.2, -0.42, 0.05, 0], [1.6, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.32, -0.08, 0.16, 0.06], [0.9, -0.10, -0.10, 0], [1.6, 0, 0, 0]]}),
		# looks down the length of the barrel, and back over her shoulder
		"idle": Keys.table({
			M.HD: [[0, 0, 0, 0], [0.5, 0.0, 0.75, 0], [1.3, 0.05, 0.80, 0], [1.9, -0.1, -0.55, 0], [2.7, -0.1, -0.6, 0], [3.3, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.6, 0, 0.18, 0], [1.4, 0, 0.18, 0], [2.0, 0, -0.14, 0], [2.7, 0, -0.14, 0], [3.3, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.7, 0, -0.02, 0], [2.0, 0, 0.03, 0], [2.15, 0, 0.0, 0], [3.3, 0, 0, 0]]}),
	}
	_own_moves = {
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0], [0.74, 0, 1, 0], [1.1, 0, 0, 0]],
			M.FI: [[0, 1, 1, 0], [0.2, 1, 0.1, 0], [0.5, 1, 0.0, 0], [0.6, 1, 1.5, 0], [0.9, 1, 1.3, 0], [1.1, 1, 1, 0]],
			M.HL: [[0, -0.2, -0.3, -0.5], [0.24, -0.27, -0.10, -0.62], [0.5, -0.28, -0.08, -0.65], [0.61, -0.17, -0.24, -0.36], [0.76, -0.19, -0.26, -0.38], [1.1, -0.2, -0.32, -0.5]],
			M.RL: [[0, 0, 0, 0], [0.24, 0.9, 0, 0.1], [0.5, 1.0, 0, 0.1], [0.61, 0.3, 0, 0], [1.1, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.26, 0.05, -0.05, 0.05], [0.5, 0.055, -0.055, 0.055], [0.62, 0.0, 0.02, 0.09], [0.8, 0.0, -0.01, 0.0], [1.1, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.26, 0.10, -0.06, -0.30], [0.5, 0.11, -0.06, -0.33], [0.62, 0.14, 0.03, 0.08], [0.82, -0.03, 0, 0], [1.1, 0, 0, 0]]}),
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.1, 0, 1, 0]],
			M.FI: [[0, 1, 1, 0], [0.16, 1, 0.2, 0], [0.3, 1, 0.0, 0], [0.38, 1, 1.5, 0]],
			M.HL: [[0, -0.2, -0.3, -0.5], [0.16, -0.26, -0.22, -0.34], [0.32, -0.12, 0.0, -0.74], [0.45, -0.13, -0.05, -0.66], [0.8, -0.13, -0.03, -0.68]],
			M.RL: [[0, 0, 0, 0], [0.32, 0.6, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.16, 0.03, -0.03, 0.08], [0.34, 0.10, -0.13, 0.10]],
			M.GR: [[0, 0, 0, 0], [0.16, 0.06, -0.10, 0], [0.34, -0.22, -0.14, -0.45]]}),
		"reload": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.18, 0, 1, 0], [1.42, 0, 1, 0], [1.68, 0, 0, 0]],
			M.FI: [[0, 1, 1, 0], [0.2, 1, 0.3, 0], [0.5, 1, 1.3, 0], [1.05, 1, 1.0, 0], [1.12, 1, 0.6, 0], [1.6, 1, 1, 0]],
			M.HL: [[0, -0.1, -0.3, -0.5], [0.3, -0.26, -0.62, -0.26], [0.5, -0.26, -0.64, -0.26], [0.86, -0.06, -0.24, -0.40], [1.02, 0.02, -0.19, -0.42], [1.14, 0.02, -0.16, -0.33], [1.26, 0.02, -0.17, -0.50], [1.68, -0.1, -0.3, -0.5]],
			M.RL: [[0, 0, 0, 0], [0.3, -0.6, 0, 0], [0.86, 0.3, 0, 0], [1.3, 0.2, 0, 0], [1.68, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.24, -0.05, -0.05, 0.05], [1.0, -0.05, -0.04, 0.05], [1.06, -0.05, -0.085, 0.05], [1.18, -0.05, -0.04, 0.09], [1.30, -0.05, -0.03, 0.0], [1.62, 0.0, 0.015, 0.02], [1.8, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.24, 0.28, 0.20, 0.55], [1.0, 0.27, 0.2, 0.60], [1.06, 0.19, 0.2, 0.58], [1.3, 0.30, 0.16, 0.45], [1.62, -0.05, 0, -0.06], [1.8, 0, 0, 0]]}),
	}


func _on_shot(_from: Vector3, _to: Vector3) -> void:
	_shot = 0.0
	_kick = 1.0
	_blow = 2.1 if player.shoots() else 1.0
	if _blow > 1.0:
		_kick = 1.8
		if _own:
			figure.hands.kick(Vector3(0.20, 1.15, 8.5), Vector3(11.5, 1.6, -4.4))
		elif _alive:
			figure.mover.shove(Vector3(12.0, -5.0, 0), 0.5)
	elif _own:
		figure.hands.kick(Vector3(0.12, 0.75, 4.0), Vector3(6.4, 1.0, -2.6))
	elif _alive:
		figure.mover.shove(Vector3(6.2, -2.8, 0), 0.35)


## She is about to be seen again after a while in which nobody posed her.
func wake() -> void:
	figure.global_transform = player.view.global_transform
	figure.mover.reset()
	_brace = 0.0
	_raise = 1.0
	_shot = 9.0


## What the charge does to the rifle.
func _shiver() -> Vector3:
	var s := _clock * TAU
	return Vector3(sin(s * 17.0), sin(s * 23.0 + 1.0), sin(s * 13.0 + 2.0)) * _charge * _charge


## Where a shot leaves the barrel, in the world.
func muzzle() -> Vector3:
	var at := gun.global_transform
	if not _own and _raise < 0.98:
		at = figure.global_transform * figure.mover.raised_weapon(player.head.rotation.x)
	return at * Vector3(0, 0.03, -1.2)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	_kick = maxf(0.0, _kick - dt * 5.0)
	_shot += dt
	_reload = _reload + dt if player.is_reloading() else 0.0
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	var calling := slot in [Kit.ONE, Kit.TWO] and phase == W
	var boring: bool = slot == Kit.ULTIMATE and phase in [W, A]
	_brace = move_toward(_brace, 1.0 if boring else 0.0, dt * (6.0 if boring else 3.0))
	_charge = Bore.charged(phase, t * 60.0) if boring else 0.0
	_upright = Bore.upright(phase, t) if boring else 0.0
	figure.set_glow(1.0 + 1.6 * (smoothstep(0.0, 0.2, t) if calling else 0.0) + 1.2 * _kick + 2.4 * _charge * _charge)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	var moves := _own_moves if _own else _seen_moves
	if into >= 0.0 and moves.has(_clip):
		_play(c, moves[_clip], into)
	elif _reload > 0.0:
		_play(c, moves.reload, _reload)
	if _own:
		c[M.GP] += REST # through the blasts nobody sees these, see ines_look.gd
		if c[M.FI] == Vector3.ZERO:
			c[M.FI] = Vector3(1, 1, 0)
		figure.hands.step(player, dt)
	else:
		_seen(c, into, dt)


static var _blown := {"coatBR": 55.0, "coatBL": 55.0, "coatFR": 16.0, "coatFL": 16.0, "tail1": 40.0, "tail2": 40.0}


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	# at a run the rifle is carried across her; it comes up in a tenth of a second
	var up: bool = _shot < 1.4 or _reload > 0.0 or into >= 0.0 or _brace > 0.0 or m.gait.going < 0.45 and _clock - _nudge < 4.0 or player.head.rotation.x > 0.35
	var idle := _fidget(dt, _calm() and _shot > 3.0 and _reload <= 0.0 and _brace <= 0.0, 3.3)
	if m.gait.going < 0.45 and _quiet < 2.0 and idle < 0.0:
		up = true
	_raise = move_toward(_raise, 1.0 if up else 0.0, dt * (9.0 if up else 2.4))
	if idle >= 0.0:
		_play(c, _seen_moves.idle, idle)
	c[M.WT].z += smoothstep(0.0, 1.0, _raise)
	# the shot: up and back at once, down through the line of aim and home; the blow runs through the coat
	var k := exp(-7.5 * _shot) * cos(10.0 * _shot) if _shot < 1.0 else 0.0
	k *= _blow
	c[M.GP] += Vector3(0.03, 0.10, 0.02) * k # about the shoulder: the butt stays out of her ribs
	c[M.GR] += Vector3(0.36, 0.03, 0.05) * k
	c[M.TW] += Vector3(0.10, -0.10, 0) * k
	for s: String in _blown:
		if _shot < 0.09:
			m.links.push[m.rig.id[s]] = figure.global_basis * Vector3(0, 0.35, 1.0) * float(_blown[s])
		else:
			m.links.push.erase(m.rig.id[s])
	# planted for the blasts: side on, the rifle held out in her right hand alone at the end of a straight arm,
	# the left one away behind her, the barrel trembling with what is in it
	var out := smoothstep(0.0, 1.0, _brace)
	c[M.HIP] += Vector3(0, -0.08, 0.02) * out
	c[M.HT] += Vector3(0, 0.45, 0) * out
	c[M.TW] += Vector3(0, 0.85, 0) * out
	c[M.HD] += Vector3(0, -0.42, 0) * out
	# first it stands on end before her, light running up it, and comes down into the line at arm's length
	c[M.GP] += Vector3(0.05, 0.10, -0.38).lerp(Vector3(0.10, -0.06, -0.20), _upright) * out
	c[M.GR] += Vector3(1.38, 0, 0) * _upright * out
	c[M.HD] += Vector3(0.16, 0, 0) * _upright * out
	c[M.TW] += Vector3(0.05, -0.25, 0) * _upright * out
	c[M.WT].y = maxf(c[M.WT].y, out)
	if out > 0.0 and c[M.HL] == Vector3.ZERO:
		c[M.HL] = Vector3(-0.30, -0.50, 0.30)
	c[M.GP] += _shiver() * 0.008
	c[M.GR] += _shiver() * 0.02
	if ending != 0:
		_end_pose(c, smoothstep(0.0, 0.7, _end_t))
	m.step(player.head.rotation.x, dt)


## Won: the rifle stands beside her and she lifts her head. Lost: it sinks and she looks at the ground.
func _end_pose(c: PackedVector3Array, k: float) -> void:
	if ending > 0:
		c[M.WT] = c[M.WT].lerp(Vector3(0, 1, 1), k)
		c[M.GP] += Vector3(0.16, -0.36, 0.30) * k
		c[M.GR] += Vector3(1.32, 0, 0) * k
		c[M.HL] = Vector3(-0.26, -0.72, -0.04)
		c[M.TW] += Vector3(0.07, 0.12, 0) * k
		c[M.HD] += Vector3(0.14 + 0.03 * sin(_end_t * 1.3), 0.25, 0) * k
	else:
		c[M.WT] = c[M.WT].lerp(Vector3(0, 0, 1), k)
		c[M.GP] += Vector3(-0.04, -0.34, 0.12) * k
		c[M.GR] += Vector3(-0.75, 0.35, 0) * k
		c[M.TW] += Vector3(-0.24, 0, 0) * k
		c[M.HD] += Vector3(-0.42, 0.1, 0) * k
		c[M.HIP] += Vector3(0.02, -0.03, 0) * k


static var _fall := {}


## She goes down on her knees, stays up a moment on the rifle, and tips over it.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = {
		"place": [[0, 0, 0, 0], [0.18, 0, -0.10, 0.06], [0.50, 0, -0.50, -0.04], [0.62, 0, -0.48, -0.05], [1.05, 0.02, -0.50, -0.08], [1.55, 0.16, -0.84, -0.22], [1.68, 0.18, -0.82, -0.22], [1.8, 0.18, -0.85, -0.22]],
		"hips": [[0, 0, 0, 0], [0.18, 16, 0, 0], [0.50, 2, 0, 0], [1.05, -14, 6, -6], [1.55, -68, 24, -58], [1.68, -64, 24, -56], [1.8, -70, 24, -60]],
		"spine": [[0, 0, 0, 0], [0.16, 14, 0, 0], [0.5, -22, 0, 0], [1.05, -16, 0, 0], [1.55, 4, 6, -4]],
		"chest": [[0, 0, 0, 0], [0.16, 16, -10, 0], [0.5, -20, 0, 0], [0.75, -10, 0, 0], [1.05, -18, 0, 0], [1.55, 6, 8, -6]],
		"neck": [[0, 0, 0, 0], [0.14, -14, 0, 0], [0.5, -18, 0, 0], [0.8, 8, 0, 0], [1.1, -24, 0, 0], [1.6, -6, 10, -10]],
		"head": [[0, 0, 0, 0], [0.14, -18, 0, 0], [0.5, -20, 0, 0], [0.8, 12, 0, 0], [1.1, -26, 0, 0], [1.6, 4, 10, -14]],
		"thighR": [[0, 0, 0, 0], [0.18, 30, 0, 0], [0.5, 12, -4, 0], [1.05, 22, -4, 0], [1.55, 8, -8, 8]],
		"shinR": [[0, 0, 0, 0], [0.18, -60, 0, 0], [0.5, -108, 0, 0], [1.05, -108, 0, 0], [1.55, -50, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.18, 24, 0, 0], [0.5, 20, 4, 0], [1.05, 26, 4, 0], [1.55, 24, 6, 0]],
		"shinL": [[0, 0, 0, 0], [0.18, -50, 0, 0], [0.5, -110, 0, 0], [1.05, -110, 0, 0], [1.55, -60, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.5, -48, 0, 0], [1.55, -40, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.5, -48, 0, 0], [1.55, -40, 0, 0]],
		"upperarmR": [[0, 0, 0, 0], [0.18, 40, 0, -18], [0.5, 44, 0, -22], [1.05, 52, 0, -24], [1.55, 160, 0, -20], [1.8, 165, 0, -20]],
		"forearmR": [[0, 0, 0, 0], [0.5, 46, 0, 0], [1.05, 38, 0, 0], [1.55, 18, 0, 0]],
		"upperarmL": [[0, 0, 0, 0], [0.18, 50, 0, 18], [0.5, 30, 0, 26], [1.05, 36, 0, 24], [1.55, 20, 0, 30]],
		"forearmL": [[0, 0, 0, 0], [0.5, 58, 0, 0], [1.05, 50, 0, 0], [1.55, 60, 0, 0]],
		"weapon": [[0, 0, 0, 0], [0.5, 0, 0, 0], [1.55, 0, 0, 0]],
		"layW": [[0, 0, 24, 0], [1.2, 0, 24, 0.0], [1.52, 1.0, 24, 0.10], [1.60, 0.94, 24, 0.10], [1.7, 1.0, 24, 0.10]],
	}
	_fall = Keys.table(_fall)
	return _fall
