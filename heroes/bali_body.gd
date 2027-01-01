extends "res://motion/actor.gd"
## Bali's body as everybody else sees it, and as he sees himself from behind his shoulder: the modelled figure and the
## spear in its hands. heroes/bali_look.gd owns it and hands it `seen` (abilities/bali_state.gd); without that he only
## stands, for menus. The poses are heroes/bali_moves.gd, how he moves: MOTION.md and kits/BALI-MOVES.md.
##
## Everything is said of the spear: where the right hand has it, how far from the butt, which way it points. Then
## motion/haft.gd lays the hands on it. Where it stands in the ground, the ground says where it is and the hands follow.

const M := Mover
const Rig := preload("res://motion/rig.gd")
const Haft := preload("res://motion/haft.gd")
const Gait := preload("res://motion/gait.gd")
const Moves := preload("res://heroes/bali_moves.gd")
const Grip := preload("res://heroes/bali_grip.gd")
const Elbows := preload("res://heroes/bali_elbows.gd")
const State := preload("res://abilities/bali_state.gd")
const SPEAR := "res://art/bali_spear.glb"

const LONG := State.LONG
const ZERO := 0.85 # metres from the butt to the origin of the model of it
const GUARD := 1.7 # seconds both hands stay on the spear at a run after he has done something
const CALM := 7.0 # and without anything to do until he sets it down beside him
const DEEP := 0.355 # metres the blade goes into the ground
const HIP := Vector3(0.094, -0.05, 0) # his right hip joint, from the middle of his hips
const TIP_IN := 0.35 # seconds stuck until it is out
const SLANTS := [-0.20, 0.632] # how a shaft may lie across his palm, radians: as far as his fingers still close round it
const ROUNDS := 13.0 # radians a second an elbow goes round the arm at most
const TURNS := 34.0 # radians a second a hand turns at most, on the shaft or off it
const STARTS := 0.080 * 3600.0 # metres a second squared an elbow starts or stops with at most, more in a blow
const ROOM := 0.30 # metres the rear hand keeps from its own shoulder
const JERKED := 0.30 # of "cord": as far as he is when a spear he goes for himself is in his hand
const OUTS := {"thrust": 0.56, "high": 0.58, "leap_hit": 0.36, "leap_land": 0.32, "stuck": 0.78, "freed": 0.52, "throw": 0.90, "right": 0.60, "left": 0.60, "kick": 0.50, "jumpkick_ends": 0.40, "grip": 0.42, "cord": 0.70}

static var _spears := {} # own or not -> the mesh that can bend
static var _fall := {}

var seen: State.Watch ## what he does, or null: he stands
var spear: Node3D ## the one in his hands
var move := "" ## the one that plays
var at := 0.0 ## seconds into it

var _haft: Haft
var _pose: PackedVector3Array # as it is drawn
var _off := PackedVector3Array() # what is left of the pose before, and how fast it goes
var _off_v := PackedVector3Array()
var _off_rate := 20.0
var _finger_names := []
var _hinges := [] ## of each finger: what it bends about, and to the side
var _kept_off := Vector3.ZERO
var _slid := 0.0
var _askew := [Vector3.ZERO, Vector3.ZERO] # which way each hand would have to slide for a better wrist: as long as degrees are too many
var _spares := [0.0, 0.0] # and how far it did
var _reaches := [0.0, 0.0] # how far each hand slid along the shaft because its arm is no longer
var _slid_way := 0.0
var _speed_of := PackedVector3Array()
var _dt := 0.016
var _raised := false # the throw began with his hands up there yet
var _odd := true # every second thrust is a little lower
var _guard := 0.0 # how much both hands are on it
var _busy := 9.0 # seconds since he did something
var _set_down := 0.0
var _fast_run := 0.0
var _was_phase := 0
var _was_since := 0.0
var _was_empty := false
var _wants_round := false
var _round := false # the right hand has it the other way round
var _grasp := 1.0 # how much the right hand is on it, apart from what the pose says: it lets go to turn round
var _on := [0.0, 0.0]
var _holds := [1.0, 0.0]
var _finger := {} # name -> [[bone, turn], ...] of each hand
var _spot := Transform3D() # the spear in the figure's axes: y to the point, its butt at the origin
var _flies := 0.0 # how much his feet are said by the move alone, and no longer by where he walks
var _soles := [Vector3.ZERO, Vector3.ZERO] # what a move adds to where the feet stand
var _steps := [0.0, 0.0]
var _shown := [Vector3.INF, Vector3.INF] # where each foot was, and how far it went in that picture
var _pace := [Vector3.ZERO, Vector3.ZERO]
var _flew := false
var _nears := 0.0 # how much his legs reach for the ground
var _walked := 0 # whether he walked and stood on the ground
var _kinks := [Vector3.ZERO, Vector3.ZERO]
var _straight := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _rolled := [0.0, 0.0] # how each hand stands on its forearm: rolled with it,
var _over := [Vector3.ZERO, Vector3.ZERO] # bent over,
var _turns := [0.0, 0.0] # and how far it still has to turn
var _aside := Vector3.ZERO # how far the spear is held off him, where the poses would have it go through
var _poles := [Vector3.ZERO, Vector3.ZERO] # which way the elbows were
var _swings := [0.0, 0.0] # how far round the arm the elbow went from there, radians
var _probe := [0, 2]
var _goes_to := [INF, INF] # where it is on its way to, because it is better there
var _hand_was := [Quaternion.IDENTITY, Quaternion.IDENTITY] # as it was drawn
var _elbow_was := [Vector3.INF, Vector3.INF]
var _wrist_was := [Vector3.INF, Vector3.INF]
var _wrist_v := [Vector3.ZERO, Vector3.ZERO]
var _elbow_v := [Vector3.ZERO, Vector3.ZERO]
var _goals := [Vector3.INF, Vector3.INF] # where each wrist was told to be, and how fast that went
var _goals_v := [Vector3.ZERO, Vector3.ZERO]
var _anew := 0 # pictures in which that may have leapt
var _slips := [Vector3.ZERO, Vector3.ZERO] # and how far behind that it is
var _slips_v := [Vector3.ZERO, Vector3.ZERO]
var _was_held := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _grip := [Vector3.ZERO, Vector3.ZERO] # where the hands have it
var _most_down := 0.45
var _tilt := 0.0
var _turned := Basis.IDENTITY # how the arms go along with looking up and down
var _flat := Vector3.RIGHT # which way the blade lies
var _bent := Vector3.ZERO
var _butt_in := 0.0 # how much the butt stands where it was planted
var _butt_v := 0.0
var _butt_was := 0.0
var _butt_out := 0.0
var _stood := Vector3.ZERO # where that is seen from him; once it is off the ground it goes with him
var _point_in := 0.0
var _step_in := Vector3.ZERO
var _twisted := 0.0 # how far he has turned since the spear stands
var _faced := 0.0
const WIDE := 0.12 # metres his right foot stands further out where he lands steeply
var _behind := 0.0
var _plant := Vector3.INF # both in the world
var _mark := Vector3.INF
var _marked := Vector3.INF # seen from him: once the point is out it goes with him
var _out_way := Vector3.ZERO
var _stuck_way := Vector3.ZERO # how it stands in the ground
var _dive_way := Vector3.ZERO
var _lined := Vector3.ZERO # how far his hand is from where the pose has it, to come down along that line
var _deep := 0.0
var _stunned := 9.0 # and since something cut him off
const KNOCKED := 0.16 # seconds his upper hand is off the shaft when a stun tears him out of the vault
var _catches := false # and his left hand was off it
var _flung := false # he was about to throw
var _torn := false # it stood in the ground then, or was about to
var _hits := 9.0 # seconds since he came down out of a flight
var _from_world := Transform3D() # the spear he takes hold of, as it stood
var _from_world_k := 0.0
var _jerks := false # it is where two sound hands cannot take it: he jerks it out by the cord, into his hand
var _steep := 45.0
var _tremble := 0.0
var _airs := 0.0
var _topple := {}
var _let_go := Transform3D() # where it was as it left his hand
var _leap_up := 0.0 # radians the leap goes up


func _ready() -> void:
	_make("bali")
	Moves.learn()
	spear = Node3D.new()
	spear.name = "Spear"
	make_spear(spear, player, true)
	figure.add_child(spear)
	var m := figure.mover
	m.style = m.style.duplicate()
	m.gait.style = m.style
	_haft = Haft.new(m.rig)
	_haft.seat = [Vector2(0.089, 0.043), Vector2(0.089, 0.044)]
	for i in 2: # the hand as modelled hangs a little bent
		var fore: Vector3 = m.rig.home[m._hands[i]] - m.rig.home[(m._arms[i] as Array)[1]]
		_straight[i] = Quaternion((_haft._stands[i] as Basis).x.normalized(), fore.normalized())
	m.carry = _carry
	m.legs = _legs
	for b: String in ["coatFR", "coatFL"]:
		m.links.add(m.rig, b, Vector3(0, -0.45, -0.06), 1.6, 0.6, 2.2, 2.4, 0.7)
	for b: String in ["coatBR", "coatBL"]:
		m.links.add(m.rig, b, Vector3(0, -0.45, 0.08), 1.4, 0.6, 2.2, 2.2, 0.8)
	m.links.add(m.rig, "tail1", Vector3(0, -0.20, 0.10), 2.2, 0.5, 1.6, 2.6, 0.55)
	_learn_fingers()
	_pose = (Moves.stands.upright if not seen else Moves.stands.guard).duplicate()
	_off.resize(Moves.COUNT)
	_off_v.resize(Moves.COUNT)
	_speed_of.resize(Moves.COUNT)
	set_rim(Desiri.FRIEND)


func set_rim(rim: Color) -> void:
	super(rim)
	if spear:
		Figure.rim_thing("bali", spear, rim, false)


# ---- the spear

## The real spear, into `into`: its point at the origin and the shaft towards +z, as Basis.looking_at() lays it. With
## `upright` it stands the way the body holds it: the butt at the origin, the point along +y.
static func make_spear(into: Node3D, whose: Object, upright := false) -> Node3D:
	var thing: Node3D = Figure.thing("bali", SPEAR, Desiri.FRIEND, false, whose)
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("figure", 1.0)
		if upright:
			mi.mesh = _bends(mi.mesh)
	thing.transform = Transform3D(Basis.IDENTITY, Vector3(0, ZERO, 0)) if upright \
			else Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, LONG - ZERO))
	into.add_child(thing)
	return thing


## The same mesh with two shapes that bow it to either side: one metre at one metre from the butt, and with the square of it.
static func _bends(mesh: ArrayMesh) -> ArrayMesh:
	if _spears.has(mesh):
		return _spears[mesh]
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	out.add_blend_shape("x")
	out.add_blend_shape("z")
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var its: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var shapes := []
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var moved := PackedVector3Array()
			for v in its:
				moved.append(axis * pow(v.y + ZERO, 2.0))
			var shape := []
			shape.resize(3)
			shape[0] = moved
			var none := PackedVector3Array()
			none.resize(its.size())
			shape[1] = none
			if a[Mesh.ARRAY_TANGENT] != null:
				var flat := PackedFloat32Array()
				flat.resize(its.size() * 4)
				shape[2] = flat
			shapes.append(shape)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes)
		out.surface_set_material(s, mesh.surface_get_material(s))
	_spears[mesh] = out
	return out


## Bows the shaft by `by` (the figure's axes) between two places on it, where it stays as it is.
func _place_spear(by: Vector3, from: float, to: float) -> void:
	var b := _spot.basis
	var side := by - b.y * by.dot(b.y)
	var c := -side * 4.0 / pow(to - from, 2.0) # how much of the square
	spear.transform = Transform3D(Basis(b.x, b.y - c * (from + to), b.z), _spot.origin + c * from * to)
	for mi: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
		if mi.get_blend_shape_count() == 2:
			mi.set_blend_shape_value(0, c.dot(b.x))
			mi.set_blend_shape_value(1, c.dot(b.z))


static func _bow_at(s: float, from: float, to: float) -> float:
	return -4.0 * (s - from) * (s - to) / pow(to - from, 2.0)


## Everything below is in the world, as it is drawn in this frame.
func point() -> Vector3:
	return spear.global_transform * Vector3(0, LONG, 0) + spear.global_basis * _bow_shape(LONG)


func butt() -> Vector3:
	return spear.global_position


