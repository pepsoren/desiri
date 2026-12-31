extends "res://motion/own.gd"
## Your own arms as arms, for any hero whose hands have a bone for every finger joint: a shoulder that stands still, a forearm that comes from it, a wrist and every finger on
## a spring of its own. Whoever poses them only says where they should be (`goal`); how they get there is carried on
## from the place and the speed they have, so no move has a seam. What is further from the shoulder comes later.

const FINGERS := 12 # numbers in a finger table, see korda_own.gd
const SHOULDER := Vector3(0.205, -0.265, 0.035) # the right one, from the eyes: behind and under what is seen
const SHARE := 0.26 # how much of a hand's way its shoulder goes along
const POLE := Vector3(0.62, -0.80, 0.18) # where a right elbow points, hanging
const WING := Vector3(0.95, -0.25, 0.10) # and lifted
const FORE_TURNS := 0.5 # of a turn of the hand is done by the forearm
const BEND := [0.80, 1.18] # radians a wrist is bent freely, and at most
const WRING := [1.75, 2.55] # and turned, forearm and wrist together
const LEAD := 0.018 # seconds a muscle needs to take up its pull
const PUSH := 0.022 # and a push from outside, to arrive
const LATER := [1.0, 0.93, 0.86, 0.79] # how quick each finger is, index to little

## A turn pulled to another one, that may swing past it: motion/springs.gd, for quaternions.
class Swivel:
	var x := Quaternion.IDENTITY
	var v := Vector3.ZERO # radians a second, from the eyes

	func step(goal: Quaternion, rate: float, damp: float, dt: float) -> Quaternion:
		var off := x * goal.inverse()
		if off.w < 0.0:
			off = -off
		var part := Vector3(off.x, off.y, off.z)
		var l := part.length()
		var y := part * (2.0 * atan2(l, off.w) / l) if l > 0.00001 else part * 2.0
		var w := TAU * rate
		var wd := w * sqrt(1.0 - damp * damp)
		var e := exp(-damp * w * dt)
		var c := cos(wd * dt)
		var s := sin(wd * dt) / wd
		var to := (y * c + (v + y * (damp * w)) * s) * e
		v = (v * c - (v * (damp * w) + y * (w * w)) * s) * e
		var a := to.length()
		x = ((Quaternion(to / a, a) if a > 0.00001 else Quaternion.IDENTITY) * goal).normalized()
		return x


var place := [Springs.Spring.new(9.0, 0.8), Springs.Spring.new(9.0, 0.8)] ## where the wrists are, from the eyes, before all liveliness
var swivel := [Swivel.new(), Swivel.new()]
var goal := [Vector3.ZERO, Vector3.ZERO] ## where a wrist should be
var facing := [Quaternion.IDENTITY, Quaternion.IDENTITY] ## how the hand should be turned
var fingers := [PackedFloat32Array(), PackedFloat32Array()] ## and its fingers bent, in degrees
var lift := [0.0, 0.0] ## 1: that elbow is held out to the side
var quick := [0.0, 0.0] ## 1: as fast as it goes, 0: coming to rest
var loose := 0.0 ## 0: exact, hardly past the goal, 1: thrown, swings past it
var middle := [Vector3.ZERO, Vector3.ZERO] ## where a hand is at home: its shoulder leans out from there
var hangs := POLE ## where the right elbow points, for those whose arm comes from elsewhere
var exact := [false, false] ## that hand never gives way at the wrist: a weapon it is tied to would slip out of it
var stands := SHOULDER ## the right shoulder, for those with others
var pump := 0.0 ## metres each hand goes forward and back with the steps
var soften := 0.0 ## seconds a kick, a step or a landing takes to arrive in the arms
var tied := [0.0, 0.0] ## 1: that hand is where `tied_at` says, to a hair: on a thing that is moved by itself, see gun_arms.gd
var tied_at := [Transform3D(), Transform3D()] ## from the eyes, all liveliness in it

