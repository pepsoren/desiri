extends "res://motion/actor.gd"
## Morra's body: the modelled figure for others, both arms in her own view, and the old machine she shoots with.
## heroes/morra_look.gd owns it and adds the kite, its line and everything else. How she moves: MOTION.md

const Kite := preload("res://abilities/morra_kite.gd")
const M := Mover
const REST := Vector3(0.20, -0.31, -0.46) # where her own view wants the machine, from the eyes
const ENDS := {Kit.ONE: 1.2, Kit.ULTIMATE: 2.4}

static var _seen_moves := {}
static var _own_moves := {}

var gun: Node3D
var charge := 0.0 ## 0..1, how much the kite has gathered: the window in the machine shows it.

var _shot := 9.0
var _spent := 0.0 # just after a shot the charge between the rails is gone
var _was := false
var _raise := 1.0
var _ride := 0.0
var _peg: Node3D
var _lights: Array[ShaderMaterial] = []
var _pull := Vector3.ZERO # which way the kite draws her, in her own axes
var _tug := 0.0
var _spin := 0.0


func _ready() -> void:
	_make("morra")
	gun = figure.hold("res://art/morra_charge.glb")
	if _own:
		figure.hands.learn_hold(figure.clip("ready"))
		figure.hands.shoulders[1] = Vector3(-0.02, -0.64, -0.44)
		figure.hands.elbows[1] = Vector3(-0.8, -0.6, 0.2)
	else:
		var m := figure.mover
		m.learn_hold("ready", figure.clip("ready"))
		var low: Dictionary = m.holds.ready.duplicate(true)
		low.turn = (Mover.Rig.euler(Vector3(-0.62, 0.50, 0.10)) * (low.turn as Quaternion)).normalized()
		low.from_neck += Vector3(-0.02, -0.09, 0.05)
		m.holds.carry = low
		for s: String in ["R", "L"]:
			var x := 1.0 if s == "R" else -1.0
			m.links.add(m.rig, "cloth1" + s, Vector3(0.07 * x, -0.23, 0.06), 1.05, 0.30, 3.2, 1.2, 1.2, 0.05)
			m.links.add(m.rig, "cloth2" + s, Vector3(0.11 * x, -0.27, 0.10), 0.65, 0.35, 3.6, 0.8, 1.2, 0.05)
			m.links.add(m.rig, "cloth3" + s, Vector3(0.06 * x, -0.27, 0.10), 0.45, 0.40, 3.8, 0.5, 1.3, 0.05)
	_line_sleeves()
	_peg = Figure.thing("morra", "res://art/morra_peg.glb", Desiri.FRIEND, _own)
	add_child(_peg)
	flies = {Kit.TWO: [6.2, 0.0]}
	_peg.hide()
	set_rim(Desiri.FRIEND)
	_learn()