func _bow_shape(s: float) -> Vector3:
	for mi: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
		if mi.get_blend_shape_count() == 2:
			return Vector3(mi.get_blend_shape_value(0), 0, mi.get_blend_shape_value(1)) * s * s
	return Vector3.ZERO


## Where the cord comes out of the bracer: the back of his left forearm, near the wrist.
func bracer() -> Vector3:
	var rig: Rig = figure.mover.rig
	var fore: int = rig.id["forearmL"]
	var way: Vector3 = (rig.at[rig.id["handL"]] - rig.at[fore])
	var out: Vector3 = rig.bent[fore] * Vector3(-0.85, 0.35, 0.40).normalized()
	out = (out - way.normalized() * out.dot(way.normalized())).normalized()
	return figure.global_transform * (rig.at[fore] + way * 0.62 + out * 0.045)


## The knuckles.
func fist(right: bool) -> Vector3:
	var rig: Rig = figure.mover.rig
	var i := 0 if right else 1
	var hand: int = rig.id["hand" + "RL"[i]]
	return figure.global_transform * (rig.at[hand] + (rig.bent[hand] as Quaternion) * (_haft._stands[i] * Vector3(0.085, 0.012, 0.0)))


## The ball of the foot.
func foot(right: bool) -> Vector3:
	var rig: Rig = figure.mover.rig
	var f := figure.mover.gait.feet[0 if right else 1]
	return figure.global_transform * (rig.at[f.bone] - (rig.bent[f.bone] as Quaternion) * f.ankle)


## The spear as it was drawn when it left his hand: its point, and the way it looked.
func let_go() -> Transform3D:
	return _let_go


## Where the hand waits for it on the cord: the same of the spear that comes home.
func catches() -> Transform3D:
	return figure.global_transform * Transform3D(_spot.basis, _spot.origin + _spot.basis.y * LONG)


# ---- what he does

func show_act(_slot: int, _phase_now: int, _seconds: float, dt: float) -> void:
	_clock += dt
	if not _live(dt, _falls()):
		_drop(dt)
		return
	if dt <= 0.0:
		return
	_dt = dt
	_suffer(dt)
	_choose(dt)
	var want := _wanted(dt)
	_wants_round = want[Moves.S].z > 0.5
	_ease_off(want, dt)
	_body(dt)
	figure.mover.step(player.head.rotation.x * _looks(), dt)
	_show_spear()


func _begins(what: String, t: float, over: float) -> void:
	move = what
	at = t
	if _pose[Moves.TOES].z > 0.5 and not what in ["dive", "stuck", "freed", "leap_hit", "leap_land", "jumpkick_ends"]: # his feet are not down yet
		over = maxf(over, 0.12)
	_off_rate = 5.8 / maxf(over, 0.02)
	_airs = -1.0 # _ease_off() starts anew
	_anew = 3


## Which move plays and how far it is, from what is told.
func _choose(dt: float) -> void:
	at += dt * (figure_pace() if move in ["thrust", "high", "right", "left", "kick"] and _was_phase == R else 1.0)
	_busy += dt
	_hits += dt
	_stunned += dt
	if not seen:
		if move != "":
			_begins("", 0.0, 0.3)
		return
	var s := seen
	if s.landed:
		_hits = 0.0
	if s.cut:
		_stunned = 0.0
		_torn = move == "stuck" or move == "freed" and at < 0.09
		_flung = move == "throw"
		_catches = _flung and at > 0.35
	var fresh := s.phase == W and (_was_phase != W or s.since < _was_since - 0.001)
	_was_phase = s.phase
	_was_since = s.since
	if not move in ["leap", "leaphigh"]:
		_leap_up *= exp(-22.0 * dt)
	var t := s.since
	if s.vault != "" or s.what != "" or s.leap != "":
		_busy = 0.0
	if s.landed and s.vault == "stuck" or s.vault == "stuck" and move != "stuck" and move != "freed":
		_begins("freed" if s.hit else "stuck", t, 0.05) # who has met somebody has it out again at once
		_behind = -1.0
		_point_in = 1.0
		_stuck_way = Vector3.ZERO
	elif s.vault == "dive":
		if move != "dive":
			_begins("dive", 0.0, 0.17)
	elif s.vault in ["plant", "rise", "top"]:
		var whole: float = State.PLANT / 60.0
		if move != "vault":
			_begins("vault", t, 0.09)
			_butt_in = 0.0
		at = t if s.vault == "plant" else whole + minf(s.vault_since, State.RISE / 60.0) if s.vault == "rise" else minf(at + 1.5 * dt, whole + State.RISE / 60.0) # sent over early he gets there faster
	elif s.leap == "sink":
		if move != _leaps():
			_begins(_leaps(), t, 0.10)
		at = t
	elif s.leap == "fly":
		if move != _leaps():
			_begins(_leaps(), 0.18, 0.08)
		at = State.SINK / 60.0 + t
		_leap_up = maxf(asin(clampf(s.leap_way.y, -1.0, 1.0)), -0.25)
	elif s.landed and move == "leaphigh":
		_begins("high", 0.16, 0.06)
	elif s.landed:
		var kicks := move == "jumpkick"
		_begins(("jumpkick_ends" if kicks else "leap_hit" if s.hit else "leap_land") if move in ["leap", "jumpkick"] else "stuck", 0.0, 0.05)
	elif s.what == "thrust" and s.phase != 0:
		var name_: String = "thrust" if not s.empty else s.blow if s.blow != "thrust" else "right"
		if name_ == "thrust" and (_pose[Moves.R].y > 0.40 if fresh else move == "high"): # his hands are up there yet: he stabs from the shoulder
			name_ = "high"
		var before: float = {"right": 0.01}.get(name_, 0.0)
		if fresh or move != name_:
			_begins(name_, before + t + (0.0 if s.phase == W else 0.117 if name_ in ["thrust", "high"] else 0.1), (0.13 if move == "stuck" else 0.055 if _guard > 0.6 or s.empty else 0.08) if s.phase == W else 0.10)
			_odd = not _odd
		elif s.phase == W:
			at = before + t
		if s.struck:
			at = maxf(at, 0.12 if name_ in ["thrust", "high"] else 0.11 if name_ == "right" else 0.10)
	elif s.what == "throw" and s.phase == W:
		if move != "throw":
			_raised = _pose[Moves.R].y > 0.40
			_begins("throw", t, 0.06)
		at = t
	elif s.spear == State.Spear.GRIP and s.empty and (jerks() or move != "grip" and not _within_hands()):
		if not jerks():
			_begins("cord", s.spear_since, 0.10)
			_jerks = true
		at = minf(s.spear_since / (State.GRIP / 60.0), 1.0) * JERKED
	elif s.spear == State.Spear.GRIP and s.empty:
		if move != "grip":
			_begins("grip", s.spear_since, 0.07)
			_from_world_k = 0.0
		at = s.spear_since
	elif s.spear == State.Spear.CORD and s.empty:
		if move != "cord":
			_begins("cord", s.spear_since, 0.17 if move != "throw" else 0.26)
			_jerks = false
		at = minf(s.spear_since, 0.335)
	elif s.home:
		if move == "cord":
			at = maxf(at, JERKED) if _jerks else 0.35
		elif move == "grip":
			at = 0.25
		else: # nobody saw it come
			_begins("", 0.0, 0.2)
	elif s.empty and move == "throw" and s.thrown:
		at = 0.46
	elif s.empty and move == "grip" and at < 0.25: # thrown out of it before it came loose
		_begins("", 0.0, 0.28)
	elif s.cut and move != "":
		_begins("", 0.0, 0.62 if _torn else 0.36 if move == "dive" else 0.28)
	elif s.what == "" and move in ["leap", "leaphigh", "jumpkick", "vault", "dive"] and not s.landed: # over, and nobody said how
		_begins("", 0.0, 0.24)
	elif move == "throw" and at < 0.44 and s.what != "throw":
		_begins("", 0.0, 0.24)
	if OUTS.has(move) and at >= OUTS[move]:
		move = "" # they all end as he stands
	_was_empty = s.empty


func figure_pace() -> float:
	return player.kit.pace_shown(Kit.WEAPON) if player.get("kit") and player.kit.get("hero") else 1.0


func _leaping() -> bool:
	return move in ["leap", "leaphigh", "leap_hit", "leap_land"]


func _leaps() -> String:
	if move in ["leap", "leaphigh", "jumpkick"]:
		return move
	return "jumpkick" if seen.empty else "leaphigh" if _pose[Moves.R].y > 0.40 else "leap" # with his hands up there yet he leaps so


## How much of looking up and down the body goes along with: nothing while he is over somewhere.
func _looks() -> float:
	return 1.0


## The pose this moment asks for.
func _wanted(dt: float) -> PackedVector3Array:
	var m := figure.mover
	var g: float = m.gait.going
	var st := Moves.stands
	var out: PackedVector3Array
	var runs := m.gait.walking or not m.grounded and _guard < 0.99 # a jump on the spot leaves both hands where they are
	_fast_run = lerpf(_fast_run, smoothstep(2.6, 5.0, Vector2(m.speed.x, m.speed.z).length()), 1.0 - exp(-8.0 * dt))
	var wants_guard := not runs or _busy < GUARD
	_guard = move_toward(_guard, 1.0 if wants_guard else 0.0, dt / (0.20 if wants_guard else 0.30))
	var c: float = cos(TAU * m.gait.clock + 0.25) * g
	var sway: float = sin(TAU * m.gait.clock) * g
	if seen and seen.empty and (move != "throw" or at > 0.45):
		out = Moves.mix(st.bare, st.bare_run, minf(g * 1.3, 1.0) * (1.0 - smoothstep(GUARD, GUARD - 0.4, _busy)))
		var k := minf(g, 1.0) * (1.0 if _busy > GUARD else 0.25)
		out[Moves.L] += Vector3(0.05 * c, 0.07 * absf(c), -0.22 * c) * k
		out[Moves.EL] += Vector3(0, 0.02, -0.12 * c) * k
		out[Moves.FREE] -= Vector3(0.05 * -c, -0.07 * absf(c), -0.22 * c) * k
		out[Moves.ER] -= Vector3(0, -0.02, -0.12 * c) * k
	else:
		var loose := Moves.mix(st.carry, st.run, _fast_run)
		loose[Moves.L] += Vector3(0.06 * c, 0.05 * maxf(c, 0.0), -0.24 * c)
		loose[Moves.EL] += Vector3(0, 0.03 * maxf(c, 0.0), -0.14 * c)
		loose[Moves.R] += Vector3(0, 0.010 * absf(sway), 0.045 * c) # it glides, and does not tip
		loose[Moves.ER] += Vector3(0, 0, 0.040 * c)
		if m.afloat > 0.0: # up in a jump: he holds it off, the other arm balances
			loose[Moves.R] += Vector3(0.03, 0.12, -0.02) * m.afloat
			loose[Moves.L] += Vector3(-0.16, 0.26, 0.06) * m.afloat
			loose[Moves.EL] += Vector3(-0.08, 0.14, 0.02) * m.afloat
		var tight := Moves.mix(st.guard, st.guard_run, minf(g * 1.2, 1.0))
		for hand: int in [Moves.R, Moves.L, Moves.ER, Moves.EL]:
			tight[hand] += Vector3(0, 0.05, 0) * m.afloat
		var k := _guard
		if not wants_guard: # the left hand lets go before the shaft slides back
			tight[Moves.ON].y = smoothstep(0.75, 0.95, k)
			st = st.duplicate()
			st.between = (st.between as PackedVector3Array).duplicate()
			st.between[Moves.ON].y = 0.0
		out = Moves.mix(loose, st.between, smoothstep(0.0, 0.45, k)) if k < 0.45 else Moves.mix(st.between, tight, smoothstep(0.45, 1.0, k))
		var quiet := ending != 0 or not seen or _busy > CALM and not runs and m.daze + m.stuck < 0.01
		if runs and seen:
			_busy = minf(_busy, CALM - 1.5)
		if _clock - _nudge < 1.5:
			_busy = minf(_busy, CALM - 1.5)
			quiet = quiet and not seen
		_set_down = move_toward(_set_down, 1.0 if quiet else 0.0, dt / (0.7 if quiet else 0.22))
		if not seen and _clock < 0.1:
			_set_down = 1.0
		if _set_down > 0.0:
			out = Moves.mix(out, _at_ease(dt), smoothstep(0.0, 1.0, _set_down))
			for hand: int in [Moves.R, Moves.L]: # round his leg, not through it
				out[hand] += Vector3(0.15, 0, -0.07) * sin(PI * smoothstep(0.0, 1.0, _set_down)) * float(quiet)
	if move == "":
		return out
	var its: PackedVector3Array
	var when := at
	var row := "throwhigh" if move == "throw" and _raised else move
	match move:
		"dive": its = _diving()
		"vault": its = _planting()
		"stuck", "freed": its = _landing()
		_: its = Moves.at(row, when)
	if Elbows.AT.has(row):
		for i in 2:
			its[Moves.ER + i] = Moves.elbow(row, i, when)
	if move == "cord": # and the left one comes to the shaft from the outside
		its[Moves.EL] += Vector3(-0.09, 0.03, 0) * smoothstep(0.36, 0.44, at) * (1.0 - smoothstep(0.60, 0.70, at))
	if move == "thrust": # out to his side, whatever he comes from
		its[Moves.ER].x += 0.05 * smoothstep(0.03, 0.08, at) * (1.0 - smoothstep(0.20, 0.32, at))
	if move == "thrust" and _odd: # not twice the same
		var k := smoothstep(0.0, 0.10, at) * (1.0 - smoothstep(0.20, 0.45, at))
		its[Moves.D] += Vector3(0.02, 0.05, 0) * k
		its[Moves.R] += Vector3(0.02, -0.02, 0) * k
	if move in ["thrust", "high", "right", "left", "kick", "throw", "grip", "cord", "leap_hit", "leap_land", "stuck", "freed"] and g > 0.05:
		# running on: the legs go their way, the hips stay up with them
		var k := minf(g * 1.3, 1.0)
		its[Moves.HIP] = its[Moves.HIP].lerp(Vector3(0, maxf(its[Moves.HIP].y, 0.86), its[Moves.HIP].z * 0.15), k)
	if OUTS.has(move): # back into whatever he is doing by then
		var last: float = OUTS[move]
		its = Moves.mix(its, out, smoothstep(last - 0.17, last, at))
	return its


