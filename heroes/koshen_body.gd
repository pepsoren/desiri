extends "res://motion/actor.gd"
## Koshen's body: the modelled figure for others, both claws in his own view, the old warning sign off his
## back and the rubble in his hand. heroes/koshen_look.gd owns it and adds what the abilities show.
## How he moves: MOTION.md

const Rock := preload("res://desiri_look/rock.gd")
const M := Mover
const ENDS := {Kit.WEAPON: 0.85, Kit.ALT: 1.15, Kit.ULTIMATE: 2.95}
const REST := Vector3(0.40, -0.31, -0.58) # the right wrist in his own view, from the eyes

static var _seen_moves := {}
static var _own_moves := {}

var planted: Node3D ## The sign in the ground, while he listens.

var _swings := 0
var _was := false
var _lump: Node3D
var _under := false
var _sign := 1.0
var _stand := Vector3.INF # where the sign goes into the ground


func _ready() -> void:
	_make("koshen")
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.IDENTITY, Vector3(0, -1.64, 0.06)) # the shoulders low beside the eyes
		h.elbows = [Vector3(0.8, -0.6, 0.3), Vector3(-0.8, -0.6, 0.3)]
	else:
		var m := figure.mover
		m.links.add(m.rig, "sign", Vector3(0, -0.42, 0.10), 2.9, 0.6, 0.4, 2.2, 0.36, -0.10) # heavy iron: it claps, it does not flap
	planted = Figure.thing("koshen", "res://art/koshen_sign.glb", Desiri.FRIEND, _own)
	add_child(planted)
	planted.position = Vector3(0.66, 0, -1.45) if _own else Vector3(0.62, 0, -0.42)
	planted.rotation_degrees.y = -20 if _own else 0
	planted.scale = Vector3.ONE * (1.25 if _own else 1.1)
	planted.hide()
	_lump = Rock.make(self, 0.24 if _own else 0.34, _own)
	_lump.hide()
	_learn()


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# the right claw; the left one is the same the other way round. He throws his whole back into it
		Kit.WEAPON: Keys.table({
			M.WT: [[0, 0.3, 0, 0], [0.06, 1, 0, 0], [0.45, 1, 0, 0], [0.85, 0, 0, 0]],
			M.HR: [[0, 0.62, -0.50, -0.05], [0.10, 0.78, 0.20, 0.10], [0.15, 0.62, 0.16, -0.42], [0.20, 0.12, -0.22, -0.80], [0.27, -0.38, -0.55, -0.56], [0.42, -0.40, -0.62, -0.42], [0.85, 0.45, -0.75, -0.30]],
			M.RR: [[0, 0, 0, 0], [0.10, 1.4, -0.4, 0], [0.20, 0.7, 0.8, 0], [0.30, 0.1, 1.2, 0], [0.7, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.10, 0.28, -0.65, -0.20], [0.21, -0.22, 0.55, 0.10], [0.28, -0.34, 0.95, 0.20], [0.44, -0.22, 0.62, 0.10], [0.66, 0.04, -0.08, 0], [0.85, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.10, 0.05, 0.05, 0.12], [0.22, -0.04, -0.08, -0.24], [0.36, -0.03, -0.09, -0.18], [0.85, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.10, 0, -0.25, 0], [0.26, 0, 0.35, 0], [0.8, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.10, 0.10, 0, 0], [0.22, 0.12, 0, 0], [0.5, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.10, 0.1, 0, 0], [0.26, 1, 0, 0], [0.8, 0, 0, 0]]}),
		# tears a lump out of the ground, up behind his head, and hurls it
		Kit.ALT: Keys.table({
			M.WT: [[0, 0, 0.5, 0], [0.05, 0.4, 1, 0], [0.75, 0.4, 1, 0], [1.15, 0, 0, 0]],
			M.HL: [[0, -0.45, -0.85, -0.45], [0.07, -0.40, -0.95, -0.52], [0.17, -0.66, -0.35, 0.05], [0.25, -0.56, 0.36, 0.30], [0.32, -0.32, 0.42, -0.40], [0.38, -0.05, 0.02, -0.82], [0.50, 0.22, -0.60, -0.62], [0.70, 0.10, -0.75, -0.50], [1.15, -0.45, -0.75, -0.30]],
			M.HR: [[0, 0.5, -0.8, -0.3], [0.25, 0.50, -0.25, -0.62], [0.40, 0.66, -0.55, 0.12], [0.8, 0.5, -0.8, -0.2]],
			M.RL: [[0, -0.4, 0, 0], [0.25, 2.0, 0, 0], [0.38, 0.6, 0, 0], [0.52, -0.3, 0, 0], [1.1, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.07, -0.35, 0.20, 0.10], [0.25, 0.36, 0.75, 0.22], [0.38, -0.42, -0.70, -0.10], [0.50, -0.48, -0.85, -0.12], [0.72, -0.15, -0.25, 0], [1.15, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.07, 0, -0.16, 0], [0.26, -0.05, 0.08, 0.14], [0.40, 0.04, -0.10, -0.24], [0.6, 0, -0.08, -0.12], [1.15, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.25, 0, 0.30, 0], [0.42, 0, -0.35, 0], [1.0, 0, 0, 0]],
			M.FI: [[0, 0, 1, 0], [0.29, 0, 1, 0], [0.34, 0, 0, 0]]}),
		# the sign off his back, into the ground, and an ear to it. It lasts as long as he listens
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.08, 1, 0, 0], [0.30, 1, 0.7, 0]],
			M.TW: [[0, 0, 0, 0], [0.13, 0.30, -0.35, -0.1], [0.27, -0.40, -0.10, 0.05], [0.42, -0.26, -0.42, -0.22], [0.6, -0.22, -0.38, -0.20]],
			M.HD: [[0, 0, 0, 0], [0.27, 0.1, 0, 0], [0.45, -0.05, 0.45, -0.75], [0.6, -0.02, 0.42, -0.66]],
			M.HIP: [[0, 0, 0, 0], [0.13, 0, 0.05, 0.03], [0.30, 0.06, -0.24, -0.05], [0.42, 0.10, -0.20, -0.06], [0.6, 0.10, -0.22, -0.06]],
			M.HL: [[0, -0.4, -0.8, -0.3], [0.3, -0.34, -0.72, -0.62]],
			M.FI: [[0, 0, 0, 0], [0.1, 1, 0, 0]]}),
		# up on his hind legs, down with both claws, holds on while the ground gives, and tears it open
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.14, 1, 1, 0], [2.45, 1, 1, 0], [2.95, 0, 0, 0]],
			M.HR: [[0, 0.5, -0.8, -0.3], [0.16, 0.40, -0.85, -0.40], [0.42, 0.52, 0.52, 0.0], [0.52, 0.48, 0.58, -0.04], [0.61, 0.30, -0.70, -0.62], [1.7, 0.30, -0.72, -0.58], [1.92, 0.26, -0.80, -0.50], [2.04, 0.70, 0.10, -0.55], [2.2, 0.80, 0.24, -0.20], [2.55, 0.62, -0.4, -0.2], [2.95, 0.5, -0.8, -0.3]],
			M.HL: [[0, -0.5, -0.8, -0.3], [0.16, -0.40, -0.85, -0.40], [0.42, -0.52, 0.52, 0.0], [0.52, -0.48, 0.58, -0.04], [0.61, -0.30, -0.70, -0.62], [1.7, -0.30, -0.72, -0.58], [1.92, -0.26, -0.80, -0.50], [2.04, -0.70, 0.10, -0.55], [2.2, -0.80, 0.24, -0.20], [2.55, -0.62, -0.4, -0.2], [2.95, -0.5, -0.8, -0.3]],
			M.RR: [[0, 0, 0, 0], [0.45, 2.4, 0, 0], [0.61, -0.2, 0, 0], [1.9, -0.2, 0, 0], [2.15, 1.6, 0.3, 0], [2.9, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.45, 2.4, 0, 0], [0.61, -0.2, 0, 0], [1.9, -0.2, 0, 0], [2.15, 1.6, -0.3, 0], [2.9, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.16, -0.30, 0, 0], [0.42, 0.75, 0, 0], [0.52, 0.82, 0, 0], [0.63, -0.60, 0, 0], [0.78, -0.45, 0, 0], [1.90, -0.58, 0, 0], [2.10, 0.62, 0, 0], [2.3, 0.66, 0, 0], [2.95, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, 0.35, 0, 0], [0.65, 0.35, 0, 0], [1.9, 0.10, 0, 0], [2.12, 0.55, 0, 0], [2.35, 0.55, 0, 0], [2.9, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.16, 0, -0.14, 0], [0.45, 0, 0.12, 0.10], [0.62, 0, -0.26, -0.12], [0.80, 0, -0.20, -0.10], [1.92, 0, -0.27, -0.08], [2.10, 0, 0.10, 0.04], [2.4, 0, 0.02, 0.02], [2.95, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.62, 0.8, 0.8, 0], [1.95, 1, 1, 0], [2.1, 0, 0, 0]]}),
		# puts his nose to the ground on one side, sniffs, and lifts an ear
		"idle": Keys.table({
			M.HD: [[0, 0, 0, 0], [0.45, -0.55, 0.45, 0], [0.62, -0.42, 0.45, 0], [0.78, -0.56, 0.42, 0], [0.94, -0.42, 0.38, 0], [1.10, -0.55, 0.32, 0], [1.6, 0.25, -0.30, 0.45], [2.5, 0.28, -0.34, 0.52], [2.62, 0.28, -0.20, 0.30], [3.1, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.45, -0.28, 0.32, 0], [1.1, -0.30, 0.24, 0], [1.6, 0.18, -0.10, 0], [2.5, 0.18, -0.12, 0], [3.1, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.45, -0.03, -0.10, -0.02], [1.1, -0.02, -0.10, -0.02], [1.6, 0, 0.03, 0], [3.1, 0, 0, 0]]}),
	}
	_own_moves = {
		Kit.WEAPON: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.10, 0.20, 0.38, 0.12], [0.15, 0.12, 0.36, -0.08], [0.20, -0.32, 0.22, -0.18], [0.26, -0.74, 0.04, -0.04], [0.36, -0.80, -0.10, 0.08], [0.60, -0.12, -0.12, 0.06], [0.72, 0.02, 0.03, 0], [0.85, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.10, 0.6, -0.5, 0.2], [0.20, 0.1, 0.7, 0.0], [0.27, -0.2, 1.3, -0.2], [0.6, 0, 0.2, 0], [0.85, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.12, 0.05, -0.06, -0.04], [0.26, -0.10, -0.16, 0.14], [0.7, 0, 0, 0]]}),
		Kit.ALT: Keys.table({
			M.HL: [[0, 0, 0, 0], [0.07, 0.04, -0.20, -0.10], [0.24, -0.08, 0.38, 0.14], [0.30, 0.02, 0.36, -0.08], [0.37, 0.30, 0.18, -0.30], [0.50, 0.46, -0.22, -0.05], [0.72, 0.16, -0.20, 0.05], [0.95, 0, 0.02, 0], [1.15, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.24, 0.9, 0, 0], [0.37, -0.7, 0, 0], [0.55, -0.6, 0, 0], [1.0, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.24, 0.04, -0.05, -0.10], [0.40, 0.14, -0.10, 0.14], [0.9, 0, 0, 0]]}),
		Kit.ONE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.13, 0.10, 0.34, 0.20], [0.29, 0.02, -0.06, -0.24], [0.36, 0.02, 0.05, -0.23], [0.5, 0.0, 0.04, -0.22]],
			M.RR: [[0, 0, 0, 0], [0.13, 0.7, 0, 0], [0.3, -0.45, 0, 0], [0.5, -0.4, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.13, 0, -0.06, 0], [0.30, 0.04, -0.34, 0], [0.4, 0.04, -0.30, 0]]}),
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.16, 0, -0.16, 0.05], [0.42, 0.02, 0.46, 0.02], [0.52, 0.0, 0.50, 0.06], [0.61, -0.14, -0.05, -0.06], [0.70, -0.14, 0.05, -0.04], [1.8, -0.14, 0.04, -0.02], [1.94, -0.12, -0.05, 0.02], [2.05, 0.10, 0.40, -0.10], [2.25, 0.22, 0.36, 0.02], [2.6, 0.02, -0.05, 0], [2.95, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.16, 0, -0.16, 0.05], [0.42, -0.02, 0.46, 0.02], [0.52, 0.0, 0.50, 0.06], [0.61, 0.14, -0.05, -0.06], [0.70, 0.14, 0.05, -0.04], [1.8, 0.14, 0.04, -0.02], [1.94, 0.12, -0.05, 0.02], [2.05, -0.10, 0.40, -0.10], [2.25, -0.22, 0.36, 0.02], [2.6, -0.02, -0.05, 0], [2.95, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.45, 0.9, 0, 0], [0.61, -0.8, 0, 0], [1.9, -0.8, 0, 0], [2.08, 0.9, 0.3, 0], [2.8, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.45, 0.9, 0, 0], [0.61, -0.8, 0, 0], [1.9, -0.8, 0, 0], [2.08, 0.9, -0.3, 0], [2.8, 0, 0, 0]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	Figure.rim_thing("koshen", planted, rim, _own)


