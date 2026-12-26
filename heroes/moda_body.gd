extends "res://motion/actor.gd"
## Moda's body: the modelled figure for others, and in his own view the gun arm that comes in from the right
## and the left hand, which is only there when it does something. His right arm is the gun, so nothing of it
## reaches for a hand: the upper arm is set, the forearm is pointed, the barrels turn.
## heroes/moda_look.gd owns it. How he moves: MOTION.md

const Minigun := preload("res://abilities/moda_minigun.gd")
const Springs := preload("res://motion/springs.gd")
const Rig := preload("res://motion/rig.gd")
const M := Mover
const ENDS := {Kit.ALT: 0.8, Kit.ONE: 1.05, Kit.ULTIMATE: 1.75}
# the gun as the model stands: along the barrels from the elbow, from them down to the shotgun, and the two mouths
const ALONG := Vector3(0.290, -0.745, -0.600)
const UNDER := Vector3(-0.185, -0.661, 0.727)
const MOUTH := Vector3(1.162, 0.269, -0.720)
const UNDER_MOUTH := Vector3(1.015, 0.322, -0.317)
const TURNS := 3.0 # of the barrels a second
const UPPER := Vector3(0.30, -0.93, 0.10) # where the upper arm points, for others: out and down
const OWN_ELBOW := Vector3(0.51, -0.44, -0.38) # his own view: the motor, from the eyes
const OWN_UPPER := Vector3(-0.25, 0.20, -0.95) # and the arm comes to it from behind him
const OWN_AIM := Vector3(0.035, 0.11, -0.32) # up and to the left, so the barrels look at what he looks at; and rolled
const OWN_SIZE := 0.82
const AWAY := Vector3(-0.50, -0.95, -0.25) # his left hand when it is not wanted

static var _seen_moves := {}
static var _own_moves := {}
static var _fall := {}
static var _meshes := {} # the glb's mesh -> the same with the barrels marked

var steaming := false

var _spin := 0.0 # how fast the barrels go, 0..1
var _turned := 0.0 # and how far round they are
var _raise := 0.0 # 1: the gun is up where he looks, 0: it hangs heavy
var _sag := 0.0 # it steams
var _kick := 0.0
var _blast := 0.0 # seconds the shotgun's mouth is still the one in use
var _load := 0.0 # pulled back before the shotgun goes
var _roar := 0.0
var _was_into := -1.0
var _heat := 0.0 # how red the barrels are now
var _firing := false
var _swing := Springs.Spring.new(1.6, 0.36) # the gun comes after him: pitch, yaw
var _yaw_was := INF
var _pitch_was := 0.0
var _bones := {}
var _gun: Node3D # on the forearm
var _mouths: Array[Vector3] = [] # in its space


func _ready() -> void:
	_make("moda")
	var sk := figure.skeleton
	for b: String in ["shoulderR", "upperarmR", "forearmR", "barrels"]:
		_bones[b] = sk.find_bone(b)
	for mi: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.skin:
			mi.mesh = _marked(mi.mesh, sk, mi.skin)
	_gun = figure.mark("forearmR")
	var back := sk.get_bone_global_rest(_bones.forearmR).affine_inverse()
	_mouths = [back * MOUTH, back * UNDER_MOUTH]
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.from_scale(Vector3.ONE * OWN_SIZE), Vector3(0, -1.64, -0.02) * OWN_SIZE)
		h.elbows = [Vector3(0.8, -0.7, 0.3), Vector3(-0.8, -0.7, 0.2)]
		h.firm[1] = 1.0
		h.shoulders[1] = Vector3(-0.80, -0.92, -0.38) # under the picture: the arm is huge, only its end is wanted
	else:
		figure.mover.hang = _arm
	_learn()


