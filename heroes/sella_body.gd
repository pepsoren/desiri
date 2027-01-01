extends "res://motion/actor.gd"
## Sella's body: the modelled figure for others, both hands in her own view. A child in a coat too big for
## her, to whom everything is new: she tilts her head at things, looks slowly about, holds out an open hand
## for a drifting spore, and watches a pod she has planted for a moment. Never a threat in how she stands.
## heroes/sella_look.gd owns it and tells it what she does. How she moves: MOTION.md

const Vfx := preload("res://vfx/vfx.gd")
const Springs := preload("res://motion/springs.gd")
const M := Mover
const ENDS := {Kit.ULTIMATE: 0.6, Kit.ONE: 1.2, Kit.ALT: 0.5}
const Turns := preload("res://motion/turns.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Own := preload("res://heroes/sella_own.gd")
const Cord := preload("res://heroes/sella_cord.gd")
const TOSSED := 0.62 # seconds of a throw with its settling
const WATCH := 1.3 # and of looking after what she has planted
# The seed in her own hand, metres from her wrist: along her fingers, off her palm, to the little finger
const PALM := Vector3(0.049, 0.0105, 0.001)
const POD_SCALE := 0.21
const POD_TURN := Basis(Vector3(0, 0, 1), 0.22) # its pink top a little towards her
const POD := "res://art/sella_pod.glb"
const ROUND := Vector3(0.065, 1.33, -0.235) # clear of what grows on her head, as she is modelled: where a stem goes by
const BONE := Color("e6e1d8") # the stalks she hangs from
const GRASP := Vector2(0.030, 0.0140) # where one lies in her fist: along her fingers, off her palm
const GRASP_SEEN := Vector2(0.060, 0.020) # and as others see her

# How others see her. A hand's pose: where it is, from the base of the neck, where its knuckles point and where its
# thumb is. These lie under every move, by as much as she does them; a move lies over them by its own weight
const FLAPS := [Vector3(0.40, -0.22, 0.04), Vector3(0.62, -0.76, -0.16), Vector3(-0.10, -0.24, -0.96)] # at a run
const CUPS := [Vector3(0.09, -0.27, -0.25), Vector3(-0.62, 0.12, -0.78), Vector3(0.78, 0.10, -0.60)] # filling: the right one
const SHAKES := [Vector3(-0.06, -0.09, -0.27), Vector3(0.74, -0.52, -0.42), Vector3(0.30, -0.10, -0.94)] # and the left
const HANGS := [Vector3(0.17, 0.27, -0.10), Vector3(-0.30, 0.46, -0.84), Vector3(0.10, 0.88, 0.46)] # under the seed head

static var _seen_moves := {}
static var _seen_turns := {} # move -> how each hand is turned through it
static var _stalk_mesh: ArrayMesh
static var _fall := {}

var floating := false ## Under the seed head.
var filling := false
var own: Own ## What does her own hands, in her own view.
var held: Node3D ## The seed in her own hand.
var fork: MeshInstance3D ## The stem she hangs from instead of stalks, if her seed head has one: heroes/sella_fork.gd.
var cord: Cord ## The sling she whirls.
var hangs := 0.0 ## Radians she hangs over to a side, for her own eyes.

var _toss := 9.0
var _winding := false
var _threw := false
var _float := 0.0
var _fill := 0.0
var _watch := 9.0
var _watched := Vector3.ZERO
var _spore := -1.0 # seconds into reaching for one
var _pod_as := Transform3D.IDENTITY
var _pod_size := 0.0
var _jelly := Springs.Spring.new(4.4, 0.22) # how the seed wobbles on her hand
var _hand_v := Vector3.ZERO
var _hand_at := Vector3.INF
var _was_clip := -1
var _was_into := -1.0
var _stalks: Array[MeshInstance3D] = []
var _hold := 0.0 # how far the stalks have come down into her hands
var _swing := Springs.Spring.new(0.62, 0.30) # how she hangs under the seed head: sideways, up, forward
var _went := Vector3.ZERO
var _grips := [Quaternion.IDENTITY, Quaternion.IDENTITY] # how her hands are turned, for others: they trail a little


func _ready() -> void:
	_make("sella")
	if _own:
		held = Figure.thing("sella", POD, Desiri.FRIEND, true, player)
		own = Own.new(self, figure, player) # first: what hangs on a bone hangs on the arms that move it
		figure.mark("handR").add_child(held)
		var rig: RefCounted = own.arms.rig
		var palm := _palm(rig, 0)
		var at: Vector3 = rig.home[rig.id["handR"]] + palm * PALM
		held.transform = figure.skeleton.get_bone_global_rest(figure.skeleton.find_bone("handR")).affine_inverse() * Transform3D(palm * POD_TURN, at)
		_pod_as = held.transform
		held.hide()
		for i in 2:
			var stalk := MeshInstance3D.new()
			stalk.mesh = _stalk()
			stalk.material_override = Figure.paint("sella", BONE, Desiri.FRIEND, true)
			stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stalk.extra_cull_margin = 2.0
			stalk.hide()
			figure.add_child(stalk)
			_stalks.append(stalk)
		cord = Cord.new(true, Desiri.FRIEND, player)
		figure.add_child(cord)
	else:
		cord = Cord.new(false, Desiri.FRIEND, player) # its rim is set with hers
		figure.add_child(cord)
		var m := figure.mover
		if m.rig.id.has("coral"): # the coral sways a little late
			m.links.add(m.rig, "coral", Vector3(0, 0.24, 0), 3.4, 0.0, 2.2, 3.0, 0.30)
		_learn(m.rig)


## The palm of hand `i` as the model stands: along the fingers, out of the palm, to the little finger, as the knuckles are.
static func _palm(rig: RefCounted, i: int) -> Basis:
	var along: Vector3 = rig.palm(i).x
	var out: Vector3 = rig.palm(i).y
	var s := "RL"[i]
	var across: Vector3 = rig.home[rig.id["fingers%s4a" % s]] - rig.home[rig.id["fingers%s1a" % s]]
	across = (across - along * across.dot(along)).normalized()
	out = (out - along * out.dot(along) - across * out.dot(across)).normalized()
	return Basis(along, out, across)


## A thin stalk of the seed head: it hangs from high above her, a little bent, and ends just under her hand (at 0).
static func _stalk() -> ArrayMesh:
	if _stalk_mesh:
		return _stalk_mesh
	const SIDES := 8
	const RINGS := 26
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var paint := PackedColorArray()
	var index := PackedInt32Array()
	for r in RINGS:
		var up := r / float(RINGS - 1)
		var y := -0.062 + 0.96 * up * up
		var wide := 0.0048 * smoothstep(-0.066, -0.040, y) + 0.0024 * smoothstep(0.0, 0.7, y)
		var mid := Vector3(0.013 * sin(y * 9.0), y, 0.009 * sin(y * 7.0))
		for k in SIDES:
			var way := Vector3(cos(TAU * k / SIDES), 0, sin(TAU * k / SIDES))
			v.append(mid + way * wide)
			n.append(way)
			paint.append(Color.WHITE)
			if r > 0:
				var a := (r - 1) * SIDES + k
				var b := (r - 1) * SIDES + (k + 1) % SIDES
				index.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = index
	_stalk_mesh = ArrayMesh.new()
	_stalk_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _stalk_mesh


## Her own hands carry on from where they are, whatever comes next: nothing has to be eased over.
func _ease(seconds: float) -> void:
	if not _own:
		super(seconds)


static func _learn(rig: RefCounted) -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# up past her ear in both fists' worth of child, and let go with all of her behind it
		"toss": Keys.table({
			M.WT: [[0, 0, 0, 0], [0.05, 0.9, 0.7, 0], [0.09, 1, 0.9, 0], [0.32, 1, 0.8, 0], [0.62, 0, 0, 0]],
			M.HR: [[0, 0.30, -0.22, 0.02], [0.05, 0.33, 0.02, 0.12], [0.09, 0.26, 0.20, 0.12], [0.133, 0.17, 0.24, -0.20], [0.185, 0.04, 0.0, -0.37], [0.27, -0.08, -0.24, -0.27], [0.38, 0.0, -0.31, -0.18], [0.62, 0.20, -0.34, -0.06]],
			M.HL: [[0, -0.26, -0.26, -0.14], [0.08, -0.17, 0.0, -0.35], [0.14, -0.20, -0.05, -0.27], [0.24, -0.31, -0.24, 0.05], [0.40, -0.30, -0.31, 0.02], [0.62, -0.27, -0.33, -0.04]],
			M.TW: [[0, 0, 0, 0], [0.08, 0.14, -0.55, 0.08], [0.133, -0.12, 0.14, 0], [0.23, -0.36, 0.50, -0.06], [0.38, -0.20, 0.28, 0], [0.62, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.075, 0, 0.02, 0.05], [0.20, 0, -0.07, -0.08], [0.62, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.075, 0.10, 0.30, 0], [0.22, 0.22, -0.24, 0.10], [0.45, 0.10, 0, 0.18], [0.62, 0, 0, 0]]}),
		# both hands out to all of them, then clutched in as they go
		Kit.ALT: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.12, 1, 1, 0], [0.55, 1, 1, 0], [0.85, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.16, 0.26, -0.04, -0.28], [0.42, 0.24, 0.02, -0.30], [0.52, 0.06, -0.06, -0.20], [0.85, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.16, -0.26, -0.04, -0.28], [0.42, -0.24, 0.02, -0.30], [0.52, -0.06, -0.06, -0.20], [0.85, -0.27, -0.33, -0.04]],
			M.HD: [[0, 0, 0, 0], [0.2, 0.10, 0, 0], [0.5, -0.06, 0, 0], [0.7, 0.18, 0, 0.14], [0.85, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.45, 0, 0.01, 0], [0.55, 0, -0.06, 0], [0.85, 0, 0, 0]]}),
		# draws the strands out between her hands, whirls the big pod past her side with all of her small self turning
		# with it, up on her toes, and flings it over the top so hard that it takes her along
		Kit.ONE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.07, 1, 1, 0], [0.90, 1, 0.9, 0], [1.2, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.10, 0.07, -0.19, -0.27], [0.22, 0.25, -0.13, -0.22], [0.32, 0.35, -0.18, -0.02], [0.42, 0.34, 0.08, 0.06],
				[0.50, 0.31, 0.12, -0.14], [0.58, 0.36, -0.10, -0.06], [0.64, 0.33, 0.20, 0.10], [0.70, 0.18, 0.26, -0.18], [0.755, 0.04, 0.0, -0.38], [0.86, -0.10, -0.25, -0.27], [0.98, -0.04, -0.31, -0.18], [1.2, 0.20, -0.33, -0.06]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.10, -0.07, -0.19, -0.27], [0.22, -0.25, -0.13, -0.22], [0.34, -0.38, -0.06, -0.10], [0.50, -0.38, -0.10, -0.14],
				[0.66, -0.20, 0.02, -0.34], [0.78, -0.32, -0.20, 0.02], [0.98, -0.30, -0.30, 0.02], [1.2, -0.27, -0.33, -0.04]],
			M.TW: [[0, 0, 0, 0], [0.10, -0.10, 0, 0], [0.24, 0.06, 0, 0], [0.38, 0.06, -0.34, 0.10], [0.50, -0.04, 0.10, -0.06], [0.62, 0.18, -0.62, 0.12], [0.70, -0.14, 0.12, 0], [0.80, -0.42, 0.56, -0.08], [0.96, -0.24, 0.32, 0], [1.2, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.12, 0, -0.05, 0], [0.26, 0, 0.01, 0], [0.40, 0.02, -0.03, 0.02], [0.50, -0.01, 0.02, -0.02], [0.62, 0.02, 0.04, 0.06], [0.80, 0, -0.10, -0.10], [1.2, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.12, -0.26, 0, 0.06], [0.28, -0.06, -0.10, 0.12], [0.60, 0.10, 0.34, -0.06], [0.70, 0.12, 0, 0], [0.82, 0.26, -0.26, 0.10], [1.0, 0.12, 0, 0.18], [1.2, 0, 0, 0]]}),
		# gathers herself small, then up on her toes with both hands to the sky for it
		Kit.ULTIMATE: Keys.table({
			M.WT: [[0, 0, 0, 0], [0.15, 1, 1, 0], [1.3, 1, 1, 0], [1.6, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [0.35, 0.10, -0.18, -0.20], [0.62, 0.10, -0.16, -0.20], [0.92, 0.22, 0.30, -0.08], [1.3, 0.24, 0.32, -0.04], [1.6, 0.27, -0.33, -0.04]],
			M.HL: [[0, -0.27, -0.33, -0.04], [0.35, -0.10, -0.18, -0.20], [0.62, -0.10, -0.16, -0.20], [0.92, -0.22, 0.30, -0.08], [1.3, -0.24, 0.32, -0.04], [1.6, -0.27, -0.33, -0.04]],
			M.HIP: [[0, 0, 0, 0], [0.45, 0, -0.12, 0], [0.95, 0, 0.04, 0], [1.6, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.45, -0.20, 0, 0], [0.95, 0.14, 0, 0], [1.6, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, -0.22, 0, 0], [0.95, 0.50, 0, 0.08], [1.6, 0, 0, 0]]}),
		# tilts her head at something, looks slowly about, and holds out her hand for a spore
		"idle": Keys.table({
			M.WT: [[0, 0, 0, 0], [2.3, 0, 0, 0], [2.7, 1, 0, 0], [4.0, 1, 0, 0], [4.5, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.45, 0.04, 0.04, 0.34], [1.0, 0.06, 0.06, 0.34], [1.6, 0.22, 0.62, 0.10], [2.2, 0.16, -0.52, -0.12], [2.8, -0.02, -0.34, 0.20], [3.3, -0.16, -0.30, 0.30], [4.0, -0.14, -0.28, 0.28], [4.5, 0, 0, 0]],
			M.HR: [[0, 0.27, -0.33, -0.04], [2.3, 0.27, -0.33, -0.04], [2.9, 0.22, -0.08, -0.30], [3.4, 0.20, -0.05, -0.31], [4.0, 0.20, -0.07, -0.30], [4.5, 0.27, -0.33, -0.04]],
			M.TW: [[0, 0, 0, 0], [1.6, 0.04, 0.16, 0], [2.3, 0.02, -0.14, 0], [4.5, 0, 0, 0]]}),
	}
	# and how the hands are turned: [seconds, knuckles, thumb], the right one and then the left
	var up := Vector3(0.10, 0.40, -0.91)
	var up_thumb := Vector3(0.94, 0.20, 0.16)
	var turns := {
		"toss": [
			[[0, Vector3(0.10, -0.30, -0.95), Vector3(0.10, 0.90, -0.30)], [0.05, Vector3(0.46, 0.60, 0.10), Vector3(-0.30, 0.20, 0.90)],
				[0.09, Vector3(0.20, 0.88, 0.42), Vector3(-0.95, 0.10, 0.20)], [0.133, Vector3(0.0, 0.88, -0.48), Vector3(-1.0, 0.0, 0.0)],
				[0.185, Vector3(-0.20, -0.20, -0.96), Vector3(-0.92, 0.36, 0.10)], [0.27, Vector3(-0.50, -0.76, -0.40), Vector3(-0.60, 0.50, -0.50)],
				[0.40, Vector3(-0.24, -0.90, -0.30), Vector3(-0.20, 0.10, -0.96)]],
			[[0, Vector3(0.10, -0.60, -0.80), Vector3(0.20, 0.70, -0.60)], [0.08, Vector3(0.10, 0.30, -0.95), Vector3(0.90, 0.40, 0.20)],
				[0.14, Vector3(0.10, 0.0, -1.0), Vector3(0.80, 0.60, 0.10)], [0.26, Vector3(-0.20, -0.80, -0.50), Vector3(0.30, 0.50, -0.80)]]],
		Kit.ALT: [
			[[0, Vector3(0.0, -0.70, -0.70), Vector3(0.20, 0.60, -0.70)], [0.16, Vector3(0.0, 0.10, -1.0), up_thumb], [0.42, up, up_thumb],
				[0.52, Vector3(-0.62, 0.40, -0.66), Vector3(0.40, 0.90, 0.10)], [0.85, Vector3(-0.30, -0.70, -0.60), Vector3(0.10, 0.50, -0.80)]]],
		Kit.ONE: [
			[[0, Vector3(0.0, -0.70, -0.70), Vector3(0.0, 0.60, -0.70)], [0.10, Vector3(-0.74, 0.10, -0.66), Vector3(0.10, 0.98, 0.10)],
				[0.22, Vector3(-0.50, 0.16, -0.85), Vector3(0.06, 0.98, 0.16)], [0.32, Vector3(0.10, -0.10, -0.99), Vector3(-0.06, 0.99, -0.10)],
				[0.42, Vector3(0.20, 0.70, -0.68), Vector3(-0.20, 0.70, 0.68)], [0.50, Vector3(0.10, 0.20, -0.97), Vector3(-0.10, 0.98, 0.18)],
				[0.58, Vector3(0.16, -0.20, -0.96), Vector3(-0.10, 0.97, -0.20)], [0.64, Vector3(0.26, 0.90, -0.10), Vector3(-0.50, 0.14, 0.86)],
				[0.70, Vector3(0.0, 0.88, -0.48), Vector3(-0.90, 0.20, 0.36)], [0.755, Vector3(-0.20, -0.20, -0.96), Vector3(-0.92, 0.36, 0.10)],
				[0.86, Vector3(-0.50, -0.76, -0.40), Vector3(-0.60, 0.50, -0.50)], [1.02, Vector3(-0.24, -0.90, -0.30), Vector3(-0.20, 0.10, -0.96)]],
			[[0, Vector3(0.0, -0.80, -0.50), Vector3(0.10, 0.50, -0.80)], [0.10, Vector3(0.74, 0.10, -0.66), Vector3(-0.10, 0.98, 0.10)],
				[0.22, Vector3(0.50, 0.16, -0.85), Vector3(-0.06, 0.98, 0.16)], [0.34, Vector3(-0.70, 0.20, -0.68), Vector3(0.50, 0.80, -0.30)],
				[0.50, Vector3(-0.70, 0.10, -0.70), Vector3(0.60, 0.70, -0.40)], [0.66, Vector3(0.10, 0.20, -0.97), Vector3(0.90, 0.40, 0.20)],
				[0.80, Vector3(-0.20, -0.70, -0.60), Vector3(0.30, 0.60, -0.70)], [1.2, Vector3(0.0, -0.80, -0.50), Vector3(0.10, 0.50, -0.80)]]],
		Kit.ULTIMATE: [
			[[0, Vector3(0.0, -0.80, -0.50), Vector3(0.10, 0.50, -0.80)], [0.35, Vector3(-0.60, 0.40, -0.66), Vector3(0.50, 0.84, 0.10)],
				[0.70, Vector3(-0.56, 0.50, -0.64), Vector3(0.46, 0.84, 0.24)], [0.92, Vector3(0.24, 0.94, -0.20), Vector3(0.80, -0.10, 0.50)],
				[1.3, Vector3(0.10, 0.90, -0.42), Vector3(0.60, 0.30, 0.70)]]],
		"idle": [
			[[2.3, Vector3(0.0, -0.80, -0.50), Vector3(0.10, 0.50, -0.80)], [2.9, Vector3(0.0, 0.10, -1.0), up_thumb], [4.0, up, up_thumb], [4.5, Vector3(0.0, -0.80, -0.50), Vector3(0.10, 0.50, -0.80)]]],
	}
	for move: Variant in turns:
		var both: Array = turns[move]
		if both.size() < 2: # the left one does as the right one
			both.append(both[0].map(func(k: Array) -> Array: return [k[0], _flip(k[1]), _flip(k[2])]))
		_seen_turns[move] = [Turns.through(rig, 0, both[0]), Turns.through(rig, 1, both[1])]


