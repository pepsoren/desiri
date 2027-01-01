extends Node3D
## Pinto, wherever he is: on Jubal's shoulder, held up over his head, beside his hands in his own view, running alone.
## Whoever has him says in a Pose how he sits or goes, in the axes of the node he hangs under; apply() bends him to it.
## Nothing here knows of players or abilities.

const Rig := preload("res://motion/rig.gd")
const Springs := preload("res://motion/springs.gd")
const Figure := preload("res://desiri_look/figure.gd")

const MODEL := "res://art/mender_buddy_rigged.glb"
const MID := Vector3(0, 0.440, -0.060) ## the point between his shoulders, as he stands on his own ground
const QUILLS := 16
const TURNS := 1.30 # radians his heads turn against his chest, at most

## How he is. Places in the axes of his parent, angles in radians, jaws and quills in degrees.
class Pose:
	var at := Vector3.ZERO ## where the point between his shoulders is
	var turn := Quaternion.IDENTITY ## how his body lies: nought is standing, looking along -z
	var bend := Vector3.ZERO ## his back, in three: hips, middle, chest. Over nought: arched up at the front
	var gaze := Quaternion.IDENTITY ## where both heads look
	var jaws := Vector2(3, 1)
	var lay := 34.0 ## how flat the quills lie back, nought: straight up
	var fan := 3.0
	var paws: Array = [[], []] ## right, left: [wrist, elbow's side, how the hand is turned, how far fingers, tips and thumb are closed]
	var feet: Array = [[], []] ## the same with ankle, knee and foot; closed: the toes

	func lerped(to: Pose, k: float) -> Pose:
		if k <= 0.0:
			return self
		if k >= 1.0:
			return to
		var p := Pose.new()
		p.at = at.lerp(to.at, k)
		p.turn = turn.slerp(to.turn, k)
		p.bend = bend.lerp(to.bend, k)
		p.gaze = gaze.slerp(to.gaze, k)
		p.jaws = jaws.lerp(to.jaws, k)
		p.lay = lerpf(lay, to.lay, k)
		p.fan = lerpf(fan, to.fan, k)
		for i in 2:
			p.paws[i] = _limb(paws[i], to.paws[i], k)
			p.feet[i] = _limb(feet[i], to.feet[i], k)
		return p

	static func _limb(a: Array, b: Array, k: float) -> Array:
		return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k), (a[2] as Quaternion).slerp(b[2], k), (a[3] as Vector3).lerp(b[3], k)]

	## The same, carried along by something that has moved.
	func moved(by: Transform3D) -> Pose:
		var p := lerped(self, 0.5)
		var q := by.basis.get_rotation_quaternion()
		p.at = by * at
		p.turn = q * turn
		p.gaze = q * gaze
		for its: Array in p.paws + p.feet:
			its[0] = by * (its[0] as Vector3)
			its[1] = q * (its[1] as Vector3)
			its[2] = q * (its[2] as Quaternion)
		return p


var player: Node ## Whose he is. Set it before he is added.
var rig: Rig
var there := 1.0 ## how much of his quills has grown back
var gone_quill := -1 ## one that has just been pulled out

var _own := false
var _paws := []
var _feet := []
var _bones := {}
var _meshes: Array[MeshInstance3D] = []
var _axes := [] # per paw: the axis its fingers close about, and the thumb's
var _toes := []
var _loose := Springs.Spring.new(3.2, 0.30) # his heads come late, and past it
var _shown := {}


func _init(for_own := false) -> void:
	_own = for_own
	name = "Pinto"


func _ready() -> void:
	var body: Node3D = load(Figure.worn(MODEL, player)).instantiate()
	add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for a: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		a.active = false
	rig = Rig.new(sk)
	for i in 2:
		var s := "RL"[i]
		_paws.append(rig.joint("b_upper" + s, "b_fore" + s, "b_hand" + s))
		_feet.append(rig.joint("b_thigh" + s, "b_shin" + s, "b_foot" + s, Vector3.FORWARD))
		var along := along_hand(i)
		_axes.append([along.cross(-back_of_hand(i)).normalized(), along * (1.0 if i == 0 else -1.0)])
		_toes.append(Vector3.RIGHT)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi)
		if _own:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0
		else:
			mi.set_instance_shader_parameter("figure", 1.0)


func set_rim(rim: Color) -> void:
	for mi in _meshes:
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, Figure.paint("mender", (mi.mesh.surface_get_material(s) as BaseMaterial3D).albedo_color, rim, _own))


# ---- his own shape, as he stands

func along_hand(i: int) -> Vector3:
	return (rig.home[rig.id["b_fingers" + "RL"[i]]] - rig.home[rig.id["b_hand" + "RL"[i]]]).normalized()


