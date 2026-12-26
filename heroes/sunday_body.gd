extends "res://motion/actor.gd"
## Sunday's body: the modelled figure for others, their right arm in their own view, the bell that hangs on
## their back and the clapper on its chain. heroes/sunday_look.gd owns it and adds what the abilities show.
## How they move: MOTION.md

const Clapper := preload("res://desiri_look/clapper.gd")
const Springs := preload("res://motion/springs.gd")
const Turns := preload("res://motion/turns.gd")
const M := Mover
const ENDS := {Kit.WEAPON: 1.05, Kit.ONE: 1.15, Kit.TWO: 1.45, Kit.ULTIMATE: 2.7}
const REST := Vector3(0.43, -0.13, -0.76) # the right wrist in their own view, from the eyes
const HANG := 1.22 # metres of chain to the middle of the iron
const LEGS := ["shinR", "footR", "shinL", "footL"]
const HANG_OWN := 0.50
# along the fingers, into the palm, to the little finger: where the chain comes over the index finger, and the hole of the fist it runs through
const HOLD := Vector3(0.115, 0.085, -0.085)
const HOLE := Vector3(0.105, 0.045, 0.0)
const HOLE_IN := Vector3(0.108, 0.050, -0.062)
const HOLE_OUT := Vector3(0.100, 0.045, 0.062)
const UPRIGHT := [Vector3(-0.3, 0.3, -0.9), Vector3(-0.6, 0.7, 0.35)] # the knuckles and the thumb's side as they carry it
# how the hand turns through a swing, from a film of a cable being swung: cocked back with the palm to the eyes,
# thrown over, and rolled palm down as the arm goes across; it comes home elbow first
const SWUNG := [
	[0.0, UPRIGHT[0], UPRIGHT[1]],
	[0.12, Vector3(0.10, 0.90, -0.35), Vector3(0.85, 0.15, 0.45)],
	[0.19, Vector3(-0.15, 0.85, -0.55), Vector3(0.45, 0.65, 0.45)],
	[0.25, Vector3(-0.60, 0.30, -0.75), Vector3(-0.35, 0.90, 0.20)],
	[0.33, Vector3(-0.78, 0.20, -0.60), Vector3(-0.10, 0.90, 0.35)],
	[0.45, Vector3(-0.80, 0.25, -0.55), Vector3(-0.50, -0.25, 0.62)],
	[0.66, Vector3(-0.58, 0.45, -0.68), Vector3(-0.60, 0.15, 0.65)],
	[0.86, Vector3(-0.36, 0.42, -0.83), Vector3(-0.62, 0.62, 0.50)],
	[1.05, UPRIGHT[0], UPRIGHT[1]]]
const BACK := Vector3(0.10, -0.40, 0.42) # where the iron meets the bell, from the eyes

static var _seen_moves := {}
static var _own_moves := {}
static var _home: RefCounted # and back again, before their legs and not through them, as others see it
static var _path: RefCounted # of the iron in a swing: angle, metres out, metres down

var clapper: Clapper
var _grip: Node3D # where the chain leaves the fist
var _hole: Array[Node3D] = [] # and where it runs inside: the middle, that side, the other side
var _turns: RefCounted

var bell_home := true ## The bell is on their back.

var _rope := Springs.Rope.new()
var _lead := 0.0 # seconds the iron has been led
var _lead_from := Vector3.ZERO
var _was_led := false
var _way := Vector3.DOWN # of the iron
var _wait := 0.0
var _ground := 0.0 # height of the floor they last stood on
var _rung := false


