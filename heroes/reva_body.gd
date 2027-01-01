extends "res://motion/actor.gd"
## Reva's body: the modelled figure for others, both arms in his own view, and the boomerang in his right hand.
## heroes/reva_look.gd owns it, tells it what the blade and the abilities do, and draws the blade in the air.
## How he moves: MOTION.md. Both arms in his own view are a matter of their own: heroes/reva_own.gd.

const Own := preload("res://heroes/reva_own.gd")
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
# how it lies in his own fist: where the handle's middle is, in metres along the fingers and into the palm; how far the
# handle leans to the fingertips; and how far it is rolled in the grip, off the line of the knuckles to the back of the
# hand, in degrees: so that both its arms show and it never looks like a hooked blade
const HELD_AT := Vector2(0.073, 0.040)
const HELD_LEAN := 6.0
const HELD_ROLL := 100.0
const OWN_SIZE := 0.66 # in his own view only: the whole metre of it would fill half the screen
const GRIP_AT := Vector3(-0.3528, 0, 0.184) # in the blade's model, with the way its grip and its far arm run
const GRIP_WAY := Vector3(0.7417, 0, -0.6707)
const BEND_WAY := Vector3(0.6707, 0, 0.7417)
# how the right hand is turned with the blade raised, as the model's "ready" clip has it
const RAISED := Vector3(0.46, -0.97, -0.61)
const WAITS := Vector3(0.44, -0.24, -0.38) # where the empty hand waits for it, from the base of the neck,
const MEETS := Vector3(0.42, -0.02, -0.46) # and where it takes it,
const TAKES := Vector3(0.30, -0.70, -0.60) # turned like this
const TRAILS := Vector3(0.44, -0.50, 0.52) # and where a hand is at a run
# elbows while the arms are doing something, and while they stream out behind him
const BENT: Array[Vector3] = [Vector3(1.0, -0.35, 0.45), Vector3(-1.0, -0.35, 0.45)]
const BACK: Array[Vector3] = [Vector3(0.5, 0.1, 1.0), Vector3(-0.5, 0.1, 1.0)]
# the fist round the grip: fingers, their tips and the thumb, in degrees, as work/models/build/rig.py has it
const CURL := Vector3(62, 66, 26)

static var _seen_moves := {}
static var _fall := {}

var held: Node3D ## The blade in the hand.
var out := false ## It is in the air: the hand is open and waits for it.
var dashing := false
var rushing := false

var own: Own ## What does his own hands, in his own view.
var home := 9.0 ## Seconds until the blade is back in his hand.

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
var _asked := false
var _waiting := 0.0
var _look := 0 # which paint is on: 0 solid, 1 faint, 2 shimmer
var _faint: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	_make("reva")
	held = Figure.thing("reva", MODEL, Desiri.FRIEND, _own, player)
	if _own: # first: what hangs on a bone hangs on the arms that move it
		own = Own.new(self, figure, player)
	figure.mark("handR").add_child(held)
	var hand := figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("handR"))
	if _own:
		held.transform = hand.affine_inverse() * fist(own.arms.rig)
	else:
		held.transform = hand.affine_inverse() * in_hand()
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


## Where it lies in his own right fist, in the model as it stands, small as he sees it.
static func fist(rig: RefCounted, held_at := HELD_AT, lean := HELD_LEAN, roll := HELD_ROLL) -> Transform3D:
	var along: Vector3 = rig.palm(0).x
	var across: Vector3 = rig.home[rig.id["fingersR4a"]] - rig.home[rig.id["fingersR1a"]] # as the knuckles really stand
	across = (across - along * across.dot(along)).normalized()
	var palm := Basis(along, along.cross(across), across) # along the fingers, into the palm, to the little finger
	var grip := (palm.x * sin(deg_to_rad(lean)) - palm.z * cos(deg_to_rad(lean))).normalized()
	var far := palm.x * cos(deg_to_rad(roll)) - palm.y * sin(deg_to_rad(roll))
	far = (far - grip * far.dot(grip)).normalized()
	var turn := Basis(grip, far, grip.cross(far)) * Basis(GRIP_WAY, BEND_WAY, GRIP_WAY.cross(BEND_WAY)).inverse()
	var at: Vector3 = rig.home[rig.id["handR"]] + palm.x * held_at.x + palm.y * held_at.y
	return Transform3D(turn.scaled(Vector3.ONE * OWN_SIZE), at - turn * GRIP_AT * OWN_SIZE)