static func _flip(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


## A pod of hers has taken hold at `point`: she watches it for a moment.
func watch(point: Vector3) -> void:
	_watched = point
	_watch = 0.0


## What a hand holds on to, in the figure's own axes.
func _grasp(rig: RefCounted, i: int, how: Vector2) -> Vector3:
	var bone: int = rig.id["hand" + "RL"[i]]
	var palm := Basis(rig.bent[bone] as Quaternion) * (_palm(rig, i) if _own else rig.palm(i) as Basis)
	return rig.at[bone] + palm.x * how.x + palm.y * how.y


## The branches of the stem, into her fists as they are now.
func hold_fork() -> void:
	var rig: RefCounted = own.arms.rig if _own else figure.mover.rig
	var fists := []
	for i in 2:
		var at := _grasp(rig, i, GRASP if _own else GRASP_SEEN)
		var way := _over_her(i) - at
		if not _own: # through her fist as that is turned
			way = Basis(rig.bent[rig.id["hand" + "RL"[i]]] as Quaternion) * (rig.palm(i) as Basis).z
			way *= signf(way.y)
		fists.append([figure.global_transform * at, (figure.global_basis * way).normalized()])
		if not _own:
			var head: int = rig.id.get("coral", rig.id.head)
			var front := ROUND * Vector3(1 - 2 * i, 1, 1) - (rig.home[head] as Vector3)
			fists[i].append(figure.global_transform * (rig.at[head] + Basis(rig.bent[head] as Quaternion) * front))
	fork.step(fists)


func _sling(into: float, dt: float) -> void:
	var rig: RefCounted = own.arms.rig if _own else figure.mover.rig
	var how := GRASP if _own else GRASP_SEEN
	cord.step(into if _clip == Kit.ONE else -1.0, _grasp(rig, 0, how), _grasp(rig, 1, how), dt)


## Where her right hand is, for what leaves it: or the big pod in her sling.
func hand(big := false) -> Vector3:
	if big and cord.place() != Vector3.INF:
		return cord.place()
	return figure.mark("handR").global_position


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	var throwing := slot == Kit.WEAPON and phase != 0
	if throwing and phase == W and not _winding:
		_ease(0.08 if _toss < TOSSED else 0.13)
		_toss = -dt
		if _own:
			own.threw()
	elif throwing and phase != W and not _threw: # the start of it was missed
		_toss = Pod.LEAVES / 60.0
		if _own:
			own.start("toss", _toss, 0.05)
	_winding = throwing and phase == W
	_threw = throwing
	# attack speed: she lets go as ever, and is back for the next one sooner
	_toss += dt * (player.kit.pace_shown(Kit.WEAPON) if _toss > Pod.LEAVES / 60.0 and player.get("kit") else 1.0)
	_watch += dt
	if not _live(dt, _falls()):
		cord.hide()
		if _own:
			own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))
			_hold = 0.0
			for stalk in _stalks:
				stalk.hide()
		return
	_float = move_toward(_float, 1.0 if floating else 0.0, dt * 3.0)
	_fill = move_toward(_fill, 1.0 if filling else 0.0, dt * 6.0)
	if _own:
		_show_own(into, dt)
		return
	var c := figure.mover.c
	c.fill(Vector3.ZERO)
	_seen(c, into, dt)


