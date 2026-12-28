extends "res://motion/acts.gd"
## What Jubal's own hands do in his own view: the left one carries Pinto, who lies along that arm with his heads beside
## the hand; the right one has the next quill ready, throws it, and takes a new one off Pinto's back when it is time.
## This says only where they should be, motion/arms.gd takes them there; Pinto goes with the left hand, his heads late.

const Creature := preload("res://heroes/mender_creature.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")

const RELEASE := 0.15 # seconds into a throw at which the quill leaves
const TAKES := 0.34 # and into taking a new one at which it is in his hand
const EARLY := 0.75 # seconds before it may be thrown he reaches for it
const SENDS := 0.5
const TAKEN := 5 # which quill
const SMALL := 0.66 # Pinto's size here: so near the eyes he would fill them
const SITS := Vector3(-0.340, -0.212, -0.610) # where he is on that arm
const FACES := -0.72 # turned in to the middle, so that both his faces show
const SEAT := Vector2(0.080, 0.038) # where a quill lies in his hand: along the fingers, into the palm
const SLANT := 0.75

# Fingers, see motion/acts.gd
const EASY := [24, 32, 31, 41, 38, 48, 44, 52, 5, 2, 12, 16]
const HOLD := [1, 31, 35, 83, 65, 65, 80, 40, 0, 20, -24, 27] # closed round a quill, the first finger and the thumb laid along it: tests/motion/grip.gd mender 0.0075 0.080 0.038 0.75
const FLUNG := [-8, 8, -4, 10, 0, 14, 8, 18, 12, -18, -4, 0]
const LIMP := [18, 26, 24, 32, 30, 38, 36, 42, 5, 0, 12, 12]
const CUP := [21, 31, 27, 38, 34, 45, 41, 51, 5, -8, 6, 12] # held out for him, half open
const UNDER := [22, 34, 26, 38, 30, 42, 34, 46, 4, 4, 18, 22] # open under Pinto's chest
const LETS := [-10, 6, -8, 6, -6, 8, -8, 8, 14, -24, -8, 0]
const POINT := [-4, 4, 35, 83, 65, 65, 80, 40, 0, 20, -24, 27] # and one stretched out

const REST := [
	[Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.15],
	[Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25]]
const EMPTY := [ # Pinto is away
	[Vector3(0.226, -0.236, -0.380), Vector3(-0.22, 0.28, -0.93), Vector3(-0.35, 0.88, 0.32), EASY, 0.15],
	[Vector3(-0.205, -0.268, -0.430), Vector3(0.36, 0.30, -0.88), Vector3(-0.86, 0.42, -0.21), CUP, 0.15]]