var _root := [Springs.Spring.new(7.0, 0.8), Springs.Spring.new(7.0, 0.8)]
var _pole := [Springs.Spring.new(5.0, 0.8), Springs.Spring.new(5.0, 0.8)]
var _flop := [Springs.Spring.new(5.6, 0.42), Springs.Spring.new(5.6, 0.42)] # the hand comes after its wrist
var _spot := [Vector3.INF, Vector3.INF]
var _led := [Vector3.ZERO, Vector3.ZERO] # the goal as muscles follow it: never at once
var _pushed := [Vector3.ZERO, Vector3.ZERO]
var _spun := [Vector3.ZERO, Vector3.ZERO]
var _bends := [PackedFloat32Array(), PackedFloat32Array()]
var _bends_v := [PackedFloat32Array(), PackedFloat32Array()]
var softness := 0.035 ## how early the shoulder comes along with a far reach
var tips := [0.55, 0.55] ## how much the last joint of a finger bends with the middle one
var _drag := [0.0, 0.0] # degrees all fingers trail
var _rolled := [0.0, 0.0]
var folded := [0.0, 0.0] ## how far each wrist is bent now, radians
var _dt := 0.0
var _fresh := true
var _soft_moved := Transform3D()
var _was_tied := [0.0, 0.0]
var _let := [Vector3.ZERO, Vector3.ZERO] # from where a tied hand would be by itself: what fades as it lets go
var _let_turn := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _knuckles := [[], []] # per finger: [its three bones, the axis it bends about, the one it spreads about, along its last bone]
var _thumb := [[], []]


func _init(f: Node3D, hero: String) -> void:
	super(f, hero)
	learn(f.clip("ready"))
	firm = [1.0, 1.0]
	for i in 2:
		_bends[i].resize(FINGERS)
		_bends_v[i].resize(FINGERS)
		fingers[i].resize(FINGERS)
		_root[i].x = _side(i, SHOULDER)
		_pole[i].x = _side(i, POLE)
		var s := "RL"[i]
		var palm := rig.palm(i) # along the fingers, into the palm, to the little finger
		for k in 4:
			var bones := []
			for part in 3:
				bones.append(rig.id["fingers%s%d%s" % [s, k + 1, "abc"[part]]])
			var way: Vector3 = (rig.home[bones[1]] - rig.home[bones[0]]).normalized()
			var on: Vector3 = (rig.home[bones[2]] - rig.home[bones[1]]).normalized()
			_knuckles[i].append([bones, way.cross(palm.y).normalized(), way.cross(palm.z).normalized(), on])
		var thumb := []
		for part in 3:
			thumb.append(rig.id["thumb%s%s" % [s, "abc"[part]]])
		var out: Vector3 = (rig.home[thumb[2]] - rig.home[thumb[1]]).normalized()
		var back := palm.z * 0.55 - palm.y * 0.84 # where the thumb's nail looks
		_thumb[i] = [thumb, out.cross(palm.z).normalized(), out.cross(palm.y).normalized(), out.cross(-back).normalized(), out]


static func _side(i: int, v: Vector3) -> Vector3:
	return v if i == 0 else Vector3(-v.x, v.y, v.z)


## They stand where they should at once: a new life.
func settle() -> void:
	_fresh = true


## A push at hand `i`, metres a second and radians a second.
func shove(i: int, by: Vector3, turn := Vector3.ZERO) -> void:
	_pushed[i] += by
	_spun[i] += turn


## The end of finger `f` of hand `i` in the figure's axes: index, middle, ring, little, thumb.
func pad(i: int, f: int) -> Vector3:
	var its: Array = _thumb[i] if f == 4 else _knuckles[i][f]
	var bone: int = its[0][2]
	rig._work_out(bone)
	return rig.at[bone] + rig.bent[bone] * ((its[4] if f == 4 else its[3]) as Vector3) * 0.027


func step(player: Node, dt: float, dying := 0.0) -> void:
	_dt = dt
	super(player, dt, dying)


func _liven(player: Node, dt: float) -> void:
	super(player, dt)
	if soften > 0.0:
		_soft_moved = moved if _fresh else _soft_moved.interpolate_with(moved, 1.0 - exp(-dt / soften))
		moved = _soft_moved


## The shoulder comes along before the arm is straight, more and more: an elbow never snaps shut or open.
func _follow(i: int, to: Vector3) -> void:
	var root: int = _arms[i][0]
	var way := to - rig.at[root]
	var full: float = _arms[i][3] + _arms[i][4]
	var soft := full * softness
	var need := soft * log(1.0 + exp((way.length() - full * 0.90) / soft))
	rig.put(root, rig.at[root] + way.normalized() * need)