func _show_own(into: float, dt: float) -> void:
	var clip := _clip if into >= 0.0 else -1
	if clip in [Kit.ALT, Kit.ONE, Kit.ULTIMATE] and (clip != _was_clip or into < _was_into - 0.05):
		own.does(clip, into)
	elif clip < 0 and _was_clip >= 0:
		own.ended(_was_clip)
	_was_clip = clip
	_was_into = into
	var v := swing(player.view.global_basis.inverse() * (player.velocity as Vector3), dt)
	hangs = v.x * 0.40
	own.by = v
	own.filling = filling
	own.floating = floating
	own.pace = player.kit.pace_shown(Kit.WEAPON) if player.get("kit") else 1.0
	own.show(dt)
	_seed(dt)
	_hang_on(dt)
	_sling(into, dt)


## The seed on her palm: gone the moment it is thrown, the next one swells up out of her hand once that is back and
## open. It is soft: it wobbles as she moves and when she touches it.
func _seed(dt: float) -> void:
	var busy := floating or own.hangs() or [Kit.ALT, Kit.ONE, Kit.ULTIMATE].any(func(m: int) -> bool: return own.playing(m) and own.since[m] < {Kit.ALT: 0.74, Kit.ONE: 1.02}.get(m, 9.0))
	var goal := 0.0 if busy else 1.0
	if filling: # shaken together bit by bit
		goal = 0.55
	if _winding:
		_pod_size = maxf(_pod_size, 0.8)
	elif _toss < 0.40 and _toss >= Pod.LEAVES / 60.0:
		_pod_size = 0.0
	_pod_size = move_toward(_pod_size, goal, dt * (8.0 if goal < _pod_size else 0.45 if filling else 4.5))
	var at: Vector3 = own.arms.place[0].x
	var now := (at - _hand_at) / dt if _hand_at != Vector3.INF and dt > 0.0 else _hand_v
	_jelly.v += (now - _hand_v).limit_length(3.0) * 0.9
	if own.touched:
		_jelly.v += Vector3(1.6, -3.4, 0.6)
	_hand_v = now
	_hand_at = at
	var by := (_jelly.step(Vector3.ZERO, dt) as Vector3).limit_length(0.16)
	var k := _pod_size * (1.0 + 0.30 * sin(_pod_size * PI))
	held.visible = k > 0.02
	k = maxf(0.02, k) * POD_SCALE
	held.transform = _pod_as * Transform3D(Basis.from_euler(Vector3(by.z, 0, -by.x)).scaled_local(Vector3(1.0 - by.y * 0.5, 1.0 + by.y, 1.0 - by.y * 0.5) * k), Vector3.ZERO)


