extends "res://motion/actor.gd"
## Reva's body: the modelled figure for others, both arms in his own view, and the boomerang in his right hand.
## heroes/reva_look.gd owns it, tells it what the blade and the abilities do, and draws the blade in the air.
## How he moves: MOTION.md

const Blade := preload("res://abilities/reva_blade.gd")
const UNSEEN := preload("res://desiri_look/shaders/unseen.gdshader")
const M := Mover
const MODEL := "res://art/reva_blade.glb"
const ENDS := {Kit.ULTIMATE: 0.75}
const RELEASE := 0.12 # seconds into a throw at which the blade leaves
const THROWN := 0.7 # and the whole throw with its settling
const CAUGHT := 0.45
const DASH := 0.55 # the dash and pulling up after it, whatever became of it
const BUMP := 0.5
const BURST := 0.6 # the start of Rush
const VEINS := 2.5 # times brighter as Rush sets them going, and
const VEINS_ON := 1.7 # while it lasts
const REST := Vector3(0.30, -0.21, -0.60) # the right wrist in his own view, from the eyes
const LEFT := Vector3(-0.33, -0.27, -0.55)
# how he holds it up before his eyes: the grip goes up from his fist, the far arm falls away to the right, flat
# towards him so that both show and it never looks like a hooked blade
const UP_GRIP := Vector3(0.30, 0.90, -0.30)
const FAR_ARM := Vector3(0.90, -0.34, -0.20)
const OWN_SIZE := 0.72 # in his own view only: the whole metre of it would fill half the screen
const GRIP_AT := Vector3(-0.3528, 0, 0.184) # in the blade's model, with the way its grip and its far arm run
const GRIP_WAY := Vector3(0.7417, 0, -0.6707)
const BEND_WAY := Vector3(0.6707, 0, 0.7417)
# how the right hand is turned with the blade raised, as the model's "ready" clip has it
const RAISED := Vector3(0.46, -0.97, -0.61)
# elbows while the arms are doing something, and while they stream out behind him
const BENT: Array[Vector3] = [Vector3(1.0, -0.35, 0.45), Vector3(-1.0, -0.35, 0.45)]
const BACK: Array[Vector3] = [Vector3(0.5, 0.1, 1.0), Vector3(-0.5, 0.1, 1.0)]
# the fist round the grip: fingers, their tips and the thumb, in degrees, as work/models/build/rig.py has it
const CURL := Vector3(62, 66, 26)

static var _seen_moves := {}
static var _own_moves := {}
static var _fall := {}

var held: Node3D ## The blade in the hand.
var out := false ## It is in the air: the hand is open and waits for it.
var dashing := false
var rushing := false

var _throw := 9.0 # seconds since a throw began
var _catch := 9.0
var _winding := false
var _had := false # it was out a frame ago
var _dash := 0.0
var _rush := 0.0
var _dash_t := 9.0 # seconds since each began
var _bump_t := 9.0
var _burst_t := 9.0
var _was_dashing := false
var _was_rushing := false
var _glow := 1.0
var _empty_at := -100 # the tick of the last throw asked of an empty hand
var _waiting := 0.0
var _look := 0 # which paint is on: 0 solid, 1 faint, 2 shimmer
var _faint: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	_make("reva")
	held = Figure.thing("reva", MODEL, Desiri.FRIEND, _own)
	figure.mark("handR").add_child(held)
	var hand := figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("handR"))
	held.transform = hand.affine_inverse() * in_hand()
	if _own:
		var h := figure.hands
		h.fist(0, CURL.x, CURL.y, CURL.z, 0.0)
		var far := (FAR_ARM - UP_GRIP.normalized() * FAR_ARM.dot(UP_GRIP.normalized())).normalized()
		var shown := Basis(UP_GRIP.normalized(), far, UP_GRIP.normalized().cross(far)) * Basis(GRIP_WAY, BEND_WAY, GRIP_WAY.cross(BEND_WAY)).inverse()
		h.grips[0] = (shown * in_hand().basis.inverse()).get_rotation_quaternion()
		held.transform *= Transform3D(Basis.from_scale(Vector3.ONE * OWN_SIZE), GRIP_AT * (1.0 - OWN_SIZE))
		h.base = Transform3D(Basis.IDENTITY, Vector3(0, -1.62, 0.04)) # the shoulders low beside the eyes
		h.shoulders = [Vector3(0.40, -0.62, -0.06), Vector3(-0.40, -0.62, -0.06)]
		h.elbows = [Vector3(0.8, -0.6, 0.3), Vector3(-0.8, -0.6, 0.3)]
	else:
		var m := figure.mover
		m.fist(0, CURL.x, CURL.y, CURL.z, 0.0)
		m.open_hand(0)
		for mesh: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
			mesh.set_instance_shader_parameter("figure", 1.0)
		# the strip of cloth at his hip
		var down := m.rig.home[m.rig.id["cloth2"]] - m.rig.home[m.rig.id["cloth1"]]
		m.links.add(m.rig, "cloth1", down, 1.0, 0.35, 3.0, 1.0, 1.2, 0.05)
		m.links.add(m.rig, "cloth2", down, 0.6, 0.40, 3.6, 0.7, 1.3, 0.05)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh)
	_faint = ShaderMaterial.new()
	_faint.shader = UNSEEN
	_faint.set_shader_parameter("tint", Blade.COLOR)
	_learn()