func show_act(slot: int, phase: int, t: float, dt: float, under := false) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	if _under and not under: # out of the hole with a jump
		_dirt(dt)
	_under = under
	planted.hide()
	_lump.hide()
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	figure.visible = figure.visible and not under
	var striking := slot == Kit.WEAPON and phase == W
	if striking and not _was:
		_swings += 1
	_was = striking
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	var moves := _own_moves if _own else _seen_moves
	var left := _swings % 2 == 1
	if into >= 0.0 and moves.has(_clip):
		if _clip == Kit.WEAPON and left:
			_play_left(c, moves[_clip], into)
		else:
			_play(c, moves[_clip], into)
	var listening := _clip == Kit.ONE and into >= 0.0
	if listening:
		planted.visible = into > SWING and figure.visible
		planted.position.y = lerpf(0.55, -0.06, clampf((into - 0.12) / 0.17, 0, 1) ** 2)
		if not _own:
			_swing_over(clampf((into - SWING) / (0.29 - SWING), 0.0, 1.0))
	_sign = 0.0 if listening and into > SWING else 1.0
	if _clip == Kit.ALT and into >= 0.03 and into < 0.32:
		_lump.visible = figure.visible
		_lump.scale = Vector3.ONE * minf(1.0, into * 9.0)
	if _own:
		_draw_own(c, into, dt)
	else:
		_seen(c, into, listening, dt)
	if _lump.visible:
		_lump.global_position = figure.mark("fingersL").global_position + global_basis * Vector3(0.02, 0.07, -0.06)
		_lump.global_basis = global_basis * Basis.from_euler(Vector3(_clock * 1.3, 0.4, 0.2)) * Basis.from_scale(_lump.scale)