## The seed in her hand goes: where it is, for what flies on from there.
func let_go(big := false) -> Transform3D:
	if big:
		return cord.let_go(_grasp(own.arms.rig, 0, GRASP))
	var at := held.global_transform
	_pod_size = 0.0
	held.hide()
	return at


## The stalks she hangs from come down into her hands as it opens over her, and slip up out of them again.
func _hang_on(dt: float) -> void:
	_hold = move_toward(_hold, 1.0 if floating else 0.0, dt * (4.5 if floating else 3.2))
	var rig: RefCounted = own.arms.rig
	if fork: # see hold_fork()
		return
	for i in 2:
		var stalk := _stalks[i]
		stalk.visible = _hold > 0.0
		if not stalk.visible:
			continue
		var at := _grasp(rig, i, GRASP)
		var way := (_over_her(i) - at).normalized()
		var side := (Basis(rig.bent[rig.id["hand" + "RL"[i]]] as Quaternion) * _palm(rig, i)).x.cross(way).normalized()
		stalk.transform = Transform3D(Basis(way.cross(side), way, side), at + way * 0.55 * (1.0 - smoothstep(0.0, 1.0, _hold)))


## Where what hangs in hand `i` comes from, for her own eyes.
func _over_her(i: int) -> Vector3:
	return Vector3((0.05 - 0.10 * i) - hangs * 0.5, player.hero.eye + 0.62, -0.26)