## Set down beside him, and a small thing now and then.
func _at_ease(dt: float) -> PackedVector3Array:
	var p := (Moves.stands.upright as PackedVector3Array).duplicate()
	var b := sin(_clock * 1.32)
	p[Moves.HIP] += Vector3(0.012 * sin(_clock * 0.41), 0, 0)
	p[Moves.L] += Vector3(0, 0.004 * b, 0.006 * sin(_clock * 0.9))
	if ending > 0: # it goes up once, and comes down beside him
		var k := smoothstep(0.15, 0.55, _end_t) * (1.0 - smoothstep(1.6, 2.1, _end_t))
		p[Moves.R] += Vector3(-0.02, 0.62, -0.02) * k
		p[Moves.ER] += Vector3(0.14, 0.42, -0.02) * k
		p[Moves.S] += Vector3(0.02, 0, 0) * k
		p[Moves.TRUNK] += Vector3(-7, 0, -3) * k
		p[Moves.HEAD] += Vector3(0.16, 0, 0) * k
		return p
	if ending < 0: # both hands on it, and his head goes down
		var k := smoothstep(0.1, 1.0, _end_t)
		var down := Moves.pose([0, .88, 0, 13, 0, .02, .37, -.36, 1.22, -.05, .52, -.36, 1.38, .22, .22, -.16, -.34, .24, -.18, -.30, 0, .28, 0, {"d": [90, 88], "aim": 0.0, "head": Vector3(-0.42, 0, 0)}])
		return Moves.mix(p, down, k)
	if _set_down < 1.0:
		return p
	var t := _fidget(dt, true, 4.4)
	if t >= 0.0: # he looks along the street, shifts his weight, and lets the butt down once
		var over := smoothstep(0.2, 1.0, t) * (1.0 - smoothstep(3.2, 4.2, t))
		var turn := sin(clampf((t - 0.3) / 3.4, 0.0, 1.0) * TAU)
		p[Moves.HEAD] += Vector3(0.02, 0.42 * turn, 0) * over
		p[Moves.TRUNK] += Vector3(0, -7.0 * turn, 1.5) * over
		p[Moves.HIP] += Vector3(-0.030, -0.006, 0) * over
		var lifts := smoothstep(1.75, 2.0, t) * (1.0 - smoothstep(2.05, 2.16, t))
		p[Moves.R] += Vector3(0, 0.055, 0) * lifts
	return p


## The rules put the butt where they like, a good step ahead or closer at a wall: he steps in to it, right foot, then left,
## until the shaft stands beside him as in the tables, and gives the way back while he flies.
func _planting() -> PackedVector3Array:
	var p := Moves.at("vault", at)
	if seen.vault == "top": # never still: he tips over towards where he will dive, his legs coming up behind him
		var k := 1.0 - exp(-4.5 * seen.vault_since)
		p[Moves.TRUNK].x += 21.0 * k
		p[Moves.HIP].y -= 0.02 * k
		p[Moves.FR] += Vector3(0, 0.12, 0.12) * k
		p[Moves.FL] += Vector3(0, 0.16, 0.10) * k
		p[Moves.R] += Vector3(0, 0.02, -0.10) * k
		p[Moves.ER] += Vector3(0, 0, -0.10) * k
		p[Moves.L] += Vector3(0, -0.04, -0.09) * k
		p[Moves.EL] += Vector3(0, -0.02, -0.10) * k
	if not _plant.is_finite():
		return p
	if at < 0.24:
		var to := _local(_plant)
		_step_in = Vector3(clampf(to.x - 0.17, -0.30, 0.20), 0, clampf(to.z + 0.62, -0.50, 0.30))
	var back := 1.0 - smoothstep(0.27, 0.52, at)
	p[Moves.HIP] += _step_in * smoothstep(0.0, 0.18, at) * back
	p[Moves.FR] += _step_in * smoothstep(0.01, 0.13, at) * back
	var left := smoothstep(0.10, 0.215, at)
	p[Moves.FL] += _step_in * left * back + Vector3(0, 0.07 * sin(PI * left), 0)
	return p


## Where the point went in right before his feet he comes down behind it, not over it: the shaft belongs in front of him.
func _landing() -> PackedVector3Array:
	var p := Moves.at(move, at)
	p[Moves.HIP].x -= 0.05 * (1.0 - smoothstep(0.08, 0.30, at)) # beside the shaft, not into it
	p[Moves.HIP].z += 0.07 * _twisted * smoothstep(0.05, 0.10, at) * (1.0 - smoothstep(0.38, 0.55, at))
	if _behind < 0.0:
		_behind = clampf(0.88 + _local(_mark).z, 0.0, 0.55) if _mark.is_finite() else 0.0
	if _behind > 0.0:
		p[Moves.R] += Vector3(0.22, 0, -0.12) * _behind * smoothstep(0.34, 0.41, at) * (1.0 - smoothstep(0.46, 0.55, at)) # so near it comes out beside him, not over his shoulder
		p[Moves.HIP].z += _behind * smoothstep(-0.02, 0.10, at) * (1.0 - smoothstep(0.42, 0.60, at))
		for i in 2: # and steps up to it again, the left foot first
			var on := smoothstep(0.51, 0.61, at) if i == 0 else smoothstep(0.42, 0.52, at)
			p[Moves.FR + i] += Vector3((WIDE * smoothstep(0.1, 0.4, _behind) if i == 0 else -0.12 * _behind) * (1.0 - on), 0.07 * sin(PI * on), _behind * smoothstep(-0.02, 0.10, at) * (1.0 - on))
	return p


func _within_hands() -> bool:
	return within_hands(_held_there())


## Is the spear he goes for where both hands can hold it, thumbs to the blade? Before his face or on the ground no wrist can.
## there: its point and which way it looks (y), from where he stands, -z ahead. His own hands (bali_own.gd) ask the same.
static func within_hands(there: Transform3D) -> bool:
	if not there.origin.is_finite():
		return true
	var way := there.basis.y
	var on := clampf((Vector3(0.1, 1.1, -0.35) - there.origin).dot(way) + LONG, 0.25, 1.1)
	var hold := there.origin + way * (on - LONG)
	return absf(way.y) < 0.6 and hold.y > 0.78 and hold.y < 1.36 and Vector2(hold.x, hold.z).length() < 0.85 and absf(hold.x) < 0.55


## True while the spear comes out of a wall into his hand by the cord, though the rules call it pulled by hand.
func jerks() -> bool:
	return _jerks and move == "cord"


## Behind the point, and in the last tenth of a second the stab.
func _diving() -> PackedVector3Array:
	var m := figure.mover
	var to := _local(seen.mark) if seen.mark.is_finite() else Vector3(0, 0, -3)
	var from: Vector3 = m.rig.at[m._arms[0][0]] + _pose[Moves.R]
	var way := to - from
	if way.length() > 1.5:
		_dive_way = (figure.global_basis * way).normalized()
		_steep = clampf(rad_to_deg(atan2(-way.y, Vector2(way.x, way.z).length())), 10.0, 85.0)
	var left := seen.dive_whole * (1.0 - seen.dive_share)
	var p := Moves.mix(Moves.at("falls", _steep), Moves.at("stabs", _steep), smoothstep(0.11, 0.0, left))
	p[Moves.FR].x += WIDE * smoothstep(0.1, 0.4, 0.88 + to.z) * smoothstep(0.11, 0.0, left) # it goes in between his feet
	return p


## Whatever cut something off, he goes on from where he was and the way he was going.
func _ease_off(want: PackedVector3Array, dt: float) -> void:
	if _airs < 0.0:
		_airs = 0.0
		for n in Moves.COUNT:
			_off[n] = _pose[n] - want[n]
			_off_v[n] = (_speed_of[n]).limit_length(3.0 if n != Moves.TRUNK else 200.0)
	var w := _off_rate
	var e := exp(-w * dt)
	for n in Moves.COUNT:
		var x := _off[n]
		var v := _off_v[n]
		var j := v + x * w
		_off[n] = (x + j * dt) * e
		_off_v[n] = (v - j * w * dt) * e
		var now := want[n] + _off[n]
		_speed_of[n] = (now - _pose[n]) / dt
		_pose[n] = now
	_pose[Moves.ON] = _pose[Moves.ON].clampf(0.0, 1.0)
	if want[Moves.TOES].z <= 0.0 and _pose[Moves.TOES].z < 0.15: # down is down: the last hundredths of it would hold his feet still
		_off[Moves.TOES].z = 0.0
		_off_v[Moves.TOES].z = 0.0
		_pose[Moves.TOES].z = 0.0


func _local(p: Vector3) -> Vector3:
	return figure.global_transform.affine_inverse() * p


# ---- the pose laid on the body

## What motion/mover.gd is told: the hips, the trunk, the head and how the feet are set.
func _body(dt: float) -> void:
	var m := figure.mover
	var c := m.c
	c.fill(Vector3.ZERO)
	var p := _pose
	var air: float = clampf(p[Moves.TOES].z, 0.0, 1.0)
	var style: Dictionary = m.style
	var stands: float = clampf(1.0 - _set_down, 0.0, 1.0)
	style.wide = lerpf(0.115, 0.225, stands)
	style.stagger = lerpf(0.05, 0.24, stands)
	style.turned = lerpf(-0.14, -0.36, stands)
	style.toes = lerpf(0.14, lerpf(0.36, 0.12, minf(1.0, m.gait.going * 2.0)), stands)
	style.bow = 0.45 * (1.0 - air)
	if air > 0.5:
		m.gait.going *= exp(-16.0 * dt)
		m.air = 0.0 # and coming down is his own business: no other landing on top of it
		m.afloat = 0.0
	var lean: float = p[Moves.TRUNK].x
	var pitch: float = player.head.rotation.x
	if _leaping():
		lean -= rad_to_deg(_leap_up) * 0.8 * air
		lean = clampf(lean, -5.0, 85.0)
	# the hips take a third of it, more when he lies on the air
	var share := lerpf(0.33, 0.70, smoothstep(18.0, 50.0, lean))
	var chest := (0.54 - 0.183 * share) / 0.357 * lean
	c[M.HIP] = Vector3(p[Moves.HIP].x, p[Moves.HIP].y - 0.93, p[Moves.HIP].z)
	var turned: float = -deg_to_rad(p[Moves.TRUNK].y)
	var hy := clampf(angle_difference(m.gait.hips, m._yaw_was if m._yaw_was != INF else m.gait.hips), -1.5, 1.5) # how far the hips stand off already
	c[M.HT] = Vector3(-deg_to_rad(lean * share), lerpf((turned * 0.5 + hy) * (1.0 - minf(1.0, m.gait.going * 2.0)), turned * 0.5 + hy, air), deg_to_rad(p[Moves.TRUNK].z * 0.4))
	c[M.TW] = Vector3(-deg_to_rad(chest), turned + hy * 0.12, deg_to_rad(p[Moves.TRUNK].z))
	var head := p[Moves.HEAD]
	head.x += deg_to_rad(chest) * 0.22
	head.y -= turned * 0.12
	if move == "dive" or move in ["stuck", "freed"] and at < 0.20:
		head.x = lerpf(head.x, -deg_to_rad(_steep) * 0.75 - pitch * 0.92 + deg_to_rad(chest) * 0.25, 1.0 - smoothstep(0.08, 0.20, at) if move != "dive" else 1.0)
	c[M.HD] = head
	for i in 2:
		m.gait.pivot[i] = Vector2(p[Moves.MORE][i + 1], p[Moves.TOES][i] * (1.0 - air))
	_pins(dt)