func _ready() -> void:
	_make("sunday")
	clapper = Clapper.new()
	clapper.own = _own
	if _own:
		_rope.most = 5.0
		_rope.rub = 3.5
		_rope.ride = Vector3(0.72, 0.85, 0.72)
	add_child(clapper)
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.IDENTITY, Vector3(0.04, -1.93, 0.04)) # the shoulders a little under and behind the eye
		h.elbows = [Vector3(0.45, -1.4, 0.1), Vector3(-0.5, -1.0, 0.1)]
		h.fist(0, 80, 98, 58, 66)
		h.grip(0, UPRIGHT[0], -UPRIGHT[1])
		h.firm[0] = 1.0
	else:
		var m := figure.mover
		m.fist(0, 80, 98, 58, 66)
		m.links.add(m.rig, "bell", Vector3(0, -0.68, 0.18), 0.55, 0.9, 0.25, 1.1, 0.45, -0.16)
		for b: String in ["coatFR", "coatFL"]:
			m.links.add(m.rig, b, Vector3(0, -0.62, -0.07), 1.3, 0.6, 1.5, 2.2, 0.8)
		for b: String in ["coatBR", "coatBL"]:
			m.links.add(m.rig, b, Vector3(0, -0.62, 0.05), 1.0, 0.6, 1.8, 1.8, 1.0)
	var rig: Mover.Rig = figure.hands.rig if _own else figure.mover.rig
	for spot: Vector3 in [HOLD, HOLE, HOLE_IN, HOLE_OUT]:
		var n := Node3D.new()
		figure.mark("handR").add_child(n)
		n.position = rig.on_hand(0, spot)
		_hole.append(n)
	_grip = _hole.pop_front()
	_turns = Turns.through(rig, 0, SWUNG)
	_learn()