## Where the blade lies in the right hand, in the model as it stands. The same as held() in work/models/poses.gd.
static func in_hand() -> Transform3D:
	var fingers := Vector3(0.244, -0.946, -0.214).normalized()
	var thumb := Vector3(-0.35, 0, -0.92)
	thumb = (thumb - fingers * thumb.dot(fingers)).normalized()
	var back := thumb.cross(fingers)
	if back.x < 0.0:
		back = -back
	var at := Vector3(0.505, 0.985, -0.060) + (fingers * 0.100 - back * 0.040) * 0.74
	var turn := Basis(thumb, fingers, thumb.cross(fingers)) * Basis(GRIP_WAY, BEND_WAY, GRIP_WAY.cross(BEND_WAY)).inverse()
	return Transform3D(turn, at - turn * GRIP_AT)


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# sidearm from beside the head, the whole body behind it, and twisting on after it has gone
		"throw": Keys.table({
			M.WT: [[0, 0.6, 0.4, 0], [0.04, 1, 0.8, 0], [0.45, 1, 0.8, 0], [0.7, 0, 0, 0]],
			M.HR: [[0, 0.42, -0.10, 0.05], [0.07, 0.46, 0.20, 0.22], [0.12, 0.56, 0.18, -0.20], [0.18, 0.20, 0.08, -0.66], [0.27, -0.36, -0.14, -0.48], [0.42, -0.34, -0.42, -0.26], [0.7, 0.34, -0.56, -0.08]],
			M.RR: [[0, 0.46, -0.97, -0.61], [0.07, 0.8, -1.0, -0.6], [0.12, 0.2, -0.6, -1.3], [0.18, 0, -0.1, -1.4], [0.27, 0, 0.8, -1.0], [0.45, 0.1, 0.6, -0.6], [0.7, 0.26, 0, -0.43]],
			M.HL: [[0, -0.28, -0.34, -0.36], [0.08, -0.24, -0.06, -0.58], [0.22, -0.48, -0.30, 0.06], [0.45, -0.42, -0.44, 0.08], [0.7, -0.34, -0.56, -0.08]],
			M.TW: [[0, 0, 0, 0], [0.08, 0.10, -0.68, -0.06], [0.15, -0.14, 0.14, 0], [0.26, -0.26, 0.86, 0.10], [0.44, -0.14, 0.50, 0.04], [0.7, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.09, 0, -0.28, 0], [0.26, 0, 0.34, 0], [0.7, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.09, 0.05, -0.04, 0.08], [0.22, -0.04, -0.09, -0.16], [0.4, -0.02, -0.05, -0.08], [0.7, 0, 0, 0]]}),
		# it comes home hard: the hand snaps shut and the arm gives with it
		"catch": Keys.table({
			M.WT: [[0, 1, 0, 0], [0.22, 1, 0, 0], [0.45, 0, 0, 0]],
			M.HR: [[0, 0.42, -0.02, -0.46], [0.07, 0.54, -0.02, -0.04], [0.20, 0.46, -0.24, 0.0], [0.45, 0.34, -0.54, -0.06]],
			M.RR: [[0, 0.3, -0.7, -0.6], [0.08, 0.8, -1.2, -0.6], [0.3, 0.46, -0.9, -0.6], [0.45, 0.26, 0, -0.43]],
			M.TW: [[0, 0, 0, 0], [0.09, 0.08, -0.28, 0], [0.3, 0, 0, 0]]}),
		# draws his arms across himself and folds up small
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.14, 1, 1, 0], [0.5, 1, 1, 0], [0.75, 0, 0, 0]],
			M.HR: [[0, 0.36, -0.52, -0.08], [0.24, -0.08, -0.10, -0.32], [0.48, -0.12, -0.06, -0.32], [0.6, 0.50, -0.40, 0.10], [0.75, 0.36, -0.52, -0.08]],
			M.HL: [[0, -0.36, -0.52, -0.08], [0.24, 0.10, -0.16, -0.34], [0.48, 0.14, -0.12, -0.34], [0.6, -0.50, -0.40, 0.10], [0.75, -0.36, -0.52, -0.08]],
			M.HIP: [[0, 0, 0, 0], [0.3, 0, -0.15, 0], [0.5, 0, -0.17, 0], [0.75, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.3, -0.30, 0, 0], [0.5, -0.32, 0, 0], [0.75, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.3, -0.34, 0, 0], [0.5, -0.36, 0, 0], [0.75, 0, 0, 0]]}),
		# one hand far ahead of him, claws open, the other with the blade swept out behind
		"dash": Keys.table({
			M.WT: [[0, 0.2, 0.5, 0], [0.04, 1, 1, 0], [0.30, 1, 1, 0], [0.55, 0, 0, 0]],
			M.HR: [[0, 0.44, -0.50, 0.40], [0.06, 0.58, -0.16, 0.56], [0.22, 0.60, -0.12, 0.54], [0.55, 0.44, -0.50, 0.40]],
			M.RR: [[0, -1.7, 0, -0.3], [0.06, -1.9, 0.3, -0.9], [0.22, -1.9, 0.3, -1.0], [0.55, -1.7, 0, -0.3]],
			M.HL: [[0, -0.36, -0.40, -0.10], [0.05, -0.12, 0.06, -0.66], [0.17, -0.16, 0.02, -0.64], [0.32, -0.54, -0.26, -0.06], [0.55, -0.42, -0.50, 0.40]],
			M.TW: [[0, 0, 0, 0], [0.05, -0.24, 0.42, 0.05], [0.18, -0.24, 0.46, 0.05], [0.34, 0.06, -0.10, 0], [0.55, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.05, 0, -0.22, 0], [0.34, 0, 0, 0]]}),
		# into something: shoulder and hands against it, and thrown back upright
		"bump": Keys.table({
			M.WT: [[0, 1, 1, 0], [0.22, 1, 1, 0], [0.5, 0, 0, 0]],
			M.HR: [[0, 0.40, -0.20, -0.30], [0.06, 0.34, -0.02, -0.30], [0.13, 0.42, -0.06, -0.16], [0.28, 0.56, -0.34, 0.16], [0.5, 0.36, -0.54, -0.08]],
			M.RR: [[0, 0.3, -0.7, -0.6], [0.06, 0.46, -0.97, -0.61], [0.28, 0.2, -0.3, -0.9], [0.5, 0.26, 0, -0.43]],
			M.HL: [[0, -0.30, -0.12, -0.46], [0.06, -0.22, 0.04, -0.36], [0.13, -0.26, 0.02, -0.24], [0.28, -0.56, -0.28, 0.10], [0.5, -0.36, -0.54, -0.08]],
			M.TW: [[0, -0.30, 0, 0], [0.06, -0.10, 0.16, 0], [0.15, 0.34, 0.10, 0], [0.30, 0.16, 0, 0], [0.5, 0, 0, 0]],
			M.HD: [[0, 0.1, 0, 0], [0.08, -0.34, 0, 0], [0.18, 0.30, 0, 0], [0.5, 0, 0, 0]],
			M.HIP: [[0, 0, -0.10, -0.08], [0.06, 0, -0.10, -0.02], [0.16, 0, -0.07, 0.16], [0.32, 0, -0.04, 0.05], [0.5, 0, 0, 0]]}),
		# gathers himself, every vein alight, and bursts out of it
		"burst": Keys.table({
			M.WT: [[0, 0.3, 0.3, 0], [0.08, 1, 1, 0], [0.24, 1, 1, 0], [0.6, 0, 0, 0]],
			M.HR: [[0, 0.36, -0.52, -0.08], [0.13, 0.22, -0.16, -0.28], [0.20, 0.24, -0.14, -0.26], [0.32, 0.60, -0.36, 0.42], [0.6, 0.44, -0.50, 0.52]],
			M.RR: [[0, 0.26, 0, -0.43], [0.13, 0.5, -1.0, -0.4], [0.32, -1.2, 0, -0.3], [0.6, -1.7, 0, -0.3]],
			M.HL: [[0, -0.36, -0.52, -0.08], [0.13, -0.14, -0.20, -0.32], [0.20, -0.16, -0.18, -0.30], [0.32, -0.60, -0.36, 0.42], [0.6, -0.42, -0.50, 0.52]],
			M.TW: [[0, 0, 0, 0], [0.14, -0.42, 0, 0], [0.32, 0.24, 0, 0], [0.6, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.14, -0.30, 0, 0], [0.32, 0.30, 0, 0], [0.6, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.14, 0, -0.14, 0.02], [0.32, 0, 0.02, -0.04], [0.6, 0, 0, 0]]}),
		# lifts the blade, rolls his wrist to look along it
		"idle": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.35, 1, 0, 0], [1.8, 1, 0, 0], [2.4, 0, 0, 0]],
			M.HR: [[0, 0.33, -0.56, -0.08], [0.45, 0.34, -0.24, -0.34], [1.7, 0.34, -0.24, -0.34], [2.4, 0.33, -0.56, -0.08]],
			M.RR: [[0, 0.26, 0, -0.43], [0.5, 0.5, -0.9, -0.6], [1.0, 0.1, -0.3, -1.0], [1.5, 0.5, -0.8, -0.6], [2.4, 0.26, 0, -0.43]],
			M.HD: [[0, 0, 0, 0], [0.5, -0.20, -0.36, 0.16], [1.6, -0.18, -0.34, 0.14], [2.2, 0, 0, 0]]}),
	}
	_own_moves = {
		"throw": Keys.table({
			M.HR: [[0, 0, 0, 0], [0.08, 0.08, 0.20, 0.14], [0.13, 0.02, 0.20, -0.14], [0.19, -0.34, 0.10, -0.22], [0.29, -0.52, -0.10, -0.04], [0.48, -0.22, -0.20, 0.06], [0.7, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.08, 0.2, -0.7, 0.2], [0.19, 0, 0.8, -0.1], [0.33, -0.1, 1.1, -0.2], [0.7, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.10, 0.04, -0.04, -0.02], [0.26, -0.08, -0.12, 0.10], [0.7, 0, 0, 0]]}),
		"catch": Keys.table({
			M.HR: [[0, 0, 0.05, -0.08], [0.07, -0.03, -0.04, 0.05], [0.2, 0, 0.02, -0.01], [0.45, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.08, 0.14, -0.08, 0], [0.3, 0, 0, 0]]}),
		# thrown forward: the claws snatch at the air ahead, the blade is swept back; then both come up as he brakes
		"dash": Keys.table({
			M.HL: [[0, 0, 0, 0], [0.05, 0.13, 0.20, -0.16], [0.12, 0.05, 0.10, -0.02], [0.22, -0.10, -0.02, 0.16], [0.32, 0.05, 0.10, -0.10], [0.55, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.05, 0.55, 0.25, 0.2], [0.22, -0.5, 0, 0.35], [0.33, 0.35, 0.1, 0], [0.55, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.05, 0.04, -0.04, 0.12], [0.20, 0.10, -0.03, 0.20], [0.32, -0.05, 0.05, -0.08], [0.55, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.06, -0.25, -0.35, -0.30], [0.20, -0.35, -0.50, -0.45], [0.33, 0.20, 0.12, 0.10], [0.55, 0, 0, 0]]}),
		# into something: both hands up against it, and it gives them back
		"bump": Keys.table({
			M.HL: [[0, 0.04, 0.10, -0.06], [0.05, 0.17, 0.25, -0.13], [0.11, 0.15, 0.23, 0.10], [0.24, 0.02, -0.05, 0.10], [0.5, 0, 0, 0]],
			M.RL: [[0, 0.4, 0, 0], [0.05, 1.05, 0.15, 0.1], [0.12, 1.15, 0.2, 0.15], [0.26, 0.1, 0, 0], [0.5, 0, 0, 0]],
			M.HR: [[0, 0, 0.02, 0], [0.05, -0.14, 0.13, -0.05], [0.11, -0.12, 0.11, 0.14], [0.24, 0.03, -0.07, 0.10], [0.5, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.05, 0.10, 0.45, 0.35], [0.12, 0.22, 0.55, 0.45], [0.26, -0.10, -0.08, -0.05], [0.5, 0, 0, 0]]}),
		# it takes hold of him: both arms come up before his eyes, tighten, and are flung down and back
		"burst": Keys.table({
			M.HL: [[0, 0, 0, 0], [0.11, 0.16, 0.19, -0.02], [0.20, 0.17, 0.21, 0.02], [0.30, -0.10, -0.08, 0.14], [0.6, 0, 0, 0]],
			M.RL: [[0, 0, 0, 0], [0.11, 0.75, 0.5, 0.35], [0.20, 0.9, 0.6, 0.4], [0.30, -0.3, 0, 0], [0.6, 0, 0, 0]],
			M.HR: [[0, 0, 0, 0], [0.11, -0.06, 0.09, 0.06], [0.20, -0.07, 0.10, 0.08], [0.30, 0.08, -0.07, 0.16], [0.6, 0, 0, 0]],
			M.RR: [[0, 0, 0, 0], [0.11, 0.22, 0.25, 0.18], [0.20, 0.26, 0.30, 0.22], [0.30, -0.25, -0.15, -0.2], [0.6, 0, 0, 0]]}),
		Kit.ULTIMATE: Keys.table({
			M.HR: [[0, 0, 0, 0], [0.22, -0.20, 0.08, 0.08], [0.5, -0.22, 0.10, 0.08], [0.75, 0, 0, 0]],
			M.HL: [[0, 0, 0, 0], [0.22, 0.20, 0.12, 0.06], [0.5, 0.22, 0.14, 0.06], [0.75, 0, 0, 0]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	Figure.rim_thing("reva", held, rim, _own)


## `look`: 0 as he is, 1 faint (unseen, to his own crew and himself), 2 the shimmer an enemy sees. Faint and
## shimmer go over everything, so that neither veins nor mask glow through.
func show_as(look: int, clock: float) -> void:
	if not _faint:
		return
	if look == 2: # it swims, so that it can be caught sight of but not followed far
		_faint.set_shader_parameter("edge", 0.3 + 0.25 * absf(sin(clock * 7.0)))
	if look == _look:
		return
	_look = look
	_faint.set_shader_parameter("body", 0.02 if look == 2 else 0.1)
	_faint.set_shader_parameter("ripple", 1.0 if look == 2 else 0.0)
	if look == 1:
		_faint.set_shader_parameter("edge", 0.45)
	if not _own:
		figure.get_node("Under").visible = look == 0 # the soft shadow at his feet would give him away
	for mesh in _meshes:
		mesh.material_override = null if look == 0 else _faint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if look == 0 and not _own else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The blade has left the hand. If nobody saw the wind-up, the throw starts from there.
func threw() -> void:
	if _throw > 0.25:
		_throw = RELEASE


## The dash has met something.
func bump() -> void:
	_bump_t = 0.0
	if _dash_t > 0.4: # too close for the dash itself to have been seen
		_dash_t = 0.1
	if not _own:
		figure.mover.shove(Vector3(0, -1.2, 1.6), 0.3)


## Seconds since the last dash and the last Rush began, for whoever moves the camera.
func since() -> Vector2:
	return Vector2(_dash_t, _burst_t)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	var winding := slot == Kit.WEAPON and phase == W
	if winding and not _winding:
		_throw = 0.0
	_winding = winding
	_throw += dt
	_catch += dt
	_dash_t = 0.0 if dashing and not _was_dashing else _dash_t + dt
	_burst_t = 0.0 if rushing and not _was_rushing else _burst_t + dt
	_bump_t += dt
	_was_dashing = dashing
	_was_rushing = rushing
	# the veins light up as Rush takes hold of him, and beat while it lasts
	var lit := 1.0
	if rushing:
		lit = lerpf(VEINS, VEINS_ON + 0.35 * sin(_burst_t * TAU * 2.4), clampf((_burst_t - 0.25) * 3.0, 0.0, 1.0))
	elif _dash_t < 0.3:
		lit = 1.7
	var glow := move_toward(_glow, lit, dt * (22.0 if lit > _glow else 5.0))
	if glow != _glow:
		_glow = glow
		figure.set_glow(glow)
	if _had and not out and _is_alive():
		_catch = 0.0
		if _own:
			figure.hands.kick(Vector3(0.3, -0.35, 0.9), Vector3(1.4, -1.0, 0.6))
		else:
			figure.mover.shove(Vector3(0.6, -2.2, 0), 0.25)
	_had = out
	held.visible = not out
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	_dash = move_toward(_dash, 1.0 if dashing else 0.0, dt * 12.0)
	_rush = move_toward(_rush, 1.0 if rushing else 0.0, dt * 6.0)
	_waiting = move_toward(_waiting, 1.0 if out else 0.0, dt * 8.0)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	if _own:
		_draw_own(c, into, dt)
	else:
		_seen(c, into, dt)


func _draw_own(c: PackedVector3Array, into: float, dt: float) -> void:
	if _throw < THROWN:
		_play(c, _own_moves.throw, _throw)
	elif _catch < CAUGHT:
		_play(c, _own_moves.catch, _catch)
	if into >= 0.0 and _own_moves.has(_clip):
		_play(c, _own_moves[_clip], into)
	if _burst_t < BURST:
		_play(c, _own_moves.burst, _burst_t)
	if _bump_t < BUMP:
		_play(c, _own_moves.bump, _bump_t)
	elif _dash_t < DASH:
		_play(c, _own_moves.dash, _dash_t)
	# on Rush the arms pump, one after the other
	var swing := sin(figure.hands.clock * TAU) * _rush * figure.hands.going
	c[M.HR] += Vector3(0.0, 0.020, -0.055) * swing
	c[M.HL] += Vector3(0.0, -0.045, 0.110) * swing
	c[M.RL].x -= 0.35 * swing
	_ask_empty()
	# waiting for it, the open hand goes a little to meet it
	c[M.HR] += REST + Vector3(-0.05, 0.05, -0.06) * _waiting + Vector3(0.01, -0.03, 0.05) * _rush + Vector3(0.0, -0.02, 0.05) * _dash
	c[M.HL] += LEFT + Vector3(-0.01, -0.03, 0.05) * _rush + Vector3(0.0, -0.02, 0.05) * _dash
	c[M.RL] += Vector3(-0.25, 0, 0)
	var holds := not out or _throw < RELEASE
	figure.hands.firm[0] = 1.0 if holds else 0.0
	var claws := 0.45 # the other hand hangs half open, claws out
	if _bump_t < 0.2:
		claws = 0.0
	elif _dash_t < 0.10:
		claws = 0.05
	elif _burst_t < 0.24:
		claws = 1.0
	c[M.FI] = Vector3(1.0 if holds else 0.12, claws, 0)
	figure.hands.step(player, dt)


## Asked to throw while the blade is away, the hand at least closes on nothing.
func _ask_empty() -> void:
	var kit: Object = player.kit
	if not "refused_tick" in kit or kit.refused_slot != Kit.WEAPON or kit.refused_tick <= _empty_at:
		return
	if kit.refused_tick > _empty_at + 12: # held down it does so once
		figure.hands.kick(Vector3(-0.25, 0.35, -0.55), Vector3(0.5, 0.6, 0))
	_empty_at = kit.refused_tick


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var holds := not out or _throw < RELEASE
	var busy := _throw < THROWN or into >= 0.0 or _bump_t < BUMP or _burst_t < BURST or _dash_t < DASH
	if _throw < THROWN:
		_play(c, _seen_moves.throw, _throw)
	elif _bump_t < BUMP:
		_play(c, _seen_moves.bump, _bump_t)
	elif _dash_t < DASH:
		_play(c, _seen_moves.dash, _dash_t)
	elif _burst_t < BURST:
		_play(c, _seen_moves.burst, _burst_t)
	elif _catch < CAUGHT:
		_play(c, _seen_moves.catch, _catch)
	elif into >= 0.0 and _seen_moves.has(_clip):
		_play(c, _seen_moves[_clip], into)
	elif _waiting > 0.0: # the empty hand held out and a little forward for it
		_hand(c, 0, Vector3(0.44, -0.24, -0.38), _waiting)
		c[M.RR] = RAISED * _waiting
	else:
		var idle := _fidget(dt, _calm(), 2.4)
		if idle >= 0.0:
			_play(c, _seen_moves.idle, idle)
	# at a run his arms trail, on Rush all the way out behind him, and the blade with them
	var trail := maxf(0.0 if busy else m.gait.going * 0.8, maxf(_rush, _dash))
	if _bump_t < BUMP or _burst_t < BURST or _dash_t < DASH:
		trail *= smoothstep(0.25, 0.5, minf(minf(_bump_t, _burst_t), _dash_t))
	_hand(c, 0, Vector3(0.44, -0.50, 0.52), trail)
	_hand(c, 1, Vector3(-0.42, -0.50, 0.52), trail)
	if not busy:
		c[M.RR] = c[M.RR].lerp(Vector3(-1.7, 0, -0.3), trail)
		c[M.RL] = c[M.RL].lerp(Vector3(-1.4, 0, 0.3), trail)
	for i in 2:
		m.elbows[i] = BENT[i].lerp(BACK[i], trail)
	c[M.TW] += Vector3(-0.22, 0, 0) * _rush + Vector3(-0.60, 0, 0) * _dash
	c[M.HIP] += Vector3(0, -0.05, -0.04) * _rush + Vector3(0, -0.20, -0.14) * _dash
	if _bump_t >= BUMP and _dash_t < DASH and not dashing: # digs in and comes up over his feet
		var brake := sin(clampf((_dash_t - 0.22) / 0.33, 0.0, 1.0) * PI)
		c[M.TW].x += 0.30 * brake
		c[M.HIP] += Vector3(0, -0.09, 0.07) * brake
	c[M.HD] += Vector3(0.12, 0, 0) * _rush + Vector3(0.26, 0, 0) * _dash # the eyes stay up
	c[M.FI] = Vector3(1.0 if holds else 0.0, 0.4, 0)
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


## Light as he is, he does not so much fall as fold and roll over on his side.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.14, 0.02, -0.06, 0.04], [0.42, 0.16, -0.48, 0.10], [0.60, 0.30, -0.72, 0.14], [0.72, 0.31, -0.68, 0.14], [0.9, 0.33, -0.75, 0.14]],
		"hips": [[0, 0, 0, 0], [0.14, 4, 8, -6], [0.42, -6, 16, -46], [0.60, -4, 18, -82], [0.72, -4, 18, -76], [0.92, -4, 18, -84]],
		"spine": [[0, -4, 0, 0], [0.14, -14, 8, -4], [0.5, -16, 6, -8], [0.62, -6, 4, 4], [0.92, -8, 4, 2]],
		"chest": [[0, 0, 0, 0], [0.14, -16, 14, 0], [0.5, -10, 8, -6], [0.62, 4, 6, 6], [0.95, 0, 6, 4]],
		"neck": [[0, 0, 0, 0], [0.14, 18, 0, 0], [0.5, 4, 0, 16], [0.7, -10, 0, -14], [1.0, -6, 0, -10]],
		"head": [[0, 0, 0, 0], [0.14, 22, 0, 0], [0.5, 6, 0, 22], [0.7, -14, 0, -18], [1.1, -8, 6, -12]],
		"thighR": [[0, 0, 0, 0], [0.14, 16, 0, 0], [0.5, 46, 0, 6], [0.95, 40, 0, 4]],
		"shinR": [[0, 0, 0, 0], [0.14, -34, 0, 0], [0.5, -74, 0, 0], [0.95, -58, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.14, 22, 0, 0], [0.5, 22, 0, -10], [0.95, 12, 0, -6]],
		"shinL": [[0, 0, 0, 0], [0.14, -46, 0, 0], [0.5, -40, 0, 0], [0.95, -20, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.5, -30, 0, 0], [0.95, -34, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.5, -30, 0, 0], [0.95, -34, 0, 0]],
		"upperarmR": [[0, 10, 0, 20], [0.14, 36, 0, 44], [0.42, 56, 0, 40], [0.62, 78, 0, 30], [0.95, 82, 0, 34]],
		"forearmR": [[0, 16, 0, 0], [0.14, 50, 0, 0], [0.5, 34, 0, 0], [0.7, 50, 0, 0], [0.95, 40, 0, 0]],
		"upperarmL": [[0, 10, 0, -20], [0.14, 30, 0, -40], [0.42, 40, 0, -30], [0.62, 20, 0, -16], [0.95, 22, 0, -20]],
		"forearmL": [[0, 16, 0, 0], [0.14, 40, 0, 0], [0.5, 58, 0, 0], [0.95, 46, 0, 0]],
	})
	return _fall
