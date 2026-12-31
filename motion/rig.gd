extends RefCounted
## A skeleton posed by plain arithmetic, once a frame. Every bone has a turn in the figure's own axes
## (x right, y up, z back), counted from how the model stands: turn.x > 0 leans back or lifts a limb to the
## front, turn.y > 0 turns left, turn.z > 0 tilts to the left. run() works out where everything is, limb()
## bends arms and legs to a spot, finish() hands the result to the engine. Nothing in between touches the engine.

var skeleton: Skeleton3D
var id := {} # bone name -> number
var count := 0
var up := PackedInt32Array() # parent
var home := PackedVector3Array() # where a bone starts in the model
var stem := PackedVector3Array() # from its parent's start to its own
var rest: Array[Quaternion] = []
var turn: Array[Quaternion] = [] # set by whoever poses, relative to the parent
var bent: Array[Quaternion] = [] # the whole turn, worked out
var at := PackedVector3Array() # and the place
var shift := Vector3.ZERO # of the hips

var _under: Array[Quaternion] = [] # the parent's rest, undone
var _base := PackedVector3Array()
var _kids := {} # bone -> all bones below it, parents first
var _marks: Array = [] # [node, bone]
var _slid := {} # bone -> moved off its parent this far
var loose := PackedInt32Array() # fingers: only ever turned on their hand, so they are not worked out unless something hangs on them
var _sent: Array[Quaternion] = [] # their turns as the engine has them
var _firm := PackedInt32Array() # all others but the first
var _put := PackedInt32Array() # bones put somewhere else altogether, see put()


func _init(sk: Skeleton3D) -> void:
	skeleton = sk
	count = sk.get_bone_count()
	for b in count:
		id[sk.get_bone_name(b)] = b
		var p := sk.get_bone_parent(b)
		var pose := sk.get_bone_global_rest(b)
		up.append(p)
		home.append(pose.origin)
		rest.append(pose.basis.get_rotation_quaternion())
		stem.append(pose.origin - home[p] if p >= 0 else pose.origin)
		_under.append(rest[p].inverse() if p >= 0 else Quaternion.IDENTITY)
		_base.append(sk.get_bone_rest(b).origin)
		turn.append(Quaternion.IDENTITY)
		bent.append(Quaternion.IDENTITY)
	at = home.duplicate()
	for b in range(1, count):
		var called := sk.get_bone_name(b)
		if called.begins_with("fingers") or called.begins_with("tips") or called.begins_with("thumb"):
			loose.append(b)
			_sent.append(Quaternion(0, 0, 0, 0))
		else:
			_firm.append(b)
	for b in count:
		var below := PackedInt32Array()
		for k in range(b + 1, count):
			if (up[k] == b or up[k] in below) and not k in loose:
				below.append(k)
		_kids[b] = below


static func euler(v: Vector3) -> Quaternion:
	return Quaternion.from_euler(v)


## The pose of a clip of the model, as turns.
func learn(clip: Animation, time := 0.0) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for b in count:
		out.append(Quaternion.IDENTITY)
	for t in clip.get_track_count():
		var b: int = id.get(String(clip.track_get_path(t).get_concatenated_subnames()), -1)
		if b >= 0 and clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var over: Quaternion = rest[up[b]] if up[b] >= 0 else Quaternion.IDENTITY
			out[b] = (over * clip.rotation_track_interpolate(t, time) * rest[b].inverse()).normalized()
	return out


## Where a clip has a bone, relative to its parent's turn: for a held thing whose bone is moved about.
func learn_place(clip: Animation, bone: String, time := 0.0) -> Vector3:
	var b: int = id[bone]
	for t in clip.get_track_count():
		if clip.track_get_type(t) == Animation.TYPE_POSITION_3D and String(clip.track_get_path(t).get_concatenated_subnames()) == bone:
			return rest[up[b]] * clip.position_track_interpolate(t, time)
	return stem[b]


func run() -> void:
	bent[0] = turn[0]
	at[0] = home[0] + shift
	for b in _firm:
		var p := up[b]
		var over := bent[p]
		bent[b] = over * turn[b]
		at[b] = at[p] + over * stem[b]


## Works out again only what hangs below a bone.
func below(bone: int) -> void:
	for b: int in _kids[bone]:
		var p := up[b]
		var over := bent[p]
		bent[b] = over * turn[b]
		at[b] = at[p] + over * stem[b]
		if _slid.has(b):
			at[b] += over * (_slid[b] as Vector3)


## Moves a bone off its place on its parent, in the parent's axes. Call before run() or below().
func slide(bone: int, by: Vector3) -> void:
	_slid[bone] = by


## Starts a limb somewhere else than on its body: only for arms of which no more is seen.
func put(bone: int, spot: Vector3) -> void:
	at[bone] = spot
	if not bone in _put:
		_put.append(bone)


## Turns a bone and all below it, in the figure's axes.
func spin(bone: int, q: Quaternion) -> void:
	bent[bone] = (q * bent[bone]).normalized()
	below(bone)