## Where the spear is held by something else than him.
func _pins(dt: float) -> void:
	_tremble = 0.0
	if move == "vault" and seen and seen.plant.is_finite():
		_plant = seen.plant
	var stands: bool = move == "vault" and _plant.is_finite() and at < (State.PLANT + State.LIFTS) / 60.0
	if stands:
		_stood = _local(_plant)
		var goes := maxf(_butt_in, smoothstep(0.0, 0.195, at))
		_butt_v = (goes - _butt_in) / dt
		_butt_in = goes
		_butt_was = goes
		_butt_out = 0.0
	elif _butt_in > 0.0: # it goes on the way it went, and from there back into his hands
		_butt_out += dt / 0.20
		_butt_v *= exp(-14.0 * dt)
		_butt_was = minf(_butt_was + _butt_v * dt, 1.0)
		_butt_in = _butt_was * (1.0 - smoothstep(0.0, 1.0, _butt_out))
	if seen and seen.mark.is_finite() and (move == "dive" or move == "stuck" and at < TIP_IN or move == "freed" and at < 0.04):
		_mark = seen.mark
		_marked = _local(_mark)
		_out_way = Vector3.ZERO
	if move == "stuck":
		_point_in = 1.0 if at < TIP_IN else move_toward(_point_in, 0.0, dt / 0.16)
		_deep = DEEP * smoothstep(-0.02, 0.025, at) * (1.0 - smoothstep(0.24, 0.38, at))
		_tremble = sin(at * TAU * 6.0) * deg_to_rad(1.5) * exp(-at * 7.0) * smoothstep(0.0, 0.03, at)
	elif move == "freed":
		_point_in = 1.0 if at < 0.04 else move_toward(_point_in, 0.0, dt / 0.13)
		_deep = DEEP * smoothstep(-0.02, 0.025, at) * (1.0 - smoothstep(0.04, 0.12, at))
	elif move == "dive":
		_point_in = 0.0
		_deep = 0.03
	else:
		_point_in = move_toward(_point_in, 0.0, dt / 0.18)


## The shaft, from what the pose says and what holds it: [the right hand's place, the way of the point, metres from the butt
## to the right hand, to the left one].
func _shaft(m: Mover, hip: Vector3, turned: Basis, mid: Vector3) -> Array:
	var p := _pose
	var shoulder: float = p[Moves.MORE].x
	var root: Vector3 = m.rig.at[m._arms[0][0]]
	var hand := (hip + p[Moves.R]).lerp(root + p[Moves.R], shoulder)
	hand = mid + turned * (hand - mid)
	var way := (turned * p[Moves.D]).normalized()
	var s: float = p[Moves.S].x
	var gap: float = p[Moves.S].y - s
	if _butt_in > 0.0:
		var stands := _stood # it swings round to there, the butt past the outside of his leg
		var far := hand.distance_to(stands)
		way = way.slerp((hand - stands) / far, _butt_in).normalized()
		var up := far if far < 1.10 else 1.10 + 0.70 * (1.0 - exp((1.10 - far) / 0.70)) # it slides up only so far, then the hand comes down to it
		hand -= way * (far - up) * _butt_in * _butt_in
		s = lerpf(s, up, _butt_in)
		var left := s + gap # and the other one stays off the blade
		left = left if left < 1.38 else 1.38 + 0.24 * (1.0 - exp((1.38 - left) / 0.24))
		gap = maxf(0.17, left - s)
		if _stunned < 0.4: # torn away in the plant: round the outside of his leg
			hand.x += 0.10 * sin(PI * minf(_butt_out, 1.0))
			var higher := 0.09 * sin(PI * minf((_stunned + 0.03) / 0.20, 1.0)) # and up the shaft, down there his wrist is bent already
			s += higher
			gap = maxf(0.17, gap - higher)
			hand += way * higher
	if move != "dive":
		_lined = Vector3.ZERO
	if move == "dive" and _mark.is_finite():
		var to := _local(_mark) - hand
		var far := to.length()
		var k := smoothstep(0.0, 0.16, at)
		if _dive_way != Vector3.ZERO and far < 3.0: # and near it the line stands: he comes down along it
			var line := figure.global_basis.inverse() * _dive_way
			var near := smoothstep(3.0, 1.9, far)
			var aside := _lined.move_toward((to - line * to.dot(line)) * near * k, 4.0 * _dt)
			_lined = aside
			hand += aside
			to -= aside
			far = to.length()
		way = way.slerp(to / maxf(far, 0.01), k).normalized()
		s = lerpf(s, maxf(s, minf(LONG + DEEP - far, 0.85)), k) # it goes in before it stops him
	elif _point_in > 0.0 and _marked.is_finite():
		var spot := _marked
		if _stuck_way == Vector3.ZERO:
			_stuck_way = (figure.global_basis * (_spot.basis.y if _dive_way != Vector3.ZERO else spot - hand)).normalized()
			_dive_way = Vector3.ZERO
		var stands := (figure.global_basis.inverse() * _stuck_way).normalized()
		# he may turn round it; when he turns further than his arms reach it comes along
		var ideal := (spot - hand).normalized()
		var off := ideal.angle_to(stands)
		if m._yaw_was != INF: # turned away from it he gives his left arm room
			var turns := absf(angle_difference(_faced, m._yaw_was)) if at > 0.05 else 0.0
			if at <= 0.05:
				_faced = m._yaw_was
			_twisted = lerpf(_twisted, smoothstep(0.2, 0.6, turns) if move == "stuck" else 0.0, 1.0 - exp(-14.0 * _dt))
		if off > 0.42:
			stands = ideal.slerp(stands, 0.42 / off).normalized()
			_stuck_way = (figure.global_basis * stands).normalized()
		if _point_in >= 1.0:
			_out_way = stands
		elif _out_way != Vector3.ZERO:
			stands = _out_way
		stands = Quaternion(Vector3.BACK, _tremble) * stands
		var k := _point_in
		way = way.slerp(stands, k).normalized()
		var tip := (hand + way * (LONG - s)).lerp(spot + stands * _deep, k)
		s = lerpf(s, clampf(LONG - (tip - hand).dot(way), 0.12, 1.2), k)
		hand = tip - way * (LONG - s)
	if move == "grip" and seen:
		var there := _held_there()
		if there.origin.is_finite():
			var its_way: Vector3 = there.basis.y
			var free := smoothstep(0.10, 0.25, at)
			var tip := there.origin
			# the hands go where the shaft is, as near to where they want to be as it comes
			var on := clampf((hand - tip).dot(its_way) + LONG, 0.20, 1.35)
			way = its_way.slerp(way, free).normalized() if its_way.dot(way) > -0.98 else way
			hand = (tip + its_way * (on - LONG)).lerp(hand, free)
			s = lerpf(on, s, free)
	return [hand, way, s, s + gap]


## The spear he is about to take, in the figure's axes: its point, y the way it looks.
func _held_there() -> Transform3D:
	if seen.spear_at.is_finite():
		_from_world = Transform3D(Haft.swept(seen.spear_way), seen.spear_at)
		_from_world_k = 1.0
	elif _from_world_k <= 0.0:
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	return figure.global_transform.affine_inverse() * _from_world


func _carry(m: Mover, pitch: float) -> void:
	var rig: Rig = m.rig
	var p := _pose
	var hip: Vector3 = rig.at[0] + HIP
	var mid: Vector3 = (rig.at[m._arms[0][0]] + rig.at[m._arms[1][0]]) * 0.5
	var aims: float = p[Moves.ON].z
	var tilt := pitch * aims
	if _leaping():
		tilt = lerpf(tilt, _leap_up, clampf(p[Moves.TOES].z, 0.0, 1.0))
	_most_down = move_toward(_most_down, 0.2 if _leaping() else 0.45, _dt * 2.0) # and a leap never goes steeply down
	if tilt < 0.0 and p[Moves.ON].x > 0.0: # arms only follow it down so far, the rest his back does
		tilt = lerpf(tilt, -_most_down * tanh(-tilt / _most_down), p[Moves.ON].x)
	# up and down the spear tips between his hands, one goes up and the other down; empty arms go round the shoulders
	var both := clampf(minf(p[Moves.ON].x, p[Moves.ON].y), 0.0, 1.0) * (1.0 - clampf(p[Moves.TOES].z, 0.0, 1.0)) * (1.0 - p[Moves.MORE].x)
	mid = mid.lerp(hip + p[Moves.R].lerp(p[Moves.L], 0.0 if tilt < 0.0 else 0.5) + Vector3(0, 0.05, 0), both * smoothstep(0.0, 0.25, absf(tilt)))
	hip += Vector3(0.08, -0.02 - 0.09 * smoothstep(0.12, 0.36, -p[Moves.R].z), 0.12 * clampf(1.0 + p[Moves.R].z * 4.0, 0.0, 1.0) - 0.14 * smoothstep(0.12, 0.36, -p[Moves.R].z)) * both * smoothstep(0.0, -0.55, tilt) * smoothstep(0.2, 0.45, _most_down) # and down there the rear hand needs room beside him
	hip.x += (0.0 if _leaping() else 0.05) * both * smoothstep(0.0, 0.35, tilt) # and up there the butt goes past his skirt
	var turned := Basis(Quaternion(Vector3.RIGHT, tilt) * Rig.euler(m._unsteady * 0.7))
	_turned = turned
	_tilt = tilt * both
	var held := _shaft(m, hip, turned, mid)
	var hand: Vector3 = held[0]
	var way: Vector3 = held[1]
	var on := [held[2], held[3]]
	var clear := _clear(m, hand, way, on)
	hand = clear[0]
	way = clear[1]
	hand = _off_shoulder(m, hand, way, on)
	hand = _spare(hand, way, on)
	hand = _reach(m, hand, way, on)
	if m.gait.going > 0.3: # and nearer to him is not through him
		if move == "thrust":
			var low: Vector3 = m.rig.at[0]
			var high: Vector3 = m.rig.at[m.rig.id["neck"]]
			hand += _out_of(hand - way * float(on[0]), way, low - Vector3(0, 0.02, 0), high - (high - low).normalized() * 0.09, 0.124 if absf(m.speed.x) > absf(m.speed.z) else 0.164)
		elif move == "vault" and at < 0.12 and absf(m.speed.x) > absf(m.speed.z): # the leg that crosses over is where the butt comes down
			for f: Gait.Foot in m.gait.feet:
				hand += _out_of(hand - way * float(on[0]), way, m.rig.at[f.joint[1]], m.rig.at[f.joint[2]], 0.074)
	# the blade lies as level as the shaft lets it, and does not spin where that means nothing
	var level := way.cross(Vector3.UP)
	_flat = (_flat - way * _flat.dot(way)).normalized().lerp(level.normalized() * (1.0 if level.dot(_flat) > 0.0 else -1.0), level.length() * (1.0 - exp(-14.0 * _dt))).normalized() if level.length() > 0.01 else (_flat - way * _flat.dot(way)).normalized()
	_spot = Transform3D(Basis(_flat, way, _flat.cross(way)), hand - way * float(on[0]))
	# he bends it: away from him in the plant, sideways when the point has met something
	var bow := p[Moves.FI].z
	var bow_from := 0.0
	var bow_to := 1.45
	if move == "leap_hit":
		bow_from = 0.20
		bow_to = LONG
	var side := Vector3.UP - way * way.y if move == "leap_hit" else Vector3(0, 0, -1) + way * way.z
	_bent = side.normalized() * (bow if move == "leap_hit" else bow * 0.034) if absf(bow) > 0.001 else Vector3.ZERO
	_place_spear(_bent, bow_from, bow_to)
	_anew -= 1
	_hold_round(p)
	for i in 2:
		_arm(m, i, hand + way * (float(on[i]) - float(on[0])) + _bent * _bow_at(on[i], bow_from, bow_to), way, hip, turned, mid)


