extends "res://motion/arms.gd"
## Your own arms round a long thin shaft: a spear. Whoever poses them says exactly where the shaft is and where on it each
## hand has it, and nothing lags behind that; the hands slide along it, let go of it and take it the other way round. What
## a body adds (steps, breath, a landing, a jolt) comes on top. motion/haft.gd lays the hands on it.

const Haft := preload("res://motion/haft.gd")
const SEATS := [Vector2(0.089, 0.0436), Vector2(0.089, 0.0436)] ## the middle of the shaft in each hand: along the fingers, into the palm
const CALM := 0.45 # how much of all liveliness turns the shaft: its far end is two metres away
const LONG := 2.15 # metres, the shaft
const BALL := Vector3(0.012, -0.085, -0.115) # from the ankle to the ball of the foot, as modelled
const PALM := 0.075 # metres from the wrist to the middle of a hand

const NAMES := ["fingers%s1a", "fingers%s1b", "fingers%s1c", "fingers%s2a", "fingers%s2b", "fingers%s2c", "fingers%s3a", "fingers%s3b", "fingers%s3c",
		"fingers%s4a", "fingers%s4b", "fingers%s4c", "thumb%sa", "thumb%sb", "thumb%sc"]
const COMES_ROUND := 28.0 # 1/s: how soon an elbow comes round
const ROLLS := 1.5 # radians a forearm rolls
const TURNS := 80.0 # and a hand about the shaft
const FOLLOWS := 34.0 # how soon fingers do what they are told, 1/s

var haft: Haft
var bent := [[], []] ## how the joints of each hand should be turned, as NAMES: for the shaft and for a free hand alike
var spot := Vector3.ZERO ## the middle of the shaft in the right hand, from the eyes
var way := Vector3.FORWARD ## which way its point looks
var roll := 0.0 ## and how it is turned about itself, radians
var on := [0.36, 0.67] ## metres from its butt to each hand
var hold := [1.0, 1.0] ## how much each hand is on it
var turned_round := false ## the right hand has it with its thumb to the butt
var off_at := [Vector3.ZERO, Vector3.ZERO] ## where the middle of a hand is that is off it
var knuckles := [Vector3.FORWARD, Vector3.FORWARD] ## and which way it looks
var thumbs := [Vector3.LEFT, Vector3.RIGHT]
var elbow_at := [Vector3(0.22, -0.45, -0.15), Vector3(-0.17, -0.45, -0.30)] ## where the elbow_at should be, from the eyes
var roots := [Vector3.ZERO, Vector3.ZERO] ## the shoulders, from the eyes
var sway := 1.0 ## how much of the liveliness is felt at all
var bow := 0.0 ## metres the shaft stands up between the hands and its point: it has met something
var bowed := Vector3.ZERO ## the same as heroes/bali_body.gd has it for its mesh: metres at one metre from the butt, with the square of it
var spear := Transform3D() ## and how the bowed one is placed
var from_world := 0.0 ## 1: the shaft is where something else holds it
var there_way := Vector3.FORWARD ## there: which way it looks
var there_butt := Vector3.ZERO
var leg := [] ## [Rig.joint, hip, the ball of the foot, where the knee points, where the toes do]: only while it is to be seen
var pose := Transform3D() ## the shaft as it is drawn, from the eyes: its butt at the origin, y to the point
var middles := [Vector3.ZERO, Vector3.ZERO] ## where each hand is, the middle of it, as drawn

var keeps := true ## elbows and hands turn as fast as they can and no faster; without it every moment is worked out by itself
var _points := [Vector3.ZERO, Vector3.ZERO] # where each elbow points
var _swings := [0.0, 0.0] # and how fast it comes round
var _turned := [[], []] # how each hand is turned, eased once and twice, and how the shaft was then
var _strays := Vector3.ZERO # how far the shaft is from where he wants it: his elbows go with it

var _give := Springs.Spring.new(4.6, 0.42) # what a jolt does to it
var _give_turn := Springs.Spring.new(5.2, 0.38)
var _joints := [[], []]
var _first := [[], []]
var _now := [[], []]
var _shoved := Vector3.ZERO
var _shoved_turn := Vector3.ZERO