## The glb's mesh with the barrels marked in UV2 for the heat shader: x is 1 on them, y runs from the motor
## end to the muzzles. Read off the bone they turn with, so it needs nothing of the model's paint. Made once.
static func _marked(was: ArrayMesh, sk: Skeleton3D, skin: Skin) -> ArrayMesh:
	if _meshes.has(was):
		return _meshes[was]
	var bone := sk.find_bone("barrels")
	var bind := -1
	for i in skin.get_bind_count():
		var named := skin.get_bind_name(i)
		if (sk.find_bone(named) if named else skin.get_bind_bone(i)) == bone:
			bind = i
	var origin := sk.get_bone_global_rest(bone).origin
	var along := ALONG.normalized()
	var now := ArrayMesh.new()
	for s in was.get_surface_count():
		var a := was.surface_get_arrays(s)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / points.size()
		var marks := PackedVector2Array()
		marks.resize(points.size())
		var least := INF
		var most := -INF
		for i in points.size():
			var held := 0.0
			for k in per:
				if bones[i * per + k] == bind:
					held += weights[i * per + k]
			var t := (points[i] - origin).dot(along)
			marks[i] = Vector2(held, t)
			if held > 0.5:
				least = minf(least, t)
				most = maxf(most, t)
		for i in points.size():
			marks[i].y = clampf((marks[i].y - least) / maxf(0.01, most - least), 0.0, 1.0) if marks[i].x > 0.0 else 0.0
		a[Mesh.ARRAY_TEX_UV2] = marks
		# the lighter versions for far off, as the import made them
		var lods := {}
		for lod: Dictionary in RenderingServer.mesh_get_surface(was.get_rid(), s).get("lods", []):
			var data: PackedByteArray = lod.index_data
			var index := PackedInt32Array()
			if points.size() <= 0x10000:
				index.resize(data.size() / 2)
				for i in index.size():
					index[i] = data.decode_u16(i * 2)
			else:
				index = data.to_int32_array()
			lods[lod.edge_length] = index
		now.add_surface_from_arrays(was.surface_get_primitive_type(s), a, [], lods,
			Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		now.surface_set_material(s, was.surface_get_material(s))
	_meshes[was] = now
	return now


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# pulls the arm back into his side, and the blast throws it
		Kit.ALT: Keys.table({
			M.TW: [[0, 0, 0, 0], [0.20, 0.03, -0.20, 0], [0.26, 0.05, -0.20, 0], [0.33, 0.24, 0.04, 0], [0.8, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.20, 0, -0.05, 0.03], [0.33, 0, -0.04, 0.09], [0.8, 0, 0, 0]]}),
		# the left hand up with the shield, and down with all of him: it stands when the hand is down
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.07, 0, 1, 0], [0.70, 0, 1, 0], [1.05, 0, 0, 0]],
			M.HL: [[0, -0.75, -0.55, -0.15], [0.24, -0.55, 0.66, -0.12], [0.29, -0.52, 0.62, -0.35], [0.36, -0.36, -0.60, -0.72], [0.66, -0.38, -0.64, -0.68], [1.05, -0.75, -0.60, -0.15]],
			M.RL: [[0, 0, 0, 0], [0.24, 1.3, 0, 0], [0.36, -0.2, 0, 0], [1.05, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.24, 0.24, -0.20, 0], [0.37, -0.40, 0.18, 0], [0.66, -0.30, 0.12, 0], [1.05, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.24, 0, 0.04, 0.03], [0.37, 0, -0.17, -0.07], [0.66, 0, -0.14, -0.05], [1.05, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.24, 0.18, 0, 0], [0.40, -0.10, 0, 0], [1.0, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.10, 0, 1, 0], [0.85, 0, 1, 0], [1.05, 0, 0, 0]]}),
		# fist up, chest out, head back
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.20, 0, 1, 0], [1.40, 0, 1, 0], [1.75, 0, 0, 0]],
			M.HL: [[0, -0.75, -0.55, -0.15], [0.35, -0.85, 0.20, -0.20], [0.62, -0.62, 0.70, -0.10], [0.80, -0.70, 0.46, -0.16], [0.98, -0.60, 0.76, -0.08], [1.30, -0.62, 0.72, -0.08], [1.75, -0.75, -0.55, -0.15]],
			M.TW: [[0, 0, 0, 0], [0.40, -0.18, -0.15, 0], [1.0, 0.44, 0.08, 0], [1.32, 0.40, 0.08, 0], [1.75, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.40, 0, -0.12, 0], [1.0, 0, 0.03, -0.03], [1.75, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.40, -0.15, 0, 0], [1.0, 0.42, 0, 0], [1.32, 0.42, 0, 0], [1.75, 0, 0, 0]],
			M.FI: [[0, 0, 0, 0], [0.20, 0, 1, 0], [1.40, 0, 1, 0], [1.75, 0, 0, 0]]}),
		# looks down at the gun, gives it a turn, rolls the stiff out of his neck
		"idle": Keys.table({
			M.HD: [[0, 0, 0, 0], [0.5, -0.30, -0.50, 0], [1.4, -0.30, -0.54, 0], [1.9, 0.10, 0.20, 0.30], [2.4, 0.10, -0.15, -0.30], [3.1, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.5, -0.04, -0.14, 0], [1.4, -0.04, -0.14, 0], [2.0, 0.10, 0, 0], [3.1, 0, 0, 0]]}),
	}
	_own_moves = {
		# the gun is drawn back before the blast throws it
		Kit.ALT: Keys.table({
			M.GP: [[0, 0, 0, 0], [0.22, 0.02, -0.01, 0.12], [0.30, 0.02, 0.02, 0.10], [0.8, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.22, -0.02, -0.02, 0.06], [0.8, 0, 0, 0]]}),
		Kit.ONE: Keys.table({
			M.HL: [[0, -0.60, -1.0, -0.50], [0.24, -0.46, -0.02, -0.80], [0.29, -0.44, -0.04, -0.88], [0.36, -0.30, -0.38, -0.92], [0.66, -0.31, -0.40, -0.90], [1.05, -0.60, -1.0, -0.50]],
			M.GP: [[0, 0, 0, 0], [0.24, 0.05, -0.02, 0], [0.38, 0.06, -0.10, 0], [0.66, 0.05, -0.08, 0], [1.05, 0, 0, 0]]}),
		Kit.ULTIMATE: Keys.table({
			M.HL: [[0, -0.60, -1.0, -0.50], [0.35, -0.62, -0.34, -0.70], [0.62, -0.46, -0.05, -0.72], [0.80, -0.49, -0.15, -0.70], [0.98, -0.44, -0.01, -0.72], [1.30, -0.46, -0.03, -0.72], [1.75, -0.60, -1.0, -0.50]],
			M.GP: [[0, 0, 0, 0], [0.62, 0.10, -0.08, 0], [1.30, 0.10, -0.08, 0], [1.75, 0, 0, 0]],
			M.GR: [[0, 0, 0, 0], [0.62, 0.22, -0.30, 0], [1.30, 0.22, -0.30, 0], [1.75, 0, 0, 0]]}),
	}