## How far a shaft from `butt_` on has to go to stay `off` a limb or the trunk.
static func _out_of(butt_: Vector3, way: Vector3, a: Vector3, b: Vector3, off: float) -> Vector3:
	var q := Geometry3D.get_closest_points_between_segments(butt_, butt_ + way * LONG, a, b)
	var gap := q[0] - q[1]
	return (gap - way * gap.dot(way)).normalized() * maxf(0.0, off - gap.length()) * 1.15


## The shaft goes round his head, his trunk and his legs and not through them, always on his right. Where one end of it
## stands fast it turns about that end.
func _clear(m: Mover, hand: Vector3, way: Vector3, on: Array) -> Array:
	var rig: Rig = m.rig
	var hips: Vector3 = rig.at[0]
	var neck: Vector3 = rig.at[rig.id["neck"]]
	var head: int = rig.id["head"]
	var skull: Vector3 = rig.at[head] + (rig.bent[head] as Quaternion) * Vector3(0, 0.10, -0.01)
	var things := [[skull, skull + Vector3(0, 0.001, 0), 0.138, 0.8], [hips - Vector3(0, 0.02, 0), neck - (neck - hips).normalized() * 0.09, 0.140, 0.8]]
	if move == "thrust" and m.gait.going > 0.3: # his hips are turned to where he runs
		things[1][2] = 0.165
	var from: Vector3 = rig.at[m._arms[0][0]]
	var across: Vector3 = rig.at[m._arms[1][0]] - from
	var down := (hips - neck).normalized() * 0.09
	things.append([from + across * 0.22 + down, from + across * 0.78 + down, 0.128, 0.8]) # his chest is broad
	var crosses := 0.15 if move == "vault" and at < 0.11 and absf(m.speed.x) > 2.5 else 0.0 # the leg that crosses over is where the butt comes down
	for i in 2:
		var j: Array = m.gait.feet[i].joint
		things.append([rig.at[j[0]], rig.at[j[1]], 0.125, 0.6])
		things.append([rig.at[j[1]], rig.at[j[2]], 0.086 + crosses, 0.6])
	if won >= 0: # over: slowly past his knee
		for n in range(3, things.size()):
			things[n][2] += 0.02
	if move == "stuck" and at < 0.30 or move == "freed" and at < 0.12: # he lands hard on it, and it stands: everything of him gives way to it
		for n in 3:
			things[n][2] += 0.045 + 0.03 * smoothstep(0.0, 0.02, at) * smoothstep(60.0, 80.0, _steep) if at < 0.045 else 0.03 if move == "freed" else 0.02 * smoothstep(0.10, 0.18, at)
	var fast := maxf(_butt_in, 0.0 if _torn and _stunned < 0.3 else _point_in) # torn out, the hole holds it no more
	var butt_ := hand - way * float(on[0])
	var tip := butt_ + way * LONG
	var stays := butt_ if _butt_in > _point_in else _marked if _point_in > 0.0 and _marked.is_finite() else tip # there is a hole, and the shaft goes through it
	var by := Vector3.ZERO
	for it: Array in things:
		var q := Geometry3D.get_closest_points_between_segments(butt_ + by, tip + by, it[0], it[1])
		var gap := q[0] - q[1]
		var deep: float = float(it[2]) - gap.length()
		if deep <= 0.0:
			continue
		var out := (gap.normalized() + Vector3(it[3], 0, 0)).normalized()
		out = (out - way * out.dot(way)).normalized()
		by += out * deep * lerpf(1.0, clampf(hand.distance_to(stays) / maxf(q[0].distance_to(stays), 0.3), 0.6, 1.6), fast) * 1.1
	_aside = _aside.lerp(by.limit_length(0.22), 1.0 - exp(-(160.0 if move in ["stuck", "freed"] and at < 0.045 else 60.0 if move in ["stuck", "freed"] and at < 0.10 or move == "vault" and m.gait.going > 0.3 else 45.0 if move == "thrust" or _stunned < 0.25 else 28.0) * _dt)) # and not all at once
	if _aside.length_squared() < 0.000001:
		return [hand, way]
	var turned := stays + (hand + _aside - stays).normalized() * hand.distance_to(stays)
	way = way.slerp((turned - stays).normalized() * (1.0 if _butt_in > _point_in else -1.0), fast).normalized()
	return [(hand + _aside).lerp(turned, fast), way]


## The rear hand keeps off its own shoulder: with the arm folded up no wrist can hold a shaft. It goes round on the outside
## and low; where the spear stands fast it slides along it.
func _off_shoulder(m: Mover, hand: Vector3, way: Vector3, on: Array) -> Vector3:
	var root: Vector3 = m.rig.at[m._arms[0][0]]
	var fast := maxf(_butt_in, _point_in)
	var from := hand - root
	var goal := Vector3.ZERO
	var slide := 0.0
	var deep := ROOM - from.length()
	if deep > 0.0 and _pose[Moves.ON].x > 0.5 and not _round:
		var out := from / ROOM + Vector3(0.9, -0.5, -0.15)
		goal = (out - way * out.dot(way)).normalized() * deep * (1.0 - fast)
		var along := from.dot(way)
		if _slid_way == 0.0:
			_slid_way = signf(along) if absf(along) > 0.04 else 1.0
		var aside := (from - way * along).length()
		slide = (_slid_way * sqrt(maxf(0.0, ROOM * ROOM - aside * aside)) - along) * fast
	elif from.length() > ROOM + 0.05:
		_slid_way = 0.0
	var k := 1.0 - exp(-(45.0 if _stunned < 0.3 or move == "stuck" and at > 0.36 else 18.0) * _dt)
	_kept_off = _kept_off.lerp(goal, k)
	_slid = lerpf(_slid, slide, k)
	on[0] = float(on[0]) + _slid
	on[1] = maxf(float(on[1]), float(on[0]) + 0.17)
	return hand + _kept_off * (1.0 - fast) + way * _slid


## Before a wrist bends to the side further than it likes, the hand slides along the shaft to where it need not.
func _spare(hand: Vector3, way: Vector3, on: Array) -> Vector3:
	for i in 2:
		var much: Vector3 = _askew[i]
		_spares[i] = clampf(float(_spares[i]) * exp(-(3.0 if _on[i] >= 1.0 else 12.0) * _dt) + clampf(much.dot(way) * (0.0060 if _stunned < 0.2 or move == "stuck" and at < 0.1 else 0.0035), -0.020, 0.020), -0.12, 0.12)
		on[i] = float(on[i]) + float(_spares[i])
	on[1] = maxf(float(on[1]), float(on[0]) + 0.17)
	return hand + way * float(_spares[0])


## No hand holds what its arm does not reach: the spear comes nearer, or where it stands fast the hand slides along it.
func _reach(m: Mover, hand: Vector3, way: Vector3, on: Array) -> Vector3:
	var fast := maxf(_butt_in, _point_in)
	if move == "grip":
		fast = maxf(fast, 1.0 - smoothstep(0.10, 0.25, at))
	var got := [0.0, 0.0]
	for n in 3:
		for i in 2:
			var need := smoothstep(0.0, 0.6, _pose[Moves.ON][i]) * (smoothstep(0.0, 0.07, at) if move == "grip" else 1.0)
			var root: Vector3 = m.rig.at[m._arms[i][0]]
			var spot := hand + way * (float(on[i]) - float(on[0]))
			var far := (float(m._arms[i][3]) + float(m._arms[i][4])) * 0.985 + 0.062
			var to := root - spot
			if to.length() <= far or need <= 0.0:
				continue
			var along := to.dot(way)
			var aside := (to - way * along).length()
			var left := maxf(0.0, absf(along) - sqrt(maxf(0.0, far * far - aside * aside))) * signf(along)
			var slides: float = clampf(got[i] + left * fast * need, _reaches[i] - 3.0 * _dt, _reaches[i] + 3.0 * _dt) - float(got[i]) # not in one go
			got[i] += slides
			on[i] = float(on[i]) + slides
			if i == 0:
				hand += way * slides
			var over := to.length() - far
			hand += to.normalized() * over * (1.0 - fast if move != "grip" else 1.0) * need # running past, he tears it along
	_reaches = got
	return hand


## When the right hand has to hold it the other way round it lets go for a moment, while the other one carries.
func _hold_round(p: PackedVector3Array) -> void:
	var want: bool = _wants_round
	if want == _round:
		_grasp = move_toward(_grasp, 1.0, _dt / 0.07)
	elif p[Moves.ON].x < 0.06 or _grasp <= 0.0 and _holds[0] < 0.05:
		_round = want
		_anew = 2
		_haft.clear(0)
		_grasp = 0.0 if p[Moves.ON].x >= 0.06 else 1.0
	else:
		_grasp = move_toward(_grasp, 0.0, _dt / 0.06)


func _arm(m: Mover, i: int, grip: Vector3, way: Vector3, hip: Vector3, turned: Basis, mid: Vector3) -> void:
	var rig: Rig = m.rig
	var p := _pose
	var hand: int = m._hands[i]
	var root: int = m._arms[i][0]
	var takes: float = p[Moves.ON][i] * (_grasp if i == 0 else 1.0)
	if seen and seen.empty and move != "grip":
		_holds[i] = 0.0
	if i == 0 and (_torn or _flung) and _stunned < (KNOCKED if _torn else 0.17): # what stuns him knocks his upper hand off, and it takes hold again
		takes = 0.0
	var was_on: float = _holds[i]
	_holds[i] = move_toward(_holds[i], takes, _dt / ((0.17 if move == "cord" and i == 1 else 0.10) if takes > _holds[i] else 0.055)) # a hand comes from somewhere
	if takes > 0.5 and was_on <= 0.6 and (_turns[i] > 0.4 or (_slips[i] as Vector3).length() > 0.004): # not closed before it is there, and turned
		_holds[i] = minf(_holds[i], move_toward(was_on, 0.6, _dt / 0.05))
	elif takes > 0.5 and was_on < 1.0 and (_slips[i] as Vector3).length() > (0.006 if was_on < 0.86 else 0.012): # nor does it close on nothing when the shaft was taken away
		_holds[i] = minf(_holds[i], maxf(minf(was_on, 0.85), was_on - _dt / 0.10))
	var on: float = smoothstep(0.0, 1.0, _holds[i])
	_on[i] = on
	var shoulder: float = p[Moves.MORE].x
	var base := hip.lerp(rig.at[m._arms[0][0]], shoulder)
	if i == 0 and _flung and _stunned < 0.35: # down past his side and not across his chest
		base += Vector3(0.40, 0.0, 0.1) * sin(PI * minf(1.0, (_stunned + 0.03) / 0.38))
	elif i == 1 and _catches and _stunned < 0.25:
		base += Vector3(-0.25, 0.0, -0.1) * sin(PI * minf(1.0, (_stunned + 0.03) / 0.28))
	var elbow := mid + (turned.slerp(Basis.IDENTITY, 0.6 * smoothstep(0.0, -0.3, _tilt)) if i == 0 else turned) * (base + p[Moves.ER + i] - mid) # the rear one stays low when he stabs down
	var knuckles := (turned * p[Moves.KR if i == 0 else Moves.KL]).normalized()
	var thumb := (turned * p[Moves.TR if i == 0 else Moves.TL]).normalized()
	var loose := rig.turned(i, knuckles, -thumb)
	var free := mid + turned * (hip + p[Moves.FREE if i == 0 else Moves.L] - mid) - knuckles * 0.075
	var goal := free
	var held := loose
	var aim := free.lerp(grip, on)
	# the shoulder goes along, a little
	var full: float = m._arms[i][3] + m._arms[i][4]
	var to := aim - rig.at[root]
	rig.put(root, rig.at[root] + to.normalized() * clampf(to.length() - full * 0.90, 0.0, 0.06)) # put(), or it is not drawn
	var pole := elbow - (rig.at[root] + aim) * 0.5
	if on < 1.0:
		pole = pole.lerp(_outside(rig, i, aim, pole), minf(1.0, 3.0 - 3.0 * on))
	pole = _no_faster(rig, i, aim, pole)
	if on > 0.0:
		var up := -way if i == 0 and _round else way
		# on its way to the shaft it is turned as it could hold one where it is by now
		var its := _best(rig, i, (free + knuckles * 0.075).lerp(grip, on) if takes > 0.5 else grip, up, pole)
		pole = its[2]
		if p[Moves.ON][i] > 0.5 and _grasp < 1.0 and i == 0: # turning round: off the shaft and back on
			free = (its[0] as Vector3) + Vector3(0.05, -0.02, 0.05)
			loose = its[1]
		goal = free.lerp(its[0], minf(on * 1.5, 1.0) if takes > 0.5 else on)
		if on >= 1.0 or takes > 0.5:
			held = its[1]
	else:
		_haft.clear(i)
		_was_held[i] = Quaternion.IDENTITY
		_swings[i] = float(_swings[i]) * exp(-9.0 * _dt)
		_goes_to[i] = INF
		pole = Quaternion((goal - rig.at[root]).normalized(), _swings[i]) * pole
	if on >= 1.0: # it turns only so fast and the shaft stays in the palm: the wrist gives
		held = _turns_to(i, held)
		var stands := Basis(held) * (_haft._stands[i] as Basis)
		goal = grip - stands.x * (_haft.seat[i] as Vector2).x - stands.y * (_haft.seat[i] as Vector2).y
	goal += _slip(i, goal, on)
	pole = _settle(rig, i, goal, pole, Basis(held) * (_haft._stands[i] as Basis), on >= 1.0)
	rig.limb(m._arms[i], goal, pole)
	rig.bent[hand] = _turns_to(i, _human(rig, i, held, on, takes > 0.5))
	_hand_was[i] = rig.bent[hand]
	if on > 0.3: # the fingers close round it as it lies in the hand that is drawn
		var as_drawn := Basis(rig.bent[hand]) * (_haft._stands[i] as Basis)
		var up := -way if i == 0 and _round else way
		_haft.lies[i] = clampf(atan2(up.dot(as_drawn.x), up.dot(-as_drawn.z)), SLANTS[0], SLANTS[1])
	rig.wring(m._arms[i][1], hand, 0.5)
	rig.below(hand)
	_grip[i] = grip
	_fingers(m, i, on, p[Moves.FI][i])