# move -> for each hand [[in by, out from, gone by], quick until, [[seconds, wrist, knuckles, thumb, fingers, elbow], ...]]
const MOVES := {
	# his arm goes back with Pinto's heads and forward with them
	"spit": [
		[],
		[[0.04, 0.66, 0.96], 0.24, [
			[0.0, Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25],
			[0.085, Vector3(-0.206, -0.338, -0.470), Vector3(0.80, 0.40, -0.44), Vector3(-0.44, 0.20, -0.86), UNDER, 0.3],
			[0.165, Vector3(-0.180, -0.334, -0.580), Vector3(0.80, 0.24, -0.55), Vector3(-0.54, 0.20, -0.80), UNDER, 0.3],
			[0.260, Vector3(-0.188, -0.340, -0.562), Vector3(0.80, 0.26, -0.54), Vector3(-0.53, 0.20, -0.80), UNDER, 0.3],
			[0.500, Vector3(-0.206, -0.362, -0.500), Vector3(0.80, 0.32, -0.49), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25],
			[0.900, Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25]]]],
	# both up with Pinto for the leap, until he sees himself from outside
	"lift": [
		[[0.05, 0.70, 1.00], 0.30, [
			[0.0, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.2],
			[0.180, Vector3(0.300, -0.060, -0.370), Vector3(-0.30, 0.86, -0.40), Vector3(-0.74, 0.20, 0.60), HOLD, 0.6],
			[0.480, Vector3(0.310, -0.010, -0.340), Vector3(-0.30, 0.90, -0.30), Vector3(-0.74, 0.10, 0.66), HOLD, 0.7],
			[1.000, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.2]]],
		[[0.05, 0.70, 1.00], 0.30, [
			[0.0, Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25],
			[0.180, Vector3(-0.310, -0.110, -0.440), Vector3(0.62, 0.72, -0.30), Vector3(-0.44, 0.60, -0.66), UNDER, 0.5],
			[0.480, Vector3(-0.330, -0.040, -0.380), Vector3(0.50, 0.82, -0.26), Vector3(-0.44, 0.50, -0.74), UNDER, 0.6],
			[1.000, Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25]]]],
	"throw": [
		[[0.035, 0.44, 0.72], 0.32, [
			[0.0, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.2],
			[0.060, Vector3(0.292, -0.070, -0.330), Vector3(0.05, 0.75, -0.65), Vector3(-0.20, 0.62, 0.76), HOLD, 0.8],
			[0.100, Vector3(0.292, 0.010, -0.330), Vector3(0.05, 0.98, 0.02), Vector3(-0.25, 0.0, 0.97), HOLD, 1.0],
			[0.150, Vector3(0.226, -0.030, -0.480), Vector3(-0.08, -0.12, -0.99), Vector3(-0.18, 0.96, -0.10), FLUNG, 0.8],
			[0.200, Vector3(0.150, -0.140, -0.505), Vector3(-0.28, -0.66, -0.70), Vector3(-0.50, 0.70, -0.45), FLUNG, 0.6],
			[0.290, Vector3(0.060, -0.226, -0.430), Vector3(-0.50, -0.55, -0.67), Vector3(-0.60, 0.76, -0.18), LIMP, 0.4],
			[0.440, Vector3(0.130, -0.262, -0.385), Vector3(-0.42, -0.06, -0.90), Vector3(-0.50, 0.85, 0.15), LIMP, 0.3],
			[0.640, Vector3(0.226, -0.236, -0.380), Vector3(-0.22, 0.28, -0.93), Vector3(-0.35, 0.88, 0.32), EASY, 0.15]]],
		[]],
	# over to Pinto's back, takes hold, and out with it
	"take": [
		[[0.26, 0.60, 0.82], 0.50, [
			[0.0, Vector3(0.226, -0.236, -0.380), Vector3(-0.22, 0.28, -0.93), Vector3(-0.35, 0.88, 0.32), EASY, 0.2],
			[0.200, Vector3(-0.010, -0.080, -0.430), Vector3(-0.88, -0.06, -0.46), Vector3(-0.20, 0.80, 0.55), EASY, 0.7],
			[0.330, Vector3(-0.120, -0.076, -0.520), Vector3(-0.90, -0.22, -0.36), Vector3(-0.20, 0.86, 0.44), HOLD, 0.8],
			[0.400, Vector3(-0.076, -0.060, -0.470), Vector3(-0.90, 0.10, -0.40), Vector3(-0.14, 0.88, 0.46), HOLD, 0.8],
			[0.560, Vector3(0.150, -0.140, -0.390), Vector3(-0.56, 0.06, -0.82), Vector3(-0.32, 0.92, 0.22), HOLD, 0.4],
			[0.780, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.15]]],
		[]],
	# points him the way, and lifts him off with the other: the palm stays up under him from first to last, it only
	# swings out from across to ahead, so that the wrist never turns over
	"send": [
		[[0.10, 0.90, 1.20], 0.42, [
			[0.0, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.2],
			[0.200, Vector3(0.210, -0.190, -0.340), Vector3(-0.30, 0.20, -0.93), Vector3(-0.34, 0.92, 0.10), POINT, 0.4],
			[0.340, Vector3(0.196, -0.156, -0.500), Vector3(-0.12, 0.02, -0.99), Vector3(-0.42, 0.90, 0.05), POINT, 0.5],
			[0.900, Vector3(0.200, -0.160, -0.490), Vector3(-0.12, 0.0, -0.99), Vector3(-0.42, 0.90, 0.05), POINT, 0.5],
			[1.150, Vector3(0.226, -0.236, -0.380), Vector3(-0.22, 0.28, -0.93), Vector3(-0.35, 0.88, 0.32), EASY, 0.15]]],
		[[0.08, 0.74, 1.10], 0.60, [
			[0.0, Vector3(-0.200, -0.350, -0.520), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.25],
			[0.270, Vector3(-0.210, -0.390, -0.460), Vector3(0.80, 0.30, -0.50), Vector3(-0.50, 0.20, -0.80), UNDER, 0.3],
			[0.360, Vector3(-0.196, -0.262, -0.505), Vector3(0.62, 0.36, -0.69), Vector3(-0.66, 0.26, -0.70), UNDER, 0.4],
			[0.460, Vector3(-0.172, -0.196, -0.565), Vector3(0.42, 0.34, -0.84), Vector3(-0.82, 0.36, -0.44), LETS, 0.4],
			[0.720, Vector3(-0.186, -0.222, -0.500), Vector3(0.38, 0.32, -0.87), Vector3(-0.85, 0.40, -0.28), CUP, 0.3],
			[1.050, Vector3(-0.205, -0.268, -0.430), Vector3(0.36, 0.30, -0.88), Vector3(-0.86, 0.42, -0.21), CUP, 0.15]]]],
	# strokes Pinto when nothing happens
	"idle": [
		[[0.7, 3.4, 4.4], 0.0, [
			[0.0, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.15],
			[1.0, Vector3(-0.030, -0.110, -0.600), Vector3(-0.90, -0.10, -0.40), Vector3(-0.30, 0.66, 0.70), HOLD, 0.5],
			[1.6, Vector3(-0.060, -0.080, -0.520), Vector3(-0.92, -0.16, -0.32), Vector3(-0.30, 0.66, 0.70), HOLD, 0.5],
			[2.2, Vector3(-0.026, -0.116, -0.606), Vector3(-0.90, -0.12, -0.40), Vector3(-0.30, 0.68, 0.68), HOLD, 0.5],
			[2.9, Vector3(-0.062, -0.080, -0.516), Vector3(-0.92, -0.16, -0.32), Vector3(-0.30, 0.66, 0.70), HOLD, 0.5],
			[3.9, Vector3(0.222, -0.212, -0.395), Vector3(-0.25, -0.16, -0.95), Vector3(-0.25, 0.95, -0.10), HOLD, 0.15]]],
		[]],
}