static func _frame(along: Vector3, side: Vector3) -> Basis:
	var x := along.normalized()
	var y := (side - x * side.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## What limb() needs to know of a limb once: three bones, and where its joint points in the model.
func joint(first: String, second: String, last: String, pole := Vector3.ZERO) -> Array:
	var a: int = id[first]
	var b: int = id[second]
	var c: int = id[last]
	var u := home[b] - home[a]
	var l := home[c] - home[b]
	var p := pole if pole != Vector3.ZERO else (u.normalized() - l.normalized())
	return [a, b, c, u.length(), l.length(), _frame(u, -p).inverse(), _frame(l, p).inverse()]


## Bends a limb so that its end is at `goal`, the joint towards `pole`. The end keeps its own turn (set bent[end]
## and call below(end) after). Returns how far short it falls.
func limb(j: Array, goal: Vector3, pole: Vector3) -> float:
	var ia: int = j[0]
	var ib: int = j[1]
	var ic: int = j[2]
	var a: float = j[3]
	var b: float = j[4]
	var s := at[ia]
	var way := goal - s
	var want := way.length()
	var far := clampf(want, absf(a - b) + 0.03, (a + b) * 0.998)
	way = way / maxf(want, 0.0001)
	var out := pole - way * pole.dot(way)
	out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP.cross(way).normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var e := s + way * along + out * sqrt(maxf(0.0, a * a - along * along))
	var t := s + way * far
	bent[ia] = (_frame(e - s, -out) * (j[5] as Basis)).get_rotation_quaternion()
	bent[ib] = (_frame(t - e, out) * (j[6] as Basis)).get_rotation_quaternion()
	at[ib] = e
	at[ic] = t
	return want - far


## A node that stays on a bone. It is moved in finish(), so it is never a frame late.
func mark(bone: String) -> Node3D:
	var node := Node3D.new()
	skeleton.add_child(node)
	_marks.append([node, id[bone]])
	node.transform = place(id[bone])
	return node


func place(b: int) -> Transform3D:
	return Transform3D(Basis(bent[b] * rest[b]), at[b])


func finish() -> void:
	skeleton.set_bone_pose_position(0, at[0])
	skeleton.set_bone_pose_rotation(0, (bent[0] * rest[0]).normalized())
	for i in loose.size():
		var b := loose[i]
		if turn[b] != _sent[i]:
			_sent[i] = turn[b]
			skeleton.set_bone_pose_rotation(b, (_under[b] * turn[b] * rest[b]).normalized())
	for b in _firm:
		var p := up[b]
		var over := bent[p].inverse()
		skeleton.set_bone_pose_rotation(b, (_under[b] * (over * bent[b]) * rest[b]).normalized())
	for b: int in _slid:
		skeleton.set_bone_pose_position(b, _base[b] + _under[b] * (_slid[b] as Vector3))
	for b in _put:
		var over := bent[up[b]].inverse()
		skeleton.set_bone_pose_position(b, _base[b] + _under[b] * (over * (at[b] - at[up[b]]) - stem[b]))
	marks()


func marks() -> void:
	for m: Array in _marks:
		var b: int = m[1]
		if b in loose:
			_work_out(b)
		(m[0] as Node3D).transform = Transform3D(Basis(bent[b] * rest[b]), at[b])


func _work_out(b: int) -> void:
	var p := up[b]
	if p in loose:
		_work_out(p)
	bent[b] = bent[p] * turn[b]
	at[b] = at[p] + bent[p] * stem[b]


## A bone with something the hero has just handed out: gone, or back.
func show_bone(bone: String, there: float) -> void:
	skeleton.set_bone_pose_scale(id[bone], Vector3.ONE * maxf(0.001, there))


## The hand as modelled (0 right, 1 left): along the fingers, into the palm, to the little finger.
func palm(i: int) -> Basis:
	var s: String = "RL"[i]
	var d := (home[id["fingers" + s]] - home[id["hand" + s]]).normalized()
	var to: Vector3 = skeleton.get_meta("little")[i] if skeleton.has_meta("little") else Vector3.BACK # where the little finger is, if somebody has measured it
	var k := (to - d * d.dot(to)).normalized()
	return Basis(d, d.cross(k) * (1.0 if i == 0 else -1.0), k)


## The turn of hand `i` that has its knuckles `along` and the little finger to `down`.
func turned(i: int, along: Vector3, down: Vector3) -> Quaternion:
	var d := along.normalized()
	var k := (down - d * down.dot(d)).normalized()
	return (Basis(d, d.cross(k) * (1.0 if i == 0 else -1.0), k) * palm(i).inverse()).get_rotation_quaternion()


## A spot on hand `i`, counted along the fingers, into the palm and to the little finger: for a node on its bone.
func on_hand(i: int, spot: Vector3) -> Vector3:
	return rest[id["hand" + "RL"[i]]].inverse() * (palm(i) * spot)


## A forearm rolls along with its hand by `share`, or the wrist would be wrung like a cloth.
func wring(fore: int, hand: int, share: float) -> void:
	var axis := (at[hand] - at[fore]).normalized()
	var by := (bent[hand] * bent[fore].inverse()).normalized()
	var roll := 2.0 * atan2(Vector3(by.x, by.y, by.z).dot(axis), by.w)
	bent[fore] = (Quaternion(axis, wrapf(roll, -PI, PI) * share) * bent[fore]).normalized()


## A real fist round something, as turns of the fingers, their tips and the thumb. In degrees: how far the fingers
## and the tips are rolled in, how far the thumb goes across the fingers and then down over them.
func fist(i: int, roll: float, tips: float, across: float, down: float) -> Array:
	var f := palm(i)
	var way := 1.0 if i == 0 else -1.0
	var by := func(axis: Vector3, angle: float) -> Quaternion: return Quaternion(axis, -deg_to_rad(angle) * way)
	return [by.call(f.z, roll), by.call(f.z, tips), by.call(f.x, down) * by.call(f.z, across)]