## The sign goes from his back past his shoulder into the ground.
func _swing_over(f: float) -> void:
	if _stand == Vector3.INF:
		_stand = Vector3(planted.position.x, -0.06, planted.position.z)
	var r := figure.mover.rig
	var b: int = r.id["sign"]
	var there := Transform3D(Basis(r.bent[b]), r.at[b]) * WORN
	var g := f * f
	planted.transform = there.interpolate_with(Transform3D(Basis.from_scale(Vector3.ONE * 1.1), _stand), g)
	planted.position += Vector3(0.16, 0.30, 0) * sin(g * PI)


## Both claws tear at the ground in turn, faster and faster.
func _scrape(c: PackedVector3Array, into: float) -> void:
	var f := smoothstep(0.0, 0.14, into)
	var a := into * (20.0 + 9.0 * into)
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		var s := sin(a + i * PI)
		var o := cos(a + i * PI)
		if _own:
			c[M.HR + i] += Vector3(x * -0.16, 0.02 + 0.17 * s, 0.02 + 0.20 * o) * f
		else:
			c[M.HR + i] = Vector3(x * 0.28, -0.78 + 0.18 * s, -0.55 + 0.30 * o)
		c[M.RR + i] += Vector3(-0.7 + 0.35 * s, 0, 0) * f
	if not _own:
		c[M.WT] = Vector3(f, f, 0)
		c[M.TW] += Vector3(-0.48, 0.24 * sin(a), 0.10 * sin(a)) * f
		c[M.HIP] += Vector3(0.03 * sin(a), -0.20 - 0.08 * into, -0.06) * f
		c[M.HD] += Vector3(0.1, 0, 0) * f