static func _soft(a: float, free: Array) -> float:
	var x := absf(a)
	if x <= free[0]:
		return a
	var room: float = free[1] - free[0]
	return signf(a) * (free[0] + room * (1.0 - exp(-(x - free[0]) / room)))


func _bare(fall: Transform3D) -> void:
	figure.transform = base
	var back := base.affine_inverse()
	var dt := _dt
	for i in 2:
		_bend(i, dt)
	rig.turn = _pose.duplicate()
	for b: int in more:
		rig.turn[b] = more[b]
	rig.bent[0] = rig.turn[0]
	rig.at[0] = rig.home[0]
	rig.below(0)
	for i in 2:
		_arm(i, fall, back, dt)
	_fresh = false
	_hold(back)
	rig.finish()


## What is held is put where it goes, after both hands. For those who hold something.
func _hold(_back: Transform3D) -> void:
	pass


func _arm(i: int, fall: Transform3D, back: Transform3D, dt: float) -> void:
	var k: float = quick[i]
	var p: Springs.Spring = place[i]
	p.rate = lerpf(lerpf(3.0, 2.5, loose), 11.0, k)
	p.damp = lerpf(0.80, 0.62, loose) if k < 0.5 else lerpf(0.82, 0.74, loose)
	var turned: Swivel = swivel[i]
	if _fresh:
		p.x = goal[i]
		p.v = Vector3.ZERO
		turned.x = facing[i]
		turned.v = Vector3.ZERO
		_root[i].x = _side(i, stands)
		_pole[i].x = _side(i, hangs)
		_spot[i] = Vector3.INF
		_led[i] = goal[i]
		_pushed[i] = Vector3.ZERO
		_spun[i] = Vector3.ZERO
	_led[i] = (_led[i] as Vector3).lerp(goal[i], 1.0 - exp(-dt / LEAD))
	var part := 1.0 - exp(-dt / PUSH)
	p.v += (_pushed[i] as Vector3) * part
	turned.v += (_spun[i] as Vector3) * part
	_pushed[i] *= 1.0 - part
	_spun[i] *= 1.0 - part
	p.step(_led[i], dt)
	turned.step(facing[i], lerpf(lerpf(2.7, 2.2, loose), 8.5, k), lerpf(0.66, 0.46, loose), dt)
	# with the steps they go in turn, the elbow with them
	var ph := TAU * clock + PI * i
	var own := Vector3(sin(ph) * pump * 0.22, sin(ph) * (0.008 + pump * 0.36) - cos(ph * 2.0) * (0.003 + pump * 0.10), cos(ph) * (0.018 + pump)) * going
	own.y += 0.004 * sin(_time * 1.7 + i * 2.0)
	var spot := fall * (moved * (p.x + own))
	var fast: float = tied[i]
	if fast > 0.0:
		if fast >= float(_was_tied[i]):
			_let[i] = (tied_at[i] as Transform3D).origin - spot
		spot += (_let[i] as Vector3) * fast
	# the shoulder goes first and a part of the way
	var root: Vector3 = _side(i, stands) + ((goal[i] as Vector3) - (middle[i] as Vector3)) * SHARE
	var from: Vector3 = _root[i].step(root, dt) + moved.origin * 0.45 + own * 0.25
	var wing: float = lift[i]
	var pole: Vector3 = _pole[i].step(_side(i, hangs.lerp(WING, wing)), dt)
	var v: Vector3 = (spot - (_spot[i] as Vector3)) / dt if _spot[i] != Vector3.INF else Vector3.ZERO
	_spot[i] = spot
	var hand: int = _hands[i]
	rig.put(_arms[i][0], back * from)
	_follow(i, back * spot)
	rig.limb(_arms[i], back * spot, pole)
	# the hand trails behind its wrist, and swings past when that stops
	var palm := rig.palm(i)
	var along: Vector3 = turned.x * palm.x
	var trail := along.cross(-v) * lerpf(0.060, 0.085, loose) * (1.0 - fast)
	var flop: Vector3 = _flop[i].step(trail.limit_length(0.55), dt)
	_drag[i] = clampf(-v.dot(turned.x * palm.y) * 9.0, -24.0, 24.0) * (1.0 - fast)
	var held := ((fall.basis * moved.basis).get_rotation_quaternion() * Rig.euler(flop + c[Mover.RR + i]) * (turned.x as Quaternion)).normalized()
	if fast > 0.0:
		if fast >= float(_was_tied[i]):
			_let_turn[i] = ((tied_at[i] as Transform3D).basis.get_rotation_quaternion() * held.inverse()).normalized()
		held = Quaternion.IDENTITY.slerp(_let_turn[i], fast) * held
	_was_tied[i] = fast
	# no further than a wrist goes, and half of its turning done by the forearm
	var fore: int = _arms[i][1]
	var arm := rig.bent[fore]
	var axis := (rig.at[hand] - rig.at[fore]).normalized()
	var by := (held * arm.inverse()).normalized()
	var roll := 2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w)
	_rolled[i] += wrapf(roll - float(_rolled[i]), -PI, PI)
	if absf(_rolled[i]) > TAU:
		_rolled[i] = wrapf(roll, -PI, PI)
	var swing := (by * Quaternion(axis, -roll)).normalized()
	if swing.w < 0.0:
		swing = -swing
	var bent := 2.0 * atan2(Vector3(swing.x, swing.y, swing.z).length(), swing.w)
	folded[i] = bent
	if bent > BEND[0] and not exact[i]:
		swing = Quaternion.IDENTITY.slerp(swing, _soft(bent, BEND) / bent)
	var roll_: float = _rolled[i] if exact[i] else _soft(_rolled[i], WRING)
	rig.bent[fore] = (Quaternion(axis, roll_ * FORE_TURNS) * arm).normalized()
	rig.bent[hand] = (swing * Quaternion(axis, roll_) * arm).normalized()
	rig.below(hand)