## Her gloves are wider than her sleeves, and at a bent wrist one looks in between: the glove goes on inside.
func _line_sleeves() -> void:
	var rig: Mover.Rig = figure.hands.rig if _own else figure.mover.rig
	for s: String in ["L", "R"]:
		var fore: int = rig.id["forearm" + s]
		var way: Vector3 = rig.home[rig.id["hand" + s]] - rig.home[fore]
		var tube := CapsuleMesh.new()
		tube.radius = 0.034
		tube.height = 0.20
		tube.radial_segments = 10
		tube.rings = 2
		var lining := MeshInstance3D.new()
		lining.mesh = tube
		lining.material_override = Figure.paint("glove", Color("20222e"), Desiri.FRIEND, _own)
		lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		figure.mark("forearm" + s).add_child(lining)
		var turn := Basis(rig.rest[fore].inverse())
		lining.transform = Transform3D(turn * Basis(Quaternion(Vector3.UP, way.normalized())), turn * (way * (1.0 - 0.105 / way.length())))


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# the peg goes up in the air with her on her toes, and down with all she weighs
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0], [0.80, 0, 1, 0], [1.2, 0, 0, 0]],
			M.HL: [[0, -0.2, -0.3, -0.3], [0.14, -0.30, -0.40, 0.0], [0.34, -0.26, 0.42, -0.12], [0.40, -0.24, 0.44, -0.16], [0.52, -0.18, -0.52, -0.46], [0.60, -0.18, -0.46, -0.46], [0.80, -0.2, -0.44, -0.44], [1.2, -0.2, -0.25, -0.3]],
			M.RL: [[0, 0, 0, 0], [0.34, 1.2, 0, 0], [0.52, 0.0, 0, 0], [1.1, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.14, -0.10, 0.30, 0], [0.36, 0.38, 0.25, 0.10], [0.52, -0.72, -0.30, 0], [0.62, -0.60, -0.22, 0], [0.80, -0.50, -0.2, 0], [1.2, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.14, 0, -0.08, 0], [0.36, 0, 0.09, 0.03], [0.52, 0, -0.34, -0.05], [0.62, 0, -0.28, -0.04], [0.82, 0, -0.27, -0.03], [1.2, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.36, 0.2, 0, 0], [0.54, 0.25, 0, 0], [1.2, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.36, 0.08, -0.05, 0.08], [0.54, 0.14, -0.02, 0.10], [1.2, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.36, 0.5, -0.3, 0], [0.54, 0.2, -0.5, 0], [1.2, 0, 0, 0]]}),
		# crouches, runs a hand up the line, and springs
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0]],
			M.HL: [[0, -0.2, -0.3, -0.3], [0.22, -0.08, 0.36, -0.10], [0.38, -0.06, 0.28, -0.12], [0.50, -0.05, 0.52, -0.05]],
			M.RL: [[0, 0, 0, 0], [0.22, 2.2, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.30, -0.20, -0.10, 0], [0.50, 0.20, -0.25, 0]],
			M.HD: [[0, 0, 0, 0], [0.22, 0.45, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.34, 0, -0.24, 0.02], [0.42, 0, -0.22, 0.02], [0.50, 0, 0.06, 0]]}),
		# takes the line high, and hauls the cloth open hand under hand with her whole weight
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.22, 0, 1, 0], [1.9, 0, 1, 0], [2.4, 0, 0, 0]],
			M.HL: [[0, -0.2, -0.3, -0.3], [0.30, -0.12, 0.46, -0.14], [0.52, -0.18, -0.10, -0.24], [0.76, -0.10, 0.48, -0.12], [0.98, -0.18, -0.14, -0.22], [1.24, -0.08, 0.52, -0.08], [1.36, -0.08, 0.54, -0.06], [1.52, -0.30, -0.50, 0.06], [1.80, -0.30, -0.46, 0.04], [2.4, -0.2, -0.25, -0.3]],
			M.RL: [[0, 0, 0, 0], [0.3, 2.0, 0, 0], [0.52, 1.2, 0, 0], [0.76, 2.0, 0, 0], [0.98, 1.2, 0, 0], [1.3, 2.1, 0, 0], [1.52, 0.2, 0, 0], [2.3, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.30, 0.16, -0.20, 0], [0.52, -0.12, 0.20, 0], [0.76, 0.18, -0.20, 0], [0.98, -0.14, 0.22, 0], [1.34, 0.30, -0.28, 0], [1.53, -0.48, 0.45, 0], [1.78, -0.36, 0.38, 0], [2.4, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.3, 0.50, 0, 0], [1.4, 0.55, 0, 0], [1.6, 0.35, 0, 0], [1.9, 0.60, 0, 0], [2.4, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.30, 0, 0.03, 0], [0.52, 0, -0.13, 0.08], [0.76, 0, 0.03, 0.02], [0.98, 0, -0.15, 0.10], [1.34, 0, 0.08, 0], [1.54, 0, -0.30, 0.14], [1.80, 0, -0.24, 0.10], [2.4, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.4, 0.06, -0.08, 0.08], [1.8, 0.06, -0.10, 0.08], [2.4, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.4, -0.4, -0.3, 0], [1.8, -0.4, -0.3, 0], [2.4, 0, 0, 0]]}),
		# shades her eyes and looks for the kite, then winds in a little
		"idle": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.30, 0, 1, 0], [1.7, 0, 1, 0], [2.1, 0, 0, 0]],
			M.HL: [[0, -0.2, -0.25, -0.3], [0.45, -0.13, 0.20, -0.20], [1.5, -0.13, 0.21, -0.20], [2.1, -0.2, -0.25, -0.3]],
			M.RL: [[0, 0, 0, 0], [0.45, 1.2, -0.9, 0.6], [1.5, 1.2, -0.9, 0.6], [2.1, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, 0.42, 0.10, 0], [1.0, 0.46, -0.30, 0], [1.5, 0.46, -0.34, 0], [2.3, -0.30, 0, 0], [3.0, -0.28, 0, 0], [3.4, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.45, 0.12, 0.05, 0], [1.5, 0.14, -0.10, 0], [2.3, -0.05, 0, 0], [3.4, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.5, 0, 0.02, 0.02], [1.5, -0.02, 0.02, 0.02], [2.2, 0.02, 0, 0], [3.4, 0, 0, 0]]}),
	}
	_own_moves = {
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.10, 0, 1, 0], [0.84, 0, 1, 0], [1.2, 0, 0, 0]],
			M.FI: [[0, 1, 1, 0], [0.12, 1, 1.8, 0], [0.62, 1, 1.8, 0], [0.75, 1, 0.4, 0], [1.2, 1, 1, 0]],
			M.HL: [[0, -0.14, -0.36, -0.46], [0.12, -0.26, -0.40, -0.44], [0.32, -0.26, 0.10, -0.50], [0.38, -0.25, 0.12, -0.50], [0.51, -0.18, -0.46, -0.56], [0.58, -0.18, -0.38, -0.56], [0.80, -0.2, -0.40, -0.54], [1.2, -0.14, -0.34, -0.46]],
			M.RL: [[0, 0, 0, 0], [0.32, 0.5, 0, 0], [0.52, -0.3, 0, 0], [1.2, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.32, 0.05, 0.03, 0.06], [0.52, 0.07, -0.12, 0.05], [0.62, 0.05, -0.05, 0.04], [0.9, 0.01, -0.02, 0], [1.2, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.32, 0.18, -0.10, 0.06], [0.52, -0.20, -0.10, -0.24], [0.9, 0, 0, 0], [1.2, 0, 0, 0]]}),
		Kit.TWO: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 0, 1, 0]],
			M.FI: [[0, 1, 1, 0], [0.2, 1, 0.3, 0], [0.27, 1, 1.8, 0]],
			M.HL: [[0, -0.14, -0.36, -0.46], [0.22, -0.22, 0.10, -0.50], [0.38, -0.22, 0.03, -0.46], [0.50, -0.22, 0.14, -0.52]],
			M.RL: [[0, 0, 0, 0], [0.22, 0.7, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.36, 0.02, -0.08, 0.04], [0.5, 0.03, -0.02, 0]],
			M.GR: [[0, 0, 0, 0], [0.36, 0.06, 0, -0.10], [0.5, -0.05, 0, -0.10]]}),
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.18, 0, 1, 0], [1.85, 0, 1, 0], [2.3, 0, 0, 0]],
			M.FI: [[0, 1, 1, 0], [0.24, 1, 0.3, 0], [0.32, 1, 1.8, 0], [0.52, 1, 1.8, 0], [0.62, 1, 0.3, 0], [0.78, 1, 1.8, 0], [0.98, 1, 1.8, 0], [1.1, 1, 0.3, 0], [1.28, 1, 1.8, 0], [1.75, 1, 1.8, 0], [2.3, 1, 1, 0]],
			M.HL: [[0, -0.14, -0.36, -0.46], [0.30, -0.22, 0.13, -0.52], [0.52, -0.24, -0.26, -0.40], [0.76, -0.21, 0.14, -0.52], [0.98, -0.24, -0.28, -0.38], [1.26, -0.20, 0.16, -0.52], [1.36, -0.20, 0.17, -0.50], [1.52, -0.28, -0.40, -0.26], [1.80, -0.26, -0.36, -0.30], [2.3, -0.14, -0.34, -0.46]],
			M.RL: [[0, 0, 0, 0], [0.3, 0.7, 0, 0], [0.52, 0.1, 0, 0], [0.76, 0.7, 0, 0], [0.98, 0.1, 0, 0], [1.3, 0.8, 0, 0], [1.52, -0.2, 0, 0], [2.3, 0, 0, 0]],
			M.GP: [[0, 0, 0, 0], [0.30, 0.02, 0.01, 0], [0.52, 0.04, -0.05, 0.02], [0.76, 0.02, 0.01, 0], [0.98, 0.04, -0.05, 0.02], [1.34, 0.02, 0.03, 0], [1.53, 0.06, -0.13, 0.05], [1.8, 0.05, -0.08, 0.03], [2.3, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.4, 0.02, 0, -0.14], [1.34, 0.05, 0, -0.16], [1.53, -0.16, 0, -0.25], [1.8, -0.06, 0, -0.18], [2.3, 0, 0, 0]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	Figure.rim_thing("morra", _peg, rim, _own)
	_lights.clear()
	for g in figure.glows:
		if g.get_meta("part") in ["glow_charge", "glow_shine"]:
			_lights.append(g)


## The machine as shots see it: at her shoulder from the first moment.
func _machine() -> Transform3D:
	if not _own and _raise < 0.98:
		return figure.global_transform * figure.mover.raised_weapon(player.head.rotation.x)
	return gun.global_transform


## Where a charge leaves the rails, in the world.
func muzzle() -> Vector3:
	return _machine() * Vector3(0, 0.082, -0.76)


## Where the kite's line runs off the spool, in the world.
func spool() -> Vector3:
	return gun.global_transform * Vector3(-0.066, 0.09, -0.045)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var shooting := slot == Kit.WEAPON and phase == R
	_shot += dt
	_spent = maxf(0.0, _spent - dt * 2.2)
	# with the trigger held what is told never changes: each next bolt is counted by her pause
	var again: float = player.kit.pause_of(Kit.WEAPON) / 60.0 if player.get("kit") and player.kit.hero else 0.6
	if shooting and (not _was or t < dt * 1.5 or _shot >= again):
		_shot = fmod(_shot, again) if _was and _shot < again * 2.0 else 0.0
		_spent = 1.0
		if _own:
			figure.hands.kick(Vector3(0.05, 0.8, 3.2), Vector3(5.2, -1.2, 2.2))
		elif _alive:
			figure.mover.shove(Vector3(5.4, -2.6, 0), 0.3)
	_was = shooting
	var into := _follow_act(-1 if shooting else slot, 0 if shooting else phase, t, dt, ENDS)
	_peg.hide()
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	for g in _lights:
		g.set_shader_parameter("energy", float(g.get_meta("energy")) * (1.0 + 0.45 * charge) * (1.0 - 0.6 * _spent))
	_find_kite(dt)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	var moves := _own_moves if _own else _seen_moves
	if into >= 0.0 and moves.has(_clip):
		_play(c, moves[_clip], into)
	var riding := _clip == Kit.TWO and into >= 0.5
	_ride = move_toward(_ride, 1.0 if riding else 0.0, dt * 5.0)
	if _own:
		c[M.GP] += REST + Vector3(0, 0.010, 0) * _tug
		c[M.GR] += Vector3(0.05 * _tug, 0, 0)
		if c[M.FI] == Vector3.ZERO:
			c[M.FI] = Vector3(1, 1, 0)
		if riding:
			c[M.HL] += Vector3(0.012 * sin(_clock * 3.1), 0.010 * sin(_clock * 4.3), 0)
		var off := c[M.WT].y
		figure.hands.shoulders[1] = Vector3(-0.02, -0.64, -0.44).lerp(Vector3(-0.32, -0.56, -0.22), off)
		figure.hands.step(player, dt)
	else:
		_seen(c, into, dt)
	if _clip == Kit.ONE and into > 0.10 and into < 0.60:
		_peg.visible = figure.visible
		var hand := figure.mark("fingersL").global_position
		_peg.global_basis = global_basis * Basis.from_euler(Vector3(-0.12, 0.6, 0.10))
		_peg.global_position = hand - _peg.global_basis.y * 0.62


## The line is never slack: it draws her towards the kite, harder in gusts.
func _find_kite(dt: float) -> void:
	var goal := Vector3(0, 0.6, 0.2)
	var kite := Kite.kite(Session.things, player.slot, int(Mover._seen_at()))
	if kite and Kite.mode(kite) != Kite.DOWN:
		var to: Vector3 = kite.pos + Vector3(0, 4, 0) - figure.global_position
		goal = (player.view as Node3D).global_basis.inverse() * to.normalized()
	elif kite:
		goal = Vector3.ZERO
	_pull = _pull.lerp(goal, 1.0 - exp(-3.0 * dt))
	var gust := sin(_clock * 1.3) + 0.6 * sin(_clock * 2.9 + 1.0) + 0.3 * sin(_clock * 7.1)
	_tug = _pull.length() * (0.55 + 0.45 * gust)


const CLOTH: Array[String] = ["cloth1R", "cloth1L", "cloth2R", "cloth2L"]


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var g := m.gait.going
	var up: bool = _shot < 1.2 or player.head.rotation.x > 0.35 or g < 0.4 and _shot < 4.0
	_raise = move_toward(_raise, 1.0 if up else 0.0, dt * (10.0 if up else 2.6))
	var idle := _fidget(dt, _calm() and _shot > 3.0, 3.4)
	if idle >= 0.0:
		_play(c, _seen_moves.idle, idle)
	c[M.WT].z += smoothstep(0.0, 1.0, _raise)
	# the shot: up at once, down through the line of aim and home; the blow runs through the cloth
	var k := exp(-9.0 * _shot) * cos(12.0 * _shot) if _shot < 1.0 else 0.0
	c[M.GP] += Vector3(0.01, 0.07, 0.05) * k
	c[M.GR] += Vector3(0.38, -0.05, 0.07) * k
	c[M.TW] += Vector3(0.12, -0.12, 0) * k
	for s in CLOTH:
		if _shot < 0.07:
			m.links.push[m.rig.id[s]] = figure.global_basis * Vector3(0, 0.25, 1.0) * 19.0
		else:
			m.links.push.erase(m.rig.id[s])
	# she leans away from the pull, and her eyes go back to the kite
	c[M.TW] += Vector3(0.09 - 0.12 * _pull.z, 0, 0.12 * _pull.x) * (0.7 + 0.5 * _tug)
	c[M.HIP] += Vector3(-_pull.x * 0.05, 0.012 * _tug, -_pull.z * 0.05)
	c[M.HD] += Vector3(0.16, 0.10 * sin(_clock * 0.7), 0.05) * (1.0 - 0.7 * _raise)
	c[M.GP] += Vector3(0, 0.015, 0) * _tug * (1.0 - _raise)
	# the left hand winds the spool while it has nothing better to do
	if c[M.WT].y <= 0.0 and _raise < 0.5 and idle < 0.0:
		var w := (0.5 - _raise) * 2.0
		_spin += dt * (6.0 + 5.0 * g + 3.0 * _tug)
		var spot: Vector3 = m.rig.at[m.rig.id["weapon"]] - m.rig.at[3]
		c[M.HL] = spot + Vector3(-0.13, 0.06 + 0.05 * sin(_spin), 0.02 + 0.05 * cos(_spin))
		c[M.WT].y = w
	if _ride > 0.0: # hangs on one arm, the legs trail and swing
		var s := sin(_clock * 2.6)
		c[M.TW] += Vector3(0.22, 0.12 * s, 0.10 + 0.10 * s) * _ride
		c[M.HIP] += Vector3(0.05 * s, 0, 0.08) * _ride
		c[M.HT] += Vector3(0.25, 0, 0.10 * s) * _ride
	if ending != 0:
		var e := smoothstep(0.0, 0.7, _end_t)
		if ending > 0: # one arm up along the line, on her toes, turning her face to it
			c[M.WT] = c[M.WT].lerp(Vector3(0, 1, 0), e)
			c[M.HL] = Vector3(-0.12, 0.42 + 0.05 * sin(_end_t * 5.0), -0.08)
			c[M.RL] = Vector3(2.1, 0, 0)
			c[M.TW] += Vector3(0.22, -0.18, 0.08 * sin(_end_t * 2.5)) * e
			c[M.HD] += Vector3(0.55, 0.1, 0) * e
			c[M.HIP] += Vector3(0.03 * sin(_end_t * 2.5), 0.03 * absf(sin(_end_t * 5.0)), 0) * e
		else: # winds the line in, head down
			c[M.TW] += Vector3(-0.30, 0, 0) * e
			c[M.HD] += Vector3(-0.62, 0, 0) * e
			c[M.HIP] += Vector3(0, -0.06, 0) * e
	m.step(player.head.rotation.x, dt)


static var _fall := {}


## The kite lifts her a last time, on her toes; then the line lets go and she drops like a cloth.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.12, 0, -0.05, 0.05], [0.40, 0, 0.10, 0.02], [0.52, 0, 0.11, 0.02], [0.80, 0.02, -0.44, 0.02], [1.02, 0.14, -0.72, 0.10], [1.12, 0.15, -0.69, 0.10], [1.25, 0.15, -0.73, 0.10]],
		"hips": [[0, 0, 0, 0], [0.12, 10, 0, 0], [0.40, 10, 20, 0], [0.52, 10, 28, 0], [0.80, 8, 50, -14], [1.02, 40, 66, -56], [1.2, 48, 70, -66]],
		"spine": [[0, 0, 0, 0], [0.12, 8, 0, 0], [0.42, 18, 0, 0], [0.80, -10, 0, 0], [1.02, -4, 0, -8], [1.3, 4, 0, -8]],
		"chest": [[0, 0, 0, 0], [0.12, 14, 0, 0], [0.42, 26, 0, 0], [0.80, -18, 0, 0], [1.02, 6, 0, -8], [1.3, 2, 0, -10]],
		"neck": [[0, 0, 0, 0], [0.12, -14, 0, 0], [0.42, 24, 0, 0], [0.80, -26, 0, 0], [1.05, 14, 0, -14], [1.35, 6, 10, -20]],
		"head": [[0, 0, 0, 0], [0.12, -14, 0, 0], [0.42, 26, 0, 0], [0.80, -28, 0, 0], [1.05, 14, 0, -10], [1.35, 6, 14, -18]],
		"thighR": [[0, 0, 0, 0], [0.42, -8, 0, 0], [0.80, 58, 0, 6], [1.05, 62, 0, 4], [1.3, 54, 0, 4]],
		"shinR": [[0, 0, 0, 0], [0.42, -8, 0, 0], [0.80, -112, 0, 0], [1.05, -92, 0, 0], [1.3, -84, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.42, 4, 0, 0], [0.80, 40, 0, -8], [1.05, 26, 0, -4], [1.3, 20, 0, -4]],
		"shinL": [[0, 0, 0, 0], [0.42, -20, 0, 0], [0.80, -96, 0, 0], [1.05, -56, 0, 0], [1.3, -48, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.42, -46, 0, 0], [0.80, -20, 0, 0], [1.3, -30, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.42, -46, 0, 0], [0.80, -30, 0, 0], [1.3, -36, 0, 0]],
		"upperarmR": [[0, 20, 0, -20], [0.42, 40, 0, 0], [0.80, 30, 0, 10], [1.05, 60, 0, 0], [1.3, 70, 0, -6]],
		"forearmR": [[0, 40, 0, 0], [0.42, 40, 0, 0], [0.80, 50, 0, 0], [1.3, 20, 0, 0]],
		"upperarmL": [[0, 30, 0, 20], [0.14, 110, 0, 10], [0.42, 168, 0, 14], [0.54, 170, 0, 14], [0.80, 120, 0, -10], [1.05, 96, 0, 6], [1.3, 92, 0, 10], [1.6, 88, 0, 12]],
		"layL": [[0, 0, -0.1, -0.4], [1.45, 0, -0.1, -0.4], [1.66, 1, -0.12, -0.42], [1.74, 0.86, -0.12, -0.42], [1.84, 1, -0.12, -0.42]],
		"forearmL": [[0, 40, 0, 0], [0.42, 10, 0, 0], [0.80, 30, 0, 0], [1.05, 20, 0, 0], [1.5, 26, 0, 0], [1.76, 64, 0, 0], [1.9, 58, 0, 0]],
	})
	return _fall