## A hand that is not on the shaft goes on the way it was going, whatever the poses say next: what they leap by it makes up
## for on the way.
func _slip(i: int, goal: Vector3, on: float) -> Vector3:
	var was: Vector3 = _goals[i]
	var off: Vector3 = _slips[i]
	var v: Vector3 = _slips_v[i]
	if was.is_finite() and on < 0.96:
		var leaps := goal - was - (_goals_v[i] as Vector3) * _dt
		if _anew > 0 and leaps.length() > 0.02:
			off -= leaps
	_goals_v[i] = ((goal - was) / _dt).limit_length(6.0) if was.is_finite() and (goal - was).length() < 0.08 else Vector3.ZERO
	_goals[i] = goal
	var w := 26.0 + 34.0 * smoothstep(0.85, 1.0, on)
	var j := v + off * w
	var e := exp(-w * _dt)
	off = (off + j * _dt) * e
	_slips_v[i] = (v - j * w * _dt) * e
	var shown: Vector3 = _wrist_was[i]
	if on < 1.0 and shown.is_finite(): # and it starts and stops only as hard as an arm does
		var by := goal + off - shown - (_wrist_v[i] as Vector3) * _dt
		var most := 0.060 * 3600.0 * _dt * _dt * _harder() * (1.0 + 2.0 * smoothstep(0.85, 1.0, on))
		if by.length() > most:
			off -= by - by.normalized() * most
	_wrist_v[i] = (goal + off - shown) / _dt if shown.is_finite() else Vector3.ZERO
	_wrist_was[i] = goal + off
	_slips[i] = off
	return off


## How much harder than otherwise a limb may start and stop: in a blow, when he hits the ground, when something stuns him.
func _harder() -> float:
	return 3.0 if _hits < 0.06 else 1.6 if _stunned < 0.11 or move in ["thrust", "high", "right", "left", "kick", "jumpkick", "throw"] else 1.0


## An elbow goes round its arm only so fast, whatever comes after what.
func _no_faster(rig: Rig, i: int, aim: Vector3, pole: Vector3) -> Vector3:
	var axis := (aim - rig.at[figure.mover._arms[i][0]] as Vector3).normalized()
	var want := (pole - axis * pole.dot(axis)).normalized()
	var was: Vector3 = _poles[i]
	was = (was - axis * was.dot(axis)).normalized()
	if was != Vector3.ZERO and want != Vector3.ZERO:
		var left := was.signed_angle_to(want, axis)
		want = was.rotated(axis, clampf(left, -ROUNDS * _dt, ROUNDS * _dt))
	_poles[i] = want
	return want * maxf(pole.length(), 0.1)


func _turns_to(i: int, to: Quaternion) -> Quaternion:
	var was: Quaternion = _hand_was[i]
	if was == Quaternion.IDENTITY:
		return to
	var by := was.angle_to(to)
	return was.slerp(to, minf(1.0, TURNS * _dt / by)).normalized() if by > 0.001 else to


## The last word on an elbow, with the hand where it will be drawn: out of his ribs, the wrist as far as wrists go, and it
## starts and stops only as hard as an arm does. Where it is wanted that may not be so: then it goes round the arm to the
## nearest place where it is.
func _settle(rig: Rig, i: int, wrist: Vector3, pole: Vector3, hand: Basis, holds: bool) -> Vector3:
	var arm: Array = figure.mover._arms[i]
	var root: Vector3 = rig.at[arm[0]]
	var a: float = arm[3]
	var b: float = arm[4]
	var way := wrist - root
	var far := clampf(way.length(), absf(a - b) + 0.03, (a + b) * 0.998)
	way = way.normalized()
	wrist = root + way * far
	var out := (pole - way * pole.dot(way)).normalized()
	var on := (a * a - b * b + far * far) / (2.0 * far)
	var middle := root + way * on
	var off := sqrt(maxf(0.0, a * a - on * on))
	var was: Vector3 = _elbow_was[i]
	var goes := was + (_elbow_v[i] as Vector3) * _dt
	var most := STARTS * _dt * _dt * _harder()
	var hips: Vector3 = rig.at[0]
	var neck: Vector3 = rig.at[rig.id["neck"]]
	neck -= (neck - hips).normalized() * 0.10
	var best := out
	var least := INF
	for n in 27:
		var by := ((n + 1) / 2) * 0.065 * (1.0 if n % 2 else -1.0) # the nearest first
		if absf(by) * 0.5 >= least:
			break
		var o := out if n == 0 else Quaternion(way, by) * out
		var elbow := middle + o * off
		var costs := absf(by) * 0.5
		if was.is_finite():
			costs += maxf(0.0, elbow.distance_to(goes) - most) / 0.010
		costs += maxf(0.0, 0.128 - Geometry3D.get_closest_point_to_segment(elbow, hips, neck).distance_to(elbow)) / (0.006 if holds else 0.003)
		if holds:
			var fore := (wrist - elbow).normalized() * hand # as the hand sees it
			var aside := rad_to_deg(asin(clampf(fore.z, -1.0, 1.0)))
			var rests := Rig._frame((wrist - elbow).normalized(), o) * (arm[6] as Basis) * (_haft._stands[i] as Basis)
			var by_ := (hand * rests.inverse()).get_rotation_quaternion()
			var twist := absf(rad_to_deg(wrapf(2.0 * atan2(Vector3(by_.x, by_.y, by_.z).dot((wrist - elbow).normalized()), by_.w), -PI, PI)))
			costs += maxf(0.0, twist - 98.0) / 5.0
			costs += maxf(0.0, (-aside if aside < 0.0 else aside * 1.286) - 33.5) / 2.5 + maxf(0.0, absf(rad_to_deg(atan2(fore.y, fore.x))) - 55.0) / 4.0
		if costs < least:
			least = costs
			best = o
	var now := middle + best * off
	_askew[i] = Vector3.ZERO
	if holds:
		var bends := rad_to_deg(asin(clampf(((wrist - now).normalized() * hand).z, -1.0, 1.0)))
		_askew[i] = -hand.z.normalized() * signf(bends) * maxf(0.0, (-bends if bends < 0.0 else bends * 1.286) - 28.0)
	_elbow_v[i] = (now - was) / _dt if was.is_finite() else Vector3.ZERO
	_elbow_was[i] = now
	return best * maxf(pole.length(), 0.1)


## [the wrist, the hand, the elbow's way]: the tables say where the elbow is while he looks straight ahead. From there it
## goes a little round the arm, in every picture to where wrist, forearm and ribs like it best.
func _best(rig: Rig, i: int, grip: Vector3, up: Vector3, pole: Vector3) -> Array:
	var arm: Array = figure.mover._arms[i]
	var root: Vector3 = rig.at[arm[0]]
	var axis := (grip - root).normalized()
	var hips: Vector3 = rig.at[0]
	var neck: Vector3 = rig.at[rig.id["neck"]].lerp(hips, 0.2)
	var was: Quaternion = _was_held[i]
	var fresh := was == Quaternion.IDENTITY
	var got := []
	var costs := [0.0, 0.0, 0.0]
	var step := 6.5 * _dt
	var home := absf(_swings[i]) > 0.15 # far off he looks whether he would not be better where the tables have it
	var alone := [0.0, 0.0, 0.0, 0.0]
	_probe[i] = (int(_probe[i]) + 1) % 5
	var looks: bool = i == 1 and _on[i] > 0.9 and move in ["", "leap_land", "throw"] # in the others the tables know best
	var probes: float = 0.0 if home and (_probe[i] < 2 or not looks) else float(_swings[i]) + [-0.9, 0.9, -1.35, 1.35, -0.6][_probe[i]] # over the hump there may be a better place
	for n in 4 if home or looks else 3:
		var by := float(_swings[i]) + (n - 1) * step if n < 3 else probes
		var its := _haft.lay(i, grip, up, arm, root, Quaternion(axis, by) * pole, SLANTS)
		var bend := maxf(0.0, rad_to_deg(_haft.bends[i]) - 29.0) / 10.0
		var side := maxf(0.0, absf(rad_to_deg(_haft.sides[i])) - 16.0) / 5.0
		var roll := maxf(0.0, absf(rad_to_deg(_haft.rolls[i])) - 50.0) / 11.0
		var turned := 0.0 if fresh else was.angle_to(its[1]) / 0.30
		var away: float = by / 0.6
		var elbow: Vector3 = _haft.elbows[i]
		var ribs := maxf(0.0, 0.155 - Geometry3D.get_closest_point_to_segment(elbow, hips, neck).distance_to(elbow)) / 0.009
		alone[n] = bend * bend + side * side + roll * roll + ribs * ribs
		if n < 3:
			costs[n] = alone[n] + turned * turned + away * away
			got.append(its)
	var k := 1
	if costs[0] < costs[1] and costs[0] <= costs[2]:
		k = 0
	elif costs[2] < costs[1]:
		k = 2
	if home and probes == 0.0 and alone[3] <= alone[1] + 0.05:
		_goes_to[i] = 0.0
	elif looks and absf(probes) < 1.7 and alone[3] < alone[1] - 3.0:
		_goes_to[i] = probes
	if not looks and _goes_to[i] != 0.0:
		_goes_to[i] = INF
	if move == "thrust" and at < 0.04: # and he stabs with it where it belongs from the first moment
		_goes_to[i] = 0.0
	elif i == 1 and move == "vault" and at < 0.06: # it goes up with the shaft on the outside, however he held it before
		_goes_to[i] = 0.25
	elif i == 0 and move == "stuck" and at < 0.04:
		_goes_to[i] = -0.4
	elif i == 1 and move == "cord" and at > 0.45:
		_goes_to[i] = 0.0
	if _goes_to[i] != INF:
		var left := float(_goes_to[i]) - float(_swings[i])
		k = 1 if absf(left) < step else 2 if left > 0.0 else 0
		if k == 1:
			_goes_to[i] = INF
	_swings[i] = float(_swings[i]) + (k - 1) * step
	_was_held[i] = got[k][1]
	return [got[k][0], got[k][1], Quaternion(axis, _swings[i]) * pole]