var pinto: Creature
var quill: MeshInstance3D ## the one in his hand
var has := true

var _gone := 0.0 # 1: Pinto is away, his hands are as without him
var _back := 9.0
var _head := Springs.Spring.new(2.8, 0.40)
var _at_rest: Vector3
var _turn_at_rest: Quaternion


func _init(body: Node3D, figure: Node3D, player: Node, its: Creature) -> void:
	super(body, figure, player, "mender")
	pinto = its
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	hold("rest", REST)
	hold("empty", EMPTY)
	teach(MOVES)
	_at_rest = REST[1][0]
	_turn_at_rest = _said[["rest", 1]][1]
	quill = MeshInstance3D.new()
	quill.mesh = quill_mesh()
	quill.material_override = Figure.paint("mender", Color("e6d9b8"), Desiri.FRIEND, true)
	quill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quill.extra_cull_margin = 2.0
	player.head.add_child(quill)


func _new_life() -> void:
	has = true
	_gone = 0.0
	_back = 9.0


## A quill as long as a forearm, thin, a little bent: its root at nought, its point along -z.
static func quill_mesh(long := 0.30, wide := 0.0085) -> ArrayMesh:
	const SIDES := 7
	const RINGS := 9
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var paint := PackedColorArray()
	var index := PackedInt32Array()
	for r in RINGS:
		var s := r / float(RINGS - 1)
		var thick := wide * (0.55 + 0.45 * smoothstep(0.0, 0.16, s)) * (1.0 - 0.94 * pow(s, 2.2))
		var mid := Vector3(0, 0.018 * sin(s * PI) * long / 0.30, -long * s)
		var tint := Color(0.62, 0.30, 0.28).lerp(Color.WHITE, smoothstep(0.02, 0.16, s)).lerp(Color(0.62, 0.55, 0.52), smoothstep(0.72, 1.0, s))
		for k in SIDES:
			var way := Vector3(cos(TAU * k / SIDES), sin(TAU * k / SIDES), 0)
			v.append(mid + way * thick)
			n.append(way)
			paint.append(tint)
			if r > 0:
				var a := (r - 1) * SIDES + k
				var b := (r - 1) * SIDES + (k + 1) % SIDES
				index.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func does(slot: int) -> void:
	match slot:
		Kit.WEAPON:
			start("spit", 0.0, 0.05, 0.02)
		Kit.ALT:
			start("throw", 0.0, 0.06)
			has = true
		Kit.ONE:
			start("lift", 0.0, 0.06)
		Kit.ULTIMATE:
			start("send", 0.0, 0.10)