## His own hands carry on from where they are, whatever comes next: nothing has to be eased over.
func _ease(seconds: float) -> void:
	if not _own:
		super(seconds)


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# sidearm from beside the head, the whole body behind it, and twisting on after it has gone
		"throw": Keys.table({
			M.WT: [[0, 0.1, 0, 0], [0.05, 0.8, 0.6, 0], [0.09, 1, 0.85, 0], [0.45, 1, 0.8, 0], [0.7, 0, 0, 0]],
			M.HR: [[0, 0.38, -0.46, 0.0], [0.035, 0.48, -0.18, 0.16], [0.08, 0.48, 0.18, 0.20], [0.12, 0.56, 0.18, -0.20], [0.18, 0.20, 0.08, -0.66], [0.27, -0.36, -0.14, -0.48], [0.42, -0.34, -0.42, -0.26], [0.7, 0.34, -0.56, -0.08]],
			M.RR: [[0, 0.46, -0.97, -0.61], [0.07, 0.8, -1.0, -0.6], [0.12, 0.2, -0.6, -1.3], [0.18, 0, -0.1, -1.4], [0.27, 0, 0.8, -1.0], [0.45, 0.1, 0.6, -0.6], [0.7, 0.26, 0, -0.43]],
			M.HL: [[0, -0.32, -0.46, -0.20], [0.09, -0.24, -0.08, -0.56], [0.22, -0.48, -0.30, 0.06], [0.45, -0.42, -0.44, 0.08], [0.7, -0.34, -0.56, -0.08]],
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
			M.WT: [[0, 0, 0, 0], [0.09, 1, 1, 0], [0.30, 1, 1, 0], [0.55, 0, 0, 0]],
			M.HR: [[0, 0.44, -0.50, 0.40], [0.06, 0.58, -0.16, 0.56], [0.22, 0.60, -0.12, 0.54], [0.55, 0.44, -0.50, 0.40]],
			M.RR: [[0, -1.7, 0, -0.3], [0.06, -1.9, 0.3, -0.9], [0.22, -1.9, 0.3, -1.0], [0.55, -1.7, 0, -0.3]],
			M.HL: [[0, -0.46, -0.40, 0.06], [0.05, -0.38, -0.20, -0.40], [0.10, -0.14, 0.04, -0.65], [0.19, -0.16, 0.02, -0.64], [0.32, -0.54, -0.26, -0.06], [0.55, -0.42, -0.50, 0.40]],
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
		if _own:
			own.start("throw", RELEASE, 0.05)


## The dash has met something.
func bump() -> void:
	_bump_t = 0.0
	if _own:
		own.start("bump", 0.0, 0.05)
	if _dash_t > 0.4: # too close for the dash itself to have been seen
		_dash_t = 0.1
	if not _own:
		_ease(0.05)
		figure.mover.shove(Vector3(0, -1.2, 1.6), 0.3)


## Seconds since the last dash and the last Rush began, for whoever moves the camera.
func since() -> Vector2:
	return Vector2(_dash_t, _burst_t)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	var winding := slot == Kit.WEAPON and phase == W
	if winding and not _winding:
		_throw = 0.0
		if _own:
			own.threw()
	_winding = winding
	_throw += dt
	_catch += dt
	_dash_t = 0.0 if dashing and not _was_dashing else _dash_t + dt
	_burst_t = 0.0 if rushing and not _was_rushing else _burst_t + dt
	_bump_t += dt
	if _own:
		if _dash_t == 0.0:
			own.dashed()
		if _burst_t == 0.0:
			own.start("burst", 0.0, 0.08)
	elif _dash_t == 0.0 or _burst_t == 0.0:
		_ease(0.07)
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
			own.caught()
		else:
			_ease(0.05)
			figure.mover.shove(Vector3(0.6, -2.2, 0), 0.25)
	_had = out
	held.visible = not out
	if not _live(dt, _falls()):
		if _own:
			own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))
		return
	_dash = move_toward(_dash, 1.0 if dashing else 0.0, dt * 12.0)
	_rush = move_toward(_rush, 1.0 if rushing else 0.0, dt * 6.0)
	_waiting = move_toward(_waiting, 1.0 if out else 0.0, dt * 8.0)
	if _own:
		_show_own(into, dt)
		return
	var c := figure.mover.c
	c.fill(Vector3.ZERO)
	_seen(c, into, dt)