## An elbow that would be in his ribs goes round them.
func _outside(rig: Rig, i: int, aim: Vector3, pole: Vector3) -> Vector3:
	var arm: Array = figure.mover._arms[i]
	var root: Vector3 = rig.at[arm[0]]
	var hips: Vector3 = rig.at[0]
	var neck: Vector3 = rig.at[rig.id["neck"]]
	var way := aim - root
	var far := clampf(way.length() - 0.07, 0.05, (float(arm[3]) + float(arm[4])) * 0.99)
	way = way.normalized()
	var on := (float(arm[3]) * float(arm[3]) - float(arm[4]) * float(arm[4]) + far * far) / (2.0 * far)
	var off := sqrt(maxf(0.0, float(arm[3]) * float(arm[3]) - on * on))
	pole = (pole - way * pole.dot(way))
	for n in 3:
		var out := pole.normalized()
		var elbow := root + way * on + out * off
		var near := Geometry3D.get_closest_point_to_segment(elbow, hips, neck - (neck - hips).normalized() * 0.10)
		var gap := elbow - near
		var deep := 0.165 - gap.length()
		if deep <= 0.0:
			break
		var push := gap - way * gap.dot(way)
		var side := Vector3.RIGHT * (1.0 if i == 0 else -1.0) # from right in the middle he goes to his own side
		push = push.normalized() + (side - way * side.dot(way)) * 0.35
		pole = out * maxf(off, 0.05) + push.normalized() * deep * 1.3
	return pole


## How a hand stands on its forearm, as it changes from picture to picture: a free one goes no further round and over than a
## wrist does; one that comes to the shaft turns to it first, along the way a forearm rolls, and closes when it is there.
func _human(rig: Rig, i: int, want: Quaternion, on: float, comes: bool) -> Quaternion:
	var arm: Array = figure.mover._arms[i]
	var fore: Quaternion = rig.bent[arm[1]]
	var axis: Vector3 = fore.inverse() * (rig.at[figure.mover._hands[i]] - rig.at[arm[1]]).normalized()
	var by := (fore.inverse() * want * (_straight[i] as Quaternion).inverse()).normalized()
	var roll := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w), -PI, PI)
	var bend := (by * Quaternion(axis, -roll)).normalized()
	if bend.w < 0.0:
		bend = -bend
	var over := Vector3(bend.x, bend.y, bend.z).normalized() * bend.get_angle() if bend.w < 0.9999999 else Vector3.ZERO
	if comes or on >= 1.0:
		if absf(roll) > 2.5 and absf(roll - _rolled[i]) > PI: # over the top: the way he can go
			roll += TAU * signf(_rolled[i] - roll)
		if on < 1.0: # and on its way no wrist is bent as far as a shaft may bend it
			over = over.limit_length(lerpf(deg_to_rad(33.0), 1.5, smoothstep(0.65, 0.97, on)))
	else:
		if absf(roll) > 2.4 and absf(_rolled[i]) > 0.3 and signf(roll) != signf(_rolled[i]):
			roll = -roll
		roll = clampf(roll, -1.45, 1.45)
		over = over.limit_length(deg_to_rad(30.0))
	var goes := 1.0 - exp(-(45.0 if comes else 20.0) * _dt)
	var most := 0.78 if comes else 0.6
	if comes: # and is right as it closes
		goes = lerpf(goes, 1.0, smoothstep(0.65, 0.97, on))
		most = lerpf(most, 2.0, smoothstep(0.65, 0.97, on))
	if on >= 1.0: # on the shaft it goes with it
		goes = 1.0
		most = 99.0
	var step: float = clampf((roll - _rolled[i]) * goes, -20.0 * most * _dt, 20.0 * most * _dt)
	_rolled[i] = _rolled[i] + step
	_over[i] = (_over[i] as Vector3) + ((over - _over[i]) * goes).limit_length(11.0 * most * _dt)
	_turns[i] = absf(roll - _rolled[i]) + (over - (_over[i] as Vector3)).length()
	var much: Vector3 = _over[i]
	var now := Quaternion(axis, _rolled[i])
	if much.length() > 0.0001:
		now = Quaternion(much.normalized(), much.length()) * now
	return (fore * now * (_straight[i] as Quaternion)).normalized()


func _learn_fingers() -> void:
	var rig: Rig = figure.mover.rig
	for i in 2:
		var turns := rig.learn(figure.clip(["grip_rear", "grip_lead"][i]))
		_finger_names.append([])
		_hinges.append([])
		for f in 5:
			var finger: String = ("fingers%s" + str(f + 1) if f < 4 else "thumb%s") % "RL"[i]
			var hinge := (turns[rig.id[finger + "a"]] if f == 4 else turns[rig.id["fingers%s3b" % "RL"[i]]]).get_axis().normalized()
			_finger_names[i].append(finger)
			_hinges[i].append([hinge, hinge.cross(rig.stem[rig.id[finger + "b"]].normalized()).normalized()])
	for of: Array in [["held", "grip_rear", "grip_lead"], ["fist", "fist", "fist"], ["open", "open_guard", "open_guard"], ["ease", "", "idle"]]:
		var hands := [[], []]
		for i in 2:
			if of[i + 1] == "":
				continue
			var turns := rig.learn(figure.clip(of[i + 1]))
			for b in rig.loose:
				var name_ := rig.skeleton.get_bone_name(b)
				if name_.trim_prefix("fingers").trim_prefix("tips").trim_prefix("thumb").begins_with("RL"[i]):
					hands[i].append([b, turns[b]])
		_finger[of[0]] = hands
	for its: Array in _finger.ease[1]: # the right hand at ease: the left one in a mirror
		var called := rig.skeleton.get_bone_name(its[0])
		for word: String in ["fingers", "tips", "thumb"]:
			if called.begins_with(word):
				called = word + "R" + called.trim_prefix(word).substr(1)
				break
		var q: Quaternion = its[1]
		_finger.ease[0].append([rig.id[called], Quaternion(q.x, -q.y, -q.z, q.w)])


## [how far beyond the model's own grip each joint of a hand is bent for a shaft that lies `lies` across its palm]
static func _closes(i: int, lies: float) -> Array:
	var at: Array = Grip.LIES
	var n := 0
	while n < at.size() - 2 and lies > float(at[n + 1]):
		n += 1
	var k := clampf((lies - float(at[n])) / (float(at[n + 1]) - float(at[n])), 0.0, 1.0)
	var a: Array = Grip.AT[i][n]
	var b: Array = Grip.AT[i][n + 1]
	var out := []
	for j in a.size():
		out.append(lerpf(a[j], b[j], k))
	return out


## Every finger touches the shaft however it lies in the hand: see tests/motion/bali_fingers.gd.
func _close(m: Mover, i: int, on: float) -> void:
	var by := _closes(i, _haft.lies[i])
	for f in 5:
		var finger: String = _finger_names[i][f]
		var hinge: Vector3 = _hinges[i][f][0]
		for j in 3:
			var bone: int = m.rig.id[finger + "abc"[j]]
			var more := Quaternion(hinge, float(by[f * 4 + j]) * on)
			if j == 0:
				more = more * Quaternion(_hinges[i][f][1] as Vector3, float(by[f * 4 + 3]) * on)
			m.rig.turn[bone] = (more * m.rig.turn[bone]).normalized()


func _fingers(m: Mover, i: int, on: float, how: float) -> void:
	var a: Array = _finger.ease[i]
	var b: Array = _finger["fist" if how > 0.0 else "open"][i]
	var held: Array = _finger.held[i]
	var k := clampf(absf(how), 0.0, 1.0)
	for n in held.size():
		var free: Quaternion = (a[n][1] as Quaternion).slerp(b[n][1], k)
		m.rig.turn[held[n][0]] = free.slerp(held[n][1], smoothstep(0.35, 1.0, on)).normalized()
	if on > 0.35:
		_close(m, i, smoothstep(0.35, 1.0, on))


## The feet: on the ground a move carries them off where they stand and back; in the air it says where they are.
func _legs(m: Mover, poses: Array) -> void:
	var p := _pose
	var air := clampf((p[Moves.TOES].z - 0.15) / 0.85, 0.0, 1.0)
	var walks := clampf(1.0 - m.gait.going * 1.6, 0.0, 1.0)
	var goes := air > 0.0 or move != "" and not m.grounded or move in ["leap", "leaphigh", "jumpkick"] and at > 0.09 or move == "vault" and at > 0.19 or not m.grounded and _flies > 0.0 and _hits < 1.0
	_flies = 1.0 if air > 0.5 else move_toward(_flies, 1.0 if goes else 0.0, _dt / (0.10 if goes or absf(m.speed.x) < absf(m.speed.z) else 0.13))
	var flies := smoothstep(0.0, 1.0, _flies)
	var aside := m.gait.walking and move in ["stuck", "freed", "leap_land"] and absf(m.speed.x) > absf(m.speed.z) # off to the side out of a wide stand
	var now_ := int(m.gait.walking) + 2 * int(m.grounded)
	var other := now_ != _walked
	_walked = now_
	if _flew and _flies < 1.0 and m.grounded and m.gait.walking and m.speed.length() > 2.5 and not move in ["stuck", "freed"]:
		_runs_on(m)
	if aside or m.gait.walking and move == "freed": # no leg waits until it is stretched
		var way_ := Basis(Vector3.UP, m._yaw_was) * Vector3(m.speed.x, 0, m.speed.z).normalized()
		for f: Gait.Foot in m.gait.feet:
			if f.down and (f.spot - m._was).dot(way_) < -0.25 and m.gait.feet[0 if f.right < 0.0 else 1].down:
				f.lift = minf(f.lift, m.gait.clock)
	_flew = _flies >= 1.0
	if _flew and air > 0.0: # and his body is in that stride by the time he comes down
		m.gait.clock += wrapf(0.5 * _ahead(m) - m.gait.clock, -0.5, 0.5) * (1.0 - exp(-9.0 * _dt))
	var near := 0.0
	if m.grounded or air > 0.0:
		_nears = 0.0
	elif m.speed.y < 0.0:
		m._ray.from = m._was + Vector3(0, 0.3, 0)
		m._ray.to = m._was - Vector3(0, 2.5, 0)
		var hit := figure.get_world_3d().direct_space_state.intersect_ray(m._ray)
		var left := (m._was.y - (hit.position as Vector3).y) / -m.speed.y if hit else 9.0
		if left < 0.20:
			_nears = minf(1.0, _nears + (1.0 - _nears) * _dt / maxf(left, _dt))
		near = smoothstep(0.0, 1.0, _nears)
	for i in 2:
		var f := m.gait.feet[i]
		var home := Moves.FOOT_R if i == 0 else Moves.FOOT_L
		var high: float = poses[i][0].y - 0.32
		if high > 0.0 and not m.grounded and air <= 0.0: # in a long fall his legs trail behind him, but no knee comes up to the shaft
			poses[i][0].y = 0.32 + 0.12 * (1.0 - exp(-high / 0.12))
		if near > 0.0: # out of a jump his legs reach for the ground
			poses[i][0].y = lerpf(poses[i][0].y, f.ankle.y + 0.05, near)
		# a step that is told halfway to end elsewhere (he stops, he jumps) goes over to there and does not begin anew
		var raw: Vector3 = poses[i][0]
		if other and flies <= 0.0 and (f.s < 0.95 or not m.grounded) and (_shown[i] as Vector3).is_finite():
			_kinks[i] = ((_shown[i] as Vector3) + (_pace[i] as Vector3) * 0.6 - raw).limit_length(1.2)
		elif other and m.grounded and not m.gait.walking and flies <= 0.0 and (_shown[i] as Vector3).is_finite():
			var wrong: Vector3 = _shown[i] - raw # its step was as good as done when he stopped: it stands where it came down
			wrong.y = 0.0
			if wrong.length() > 0.08:
				f.spot += Basis(Vector3.UP, m._yaw_was) * wrong
				raw += wrong
		var left_: Vector3 = _kinks[i]
		_kinks[i] = left_ * exp(-15.0 * _dt)
		if m.grounded: # and over the ground, not along it
			left_.y = maxf(left_.y, clampf((Vector2(left_.x, left_.z).length() - 0.004) * 1.2, 0.0, 0.06))
		if m.grounded and (aside or not m.gait.walking) and flies <= 0.0 and air <= 0.0 and f.s < 1.0 and (_shown[i] as Vector3).is_finite(): # and when he stops it goes no harder than a leg can
			var by := raw + left_ - (_shown[i] as Vector3) - (_pace[i] as Vector3)
			var most := (180.0 if move == "vault" else 160.0) * _dt * _dt
			if by.length() > most:
				var less := by - by.normalized() * most
				left_ -= less
				_kinks[i] -= less * exp(-15.0 * _dt)
		poses[i][0] = raw + left_
		_pace[i] = (poses[i][0] as Vector3) - (_shown[i] as Vector3) if (_shown[i] as Vector3).is_finite() else Vector3.ZERO
		_shown[i] = poses[i][0]
		var off := p[Moves.FR + i] - home
		if flies > 0.0: # the gait would run after him at the speed he flies: he comes down as he stands in the guard
			var spot_ := home + Vector3(0, f.ankle.y, 0)
			if m.grounded: # a slope is a slope
				spot_.y += m._floor_at(m._was + Basis(Vector3.UP, m._yaw_was) * home, m._was.y) - m._was.y
			poses[i][0] = (poses[i][0] as Vector3).lerp(spot_, flies)
			poses[i][1] = (poses[i][1] as Quaternion).slerp(Quaternion(Vector3.UP, float(m.style.turned) - f.right * float(m.style.toes)), flies)
		var ground := off * lerpf(walks, 1.0, flies)
		var hurries := Vector2(ground.x - _soles[i].x, ground.z - _soles[i].z).length() / _dt
		_soles[i] = ground
		_steps[i] = lerpf(_steps[i], clampf((hurries - 0.12) * 0.045, 0.0, 0.055) * (1.0 - air), 1.0 - exp(-45.0 * _dt)) # no foot is pushed over the ground
		ground.y = maxf(ground.y, _steps[i])
		if goes and _flies < 1.0 and m.gait.going > 0.1 and _leaping():
			ground.y += 0.06 * sin(PI * _flies)
		poses[i][0] += ground
		if air <= 0.0:
			if flies > 0.5 and not m.grounded:
				_finds(m, f, home)
			continue
		var turn := Quaternion(Vector3.UP, -f.right * 0.10) * Quaternion(Vector3.RIGHT, -float(p[Moves.TOES][i]))
		var spot := p[Moves.FR + i]
		if _leap_up != 0.0 and _leaping(): # legs and all, along the way he flies
			var hips := m.rig.at[0]
			spot = hips + Quaternion(Vector3.RIGHT, _leap_up * 0.8) * (spot - hips)
			turn = Quaternion(Vector3.RIGHT, _leap_up * 0.8) * turn
		poses[i][0] = (poses[i][0] as Vector3).lerp(spot + Vector3(0, 0.07, 0) + turn * Vector3(0, 0.035, 0), air)
		poses[i][1] = (poses[i][1] as Quaternion).slerp(turn, air)
		_finds(m, f, home)
		f.down = m.grounded and air < 0.5