## Every joint of hand `i`: the index finger first, the others each a little after it.
func _bend(i: int, dt: float) -> void:
	var p: PackedFloat32Array = _bends[i]
	var v: PackedFloat32Array = _bends_v[i]
	var to: PackedFloat32Array = fingers[i]
	if _fresh:
		p = to.duplicate()
		v.fill(0.0)
	var damp := lerpf(0.58, 0.40, loose)
	var base_rate := lerpf(4.6, 9.0, quick[i])
	var past := sqrt(1.0 - damp * damp)
	for n in FINGERS:
		var trails := float(_drag[i]) * (0.6 if n % 2 == 0 else 1.0) if n < 8 else 0.0
		var rate: float = base_rate * (LATER[n / 2] * (1.0 if n % 2 == 0 else 0.84) if n < 8 else 0.9)
		var w := TAU * rate
		var wd := w * past
		var e := exp(-damp * w * dt)
		var cs := cos(wd * dt)
		var s := sin(wd * dt) / wd
		var y := p[n] - to[n] - trails
		p[n] = to[n] + trails + (y * cs + (v[n] + y * damp * w) * s) * e
		v[n] = (v[n] * cs - (v[n] * damp * w + y * w * w) * s) * e
	_bends[i] = p
	_bends_v[i] = v
	for f in 4:
		var its: Array = _knuckles[i][f]
		var axis: Vector3 = its[1]
		var fan := deg_to_rad(p[8]) * (f - 1.4) / 1.5
		var root := clampf(p[f * 2], -24.0, 84.0) # as far as a finger goes
		var mid := clampf(p[f * 2 + 1], -4.0, 96.0)
		more[its[0][0]] = Quaternion(its[2], fan) * Quaternion(axis, deg_to_rad(root))
		more[its[0][1]] = Quaternion(axis, deg_to_rad(mid))
		more[its[0][2]] = Quaternion(axis, deg_to_rad(mid * tips[i]))
	var thumb: Array = _thumb[i]
	more[thumb[0][0]] = Quaternion(thumb[1], deg_to_rad(p[9])) * Quaternion(thumb[2], deg_to_rad(p[10] * 0.65))
	more[thumb[0][1]] = Quaternion(thumb[2], deg_to_rad(p[10] * 0.35)) * Quaternion(thumb[3], deg_to_rad(p[11] * 0.7))
	more[thumb[0][2]] = Quaternion(thumb[3], deg_to_rad(p[11]))