func _show_own(into: float, dt: float) -> void:
	var folding := into >= 0.0 and _clip == Kit.ULTIMATE
	if folding and not _asked:
		own.start("unseen", into, 0.12)
	elif not folding and _asked and own.since.unseen < 0.45: # cut off
		own.stop("unseen")
	_asked = folding
	var kit: Object = player.kit
	if "refused_tick" in kit and kit.refused_slot == Kit.WEAPON and kit.refused_tick > _empty_at:
		if kit.refused_tick > _empty_at + 12: # held down it does so once
			own.grasped()
		_empty_at = kit.refused_tick
	own.out = out
	own.home = home
	own.rushing = rushing
	own.hidden = _look != 0
	own.show(dt)


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var holds := not out or _throw < RELEASE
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
	elif _waiting <= 0.0:
		var idle := _fidget(dt, _calm(), 2.4)
		if idle >= 0.0:
			_play(c, _seen_moves.idle, idle)
	# under what a move has them do: the empty hand is held out for the blade and goes to meet it, and at a run his arms
	# trail, on Rush all the way out behind him, and the blade with them. A move that ends leaves them there
	var meets := smoothstep(0.28, 0.02, home) if out else 0.0
	var waits := WAITS.lerp(MEETS, meets)
	var dash := smoothstep(0.0, 1.0, _dash)
	var rush := smoothstep(0.0, 1.0, _rush)
	var trail := maxf(m.gait.going * 0.8, maxf(rush, dash))
	for i in 2:
		var for_it := _waiting if i == 0 else 0.0
		var back := trail * (1.0 - 0.65 * for_it)
		var w := clampf(c[M.WT][i], 0.0, 1.0)
		var share := maxf(for_it, back)
		if share > 0.0:
			var behind := TRAILS * Vector3(1.0 - 1.95 * i, 1, 1)
			c[M.HR + i] = (waits.lerp(behind, back) if for_it > 0.0 else behind).lerp(c[M.HR + i], w)
			c[M.WT][i] = maxf(w, share)
		var turn := (RAISED.lerp(TAKES, meets) * for_it).lerp(Vector3(-1.7, 0, -0.3) if i == 0 else Vector3(-1.4, 0, 0.3), back)
		c[M.RR + i] = turn.lerp(c[M.RR + i], w)
		m.elbows[i] = BENT[i].lerp(BACK[i], back * (1.0 - w))
	c[M.TW] += Vector3(-0.22, 0, 0) * rush + Vector3(-0.60, 0, 0) * dash
	c[M.HIP] += Vector3(0, -0.05, -0.04) * rush + Vector3(0, -0.20, -0.14) * dash
	if _bump_t >= BUMP and _dash_t < DASH and not dashing: # digs in and comes up over his feet
		var brake := sin(clampf((_dash_t - 0.22) / 0.33, 0.0, 1.0) * PI)
		c[M.TW].x += 0.30 * brake
		c[M.HIP] += Vector3(0, -0.09, 0.07) * brake
	c[M.HD] += Vector3(0.12, 0, 0) * rush + Vector3(0.26, 0, 0) * dash # the eyes stay up
	c[M.FI] = Vector3(1.0 if holds else 0.0, 0.4, 0)
	m.step(player.head.rotation.x, dt)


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