## Hanging under the seed head she swings after it: behind as it gathers way, on past it as it stops. `v` is how
## fast she goes, in her own axes; so is what comes back, in radians.
func swing(v: Vector3, dt: float) -> Vector3:
	v = player.view.global_basis * Vector3(v.x, 0, v.z)
	if floating:
		_swing.v += (_went - v).limit_length(3.0) * 0.19
	_went = v
	_swing.step(Vector3.ZERO, dt)
	return player.view.global_basis.inverse() * _swing.x * _float


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var busy := into >= 0.0 or _toss < TOSSED or floating
	var idle := -1.0
	var plays: Variant = null
	var at := 0.0
	if into >= 0.0 and _seen_moves.has(_clip):
		plays = _clip
		at = into
	elif _toss < TOSSED:
		plays = "toss"
		at = _toss
	elif not floating:
		idle = _fidget(dt, _calm() and _watch > WATCH and _fill <= 0.0, 4.5)
		if idle >= 0.0:
			plays = "idle"
			at = idle
	if plays != null:
		_play(c, _seen_moves[plays], at)
	if idle > 2.4 and idle < 3.9 and Engine.get_frames_drawn() % 6 == 0: # the spore she reaches for
		var to: Vector3 = hand() + Vector3(0, 0.05, 0)
		var from: Vector3 = to + Vector3(sin(idle * 3.0) * 0.12, 0.28 * (3.9 - idle), cos(idle * 3.0) * 0.12)
		Vfx.play("sella_spore", from, {"way": (to - from) * 0.8, "life": 0.3})
	# looking after what she has just planted: a turn of the head and a tilt
	if _watch < WATCH and not busy and m.gait.going < 0.6:
		var k := smoothstep(0.0, 0.25, _watch) * (1.0 - smoothstep(WATCH - 0.3, WATCH, _watch))
		var to: Vector3 = _watched - (player.view.global_position + Vector3(0, player.hero.eye, 0))
		var yaw := clampf(angle_difference(player.view.global_rotation.y, atan2(-to.x, -to.z)), -1.3, 1.3)
		var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.5)
		c[M.HD] += Vector3(pitch, yaw * 0.75, 0.30) * k
		c[M.TW] += Vector3(0, yaw * 0.25, 0) * k
	# under what a move has them do: at a run her arms flap out to the sides, as a child's do in sleeves too long for
	# them; filling her bag she shakes a sleeve out over a cupped hand; under the seed head she hangs by both
	var run: float = m.gait.going
	var ph: float = TAU * m.gait.clock
	var fill := smoothstep(0.0, 1.0, _fill)
	var hang := smoothstep(0.0, 1.0, _float)
	var beat := _clock * TAU * 2.5
	for i in 2:
		var side := Vector3(1.0 - 2.0 * i, 1, 1)
		var swings := Vector3(0, 0.07 * sin(ph), 0.08 * cos(ph)) * side.x
		var its := [Vector3.ZERO, Quaternion.IDENTITY, 0.0]
		_over(its, FLAPS[0] * side + swings, _turned(i, FLAPS), run * 0.75)
		if i == 0:
			_over(its, CUPS[0] + Vector3(0, 0.006 * sin(beat - 1.3), 0), _turned(0, CUPS), fill)
		else:
			_over(its, SHAKES[0] + Vector3(0.008 * sin(beat * 0.5), 0.030 * sin(beat), 0),
					Quaternion(Vector3.RIGHT, 0.45 * sin(beat - 0.7)) * _turned(1, SHAKES, false), fill)
		_over(its, HANGS[0] * side + Vector3(0, 0.018 * sin(_clock * 1.55 + PI * i), 0), _turned(i, HANGS), hang)
		if plays != null:
			_over(its, c[M.HR + i], _seen_turns[plays][i].at(at), clampf(c[M.WT][i], 0.0, 1.0))
		c[M.HR + i] = its[0]
		c[M.WT][i] = its[2]
		_grips[i] = (_grips[i] as Quaternion).slerp(its[1], 1.0 - exp(-dt * 30.0)).normalized()
		m.grips[i] = _grips[i]
	c[M.HD] += Vector3(0.05, 0, 0.08 * sin(ph * 0.5)) * run
	c[M.HD] += Vector3(-0.34, 0.10, 0.12 + 0.03 * sin(beat * 0.5)) * fill
	c[M.TW] += Vector3(-0.08, 0.03 * sin(beat * 0.5), 0) * fill
	if _float > 0.0: # looking down at what she is doing
		c[M.HD] += Vector3(-0.20, 0, 0.12 * sin(_clock * 1.7)) * hang
		c[M.TW] += Vector3(0.10, 0, 0.05 * sin(_clock * 1.3)) * hang
		var by := swing(m.speed, dt)
		var stem := Vector3(0, 1.40, 0) # what she swings about
		var turn := Basis.from_euler(Vector3(-by.z, 0, by.x))
		figure.global_transform = figure.global_transform * Transform3D(turn, stem - turn * stem)
	c[M.FI] = Vector3(0.2 + 0.2 * fill + 0.6 * hang, 0.2 + 0.6 * hang, 0)
	m.step(player.head.rotation.x, dt)
	_sling(into, dt)