## Out of the air at a run: the foot that is ahead has just come down, the other one is on its way past it.
func _runs_on(m: Mover) -> void:
	var g := m.gait
	var ahead := _ahead(m)
	var f := g.feet[ahead]
	var behind := g.feet[1 - ahead]
	f.land = floorf(g.clock) + 1.0 + 0.5 * ahead
	g.clock = f.land + 0.06
	f.down = true
	f.lift = f.land + g.duty
	behind.down = false
	behind.s = 0.0
	behind.from = behind.spot
	behind.from_yaw = behind.yaw
	behind.from_heel = behind.heel
	behind.began = g.clock
	behind.land = f.land + 0.5
	behind.lift = behind.land + g.duty


func _ahead(m: Mover) -> int:
	var way := Basis(Vector3.UP, m._yaw_was) * Vector3(m.speed.x, 0, m.speed.z)
	return 0 if m.gait.feet[0].spot.dot(way) > m.gait.feet[1].spot.dot(way) else 1


## The ground finds his feet as he stands in the guard.
func _finds(m: Mover, f: Gait.Foot, home: Vector3) -> void:
	var yaw: float = m._yaw_was
	f.yaw = yaw + float(m.style.turned) - f.right * float(m.style.toes)
	f.spot = m._was + Basis(Vector3.UP, yaw) * home - Basis(Vector3.UP, f.yaw) * Vector3(0, 0, f.ankle.z)
	f.spot.y = m._floor_at(f.spot, m._was.y) if m.grounded else m._was.y
	f.up = 0.0
	f.heel = 0.0
	f.s = 1.0
	f.down = false


func _show_spear() -> void:
	var has := not seen or not seen.empty or move == "grip" and _from_world_k > 0.0
	if spear.visible and not has:
		_let_go = catches()
	spear.visible = has
	if move != "grip":
		_from_world_k = 0.0


# ---- down

func _on_down() -> void:
	move = ""
	if not spear.visible:
		_topple = {}
		return
	var now := spear.global_transform.orthonormalized()
	spear.top_level = true
	spear.global_transform = now
	for mi: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
		if mi.get_blend_shape_count() == 2:
			mi.set_blend_shape_value(0, 0.0)
			mi.set_blend_shape_value(1, 0.0)
	_topple = {"v": Vector3.UP * 0.4 + figure.global_basis * Vector3(0.7, 0, -0.2), "spin": figure.global_basis * Vector3(-0.5, 0.5, -0.9), "lies": 0.0}


## Nobody holds it: a long stick that falls about its middle, meets the ground with one end, and lies down.
func _drop(dt: float) -> void:
	if _topple.is_empty() or dt <= 0.0 or _topple.lies > 0.4:
		return
	var ground: float = figure.global_position.y + 0.022
	var now := spear.global_transform
	var middle := now * Vector3(0, 1.10, 0)
	var v: Vector3 = _topple.v
	var spin: Vector3 = _topple.spin
	for n in 3:
		var h := dt / 3.0
		v += Vector3.DOWN * 13.0 * h
		middle += v * h
		var y := now.basis.y
		if spin.length() > 0.001:
			now.basis = Basis(spin.normalized(), spin.length() * h) * now.basis
		y = now.basis.y
		for end: float in [-1.10, 1.05]:
			var low := middle.y + y.y * end - ground
			if low < 0.0:
				var arm := y * end
				var falls := (v + spin.cross(arm)).y
				middle.y -= low * 0.6
				if falls < 0.0: # that end stops, the other one goes on down
					var side := arm.cross(Vector3.UP)
					var push := -falls * 1.18 / (1.0 + side.length_squared() / 0.42)
					v += Vector3.UP * push
					spin += side * push / 0.42
				v *= Vector3(0.96, 1.0, 0.96)
				spin *= 0.97
	now.origin = middle - now.basis.y * 1.10
	spear.global_transform = now.orthonormalized()
	_topple.v = v
	_topple.spin = spin
	var ends := [middle.y - now.basis.y.y * 1.10 - ground, middle.y + now.basis.y.y * 1.05 - ground]
	_topple.lies = _topple.lies + dt if maxf(ends[0], ends[1]) < 0.02 else 0.0


func _on_back() -> void:
	spear.top_level = false
	_topple = {}
	_haft.clear()
	move = ""
	_round = false
	_grasp = 1.0
	_holds = [1.0, 1.0]
	_busy = 9.0
	_poles = [Vector3.ZERO, Vector3.ZERO]
	_goals = [Vector3.INF, Vector3.INF]
	_slips = [Vector3.ZERO, Vector3.ZERO]
	_slips_v = [Vector3.ZERO, Vector3.ZERO]
	_hand_was = [Quaternion.IDENTITY, Quaternion.IDENTITY]
	_elbow_was = [Vector3.INF, Vector3.INF]
	_wrist_was = [Vector3.INF, Vector3.INF]
	_pose = Moves.stands.guard.duplicate()
	_off.fill(Vector3.ZERO)
	_off_v.fill(Vector3.ZERO)
	_speed_of.fill(Vector3.ZERO)


## The view steps out of his eyes and finds him already doing it.
func wake() -> void:
	figure.mover.reset()
	_on_back()


## His knees go, he is down on them a moment, and falls over backwards, the right arm flung out.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.18, 0, -0.14, 0.03], [0.42, 0, -0.47, 0.03], [0.58, 0.01, -0.45, 0.03], [0.94, 0.03, -0.85, 0.16], [1.05, 0.03, -0.825, 0.18], [1.20, 0.03, -0.87, 0.18]],
		"hips": [[0, 0, 0, 0], [0.18, 8, 0, 0], [0.42, 2, -6, 0], [0.60, 12, -8, -2], [0.94, 78, -10, -4], [1.05, 75, -10, -4], [1.20, 83, -10, -4]],
		"spine": [[0, 0, 0, 0], [0.18, 10, 0, 0], [0.42, -12, 0, 0], [0.64, 2, 0, -3], [0.94, 5, 0, -4], [1.20, 1, 0, -4]],
		"chest": [[0, 0, 0, 0], [0.16, 14, 0, 0], [0.42, -14, 0, 0], [0.66, 6, -6, -3], [0.94, 8, -8, -4], [1.20, 3, -6, -4]],
		"neck": [[0, 0, 0, 0], [0.16, 10, 0, 0], [0.46, -18, 0, 0], [0.72, 8, 0, 0], [0.96, -10, -4, 0], [1.20, -4, -8, 0]],
		"head": [[0, 0, 0, 0], [0.16, 10, 0, 0], [0.48, -22, 0, 0], [0.75, 10, 0, 0], [0.98, -8, -10, 0], [1.24, 2, -34, 0]],
		"thighR": [[0, 0, 0, 0], [0.18, 24, 0, 0], [0.42, 6, 0, 3], [0.60, 2, 0, 3], [0.94, 24, 0, 6], [1.20, 14, 0, 9]],
		"shinR": [[0, 0, 0, 0], [0.18, -54, 0, 0], [0.42, -106, 0, 0], [0.60, -104, 0, 0], [0.94, -30, 0, 0], [1.20, -8, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.18, 32, 0, 0], [0.42, 10, 0, -5], [0.60, 6, 0, -5], [0.94, 54, 0, -12], [1.20, 48, 0, -20]],
		"shinL": [[0, 0, 0, 0], [0.18, -62, 0, 0], [0.42, -108, 0, 0], [0.60, -104, 0, 0], [0.94, -74, 0, 0], [1.20, -68, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.42, -40, 0, 0], [1.20, -28, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.42, -40, 0, 0], [1.20, -14, 0, 0]],
		"upperarmR": [[0, 34, 0, 10], [0.18, 20, 0, 16], [0.46, 8, 0, 8], [0.70, 60, 0, 14], [0.94, 122, 0, 14], [1.20, 166, 0, 24]],
		"forearmR": [[0, 60, 0, 0], [0.46, 14, 0, 0], [0.80, 30, 0, 0], [1.20, 18, 0, 0]],
		"upperarmL": [[0, 40, 0, -10], [0.18, 24, 0, -18], [0.46, 6, 0, -8], [0.74, 24, 0, -30], [0.96, -2, 0, -46], [1.20, -14, 0, -42]],
		"forearmL": [[0, 60, 0, 0], [0.46, 14, 0, 0], [0.86, 30, 0, 0], [1.20, 16, 0, 0]],
		"layR": [[0, 0, 0.26, 0.42], [0.92, 0, 0.26, 0.42], [1.12, 1, 0.28, 0.40], [1.17, 0.9, 0.28, 0.40], [1.24, 1, 0.28, 0.40]],
		"layL": [[0, 0, -0.42, -0.16], [0.96, 0, -0.42, -0.16], [1.18, 1, -0.44, -0.12], [1.23, 0.9, -0.44, -0.12], [1.30, 1, -0.44, -0.12]], # they come down after his back
		"coatFR": [[0, 0, 0, 0], [0.42, 24, 0, 0], [0.94, 8, 0, 0], [1.20, 4, 0, 0]], "coatFL": [[0, 0, 0, 0], [0.42, 24, 0, 0], [0.94, 32, 0, 0], [1.20, 28, 0, 0]],
		"coatBR": [[0, 0, 0, 0], [0.42, -24, 0, 0], [1.20, 0, 0, 0]], "coatBL": [[0, 0, 0, 0], [0.42, -24, 0, 0], [1.20, 0, 0, 0]],
	})
	return _fall