## Out of the back of his hand: the thumb is on the inside.
func back_of_hand(i: int) -> Vector3:
	var along := along_hand(i)
	var thumb: Vector3 = rig.home[rig.id["b_thumb" + "RL"[i]]] - rig.home[rig.id["b_hand" + "RL"[i]]]
	return along.cross(thumb - along * thumb.dot(along)).normalized() * (1.0 if i == 0 else -1.0)


static func _axes_of(along: Vector3, up: Vector3) -> Basis:
	var x := along.normalized()
	var y := (up - x * up.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## The turn of front hand `i` with its fingers `along` and its back to `back`.
func hand(i: int, along: Vector3, back: Vector3) -> Quaternion:
	return (_axes_of(along, back) * _axes_of(along_hand(i), back_of_hand(i)).inverse()).get_rotation_quaternion()


## And of a foot: where its toes point, and its instep.
func foot(i: int, along: Vector3, up: Vector3) -> Quaternion:
	var its: Vector3 = rig.home[rig.id["b_toes" + "RL"[i]]] - rig.home[rig.id["b_foot" + "RL"[i]]]
	return (_axes_of(along, up) * _axes_of(its, Vector3(0, 1, -1)).inverse()).get_rotation_quaternion()


func at_home(bone: String) -> Vector3:
	return rig.home[rig.id[bone]]


# ---- bending him

func apply(p: Pose, dt: float) -> void:
	transform = Transform3D(Basis(p.turn), p.at) * Transform3D(Basis.IDENTITY, -MID)
	var back := transform.affine_inverse()
	var into := p.turn.inverse()
	rig.shift = Vector3.ZERO
	var hips: int = rig.id.b_hips
	var chest: int = rig.id.b_chest
	rig.turn[hips] = Quaternion(Vector3.RIGHT, p.bend.x)
	rig.turn[rig.id.b_spine] = Quaternion(Vector3.RIGHT, p.bend.y)
	rig.turn[chest] = Quaternion(Vector3.RIGHT, p.bend.z)
	# both heads look there, in two joints, and swing past it a little
	var want := into * p.gaze
	var way := want * Vector3.FORWARD
	var late := _loose.step(way, dt) if dt > 0.0 else way
	want = (Quaternion(way, late.normalized()) * want).normalized() if late.length() > 0.2 and way.dot(late.normalized()) > -0.9 else want
	var over := Quaternion(Vector3.RIGHT, p.bend.x + p.bend.y + p.bend.z)
	var rel := (over.inverse() * want).normalized()
	if rel.w < 0.0:
		rel = -rel
	var angle := rel.get_angle()
	if angle > TURNS:
		rel = Quaternion(rel.get_axis(), TURNS)
	var half := Quaternion.IDENTITY.slerp(rel, 0.42)
	rig.turn[rig.id.b_neck] = half
	rig.turn[rig.id.b_head] = half.inverse() * rel
	rig.turn[rig.id.b_jawR] = Quaternion(Vector3.RIGHT, -deg_to_rad(p.jaws.x))
	rig.turn[rig.id.b_jawL] = Quaternion(Vector3.RIGHT, -deg_to_rad(p.jaws.y))
	for n in QUILLS:
		var side := (1.0 if n % 2 else -1.0) * (0.55 + 0.45 * sin(n * 1.9))
		rig.turn[rig.id["b_quill%d" % n]] = Quaternion(Vector3.BACK, deg_to_rad(p.fan) * side) * Quaternion(Vector3.RIGHT, deg_to_rad(p.lay))
	for i in 2:
		var s := "RL"[i]
		var close: Vector3 = p.paws[i][3]
		rig.turn[rig.id["b_fingers" + s]] = Quaternion(_axes[i][0], deg_to_rad(close.x))
		rig.turn[rig.id["b_tips" + s]] = Quaternion(_axes[i][0], deg_to_rad(close.y))
		rig.turn[rig.id["b_thumb" + s]] = Quaternion(_axes[i][1], deg_to_rad(close.z))
		rig.turn[rig.id["b_toes" + s]] = Quaternion(Vector3.RIGHT, -deg_to_rad(p.feet[i][3].x))
	rig.run()
	# hips and shoulders bend about the point between his shoulders, not about his hips
	rig.shift = MID - _mid()
	rig.run()
	for i in 2:
		_reach(_paws[i], p.paws[i], back, into)
		_reach(_feet[i], p.feet[i], back, into)
	_quills()
	rig.finish()


func _mid() -> Vector3:
	var chest: int = rig.id.b_chest
	return rig.at[chest] + rig.bent[chest] * (MID - rig.home[chest])


func _reach(joint: Array, its: Array, back: Transform3D, into: Quaternion) -> void:
	rig.limb(joint, back * (its[0] as Vector3), into * (its[1] as Vector3))
	var end: int = joint[2]
	rig.bent[end] = (into * (its[2] as Quaternion)).normalized()
	rig.below(end)


func _quills() -> void:
	for n in QUILLS:
		# they come through one after the other, from his neck back
		var out := clampf(there * 1.6 - 0.6 * (QUILLS - 1 - n) / (QUILLS - 1.0), 0.0, 1.0) if n != gone_quill else 0.0
		if _shown.get(n, 1.0) != out:
			_shown[n] = out
			rig.show_bone("b_quill%d" % n, out)


# ---- places on him, in the world

func mouth() -> Vector3:
	if not rig:
		return global_position
	var h: int = rig.id.b_head
	return global_transform * (rig.at[h] + rig.bent[h] * Vector3(0, -0.075, -0.17))


## Where quill `n` stands, for a hand that takes it: its root and which way it points.
func quill(n: int) -> Array:
	var b: int = rig.id["b_quill%d" % n]
	return [global_transform * rig.at[b], global_basis * (rig.bent[b] * Vector3.UP)]


func top_of_head() -> Vector3:
	var h: int = rig.id.b_head
	return global_transform * (rig.at[h] + rig.bent[h] * Vector3(0, 0.10, -0.08))


# ---- going on his own ground: the parent's -z is where he goes, its origin the ground under him

## Standing. `low`: metres crouched.
func standing(clock: float, low := 0.0) -> Pose:
	var p := Pose.new()
	var breath := sin(clock * TAU * 0.5)
	p.at = MID + Vector3(0, -0.02 - low + 0.006 * breath, 0)
	p.turn = Quaternion(Vector3.RIGHT, -0.04 - low * 0.5)
	p.bend = Vector3(-low * 0.8, 0, low * 0.8)
	p.gaze = Quaternion.from_euler(Vector3(0, sin(clock * 0.9) * 0.2, sin(clock * 1.3) * 0.1))
	p.lay = 24.0
	for i in 2:
		var side := 1.0 - 2.0 * i
		p.paws[i] = [Vector3(side * 0.185, 0.062, -0.190), Vector3(side * 0.5, 0, 1), hand(i, Vector3(-side * 0.02, -0.10, -1), Vector3.UP), Vector3(-8, 10, 0)]
		p.feet[i] = [at_home("b_foot" + "RL"[i]), Vector3(side * 0.35, 0, -1), Quaternion.IDENTITY, Vector3.ZERO]
	return p


## At a gallop: gathered, thrown forward, both front hands reaching. `ph` counts strides, `k` how hard he goes.
func running(ph: float, k := 1.0) -> Pose:
	var p := Pose.new()
	var turn := TAU * ph
	var open := cos(turn) # 1: stretched out
	p.at = MID + Vector3(0, -0.05 + 0.055 * sin(turn * 1.0 + 0.6) * k, 0)
	p.turn = Quaternion(Vector3.RIGHT, -0.02 + 0.15 * sin(turn - 0.5) * k)
	p.bend = Vector3(0.34 * open - 0.06, 0.18 * open, -0.12 * open) * k
	p.gaze = Quaternion.from_euler(Vector3(-0.04 + 0.07 * sin(turn - 1.0), 0.05 * sin(turn * 0.5), 0.10 * sin(turn * 0.5 + 0.7)))
	p.jaws = Vector2(16.0 + 8.0 * sin(turn), 10.0 + 8.0 * sin(turn - 0.9))
	p.lay = 46.0 + 8.0 * sin(turn - 1.2)
	p.fan = 4.0
	for i in 2:
		var side := 1.0 - 2.0 * i
		p.paws[i] = _stride(fposmod(ph - 0.50 - 0.10 * i, 1.0), Vector3(side * 0.150, 0.062, -0.24), 0.34 * k, 0.19 * k, true, i)
		p.feet[i] = _stride(fposmod(ph - 0.02 - 0.09 * i, 1.0), Vector3(side * 0.130, 0.134, 0.13), 0.32 * k, 0.15 * k, false, i)
	return p


func _stride(u: float, home: Vector3, reach: float, high: float, front: bool, i: int) -> Array:
	const DOWN := 0.30 # of a stride a foot stands
	var z := 0.0
	var y := 0.0
	var tilt := 0.0 # radians the hand or foot hangs off level: over nought it trails
	var close := Vector3.ZERO
	if u < DOWN:
		var s := u / DOWN
		z = lerpf(-reach, reach, s)
		tilt = 0.75 * smoothstep(0.55, 1.0, s)
		y = 0.05 * smoothstep(0.55, 1.0, s)
	else:
		var s := (u - DOWN) / (1.0 - DOWN)
		var e := s * s * (3.0 - 2.0 * s)
		z = lerpf(reach, -reach, e)
		y = high * sin(PI * pow(s, 0.8)) + 0.05 * (1.0 - smoothstep(0.0, 0.3, s))
		tilt = lerpf(0.75, -0.25, smoothstep(0.1, 0.9, s)) * (1.0 - smoothstep(0.85, 1.0, s) * 0.8)
		close = Vector3(34, 40, 8) * sin(PI * s)
	var side := 1.0 - 2.0 * i
	var hang := Quaternion(Vector3.RIGHT, -tilt)
	var turned := hang * (hand(i, Vector3(-side * 0.05, -0.10, -1), Vector3.UP) if front else Quaternion.IDENTITY)
	return [home + Vector3(0, y, z), Vector3(side * 0.5, 0, 1) if front else Vector3(side * 0.3, 0.1, -1), turned, close if front else Vector3(-close.x * 0.4, 0, 0)]


## In the air: `k` 0 stretched for the far side, 1 with everything drawn in, about to go off.
func leaping(k: float, clock: float) -> Pose:
	var p := Pose.new()
	p.at = MID
	p.turn = Quaternion(Vector3.RIGHT, lerpf(0.30, -0.35, k))
	p.bend = Vector3(lerpf(0.30, -0.45, k), lerpf(0.16, -0.40, k), lerpf(-0.10, -0.25, k))
	p.gaze = Quaternion(Vector3.RIGHT, lerpf(0.02, -0.55, k))
	p.jaws = Vector2(30, 24).lerp(Vector2(6, 4), k)
	p.lay = lerpf(44.0, -4.0, k) + 3.0 * sin(clock * 50.0) * k
	p.fan = lerpf(4.0, 26.0, k)
	for i in 2:
		var side := 1.0 - 2.0 * i
		var far := Vector3(side * 0.15, 0.36, -0.56)
		var near := Vector3(side * 0.13, 0.20, -0.18)
		p.paws[i] = [far.lerp(near, k), Vector3(side * 0.6, -0.1, 0.8), hand(i, Vector3(0, lerpf(0.15, -0.9, k), -1).normalized(), Vector3(0, 1, lerpf(0.1, -0.8, k))), Vector3(-14, 6, 0).lerp(Vector3(46, 52, 10), k)]
		p.feet[i] = [Vector3(side * 0.15, 0.24, 0.52).lerp(Vector3(side * 0.13, 0.13, 0.08), k), Vector3(side * 0.4, -0.2, -1), Quaternion(Vector3.RIGHT, lerpf(-1.1, -0.2, k)), Vector3(18, 0, 0)]
	return p


## Everything flung out: the quills have just gone.
func burst(clock: float) -> Pose:
	var p := standing(clock, 0.10)
	p.bend = Vector3(-0.20, -0.25, -0.10)
	p.gaze = Quaternion(Vector3.RIGHT, 0.35)
	p.jaws = Vector2(38, 34)
	p.lay = -10.0
	p.fan = 40.0
	for i in 2:
		var side := 1.0 - 2.0 * i
		p.paws[i][0] = Vector3(side * 0.27, 0.062, -0.20)
	return p


## Lying where he fell, on his side.
func dead() -> Pose:
	var p := Pose.new()
	p.at = Vector3(0, 0.17, -0.06)
	p.turn = Quaternion(Vector3.UP, 0.5) * Quaternion(Vector3.BACK, 1.45)
	p.bend = Vector3(-0.25, -0.2, -0.1)
	p.gaze = p.turn * Quaternion(Vector3.RIGHT, -0.35)
	p.jaws = Vector2(14, 6)
	p.lay = 40.0
	for i in 2:
		p.paws[i] = [Vector3(-0.10 - 0.16 * i, 0.05 + 0.03 * i, -0.36 + 0.22 * i), Vector3(0.3, 1, 0.4), hand(i, Vector3(-0.5, -0.05, -0.8), Vector3(0.2, 0.3, -0.2) if i == 0 else Vector3(0, 1, 0)), Vector3(30, 36, 8)]
		p.feet[i] = [Vector3(-0.06 - 0.20 * i, 0.08 + 0.05 * i, 0.34 - 0.10 * i), Vector3(-1, 0.2, -0.6), p.turn * Quaternion(Vector3.RIGHT, -0.5), Vector3(20, 0, 0)]
	return p