static func _learn() -> void:
	if _seen_moves:
		return
	_path = Keys.through([[0.0, -0.5, 0.7, -0.6], [0.11, -1.45, 1.2, -0.35], [0.17, -1.1, 2.5, -0.25], [0.25, 0.0, 3.8, -0.2], [0.32, 1.0, 3.7, -0.25], [0.40, 1.45, 3.0, -0.45], [0.46, 1.6, 2.3, -0.7]])
	_home = Keys.through([[0.42, -2.43, -0.5, -0.5], [0.54, -1.75, -1.05, -1.05], [0.68, -0.70, -1.45, -1.20], [0.80, 0.20, -1.60, -0.90], [0.90, 0.48, -1.62, -0.45]])
	_seen_moves = {
		# the whole body winds back, then throws the iron across: the arm only holds on
		Kit.WEAPON: Keys.table({
			M.WT: [[0, 0.2, 0, 0], [0.07, 1, 0, 0], [0.62, 1, 0, 0], [1.05, 0, 0, 0]],
			M.HR: [[0, 0.60, -0.60, 0.05], [0.13, 0.70, -0.02, 0.34], [0.19, 0.66, -0.02, -0.10], [0.25, 0.30, -0.10, -0.66], [0.34, -0.22, -0.20, -0.60], [0.46, -0.30, -0.38, -0.46], [0.66, 0.05, -0.55, -0.46], [1.05, 0.55, -0.66, -0.10]],
			M.TW: [[0, 0, 0, 0], [0.13, 0.12, -0.85, -0.14], [0.25, -0.16, 0.25, 0.10], [0.36, -0.30, 0.95, 0.18], [0.52, -0.22, 0.70, 0.10], [0.8, 0.04, -0.12, -0.03], [1.05, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.13, 0, -0.32, 0], [0.34, 0, 0.42, 0], [0.55, 0, 0.30, 0], [0.95, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.13, 0.07, -0.03, 0.12], [0.27, -0.03, -0.13, -0.16], [0.40, -0.05, -0.15, -0.14], [0.8, 0, -0.03, 0], [1.05, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.1, 0, 0.8, 0], [0.6, 0, 0.8, 0], [1.0, 0, 0, 0]]}),
		# one knock on the bell behind them, thrown over the shoulder
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 1, 0, 0], [0.75, 1, 0, 0], [1.15, 0, 0, 0]],
			M.HR: [[0, 0.60, -0.60, 0.0], [0.24, 0.42, -0.30, -0.58], [0.38, 0.46, 0.22, -0.42], [0.49, 0.44, 0.26, 0.02], [0.62, 0.42, 0.18, 0.04], [0.85, 0.52, -0.25, -0.35], [1.15, 0.56, -0.62, -0.10]],
			M.RR: [[0, 0, 0, 0], [0.24, 0.6, 0, 0], [0.49, 2.2, 0, 0], [0.65, 2.0, 0, 0], [1.1, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.24, -0.20, 0.12, 0], [0.40, 0.18, -0.20, 0], [0.50, 0.24, -0.25, 0], [0.58, -0.20, 0.02, 0], [0.85, 0.05, 0, 0], [1.15, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.4, 0.05, 0, 0], [0.56, -0.38, 0, 0], [0.9, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.24, 0, -0.09, 0.0], [0.47, 0, 0.02, 0.05], [0.58, 0, -0.08, -0.08], [1.1, 0, 0, 0]]}),
		# down under it, and with legs, back and both arms up and over
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.14, 1, 1, 0], [1.05, 1, 1, 0], [1.45, 0, 0, 0]],
			M.HR: [[0, 0.60, -0.60, 0.0], [0.28, 0.46, 0.12, 0.10], [0.48, 0.42, 0.14, 0.16], [0.70, 0.26, 0.50, -0.42], [0.86, 0.26, 0.10, -0.68], [1.05, 0.40, -0.40, -0.50], [1.45, 0.58, -0.62, -0.05]],
			M.HL: [[0, -0.60, -0.60, 0.0], [0.28, -0.46, 0.12, 0.10], [0.48, -0.42, 0.14, 0.16], [0.70, -0.26, 0.50, -0.42], [0.86, -0.26, 0.10, -0.68], [1.05, -0.40, -0.40, -0.50], [1.45, -0.58, -0.62, -0.05]],
			M.RR: [[0, 0, 0, 0], [0.3, 2.4, 0, 0], [0.7, 1.6, 0, 0], [0.9, 0.5, 0, 0], [1.4, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.3, 2.4, 0, 0], [0.7, 1.6, 0, 0], [0.9, 0.5, 0, 0], [1.4, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.30, -0.42, 0, 0], [0.48, -0.46, 0, 0], [0.68, 0.30, 0, 0], [0.88, -0.50, 0, 0], [1.1, -0.22, 0, 0], [1.45, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.35, -0.2, 0, 0], [0.7, 0.45, 0, 0], [0.95, 0.25, 0, 0], [1.4, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.32, 0, -0.26, 0.10], [0.48, 0, -0.29, 0.10], [0.70, 0, 0.05, -0.06], [0.90, 0, -0.17, -0.10], [1.45, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.3, 0, 1, 0], [0.66, 0, 1, 0], [0.74, 0, 0, 0]]}),
		# round and round over their head, wider and faster, and into the bell
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.25, 1, 0.8, 0], [1.75, 1, 0.8, 0], [2.6, 0, 0, 0]],
			M.HR: [[0, 0.60, -0.60, 0.0], [0.35, 0.40, 0.44, -0.16], [1.25, 0.40, 0.52, -0.14], [1.36, 0.42, 0.44, -0.46], [1.50, 0.44, 0.20, 0.10], [1.68, 0.44, 0.12, 0.08], [2.1, 0.50, -0.35, -0.30], [2.7, 0.58, -0.62, -0.06]],
			M.RR: [[0, 0, 0, 0], [0.35, 2.2, 0, 0], [1.5, 2.4, 0, 0], [2.4, 0, 0, 0]],
			M.HL: [[0, -0.6, -0.6, 0], [0.4, -0.68, -0.28, -0.22], [1.3, -0.72, -0.12, -0.26], [1.5, -0.66, -0.40, 0.10], [1.9, -0.60, -0.45, -0.2], [2.7, -0.58, -0.62, 0]],
			M.TW: [[0, 0, 0, 0], [0.4, 0.10, 0.10, 0], [1.2, 0.16, 0.16, 0], [1.36, -0.22, 0.30, 0], [1.50, 0.30, -0.42, 0], [1.60, -0.46, 0.05, 0], [1.9, -0.30, 0, 0], [2.7, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [1.3, 0.12, 0, 0], [1.6, -0.55, 0, 0], [1.95, -0.45, 0, 0], [2.6, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.5, 0, -0.07, 0], [1.3, 0, -0.12, 0.02], [1.48, 0, 0.0, 0.07], [1.62, 0, -0.24, -0.12], [2.0, 0, -0.14, -0.05], [2.7, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.4, 0, 0.6, 0], [2.0, 0, 0.8, 0], [2.6, 0, 0, 0]]}),
		# shifts the weight of the bell on their back, and listens to it
		"idle": Keys.table({
			M.TW: [[0, 0, 0, 0], [0.4, -0.14, 0, 0.06], [0.75, 0.10, 0.10, -0.10], [1.05, -0.05, -0.06, 0.04], [1.8, 0, 0.14, 0.04], [2.8, 0, 0.12, 0.04], [3.4, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.4, 0, -0.08, 0], [0.7, 0, 0.035, 0], [1.0, 0, -0.03, 0], [1.4, 0, 0, 0], [3.4, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [1.3, 0, 0, 0], [1.9, -0.12, 0.55, 0.18], [2.8, -0.12, 0.6, 0.2], [3.4, 0, 0, 0]]}),
	}
	_own_moves = {
		Kit.WEAPON: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.12, 0.20, 0.26, 0.16], [0.18, 0.12, 0.28, 0.06], [0.25, -0.40, 0.03, -0.08], [0.33, -0.80, 0.02, -0.06], [0.44, -0.92, 0.10, -0.02], [0.66, -0.48, 0.13, 0.0], [0.86, -0.06, 0.09, 0.0], [1.05, 0, 0, 0]]}),
		Kit.ONE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.2, -0.05, -0.08, -0.04], [0.36, 0.06, 0.32, 0.10], [0.48, 0.12, 0.40, 0.44], [0.62, 0.12, 0.34, 0.40], [0.9, 0.0, -0.06, 0.0], [1.15, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.36, 0.7, 0, 0], [0.48, 1.4, 0, 0], [0.9, -0.1, 0, 0], [1.15, 0, 0, 0]]}),
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0], [1.1, 0, 1, 0], [1.4, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.24, 0.26, 0.26, 0.50], [0.48, 0.26, 0.33, 0.66], [0.66, -0.12, 0.50, 0.0], [0.78, -0.20, 0.10, -0.12], [0.98, -0.02, -0.20, 0.05], [1.4, 0, 0, 0]],
			M.HL: [[0, 0.04, -0.4, 0.1], [0.3, 0.0, 0.34, 0.42], [0.48, 0.0, 0.33, 0.46], [0.66, 0.20, 0.46, 0.0], [0.78, 0.20, 0.10, -0.12], [0.98, 0.02, -0.20, 0.05], [1.4, 0, -0.45, 0.1]],
			M.RR: [[0, 0, 0, 0], [0.3, 1.2, 0, 0], [0.66, 1.0, 0, 0], [0.8, 0.0, 0, 0], [1.4, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.3, 1.2, 0, 0], [0.66, 1.0, 0, 0], [0.8, 0.0, 0, 0], [1.4, 0, 0, 0]]}),
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.3, -0.10, 0.34, 0.14], [1.24, -0.10, 0.38, 0.12], [1.36, -0.14, 0.32, -0.08], [1.50, 0.06, 0.28, 0.50], [1.66, 0.06, 0.20, 0.46], [1.95, 0.0, -0.10, 0.02], [2.3, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.3, 0.9, 0, 0], [1.3, 1.0, 0, 0], [1.5, 1.5, 0, 0], [2.0, -0.1, 0, 0], [2.4, 0, 0, 0]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	clapper.set_rim(rim)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	var alive := _live(dt, _falls())
	clapper.visible = figure.visible
	if not alive:
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		_swing(-1.0, dt)
		return
	if ending > 0 and into < 0.0: # rings for all to hear
		_clip = Kit.ONE
		into = fmod(_end_t + 0.1, 1.9)
		if into > 1.15:
			into = -1.0
		_done = true
		_t = 0.0
	if _own:
		var h := figure.hands
		h.fresh()
		if into >= 0.0 and _own_moves.has(_clip):
			_play(h.c, _own_moves[_clip], into)
		h.c[M.HR] += REST
		var up := h.c[M.WT].y
		h.shoulders[1] = Vector3(-0.40, lerpf(-0.95, -0.56, up), lerpf(0.4, 0.095, up)) # that arm is out of sight until it is needed
		h.c[M.HL] = Vector3(-0.45, -1.15, 0.15).lerp(Vector3(-REST.x, REST.y, REST.z) + h.c[M.HL], up)
		h.c[M.FI] = Vector3(1, 1, 0)
		var swings := into >= 0.0 and _clip == Kit.WEAPON
		h.grips[0] = _turns.at(into if swings else 0.0)
		var over := sin(clampf((into - 0.2) / 0.85, 0.0, 1.0) * PI) if swings else 0.0
		h.elbows[0] = Vector3(0.45, -1.4, 0.1).lerp(Vector3(0.6, -1.0, -0.3), over)
		h.shoulders[0] = Vector3(0.385, lerpf(-0.33, -0.56, up), 0.095).lerp(Vector3(0.30, -0.62, -0.12), over)
		h.step(player, dt)
	else:
		_seen(into, dt)
	_swing(into, dt)