func _init(f: Node3D, hero: String) -> void:
	super(f, hero)
	haft = Haft.new(rig)
	haft.seat = SEATS.duplicate()
	for i in 2:
		_joints[i] = NAMES.map(func(n: String) -> int: return rig.id[n % "RL"[i]])


## The fingers of hand `i` as a clip of the model has them.
func fingers_of(i: int, clip: String, other := false) -> Array:
	var turns := rig.learn(figure.clip(clip))
	var out := []
	for n: String in NAMES:
		var q: Quaternion = turns[rig.id[n % "RL"[1 - i if other else i]]]
		out.append(Quaternion(q.x, -q.y, -q.z, q.w) if other else q)
	return out


static func blend(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var out := []
	for n in a.size():
		out.append((a[n] as Quaternion).slerp(b[n], k))
	return out


## Every joint of hand `i`, eased twice over so that none starts at once; the index finger first, the others after it.
func _bend(i: int, dt: float) -> void:
	if _fresh:
		_first[i] = bent[i].duplicate()
		_now[i] = bent[i].duplicate()
	for n in NAMES.size():
		var part := 1.0 - exp(-dt * lerpf(FOLLOWS, 80.0, clampf(float(hold[i]) * 3.0 - 2.0, 0.0, 1.0)) * (LATER[n / 3] if n < 12 else 0.9))
		_first[i][n] = (_first[i][n] as Quaternion).slerp(bent[i][n], part)
		_now[i][n] = (_now[i][n] as Quaternion).slerp(_first[i][n], part)
		more[_joints[i][n]] = _now[i][n]


## The turn of hand `i` with its knuckles `along` and its thumb's side to `thumb`: by where its knuckles really are.
func laid(i: int, along: Vector3, thumb: Vector3) -> Quaternion:
	var d := along.normalized()
	var k := -(thumb - d * thumb.dot(d)).normalized()
	return (Basis(d, d.cross(k) * (1.0 if i == 0 else -1.0), k) * (haft._stands[i] as Basis).inverse()).get_rotation_quaternion()


## A blow on the shaft itself, metres a second and radians a second.
func strike(by: Vector3, turn := Vector3.ZERO) -> void:
	_shoved += by
	_shoved_turn += turn


func _bare(fall: Transform3D) -> void:
	var dt := _dt
	figure.transform = base
	if _fresh:
		_give.stop()
		_give_turn.stop()
		_shoved = Vector3.ZERO
		_shoved_turn = Vector3.ZERO
	var part := 1.0 - exp(-dt / PUSH)
	_give.v += _shoved * part
	_give_turn.v += _shoved_turn * part
	_shoved *= 1.0 - part
	_shoved_turn *= 1.0 - part
	_give.step(Vector3.ZERO, dt)
	_give_turn.step(Vector3.ZERO, dt)
	for i in 2:
		_bend(i, dt)
	rig.turn = _pose.duplicate()
	for b: int in more:
		rig.turn[b] = more[b]
	rig.bent[0] = rig.turn[0]
	rig.at[0] = rig.home[0]
	rig.below(0)
	# with the steps the hands ride a little, in turn: the one ahead up as the one behind goes down
	var ph := TAU * clock
	var rides := [Vector3(sin(ph) * 0.3, -absf(cos(ph)) * 0.6 + 0.35, cos(ph) * 0.8) * pump * going, Vector3(sin(ph) * 0.3, -absf(cos(ph + 0.5)) * 0.6 + 0.35, cos(ph + 0.3) * 0.8) * pump * going]
	var lively := Transform3D(Basis(Quaternion.IDENTITY.slerp(moved.basis.get_rotation_quaternion(), sway)), moved.origin * sway)
	var calm := Basis(Quaternion.IDENTITY.slerp(lively.basis.get_rotation_quaternion(), CALM))
	var y := (calm * Basis.from_euler(_give_turn.x) * way).normalized()
	y = (fall.basis * y).normalized()
	var held: Vector3 = fall * (spot + lively.origin + _give.x + (rides[0] as Vector3))
	_strays = Vector3.ZERO
	if from_world > 0.0: # and his hands as near to where he wants them as it comes
		y = y.slerp(there_way, from_world).normalized() if y.dot(there_way) > -0.98 else there_way
		var s := clampf((held - there_butt).dot(there_way), 0.20, 1.35)
		_strays = (there_butt + there_way * s - held) * from_world * 0.75
		held = held.lerp(there_butt + there_way * s, from_world)
		var gap := float(on[1]) - float(on[0])
		on[0] = lerpf(on[0], s, from_world)
		on[1] = float(on[0]) + gap
	pose = Transform3D(Haft.swept(y, roll), held - y * float(on[0]))
	var up := fall.basis * Vector3.UP
	bowed = Vector3.ZERO
	spear = pose
	if absf(bow) > 0.0001: # between the right hand and the point
		var from := float(on[0])
		var c := -(up - y * up.dot(y)).normalized() * bow * 4.0 / pow(LONG - from, 2.0)
		spear = Transform3D(Basis(pose.basis.x, y - c * (from + LONG), pose.basis.z), pose.origin + c * from * LONG)
		bowed = Vector3(c.dot(pose.basis.x), 0, c.dot(pose.basis.z))
	for i in 2:
		_place(i, fall, lively, y, rides[i])
	_step_out(fall)
	_fresh = false
	rig.finish()


## His right leg, as far as a kick brings it before his eyes.
func _step_out(fall: Transform3D) -> void:
	if not leg:
		return
	var back := base.affine_inverse()
	var its: Array = leg[0]
	var toes := (leg[4] as Vector3).normalized()
	var foot: int = its[2]
	var knee: Vector3 = leg[3]
	# the foot as modelled: the toes ahead (-z), the sole down
	var side := (Vector3.RIGHT - toes * toes.x).normalized()
	var turn := Basis(side, (-toes).cross(side), -toes)
	rig.put(its[0], back * (fall * (leg[1] as Vector3)))
	var ankle: Vector3 = (fall * (leg[2] as Vector3)) - turn * BALL
	rig.limb(its, back * ankle, knee)
	rig.bent[foot] = turn.get_rotation_quaternion()
	rig.below(foot)


func _place(i: int, fall: Transform3D, lively: Transform3D, y: Vector3, ride: Vector3) -> void:
	var back := base.affine_inverse()
	var hand: int = _hands[i]
	var root: int = _arms[i][0]
	var k := float(hold[i])
	var from: Vector3 = fall * ((roots[i] as Vector3) + lively.origin * 0.5 + _give.x * 0.4 + ride * 0.3 + _strays * 0.5 * k)
	var pole: Vector3 = fall * ((elbow_at[i] as Vector3) + lively.origin * 0.75 + _give.x * 0.7 + ride * 0.6 + _strays * k) - from
	rig.put(root, back * from)
	var stands: Basis = haft._stands[i]
	var palm := Vector3.ZERO # the point of the hand that goes to the shaft, and where in the hand that is
	var seat := Vector2(PALM, 0)
	var turn := Quaternion.IDENTITY
	if k < 1.0:
		turn = (fall.basis * lively.basis).get_rotation_quaternion() * laid(i, knuckles[i], thumbs[i])
		palm = back * (fall * (lively * (off_at[i] as Vector3) + ride))
	var frame := spear.basis.orthonormalized().get_rotation_quaternion()
	var up := -y if i == 0 and turned_round else y
	if k > 0.0:
		var s := float(on[i])
		var g := back * (spear * (Vector3(0, s, 0) + bowed * s * s))
		palm = g if k >= 1.0 else palm.lerp(g, k)
		seat = seat.lerp(haft.seat[i], k)
		pole = _swivel(i, palm - rig.at[root], pole)
		_follow(i, palm)
		var its: Quaternion = haft.lay(i, g, up, _arms[i], rig.at[root], pole)[1]
		rig.put(root, back * from)
		turn = its if k >= 1.0 else turn.slerp(its, k)
	else:
		pole = _swivel(i, palm - rig.at[root], pole)
	if keeps:
		turn = _eased(i, turn, frame, up, k)
	var hold_ := Basis(turn) * stands
	var goal := palm - hold_.x * seat.x - hold_.y * seat.y
	_follow(i, goal)
	rig.limb(_arms[i], goal, pole)
	rig.bent[hand] = _soft_wrist(i, turn, k)
	rig.wring(_arms[i][1], hand, FORE_TURNS)
	rig.below(hand)
	middles[i] = base * ((rig.at[hand] as Vector3) + (rig.bent[hand] as Quaternion) * (haft._stands[i] as Basis).x * PALM)


func _soft_roll(i: int, turn: Quaternion, k: float) -> Quaternion:
	var arm: Array = _arms[i]
	var root: Vector3 = rig.at[arm[0]]
	var elbow: Vector3 = rig.at[arm[1]]
	var line: Vector3 = (rig.at[arm[2]] - root).normalized()
	var out := (elbow - root) - line * (elbow - root).dot(line)
	if out.length() < 0.03:
		return turn
	var fore: Vector3 = (rig.at[arm[2]] - elbow).normalized()
	var rests := (Rig._frame(fore, out.normalized()) * (arm[6] as Basis)).get_rotation_quaternion()
	var by := (turn * rests.inverse()).normalized()
	var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(fore), by.w), -PI, PI)
	var past := absf(roll) - ROLLS
	var round_ := 0.22 # it comes up against that softly, and leaves it so
	var over := (past if past > round_ else pow(maxf(0.0, past + round_), 2.0) / (4.0 * round_)) * (1.0 - k) * smoothstep(0.03, 0.06, out.length()) * (1.0 - smoothstep(2.7, PI, absf(roll)))
	return (Quaternion(fore, -signf(roll) * over) * turn).normalized()