func set_crew(friend: bool) -> void:
	set_rim(Desiri.rim(friend))


## Where shots leave: the end of the barrels, or the shotgun's mouth under them while that one fires.
func muzzle() -> Vector3:
	return _gun.global_transform * _mouths[1 if _blast > 0.0 else 0]


func kick(hard := 1.0) -> void:
	_kick = minf(1.0, _kick + 0.35 * hard)
	if _own:
		figure.hands.kick(Vector3(0, 0, 0.16) * hard, Vector3(0.20, 0, 0) * hard)


## How red the barrels are to be, 0..1 (Minigun.glow). Gone at once when he is not alive.
func set_heat(wanted: float, dt: float) -> void:
	var next := 0.0 if not player.alive else lerpf(_heat, wanted, 1.0 - exp(-12.0 * dt))
	if absf(next - wanted) < 0.002:
		next = wanted
	if next == _heat:
		return
	_heat = next
	for mi: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("heat", _heat)


## `slot` and `phase` of what he does, `t` seconds into it, `shown`: the bits of Minigun.shown().
func show_act(slot: int, phase: int, t: float, dt: float, shown := 0) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	steaming = shown & Minigun.STEAMING != 0
	_firing = shown & Minigun.FIRING != 0
	var spinning := shown & Minigun.SPINNING != 0
	var winding := phase == W and slot == Kit.ALT
	_spin = move_toward(_spin, 1.0 if spinning else 0.0, dt / (0.6 if spinning else 0.35))
	_turned = fposmod(_turned + _spin * TURNS * TAU * dt, TAU)
	_raise = move_toward(_raise, 1.0 if spinning or _clip == Kit.ALT and into >= 0.0 else 0.0, dt * (6.0 if spinning or winding else 2.0))
	_sag = move_toward(_sag, 1.0 if steaming else 0.0, dt * 3.0)
	_kick = move_toward(_kick, 0.0, dt * 4.5)
	_load = smoothstep(0.0, 0.2, t) if winding else move_toward(_load, 0.0, dt * 12.0)
	_blast = 0.45 if winding else maxf(0.0, _blast - dt)
	if _clip == Kit.ALT and into >= 0.25 and _was_into >= 0.0 and _was_into < 0.25:
		_thrown()
	_was_into = into if _clip == Kit.ALT else -1.0
	_roar = smoothstep(0.25, 0.6, into) * (1.0 - smoothstep(1.3, 1.7, into)) if _clip == Kit.ULTIMATE else 0.0
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	var moves := _own_moves if _own else _seen_moves
	if not _live(dt, _falls()):
		if _own:
			var down := clampf(_fallen * 2.0, 0.0, 1.0)
			c[M.HL] = AWAY
			figure.hands.step(player, dt, down)
			_draw_gun(down)
		else:
			_on_floor()
		return
	if into >= 0.0 and moves.has(_clip):
		_play(c, moves[_clip], into)
	if _own:
		_draw_own(c, into, dt)
	else:
		_seen(c, dt)