func show(dt: float) -> void:
	var was: float = since.throw
	var took: float = since.take
	tick(dt)
	if playing("throw") and was < RELEASE and since.throw >= RELEASE:
		has = false
	_reaches()
	if playing("take") and took < TAKES and since.take >= TAKES:
		has = true
	var away: bool = _body.away and not (playing("send") and since.send < SENDS)
	if _gone > 0.5 and not away:
		_back = 0.0
		arms.shove(1, Vector3(0.1, -1.3, 0.3), Vector3(-2.0, 0, 0))
	_back += dt
	_gone = move_toward(_gone, 1.0 if away else 0.0, dt * (3.0 if away else 9.0))
	arms.loose = 0.38
	lands = 0.28 # he carries somebody
	swing_by(0.028)
	if away or not has:
		rest_t = 0.0
	var idle := fmod(rest_t, 13.0) - 5.0
	var gone := smoothstep(0.0, 1.0, _gone)
	for i in 2:
		var held: Array = between(_said[["rest", i]], _said[["empty", i]], gone if i == 1 else 0.0 if has else 1.0)
		arms.middle[i] = held[0]
		held = breathing(i, held, 0.7, 0.12 if i == 0 and has else 1.0) # what holds a quill holds it still
		if idle > 0.0:
			held = in_move("idle", i, idle, held)
		give(i, acted(i, held))
	arms.step(_player, dt)
	_with_quill()
	_with_pinto(dt, idle)


## Time to take the next one: so that it is in his hand when it may be thrown.
func _reaches() -> void:
	if has or _body.away or playing("throw") and since.throw < 0.60 or playing("take") or playing("send"):
		return
	var kit: RefCounted = _player.get("kit")
	var left := 0.0
	if kit and kit.get("phase") != null and kit.phase[Kit.ALT] == preload("res://abilities/ability.gd").Phase.WAITING:
		left = kit.left[Kit.ALT] / 60.0
	if left <= EARLY:
		start("take", 0.0, 0.18)


## It lies aslant through his closed hand: his fingers round it, his thumb along it, its point ahead.
func _with_quill() -> void:
	quill.visible = has and not _body.out
	if not quill.visible:
		return
	var rig: RefCounted = arms.rig
	var bone: int = rig.id.handR
	var palm := Basis(rig.bent[bone] as Quaternion) * (rig.palm(0) as Basis)
	var at: Vector3 = rig.at[bone] + palm.x * SEAT.x + palm.y * SEAT.y
	var way := palm.x * sin(SLANT) - palm.z * cos(SLANT)
	var side := way.cross(palm.y).normalized()
	quill.transform = arms.base * Transform3D(Basis(side, side.cross(-way), -way), at - way * 0.070)


## Where the quill in his hand is, in the world, for what flies on from there.
func let_go() -> Transform3D:
	return quill.global_transform