func _dirt(_dt: float) -> void:
	if _own:
		figure.hands.kick(Vector3(0, 2.2, 0), Vector3(3.0, 0, 0))
	else:
		figure.mover.shove(Vector3(3.0, 0, 0), -1.0)


func _draw_own(c: PackedVector3Array, into: float, dt: float) -> void:
	if _clip == Kit.TWO and into >= 0.0 and _phase == W:
		_scrape(c, into)
	if _clip == Kit.ULTIMATE and into > 0.66 and into < 1.96: # it shakes under his hands
		var hard := 0.006 + 0.010 * (into - 0.66)
		c[M.HR].y += sin(_clock * 61.0) * hard
		c[M.HL].y += sin(_clock * 53.0 + 1.0) * hard
	c[M.HR] += REST
	c[M.HL] += Vector3(-REST.x, REST.y - 0.03, REST.z)
	for i in 2: # the hooks point ahead and a little in
		c[M.RR + i] += Vector3(-0.35, 0, 0)
	c[M.FI] = Vector3(1, 1, 0)
	var up := maxf(0.0, c[M.HR].y - 0.0)
	figure.hands.base.origin.z = 0.06 + 0.5 * minf(up, 0.4)
	figure.hands.step(player, dt)


func _seen(c: PackedVector3Array, into: float, listening: bool, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	if _clip == Kit.TWO and into >= 0.0 and _phase == W:
		_scrape(c, into)
	var idle := _fidget(dt, _calm(), 3.1)
	if idle >= 0.0:
		_play(c, _seen_moves.idle, idle)
	# the nose never quite rests
	var sniff := maxf(0.0, sin(_clock * 0.9 + player.slot)) * sin(_clock * 21.0)
	c[M.HD] += Vector3(0.035 * sniff, 0.10 * sin(_clock * 0.63), 0.07 * sin(_clock * 0.41)) * (1.0 - 0.7 * m.gait.going)
	if listening and into > 0.45:
		# holds his breath, then presses the ear closer, first here, then there
		var on := smoothstep(0.45, 0.9, into)
		var press := sin(into * 2.6)
		c[M.HD] += Vector3(0.09 * press, 0.16 * sin(into * 1.7), 0.09 * sin(into * 9.0) * maxf(0.0, sin(into * 2.6))) * on
		c[M.TW] += Vector3(-0.07 * press, 0.09 * sin(into * 1.7), 0.05 * press) * on
		c[M.HIP] += Vector3(0.03 * sin(into * 1.7), -0.035 * press, 0) * on
	if listening:
		var top := planted.position + Vector3(-0.05, 0.86, 0.10)
		var back := Vector3(0.22, 0.05, 0.42)
		c[M.HR] = back.lerp(top - m.rig.at[3], smoothstep(0.10, 0.24, into))
		c[M.RR] = Vector3(-0.4, 0, 0)
	if _clip == Kit.ULTIMATE and into > 0.66 and into < 1.96:
		var hard := 0.008 + 0.014 * (into - 0.66)
		c[M.HIP].y += sin(_clock * 57.0) * hard
		c[M.TW].x += sin(_clock * 43.0) * hard * 1.5
	if ending != 0:
		var k := smoothstep(0.0, 0.8, _end_t)
		if ending > 0: # up on his hind legs, beating his chest in turn
			var beat := maxf(0.0, _end_t - 0.7) * TAU * 1.5
			for i in 2:
				var x := 1.0 if i == 0 else -1.0
				var hit := maxf(0.0, sin(beat + i * PI))
				c[M.HR + i] = Vector3(x * lerpf(0.18, 0.50, hit), -0.30 + 0.12 * hit, lerpf(-0.36, -0.52, hit))
				c[M.RR + i] = Vector3(1.0, x * 0.9, 0)
			c[M.WT] = Vector3(k, k, 0)
			c[M.FI] = Vector3(1, 1, 0)
			c[M.TW] += Vector3(0.72 + 0.04 * sin(beat * 2.0), 0.10 * sin(beat), 0) * k
			c[M.HD] += Vector3(0.45, 0, 0) * k
			c[M.HIP] += Vector3(0, 0.08, 0) * k
		else:
			c[M.TW] += Vector3(-0.30, 0, 0) * k
			c[M.HD] += Vector3(-0.45, 0.2 * sin(_end_t * 1.4), 0) * k
			c[M.HIP] += Vector3(0, -0.22, 0.05) * k
	m.rig.show_bone("sign", _sign)
	m.step(player.head.rotation.x, dt)


const WORN := Transform3D(Vector3(0.992, 0.118, -0.039), Vector3(-0.124, 0.960, -0.253), Vector3(0.007, 0.256, 0.967), Vector3(0.055, -0.178, 0.158)) # how the sign hangs on its bone
const SWING := 0.07 # seconds into listening his hand has the sign


static var _fall := {}


## Pitches forward over his own claws, slides, and the sign claps down on him.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.16, 0, 0.05, 0.06], [0.48, 0, -0.34, -0.30], [0.62, 0, -0.52, -0.42], [0.74, 0, -0.47, -0.46], [0.90, 0, -0.55, -0.50]],
		"hips": [[0, -30, 0, 0], [0.16, -4, 0, 0], [0.48, -58, 6, 6], [0.62, -78, 8, 8], [0.74, -72, 8, 8], [0.92, -80, 8, 8]],
		"spine": [[0, -6, 0, 0], [0.16, 16, 0, 0], [0.5, -4, 0, 0], [0.62, 8, 0, 0], [0.92, 2, 0, 0]],
		"chest": [[0, 0, 0, 0], [0.16, 16, 12, 0], [0.5, -6, 0, 0], [0.62, 12, 0, 0], [0.80, -2, 0, 0], [0.95, 2, 0, 0]],
		"neck": [[0, 20, 0, 0], [0.16, 10, 0, 0], [0.5, 34, 0, 0], [0.62, 14, 0, 0], [0.8, 24, 14, 0], [1.1, 14, 24, 0]],
		"head": [[0, 20, 0, 0], [0.16, 24, 0, 0], [0.5, 30, 0, 0], [0.62, 8, 0, 0], [0.8, 26, 20, 0], [1.2, 14, 34, 0]],
		"thighR": [[0, 20, 0, 0], [0.16, 10, 0, 0], [0.5, 10, 0, 14], [0.7, -4, 0, 16], [0.95, 4, 0, 18]],
		"shinR": [[0, -30, 0, 0], [0.16, -30, 0, 0], [0.5, -70, 0, 0], [0.7, -30, 0, 0], [0.95, -22, 0, 0]],
		"thighL": [[0, 20, 0, 0], [0.16, 24, 0, 0], [0.5, 40, 0, -20], [0.7, 34, 0, -26], [0.95, 38, 0, -28]],
		"shinL": [[0, -30, 0, 0], [0.16, -40, 0, 0], [0.5, -90, 0, 0], [0.95, -76, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.5, -40, 0, 0], [0.95, -44, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.5, -40, 0, 0], [0.95, -40, 0, 0]],
		"upperarmR": [[0, 20, 0, 0], [0.16, 70, 0, 20], [0.48, 110, 0, 10], [0.62, 130, 0, 22], [0.95, 138, 0, 26]],
		"forearmR": [[0, 20, 0, 0], [0.16, 40, 0, 0], [0.5, 20, 0, 0], [0.7, 40, 0, 0], [0.95, 26, 0, 0]],
		"upperarmL": [[0, 20, 0, 0], [0.16, 50, 0, -24], [0.48, 90, 0, -10], [0.62, 70, 0, -30], [0.95, 62, 0, -36]],
		"forearmL": [[0, 20, 0, 0], [0.16, 50, 0, 0], [0.5, 30, 0, 0], [0.95, 60, 0, 0]],
	})
	return _fall