## Dead, the barrels come to lie on the floor and not in it.
func _on_floor() -> void:
	var r := figure.mover.rig
	var f: int = _bones.forearmR
	var way := r.bent[f] * ALONG.normalized()
	var least := clampf((0.30 - r.at[f].y) / 1.25, -1.0, 0.1)
	if way.y >= least:
		return
	var flat := Vector3(way.x, 0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.05 else Vector3.FORWARD
	r.spin(f, Quaternion(way, flat * sqrt(1.0 - least * least) + Vector3.UP * least))
	r.finish()


## The blast throws him.
func _thrown() -> void:
	_kick = 1.0
	if _own:
		figure.hands.kick(Vector3(0.1, 0.35, 1.3), Vector3(1.6, 0.3, -0.5))
	else:
		figure.mover.shove(Vector3(2.4, -1.2, 0), 0.5)


func _draw_own(c: PackedVector3Array, into: float, dt: float) -> void:
	var h := figure.hands
	var wanted := into >= 0.0 and (_clip == Kit.ONE or _clip == Kit.ULTIMATE)
	h.rig.show_bone("upperarmL", 1.0 if wanted else 0.0)
	if not wanted:
		c[M.HL] = AWAY
	c[M.HR] = Vector3(0.5, -0.8, -0.3) # not seen: the gun is set after
	# the palm out with the shield, then down on it; a fist for the war cry
	if _clip == Kit.ULTIMATE:
		h.fist(1, 80, 98, 58, 66)
		c[M.FI] = Vector3(0, 1, 0)
		h.grip(1, Vector3(0.15, 1.0, -0.10), Vector3(1.0, -0.1, 0.25))
	else:
		h.fist(1, 0, 0, 0, 0)
		var down := smoothstep(0.27, 0.36, into) if _clip == Kit.ONE else 0.0
		h.grip(1, Vector3(0.15, 1.0, -0.3).lerp(Vector3(0.2, 0.1, -1.0), down), Vector3(-1.0, 0.15, 0.0))
	h.step(player, dt)
	_draw_gun(0.0)


## The gun arm in his own view, laid where it goes after the hands are done.
func _draw_gun(dying: float) -> void:
	var h := figure.hands
	var r := h.rig
	var c := h.c
	var d := dying * dying
	var fall := Transform3D(Basis.from_euler(Vector3(-0.9 * d, 0.3 * d, 0.7 * d)), Vector3(0.05, -0.75, 0.12) * d)
	var shake := Vector3(sin(_clock * 71.0), sin(_clock * 93.0), 0) * (0.006 if _firing else 0.0)
	var spot := fall * (h.moved * (OWN_ELBOW + c[M.GP] + shake + Vector3(0.0, -0.07 * _sag, 0.04 * _kick)))
	var carried := (fall.basis * h.moved.basis).get_rotation_quaternion()
	var back := h.base.basis.get_rotation_quaternion().inverse()
	var turn := back * carried * Rig.euler(c[M.GR] + OWN_AIM + Vector3(-0.20 * _sag, 0, 0)) * _along_front()
	var upper := Quaternion(_rest_upper(r), back * (carried * OWN_UPPER.normalized()))
	var a: int = _bones.upperarmR
	var f: int = _bones.forearmR
	r.turn[f] = upper.inverse() * turn
	r.turn[_bones.barrels] = Quaternion(ALONG.normalized(), _turned)
	r.bent[a] = upper
	r.put(a, h.base.affine_inverse() * spot - upper * r.stem[f])
	r.below(a)
	r.finish()


func _rest_upper(r: Rig) -> Vector3:
	return r.stem[_bones.forearmR].normalized()


## From the gun as modelled to pointing ahead, the shotgun under it.
static func _along_front() -> Quaternion:
	var along := ALONG.normalized()
	var under := (UNDER - along * UNDER.dot(along)).normalized()
	var was := Basis(along, under, along.cross(under))
	var now := Basis(Vector3.FORWARD, Vector3.DOWN, Vector3.FORWARD.cross(Vector3.DOWN))
	return (now * was.inverse()).get_rotation_quaternion()


func _seen(c: PackedVector3Array, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var idle := _fidget(dt, _calm(), 3.1)
	if idle >= 0.0:
		_play(c, _seen_moves.idle, idle)
		if idle > 0.6 and idle < 1.1:
			_turned = fposmod(_turned + dt * 7.0, TAU)
	if ending != 0:
		var k := smoothstep(0.0, 0.8, _end_t)
		if ending > 0: # the fist and the gun up, pumped
			var pump := maxf(0.0, sin(maxf(0.0, _end_t - 0.7) * TAU * 1.3))
			c[M.HL] = Vector3(-0.66, lerpf(0.40, 0.78, pump), -0.10)
			c[M.WT] = Vector3(0, k, 0)
			c[M.FI] = Vector3(0, 1, 0)
			c[M.TW] += Vector3(0.28, 0.08 * sin(_end_t * 4.0), 0) * k
			c[M.HD] += Vector3(0.25, 0, 0) * k
			_roar = k * (0.6 + 0.4 * pump)
		else:
			c[M.TW] += Vector3(-0.32, 0, 0) * k
			c[M.HD] += Vector3(-0.45, 0.2 * sin(_end_t * 1.4), 0) * k
			c[M.HIP] += Vector3(0, -0.14, 0.04) * k
			_sag = k
	# the gun is heavy: it comes round after him, and drops with each step
	var yaw := figure.global_rotation.y
	var pitch: float = player.head.rotation.x
	if _yaw_was == INF:
		_yaw_was = yaw
		_pitch_was = pitch
	var rate := Vector2(pitch - _pitch_was, angle_difference(_yaw_was, yaw)) / maxf(dt, 0.001)
	_yaw_was = yaw
	_pitch_was = pitch
	var step := sin(TAU * m.gait.clock * 2.0 - 1.2) * m.gait.going
	_swing.step(Vector3(clampf(-rate.x * 0.05, -0.2, 0.2) + step * 0.06, clampf(-rate.y * 0.05, -0.3, 0.3), 0), minf(dt, 0.05))
	m.step(pitch, dt)


## The gun arm for others: set before the body is worked out.
func _arm(m: Mover) -> void:
	var r := m.rig
	var pitch: float = player.head.rotation.x
	var up := lerpf(pitch * 0.6 - 0.30, pitch, _raise) - 0.45 * _sag + 0.07 * _kick + _swing.x.x * (1.0 - 0.7 * _raise) + 0.55 * _roar
	var side := _swing.x.y * (1.0 - 0.7 * _raise) - 0.55 * _roar - 0.04 * (1.0 - _raise)
	var shake := Vector2(sin(_clock * 71.0), sin(_clock * 93.0)) * (0.012 if _firing else 0.0)
	var aim := Quaternion(Vector3.UP, side + shake.x) * Quaternion(Vector3.RIGHT, clampf(up, -1.15, 1.25) + shake.y) * _along_front()
	# the upper arm goes with it a little: forward when he aims up, back before the blast, out for the war cry
	var way := UPPER + Vector3(0.45 * _roar, 0.30 * _roar, -0.35 * maxf(0.0, up) - 0.25 * _raise + 0.45 * _load + 0.12 * _kick)
	var upper := Quaternion(_rest_upper(r), way.normalized())
	var a: int = _bones.upperarmR
	var over := r.turn[0] * r.turn[1] * r.turn[2] * r.turn[_bones.shoulderR]
	r.turn[a] = over.inverse() * upper
	r.turn[_bones.forearmR] = upper.inverse() * aim
	r.turn[_bones.barrels] = Quaternion(ALONG.normalized(), _turned)


## Down on his knees, then onto the gun, and the drum comes after.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.30, 0, -0.30, 0.02], [0.55, 0, -0.34, 0.0], [0.90, 0, -0.55, -0.34], [1.05, 0, -0.52, -0.38], [1.25, 0, -0.60, -0.42]],
		"hips": [[0, -4, 0, 0], [0.30, 6, 0, 0], [0.55, -6, 0, 0], [0.90, -72, 6, 6], [1.05, -66, 6, 6], [1.25, -76, 6, 6]],
		"spine": [[0, 8, 0, 0], [0.30, 14, 0, 0], [0.55, -8, 0, 0], [0.90, 6, 0, 0], [1.25, 0, 0, 0]],
		"chest": [[0, 10, 8, 0], [0.30, 16, 10, 0], [0.55, -10, 0, 0], [0.90, 10, -8, 0], [1.05, -2, -8, 0], [1.25, 4, -8, 0]],
		"neck": [[0, 14, 0, 0], [0.30, 20, 0, 0], [0.55, -10, 0, 0], [0.90, 24, 16, 0], [1.3, 14, 26, 0]],
		"head": [[0, 14, 0, 0], [0.30, 22, 0, 0], [0.55, -14, 0, 0], [0.90, 20, 20, 0], [1.3, 10, 30, 0]],
		"thighR": [[0, 14, 0, 0], [0.30, 44, 0, 6], [0.55, 40, 0, 8], [0.90, 2, 0, 12], [1.25, 2, 0, 12]],
		"shinR": [[0, -24, 0, 0], [0.30, -100, 0, 0], [0.55, -100, 0, 0], [0.90, -30, 0, 0], [1.25, -20, 0, 0]],
		"thighL": [[0, 20, 0, 0], [0.30, 52, 0, -8], [0.55, 46, 0, -10], [0.90, 22, 0, -16], [1.25, 20, 0, -18]],
		"shinL": [[0, -30, 0, 0], [0.30, -108, 0, 0], [0.55, -104, 0, 0], [0.90, -60, 0, 0], [1.25, -56, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.5, -30, 0, 0], [1.25, -40, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.5, -30, 0, 0], [1.25, -36, 0, 0]],
		"upperarmR": [[0, 14, 0, 6], [0.30, 0, 0, 8], [0.55, 6, 0, 8], [0.90, 60, 0, 6], [1.25, 68, 0, 6]],
		"forearmR": [[0, 10, 0, 0], [0.30, -12, 0, 0], [0.55, -4, 0, 0], [0.90, 34, 0, 0], [1.25, 30, 0, 0]],
		"upperarmL": [[0, 30, 0, -20], [0.30, 16, 0, -28], [0.55, 40, 0, -24], [0.90, 80, 0, -40], [1.25, 68, 0, -50]],
		"forearmL": [[0, 30, 0, 0], [0.30, 20, 0, 0], [0.55, 40, 0, 0], [0.90, 40, 0, 0], [1.25, 50, 0, 0]],
		"layL": [[0, 0, 0, 0], [0.55, 0, -0.40, -0.45], [1.10, 1, -0.30, -0.50]], # the hand flat on the ground beside him
	})
	return _fall