func _seen(into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	m.fresh()
	if into >= 0.0 and _seen_moves.has(_clip):
		_play(m.c, _seen_moves[_clip], into)
	var idle := _fidget(dt, _calm(), 3.4)
	if idle >= 0.0:
		_play(m.c, _seen_moves.idle, idle)
	m.c[M.FI].x = 1.0
	m.grips[0] = _turns.at(into) if into >= 0.0 and _clip == Kit.WEAPON else null
	var run := m.gait.going
	# it is heavy: they carry it bent, and the arm with the chain hangs back
	var load_ := 1.0 if bell_home else 0.35
	m.c[M.TW] += Vector3(-0.10 * load_, 0, 0)
	m.c[M.HD] += Vector3(0.05, 0, 0) * load_
	if _clip == Kit.ULTIMATE and into >= 0.0 and into < 1.4: # sways against the iron going round
		var a := into * into * 5.0
		m.c[M.HIP] += Vector3(-cos(a), 0, -sin(a)) * 0.06 * minf(1.0, into * 2.0)
		m.c[M.TW] += Vector3(sin(a) * 0.10, 0, cos(a) * 0.12) * minf(1.0, into * 2.0)
	if ending < 0:
		var k := smoothstep(0.0, 0.9, _end_t)
		m.c[M.TW] += Vector3(-0.38, 0, 0) * k
		m.c[M.HD] += Vector3(-0.55, 0, 0) * k
		m.c[M.HIP] += Vector3(0, -0.10, 0.04) * k
	m.links.push.clear()
	var home: int = m.rig.id["bell"]
	if _hits(into):
		m.links.push[home] = figure.global_basis * Vector3(0.0, 0, 1.0) * (170.0 if _clip == Kit.ULTIMATE else 90.0)
	elif _clip == Kit.ULTIMATE and into >= 0.0 and into < 1.45: # swings wider and wider by itself
		m.links.push[home] = figure.global_basis * Vector3(sin(into * TAU * 0.95), 0, 0.4) * 9.0 * into
	m.rig.show_bone("bell", 1.0 if bell_home else 0.0)
	m.step(player.head.rotation.x, dt)
	if run > 0.3 and m.links.knock > 1.0: # the bell nudges them on
		m.shove(Vector3(-0.25, 0, 0) * m.links.knock)


## The moment the iron meets the bell.
func _hits(into: float) -> bool:
	var at := 0.49 if _clip == Kit.ONE else 1.5 if _clip == Kit.ULTIMATE else -1.0
	return at > 0.0 and into >= at and into < at + 0.045


# ---- the chain and the clapper

## Where the iron is, in the world.
func iron() -> Vector3:
	return _rope.at[8] if _rope.at[0] != Vector3.INF else Vector3.INF


## Where the iron is led to, from the eyes; Vector3.INF: it hangs, lies or drags.
func _led(into: float) -> Vector3:
	if into < 0.0:
		return Vector3.INF
	match _clip:
		Kit.WEAPON:
			if into < 0.42:
				var p: Vector3 = _path.at(into)
				var from := REST if _own else Vector3(0.36, 0, -0.30)
				if _own: # nearer than for others, or it would be a speck
					p = Vector3(p.x, minf(p.y, 0.6 + p.y * 0.42), p.z * 0.6)
				return Vector3(from.x, 0, from.z) + Vector3(-sin(p.x), 0, -cos(p.x)) * p.y + Vector3(0, p.z, 0)
			if not _own and into < 0.90: # low, however far up or down they look
				return Basis(Vector3.RIGHT, -player.head.rotation.x * smoothstep(0.42, 0.6, into)) * _home.at(into)
		Kit.ONE:
			if into > 0.20 and into < 0.52:
				var f := (into - 0.20) / 0.29
				var a := Vector3(0.44, -0.62, -0.95)
				var top := Vector3(0.40, 0.95, -0.35)
				return a.lerp(top, f).lerp(top.lerp(BACK, f), f) if f < 1.0 else BACK
		Kit.ULTIMATE:
			if into > 0.12 and into < 1.53:
				var a := into * into * 5.0
				var hub := Vector3(0.34, 0.12, -0.42) if _own else Vector3(0.4, 0.50, -0.14)
				var wide := 0.55 + 0.35 * minf(1.0, into)
				var round_ := hub + Vector3(cos(a) * wide, 0.20, sin(a) * wide - (0.2 if _own else 0.0))
				var hit := smoothstep(1.28, 1.5, into)
				return round_.lerp(Vector3(0.35, 1.0, 0.1), sin(hit * PI) * 0.6).lerp(BACK, hit * hit)
	return Vector3.INF


func _swing(into: float, dt: float) -> void:
	_wait += dt
	if dt <= 0.0 or not figure.visible:
		return
	if not _own and _alive and figure.mover.waits():
		return
	dt = minf(_wait, 0.1)
	_wait = 0.0
	var hand := _grip.global_position
	var led := _led(into)
	var feet: Vector3 = player.view.global_position if _alive else figure.global_position
	if _own and player.grounded or not _own and figure.mover.grounded:
		_ground = feet.y
	_rope.floor_ = clampf(_ground, feet.y - 0.6, feet.y) if _alive or _fallen < 4.6 else -INF
	_rope.body = feet
	_rope.body_radius = 0.0 if _own or not _alive else 0.36
	_rope.legs.clear()
	if not _own and _alive:
		var m := figure.mover
		_rope.out = figure.global_basis.x
		for s: String in LEGS:
			_rope.legs.append(figure.global_transform * m.rig.at[m.rig.id[s]])
	var free := HANG_OWN if _own else HANG
	if led != Vector3.INF:
		var to: Vector3 = (player.head as Node3D).global_transform * led
		if not _was_led:
			_lead = 0.0
			_lead_from = _rope.at[8] if _rope.at[0] != Vector3.INF else hand
		_lead += dt
		to = _lead_from.lerp(to, smoothstep(0.0, 0.11, _lead))
		_rope.length = maxf(free, hand.distance_to(to) * 1.015)
		_rope.step(hand, dt, to, 1.0)
	else: # and comes home by its own weight, the chain running back through the hand
		_rope.length = lerpf(_rope.length, free, 1.0 - exp(-9.0 * dt))
		_rope.step(hand, dt)
	_was_led = led != Vector3.INF
	var last := _rope.at[8] - _rope.at[6]
	if led == Vector3.INF and _rope.at[8].y < _rope.floor_ + _rope.iron + 0.03: # on the floor it lies down
		var flat := Vector3(last.x, 0, last.z)
		last = flat if flat.length() > 0.08 else Vector3(_way.x, 0, _way.z) if Vector2(_way.x, _way.z).length() > 0.05 else figure.global_basis.x
	if last.length() > 0.02:
		# (slerp has no axis to turn about when the two are nearly the same)
		_way = _way.lerp(last.normalized(), 1.0 - exp(-22.0 * dt)).normalized() if _way.dot(last.normalized()) > -0.95 else last.normalized()
	_rope.iron = lerpf(0.14, 0.27, absf(_way.y))
	clapper.lay(_rope.at, _way, PackedVector3Array([_hole[0].global_position, _hole[1].global_position]))
	clapper.trail(_hole[2].global_position, (_hole[2].global_position - _hole[0].global_position).normalized(), dt)


func _on_back() -> void:
	_rope.at[0] = Vector3.INF


static var _fall := {}


## To the knees like a wall that gives way, then they sit back against their bell and the head sinks.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.22, 0, -0.10, 0.10], [0.62, 0, -0.46, -0.06], [0.76, 0, -0.42, -0.05], [1.0, 0, -0.45, 0.0], [1.7, 0, -0.68, 0.34], [1.86, 0, -0.65, 0.34], [2.05, 0, -0.68, 0.34]],
		"hips": [[0, 0, 0, 0], [0.22, 12, 0, 0], [0.62, -8, 0, 0], [1.0, -4, 0, 0], [1.7, 22, 0, 0], [1.9, 17, 0, 0], [2.1, 20, 0, 0]],
		"spine": [[0, 0, 0, 0], [0.2, 12, 0, 0], [0.62, -20, 0, 0], [1.0, -12, 0, 0], [1.7, 2, 0, 0]],
		"chest": [[0, 0, 0, 0], [0.2, 14, 8, 0], [0.64, -26, 0, 0], [0.95, -12, 0, 4], [1.7, 6, 0, 4], [1.9, -4, 0, 4], [2.3, -6, 0, 5]],
		"neck": [[0, 0, 0, 0], [0.2, -10, 0, 0], [0.64, -16, 0, 0], [1.0, 4, 0, 0], [1.7, -14, 0, 0], [2.3, -22, 0, 4]],
		"head": [[0, 0, 0, 0], [0.2, -8, 0, 0], [0.7, -22, 0, 0], [1.05, 12, 0, 0], [1.7, -4, 0, 0], [2.4, -30, 6, 8]],
		"thighR": [[0, 0, 0, 0], [0.22, 30, 0, 0], [0.62, 16, 0, 10], [1.0, 20, 0, 10], [1.7, 62, 0, 24], [2.0, 58, 0, 26]],
		"shinR": [[0, 0, 0, 0], [0.22, -50, 0, 0], [0.62, -104, 0, 0], [1.0, -108, 0, 0], [1.7, -62, 0, 0], [2.0, -54, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.22, 22, 0, 0], [0.62, 20, 0, -10], [1.0, 26, 0, -10], [1.7, 72, 0, -22], [2.0, 70, 0, -24]],
		"shinL": [[0, 0, 0, 0], [0.22, -40, 0, 0], [0.62, -108, 0, 0], [1.0, -112, 0, 0], [1.7, -80, 0, 0], [2.0, -76, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.62, -50, 0, 0], [1.2, -46, 0, 0], [1.7, 6, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.62, -50, 0, 0], [1.2, -46, 0, 0], [1.7, 6, 0, 0]],
		"upperarmR": [[0, 4, 0, -30], [0.3, 34, 0, -18], [0.64, 18, 0, -24], [1.7, 10, 0, -20], [2.0, 14, 0, -26]],
		"forearmR": [[0, 14, 0, -8], [0.64, 22, 0, 0], [1.7, 18, 0, 0]],
		"upperarmL": [[0, 4, 0, 30], [0.3, 46, 0, 18], [0.64, 40, 0, 22], [1.0, 34, 0, 24], [1.7, 26, 0, 22], [2.0, 30, 0, 26]],
		"forearmL": [[0, 14, 0, 8], [0.64, 40, 0, 0], [1.7, 34, 0, 0]],
	})
	return _fall