func _with_pinto(dt: float, idle: float) -> void:
	var goes := 0.0
	var sent: float = since.send if playing("send") else 9.0
	if sent < SENDS + 0.22:
		goes = smoothstep(0.30, SENDS, sent) + maxf(0.0, sent - SENDS) * 6.0
	var there: bool = not _body.out and not (_body.away and _body._runs())
	pinto.visible = there
	if not there:
		return
	var rig: RefCounted = arms.rig
	var wrist: Vector3 = arms.base * (rig.at[rig.id.handL] as Vector3)
	var elbow: Vector3 = arms.base * (rig.at[rig.id.forearmL] as Vector3)
	var turned: Quaternion = (rig.bent[rig.id.handL] * (_turn_at_rest).inverse()).normalized()
	turned = Quaternion.IDENTITY.slerp(turned, 0.30)
	var by := wrist - _at_rest
	var p := Creature.Pose.new()
	var breath := sin(clock * TAU * 0.5)
	# as he spits he turns round to where it goes
	var aims := 0.0
	if playing("spit"):
		aims = smoothstep(0.0, 0.07, since.spit) * (1.0 - smoothstep(0.34, 0.80, since.spit))
	p.at = SITS + Vector3(0, 0.003 * breath + 0.035 * aims, 0) + by * 0.92
	p.turn = turned * Quaternion(Vector3.UP, FACES * (1.0 - 0.45 * aims)) * Quaternion(Vector3.RIGHT, 0.40 - 0.15 * aims)
	p.bend = Vector3(-0.2, 0, 0.20 + 0.02 * breath)
	var wander := Vector3(sin(clock * 0.53) * 0.05, -0.05 + sin(clock * 0.37 + 1.0) * 0.16 + sin(clock * 0.91) * 0.05, 0.05 + sin(clock * 0.71) * 0.08)
	wander.y -= 0.45 * smoothstep(0.55, 0.85, sin(clock * 0.61 + 2.0)) * (1.0 - arms.going)
	if idle > 0.0:
		wander = wander.lerp(Vector3(0.16, -0.30, 0.22), smoothstep(0.6, 1.1, idle) * (1.0 - smoothstep(3.2, 3.9, idle)))
	if playing("take"): # he feels it
		var k := smoothstep(TAKES - 0.06, TAKES + 0.02, since.take) * (1.0 - smoothstep(TAKES + 0.05, TAKES + 0.35, since.take))
		wander += Vector3(0.22, -0.10, -0.20) * k
		p.jaws += Vector2(16, 12) * k
	p.gaze = Quaternion.from_euler(wander + Vector3(0.55, -1.45, 0)).slerp(Quaternion.from_euler(Vector3(0.12, -0.25, 0)), aims)
	p.jaws += Vector2(3.0 + 2.0 * breath, 2.0)
	p.lay = 26.0 + 3.0 * breath + 5.0 * arms.going
	p.fan = 7.0
	if playing("spit"):
		var s: Vector3 = _body._spit.at(since.spit)
		p.at += Vector3(0, s.x * 0.30, s.x * 0.45)
		p.gaze = Quaternion(Vector3.RIGHT, s.y) * p.gaze
		p.jaws += Vector2(s.z, s.z * 0.9)
		p.lay -= s.z * 0.6
	var along := (wrist - elbow).normalized()
	for i in 2:
		var side := 1.0 - 2.0 * i
		var on := elbow.lerp(wrist, 0.72) if i == 0 else elbow.lerp(wrist, 0.42)
		p.paws[i] = [on + Vector3(side * 0.050, 0.030, 0.02), Vector3(side, -0.1, 0.5), pinto.hand(i, (along + Vector3(-side * 0.45, -0.35, 0)).normalized(), Vector3(side * 0.6, 0.7, 0.1)), Vector3(40, 46, 26)]
		p.feet[i] = [p.at + Vector3(side * 0.13, -0.26, 0.40), Vector3(side, 0, -0.5), Quaternion.IDENTITY, Vector3.ZERO]
	if goes > 0.0:
		p.at += Vector3(0.30 * minf(goes, 1.0), 0.24 * sin(minf(goes, 1.4) * PI * 0.6), -1.35 * goes) # out to where mender_buddy.gd takes over
		p = p.lerped(pinto.leaping(0.0, clock).moved(Transform3D(Basis(p.turn.slerp(Quaternion.IDENTITY, minf(goes, 1.0))), p.at) * Transform3D(Basis.IDENTITY, -Creature.MID)), smoothstep(0.0, 0.5, goes))
	elif sent < 0.30:
		p.at += Vector3(0, -0.045, 0.06) * smoothstep(0.0, 0.26, sent)
	if _back < 0.24:
		p.at += Vector3(-0.10, -0.30, 0.10) * (1.0 - smoothstep(0.0, 0.24, _back))
	pinto.gone_quill = TAKEN if not has or since.take < 9.0 and since.take > TAKES and since.take < 2.4 else -1
	pinto.apply(p, dt)
	var size := lerpf(SMALL, 1.0, minf(goes, 1.0))
	pinto.transform = Transform3D(pinto.transform.basis.scaled(Vector3.ONE * size), p.at + (pinto.transform.origin - p.at) * size)