## Which way an elbow points from the line between shoulder and hand. Where that says little, with the arm nearly straight
## or the elbow asked for near the line, it could swing right round in no time: it keeps where it was and turns from there.
func _swivel(i: int, line: Vector3, pole: Vector3) -> Vector3:
	if not keeps:
		return pole
	var y := line.normalized()
	var out := pole - y * pole.dot(y)
	var says := smoothstep(0.0, 0.10, out.length())
	out = out.normalized()
	if _fresh or (_points[i] as Vector3) == Vector3.ZERO:
		_points[i] = out
		_swings[i] = 0.0
		return pole
	var was: Vector3 = _points[i]
	was = (was - y * was.dot(y)).normalized()
	var left := was.signed_angle_to(out, y)
	var rate := COMES_ROUND * says
	_swings[i] += (left * rate * rate - 2.0 * COMES_ROUND * float(_swings[i])) * _dt / (1.0 + 2.0 * COMES_ROUND * _dt)
	_points[i] = was.rotated(y, float(_swings[i]) * _dt)
	return _points[i]


## The best way to have the shaft can change in no time, and so can the shorter way round to it. A hand turns to it, and
## goes along with the shaft as far as it is on it. What lies in the palm stays there.
func _eased(i: int, turn: Quaternion, frame: Quaternion, up: Vector3, k: float) -> Quaternion:
	if _fresh or _turned[i].is_empty():
		_turned[i] = [turn, turn, frame]
		return turn
	var along: Quaternion = Quaternion.IDENTITY.slerp((frame * (_turned[i][2] as Quaternion).inverse()).normalized(), k)
	var part := 1.0 - exp(-_dt * TURNS)
	var first := (along * (_turned[i][0] as Quaternion)).normalized().slerp(turn, part)
	var q := (along * (_turned[i][1] as Quaternion)).normalized().slerp(first, part)
	_turned[i] = [first, q, frame]
	if k > 0.0:
		var stands: Basis = haft._stands[i]
		var hand := Basis(q) * stands
		var lies := clampf(atan2(up.dot(hand.x), up.dot(-hand.z)), -0.40, 0.66)
		var so := -hand.z * cos(lies) + hand.x * sin(lies)
		haft.lies[i] = lies
		if so.dot(up) > -0.98:
			q = (Quaternion.IDENTITY.slerp(Quaternion(so.normalized(), up.normalized()), k) * q).normalized()
	return q


## A free hand goes no further than its wrist does, nor its forearm rolls.
func _soft_wrist(i: int, turn: Quaternion, k: float) -> Quaternion:
	if k >= 1.0:
		return turn
	turn = _soft_roll(i, turn, k)
	var fore: int = _arms[i][1]
	var along := (rig.at[_hands[i]] - rig.at[fore]).normalized()
	var way_: Vector3 = turn * (haft._stands[i] as Basis).x
	var bent := along.angle_to(way_)
	if bent <= BEND[0]:
		return turn
	var axis := along.cross(way_).normalized()
	return (Quaternion(axis, (_soft(bent, BEND) - bent) * (1.0 - k)) * turn).normalized()