## Lays a hand's pose over what it has, `k` of it. `its`: [where, how turned, how much of it is not just hanging down].
static func _over(its: Array, at: Vector3, turn: Quaternion, k: float) -> void:
	if k <= 0.0:
		if its[2] <= 0.0: # nothing yet: where the next will be
			its[0] = at
			its[1] = turn
		return
	var all: float = its[2] + k * (1.0 - its[2])
	its[0] = (its[0] as Vector3).lerp(at, k / all)
	its[1] = turn if its[2] <= 0.0 else (its[1] as Quaternion).slerp(turn, k / all)
	its[2] = all


## One of the poses above as the turn of hand `i`: they are told for the right one.
func _turned(i: int, pose: Array, flips := true) -> Quaternion:
	var knuckles: Vector3 = pose[1]
	var thumb: Vector3 = pose[2]
	if i == 1 and flips:
		knuckles = _flip(knuckles)
		thumb = _flip(thumb)
	return figure.mover.rig.turned(i, knuckles, -thumb)


## She sits down where she is, surprised, and lies back.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.12, 0, -0.02, 0.02], [0.38, 0, -0.30, 0.10], [0.62, 0, -0.38, 0.18], [0.9, 0, -0.42, 0.24]],
		"hips": [[0, 0, 0, 0], [0.14, -6, 0, 0], [0.38, 8, 0, 4], [0.62, 46, 0, 4], [0.9, 78, 4, 4]],
		"spine": [[0, -4, 0, 0], [0.14, -10, 0, 0], [0.4, 12, 0, 0], [0.7, 10, 0, 4], [0.95, 4, 0, 4]],
		"chest": [[0, 0, 0, 0], [0.14, -12, 0, 0], [0.4, 10, 0, 0], [0.7, 6, 0, -4], [0.95, 0, 0, -4]],
		"neck": [[0, 0, 0, 0], [0.14, 16, 0, 10], [0.5, -8, 0, 14], [0.8, 10, 0, 16], [1.1, 4, 0, 18]],
		"head": [[0, 0, 0, 0], [0.14, 14, 0, 12], [0.5, -10, 0, 18], [0.8, 8, 0, 20], [1.2, 2, 12, 20]],
		"thighR": [[0, 0, 0, 0], [0.38, 78, 0, 8], [0.62, 62, 0, 12], [0.95, 14, 0, 12]],
		"shinR": [[0, 0, 0, 0], [0.38, -40, 0, 0], [0.62, -18, 0, 0], [0.95, -8, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.38, 84, 0, -10], [0.62, 70, 0, -14], [0.95, 22, 0, -14]],
		"shinL": [[0, 0, 0, 0], [0.38, -64, 0, 0], [0.62, -44, 0, 0], [0.95, -30, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.6, -20, 0, 0], [0.95, -28, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.6, -20, 0, 0], [0.95, -28, 0, 0]],
		"upperarmR": [[0, 10, 0, 20], [0.14, 50, 0, 50], [0.4, 30, 0, 46], [0.7, 4, 0, 62], [0.95, 0, 0, 70]],
		"forearmR": [[0, 16, 0, 0], [0.14, 40, 0, 0], [0.5, 30, 0, 0], [0.95, 20, 0, 0]],
		"upperarmL": [[0, 10, 0, -20], [0.14, 50, 0, -50], [0.4, 30, 0, -46], [0.7, 4, 0, -56], [0.95, 0, 0, -62]],
		"forearmL": [[0, 16, 0, 0], [0.14, 40, 0, 0], [0.5, 30, 0, 0], [0.95, 30, 0, 0]],
	})
	return _fall
