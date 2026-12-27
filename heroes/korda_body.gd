extends "res://motion/actor.gd"
## Korda's body: for others two modelled figures, one for each side of the tape, of which one shows; their bare
## arms in their own view. Composed, upright and exact on the first side, loose and quick on the far one, never
## hunched. heroes/korda_look.gd owns it, tells it what they do and which side plays. How they move: MOTION.md
##
## Their own view is a matter of its own: heroes/korda_own.gd.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Turns := preload("res://motion/turns.gd")
const Rig := preload("res://motion/rig.gd")
const Own := preload("res://heroes/korda_own.gd")
const M := Mover

const ENDS := {Kit.WEAPON: 0.62, Kit.ALT: 0.62, Kit.ONE: 0.62, Kit.TWO: 0.78, Kit.ULTIMATE: 2.3}
const AIMING := 0.45 # seconds the hands stay up after a needle
const SPIN := [0.9, 2.6] # radians a second of the reels at rest, first and far side
const WHIPS := ["whipA", "whipB", "whipC", "whipD"]
const OWN_ENDS := {Kit.WEAPON: 0.70, Kit.ALT: 0.76, Kit.ONE: 0.76, Kit.TWO: 0.90, Kit.ULTIMATE: 2.74}

# What others see. HR, HL: [in by, out from, gone by] and [[seconds, wrist, knuckles, thumb's side, how far shut], ...],
# places from the base of the neck (right, up, back). The rest as in mover.gd.
const LOW_R := [Vector3(0.27, -0.46, -0.06), Vector3(-0.05, -0.98, -0.20), Vector3(-0.25, 0.10, -0.96), 0.3]
const LOW_L := [Vector3(-0.27, -0.46, -0.06), Vector3(0.05, -0.98, -0.20), Vector3(0.25, 0.10, -0.96), 0.3]
const NEEDLES := [
	[Vector3(0.17, -0.10, -0.42), Vector3(-0.12, 0.26, -0.96), Vector3(-0.72, 0.66, 0.24), 0.45],
	[Vector3(-0.17, -0.12, -0.41), Vector3(0.12, 0.26, -0.96), Vector3(0.72, 0.66, 0.24), 0.45]]
const WINDING := [
	[Vector3(0.13, -0.12, -0.36), Vector3(-0.66, 0.20, -0.72), Vector3(-0.30, 0.86, 0.40), 0.7],
	[Vector3(-0.13, -0.22, -0.34), Vector3(0.56, 0.36, -0.75), Vector3(0.40, 0.80, 0.42), 0.6]]
const SEEN := {
	# the Lash: the arm drawn across the chest, then thrown out and past, straight
	Kit.WEAPON: [
		[[0.06, 0.36, 0.60], [
			[0.0, Vector3(0.10, -0.12, -0.34), Vector3(-0.80, 0.20, -0.56), Vector3(-0.10, 0.94, 0.30), 0.5],
			[0.11, Vector3(-0.17, 0.02, -0.24), Vector3(-0.84, 0.46, -0.28), Vector3(0.10, 0.62, 0.78), 0.7],
			[0.17, Vector3(0.20, 0.02, -0.52), Vector3(0.10, 0.10, -0.99), Vector3(-0.30, 0.94, 0.12), 0.0],
			[0.26, Vector3(0.58, -0.06, -0.30), Vector3(0.80, 0.06, -0.60), Vector3(-0.10, 0.99, 0.05), 0.0],
			[0.40, Vector3(0.52, -0.24, -0.20), Vector3(0.70, -0.40, -0.58), Vector3(-0.20, 0.80, -0.56), 0.2]]],
		[[0.08, 0.30, 0.55], [
			[0.0] + LOW_L, [0.17, Vector3(-0.40, -0.30, 0.14), Vector3(-0.56, -0.80, 0.16), Vector3(0.10, -0.20, -0.97), 0.1]]],
		{M.TW: [[0, 0, 0, 0], [0.11, 0.04, 0.60, 0], [0.19, -0.08, -0.55, 0], [0.32, 0, -0.40, 0], [0.58, 0, 0, 0]],
		M.HIP: [[0, 0, 0, 0], [0.11, 0, -0.05, 0.03], [0.20, 0, -0.02, -0.05], [0.58, 0, 0, 0]]}],
	# Flip: both hands on a wheel in front of them, one high and one low, and right round with it
	Kit.ALT: [
		[[0.08, 0.40, 0.62], [
			[0.0, Vector3(0.20, -0.20, -0.34), Vector3(-0.30, 0.50, -0.81), Vector3(-0.50, 0.72, 0.48), 0.4],
			[0.15, Vector3(0.12, 0.20, -0.36), Vector3(-0.62, 0.56, -0.55), Vector3(-0.60, 0.10, 0.79), 0.6],
			[0.20, Vector3(0.10, 0.21, -0.36), Vector3(-0.64, 0.54, -0.55), Vector3(-0.60, 0.10, 0.79), 0.6],
			[0.31, Vector3(0.50, -0.26, -0.22), Vector3(0.62, -0.46, -0.64), Vector3(-0.10, 0.76, -0.64), 0.0],
			[0.42, Vector3(0.46, -0.30, -0.18), Vector3(0.56, -0.56, -0.61), Vector3(-0.10, 0.70, -0.70), 0.1]]],
		[[0.08, 0.40, 0.62], [
			[0.0, Vector3(-0.20, -0.24, -0.34), Vector3(0.30, 0.40, -0.87), Vector3(0.50, 0.76, 0.42), 0.4],
			[0.15, Vector3(-0.12, -0.32, -0.34), Vector3(0.70, -0.10, -0.71), Vector3(-0.10, 0.98, -0.18), 0.6],
			[0.20, Vector3(-0.10, -0.33, -0.34), Vector3(0.70, -0.10, -0.71), Vector3(-0.10, 0.98, -0.18), 0.6],
			[0.31, Vector3(-0.48, 0.22, -0.20), Vector3(-0.52, 0.72, -0.46), Vector3(0.60, 0.66, 0.46), 0.0],
			[0.42, Vector3(-0.46, 0.14, -0.18), Vector3(-0.54, 0.66, -0.52), Vector3(0.60, 0.68, 0.42), 0.1]]],
		{M.TW: [[0, 0, 0, 0], [0.17, -0.06, 0.18, 0.16], [0.30, 0.12, -0.20, -0.22], [0.62, 0, 0, 0]],
		M.HIP: [[0, 0, 0, 0], [0.17, 0, -0.07, 0], [0.30, 0, 0.02, 0], [0.62, 0, 0, 0]],
		M.HD: [[0, 0, 0, 0], [0.17, -0.06, 0, 0.16], [0.30, 0.10, 0, -0.20], [0.62, 0, 0, 0]]}],
	# the Loop: swung back low and tossed underhand, a step into it
	Kit.ONE: [
		[[0.05, 0.40, 0.62], [
			[0.0, Vector3(0.30, -0.44, 0.06), Vector3(0.05, -0.90, 0.42), Vector3(0.30, -0.36, -0.88), 0.7],
			[0.08, Vector3(0.32, -0.40, 0.24), Vector3(0.10, -0.80, 0.60), Vector3(0.40, -0.50, -0.77), 0.7],
			[0.16, Vector3(0.20, -0.20, -0.46), Vector3(-0.10, 0.20, -0.97), Vector3(0.86, 0.50, 0.02), 0.1],
			[0.27, Vector3(0.15, 0.12, -0.44), Vector3(-0.14, 0.74, -0.66), Vector3(0.80, 0.44, 0.40), 0.0],
			[0.40, Vector3(0.17, 0.02, -0.42), Vector3(-0.12, 0.56, -0.82), Vector3(0.50, 0.70, 0.50), 0.2]]],
		[[0.08, 0.34, 0.60], [
			[0.0] + LOW_L, [0.15, Vector3(-0.36, -0.36, 0.10), Vector3(-0.44, -0.86, 0.26), Vector3(0.10, -0.24, -0.96), 0.2]]],
		{M.TW: [[0, 0, 0, 0], [0.08, -0.08, -0.34, 0], [0.19, -0.10, 0.34, 0], [0.62, 0, 0, 0]],
		M.HIP: [[0, 0, 0, 0], [0.09, 0, -0.08, 0.04], [0.20, 0, -0.02, -0.08], [0.62, 0, 0, 0]]}],
	# Playback: drawn like a bow, the left hand out ahead, the right one back past the ear, and loosed
	Kit.TWO: [
		[[0.06, 0.52, 0.76], [
			[0.0, Vector3(0.06, -0.06, -0.42), Vector3(-0.40, 0.20, -0.89), Vector3(-0.40, 0.86, 0.30), 0.7],
			[0.08, Vector3(0.02, 0.00, -0.44), Vector3(-0.42, 0.24, -0.87), Vector3(-0.36, 0.86, 0.36), 0.8],
			[0.26, Vector3(0.36, 0.10, 0.02), Vector3(-0.44, 0.30, -0.85), Vector3(-0.44, 0.76, 0.48), 0.8],
			[0.34, Vector3(0.14, 0.04, -0.54), Vector3(-0.06, 0.12, -0.99), Vector3(-0.60, 0.78, 0.14), 0.0],
			[0.52, Vector3(0.16, -0.02, -0.53), Vector3(-0.04, -0.08, -0.99), Vector3(-0.60, 0.80, -0.02), 0.1]]],
		[[0.06, 0.34, 0.66], [
			[0.0, Vector3(-0.10, -0.08, -0.44), Vector3(0.30, 0.30, -0.90), Vector3(0.30, 0.86, 0.40), 0.5],
			[0.10, Vector3(-0.08, 0.02, -0.50), Vector3(0.24, 0.40, -0.88), Vector3(0.24, 0.86, 0.45), 0.6],
			[0.27, Vector3(-0.12, 0.04, -0.54), Vector3(0.10, 0.36, -0.93), Vector3(0.20, 0.90, 0.38), 0.6],
			[0.37, Vector3(-0.42, -0.28, 0.04), Vector3(-0.52, -0.80, -0.10), Vector3(0.10, -0.10, -0.99), 0.0]]],
		{M.TW: [[0, 0, 0, 0], [0.24, 0.06, -0.52, 0], [0.34, -0.08, 0.40, 0], [0.50, -0.02, 0.22, 0], [0.76, 0, 0, 0]],
		M.HIP: [[0, 0, 0, 0], [0.24, 0, -0.05, 0.05], [0.35, 0, -0.03, -0.07], [0.76, 0, 0, 0]]}],
	# Last reel: gathered at the belt, drawn up overhead on its threads, tall, and thrown wide as the dome comes down
	Kit.ULTIMATE: [
		[[0.24, 1.86, 2.25], [
			[0.0, Vector3(0.16, -0.36, -0.28), Vector3(-0.60, 0.10, -0.79), Vector3(-0.20, 0.96, 0.10), 0.3],
			[0.35, Vector3(0.13, -0.34, -0.30), Vector3(-0.60, 0.34, -0.72), Vector3(-0.10, 0.86, 0.50), 0.4],
			[0.85, Vector3(0.20, 0.04, -0.38), Vector3(-0.44, 0.76, -0.48), Vector3(-0.30, 0.40, 0.87), 0.2],
			[1.25, Vector3(0.22, 0.44, -0.12), Vector3(-0.30, 0.94, -0.10), Vector3(-0.30, 0.0, 0.95), 0.1],
			[1.45, Vector3(0.17, 0.48, -0.08), Vector3(-0.34, 0.94, 0.02), Vector3(-0.30, -0.10, 0.95), 0.6],
			[1.57, Vector3(0.60, 0.02, -0.16), Vector3(0.90, 0.30, -0.30), Vector3(-0.20, 0.90, 0.38), 0.0],
			[1.86, Vector3(0.56, -0.10, -0.16), Vector3(0.84, 0.10, -0.52), Vector3(-0.10, 0.98, 0.16), 0.1]]],
		[[0.24, 1.86, 2.25], [
			[0.0, Vector3(-0.16, -0.38, -0.28), Vector3(0.60, 0.10, -0.79), Vector3(0.20, 0.96, 0.10), 0.3],
			[0.35, Vector3(-0.13, -0.36, -0.30), Vector3(0.60, 0.34, -0.72), Vector3(0.10, 0.86, 0.50), 0.4],
			[0.85, Vector3(-0.20, 0.02, -0.38), Vector3(0.44, 0.76, -0.48), Vector3(0.30, 0.40, 0.87), 0.2],
			[1.25, Vector3(-0.22, 0.43, -0.12), Vector3(0.30, 0.94, -0.10), Vector3(0.30, 0.0, 0.95), 0.1],
			[1.45, Vector3(-0.17, 0.47, -0.08), Vector3(0.34, 0.94, 0.02), Vector3(0.30, -0.10, 0.95), 0.6],
			[1.57, Vector3(-0.60, 0.02, -0.16), Vector3(-0.90, 0.30, -0.30), Vector3(0.20, 0.90, 0.38), 0.0],
			[1.86, Vector3(-0.56, -0.10, -0.16), Vector3(-0.84, 0.10, -0.52), Vector3(0.10, 0.98, 0.16), 0.1]]],
		{M.HD: [[0, 0, 0, 0], [0.35, -0.16, 0, 0], [1.2, 0.16, 0, 0], [1.45, 0.24, 0, 0], [1.60, 0.04, 0, 0], [2.2, 0, 0, 0]],
		M.TW: [[0, 0, 0, 0], [0.35, -0.04, 0, 0], [1.4, 0.10, 0, 0], [1.58, -0.02, 0, 0], [2.2, 0, 0, 0]],
		M.HIP: [[0, 0, 0, 0], [0.35, 0, -0.09, 0], [1.3, 0, 0.015, 0], [1.46, 0, 0.02, 0], [1.60, 0, -0.08, 0], [2.2, 0, 0, 0]]}],
	# an ear to the tape: the hand up at the hood, the head over to it
	"idle": [
		[[0.8, 2.9, 3.6], [
			[0.0] + LOW_R,
			[0.9, Vector3(0.22, 0.07, -0.15), Vector3(-0.30, 0.94, 0.10), Vector3(-0.30, -0.10, 0.95), 0.25],
			[2.9, Vector3(0.21, 0.09, -0.14), Vector3(-0.32, 0.93, 0.12), Vector3(-0.30, -0.10, 0.95), 0.2]]],
		[],
		{M.HD: [[0, 0, 0, 0], [1.0, -0.05, -0.16, -0.26], [2.6, -0.07, -0.20, -0.28], [3.5, 0, 0, 0]]}],
	# loose: they roll their shoulders and shake the tape out of both hands
	"idle_far": [
		[[0.4, 1.7, 2.3], [
			[0.0] + LOW_R,
			[0.5, Vector3(0.38, -0.30, -0.22), Vector3(0.36, -0.40, -0.84), Vector3(-0.60, 0.60, -0.52), 0.1],
			[1.7, Vector3(0.40, -0.32, -0.20), Vector3(0.40, -0.44, -0.80), Vector3(-0.60, 0.60, -0.52), 0.0]]],
		[[0.5, 1.8, 2.4], [
			[0.0] + LOW_L,
			[0.6, Vector3(-0.38, -0.32, -0.20), Vector3(-0.36, -0.44, -0.82), Vector3(0.60, 0.60, -0.52), 0.1],
			[1.8, Vector3(-0.40, -0.34, -0.18), Vector3(-0.40, -0.48, -0.78), Vector3(0.60, 0.60, -0.52), 0.0]]],
		{M.HD: [[0, 0, 0, 0], [0.5, 0.06, 0.10, 0.30], [1.1, 0.04, -0.10, -0.26], [1.8, 0, 0, -0.10], [2.4, 0, 0, 0]],
		M.TW: [[0, 0, 0, 0], [0.5, 0.05, 0.14, 0], [1.1, 0.03, -0.14, 0], [2.3, 0, 0, 0]]}],
	# won, first side: a hand to the chest and a short nod, then held out to the side, open
	"won": [
		[[0.7, 99.0, 100.0], [
			[0.0] + LOW_R,
			[0.8, Vector3(-0.02, -0.20, -0.25), Vector3(-0.90, 0.36, -0.20), Vector3(-0.10, 0.60, 0.79), 0.2],
			[2.0, Vector3(-0.02, -0.20, -0.25), Vector3(-0.90, 0.36, -0.20), Vector3(-0.10, 0.60, 0.79), 0.2],
			[2.9, Vector3(0.46, -0.20, -0.30), Vector3(0.62, 0.20, -0.76), Vector3(0.70, 0.40, 0.58), 0.1]]],
		[],
		{M.HD: [[0, 0, 0, 0], [0.9, 0.02, 0, 0], [1.3, -0.26, 0, 0], [1.8, -0.20, 0, 0], [2.4, 0.10, 0, 0], [3.0, 0.08, -0.14, 0]],
		M.TW: [[0, 0, 0, 0], [1.3, -0.08, 0, 0], [2.4, 0.03, -0.10, 0]]}],
	# far side: both arms flung up and out
	"won_far": [
		[[0.35, 99.0, 100.0], [
			[0.0] + LOW_R,
			[0.6, Vector3(0.44, 0.34, -0.12), Vector3(0.40, 0.90, -0.16), Vector3(-0.66, 0.30, 0.68), 0.0]]],
		[[0.45, 99.0, 100.0], [
			[0.0] + LOW_L,
			[0.7, Vector3(-0.50, 0.22, -0.14), Vector3(-0.60, 0.78, -0.18), Vector3(0.60, 0.44, 0.66), 0.0]]],
		{M.HD: [[0, 0, 0, 0], [0.7, 0.26, 0, 0.16]], M.TW: [[0, 0, 0, 0], [0.7, 0.14, 0, 0]]}],
	# lost: the hands folded in front, the head down, still straight
	"lost": [
		[[0.8, 99.0, 100.0], [
			[0.0] + LOW_R,
			[1.0, Vector3(0.09, -0.50, -0.20), Vector3(-0.70, -0.68, -0.20), Vector3(-0.10, 0.20, -0.97), 0.35]]],
		[[0.9, 99.0, 100.0], [
			[0.0] + LOW_L,
			[1.1, Vector3(-0.09, -0.48, -0.25), Vector3(0.70, -0.68, -0.20), Vector3(0.10, 0.20, -0.97), 0.35]]],
		{M.HD: [[0, 0, 0, 0], [1.4, -0.42, 0, 0]]}],
	# far side: a hand thrown up at it, and dropped
	"lost_far": [
		[[0.3, 1.3, 1.8], [
			[0.0] + LOW_R,
			[0.45, Vector3(0.42, 0.06, -0.26), Vector3(0.44, 0.74, -0.50), Vector3(-0.60, 0.60, 0.53), 0.1],
			[1.3, Vector3(0.46, -0.10, -0.24), Vector3(0.62, 0.40, -0.68), Vector3(-0.40, 0.86, 0.30), 0.2]]],
		[],
		{M.HD: [[0, 0, 0, 0], [0.5, 0.10, -0.20, 0], [1.6, -0.30, 0.30, 0.20]], M.TW: [[0, 0, 0, 0], [0.5, 0, -0.12, 0], [1.6, -0.05, 0.10, 0]]}],
}

static var _fall := {}

var far := false ## The side of the tape that plays.
var winding := false ## The tape is being wound back.
var own: Own ## What does their own hands, in their own view.

var _faces: Array[Figure] = [] # the first side's and the far one's
var _reels: Array = [] # per figure: [bone, its rest turn, its axis]
var _turned := 0.0 # radians the reels have turned
var _whirl := 0.0 # they race for a moment
var _needle := 9.0 # seconds since the last needle left
var _hand_next := 0
var _flick := [9.0, 9.0]
var _burning: Array[MeshInstance3D] = [] # what the far side adds to their own arms
var _said := {} # the moves others see, ready to be read
var _firing := 0.0 # seconds since the first needle of a row
var _was_firing := false
var _was_winding := false


func _ready() -> void:
	_make("korda")
	if _own:
		_make_hands()
		return
	var other := Figure.make("korda_far", false)
	other.player = player
	other.top_level = true
	player.add_child(other)
	other.global_transform = player.view.global_transform
	other.hide()
	_faces = [figure, other]
	for f in _faces:
		for i in 2:
			f.mover.fist(i, 62, 66, 14, 22)
		var its := []
		for bone: String in ["reelR", "reelL"]:
			var b := f.skeleton.find_bone(bone)
			if b >= 0:
				its.append([b, f.skeleton.get_bone_rest(b).basis.get_rotation_quaternion(),
						(f.skeleton.get_bone_global_rest(b).basis.inverse() * Vector3.BACK).normalized()])
		_reels.append(its)
	_strings(other)


func _notification(what: int) -> void: # the actor frees the figure that shows, this the other one
	if what == NOTIFICATION_PREDELETE:
		for f: Variant in _faces:
			if is_instance_valid(f) and not f.is_queued_for_deletion():
				f.queue_free()


## The loose tape of the far side swings after them.
func _strings(f: Figure) -> void:
	var sk := f.skeleton
	for whip: String in WHIPS:
		var from := PackedVector3Array()
		for i in 4:
			var b := sk.find_bone("%s%d" % [whip, i + 1])
			if b < 0:
				break
			from.append(sk.get_bone_global_rest(b).origin)
		for i in from.size():
			var tip_ := from[i + 1] - from[i] if i + 1 < from.size() else from[i] - from[i - 1]
			f.mover.links.add(f.mover.rig, "%s%d" % [whip, i + 1], tip_, 2.2, 0.35, 2.0, 3.0, 0.45)


func set_rim(rim: Color) -> void:
	_rim = rim
	if _own:
		figure.set_rim(rim)
	for f in _faces:
		f.set_rim(rim)


## The other side of the tape plays.
func turn_to(far_now: bool) -> void:
	_whirl = 0.5
	if far_now == far:
		return
	far = far_now
	if _own:
		for b in _burning:
			b.visible = far
		return
	var next := _faces[int(far)]
	next.global_transform = figure.global_transform
	next.mover.reset()
	next.visible = figure.visible
	figure.visible = false
	figure = next


## A needle leaves their fingers, or the Lash, the strip and the loop their hand: where that is.
func muzzle() -> Vector3:
	var i := 0
	if not far and (_act() & Kit.ACT_SLOT) - 1 != Kit.TWO:
		i = own.shoot() if _own else _hand_next # the needles, off one hand and then the other
		_hand_next = 1 - i
		_needle = 0.0
		_flick[i] = 0.0
	return tip(i)


## The index fingertip of hand `i`, 0 the right one.
func tip(i := 0) -> Vector3:
	return finger(i, 0)


## The end of finger `f` of hand `i`: index, middle, ring, little. As it is drawn now.
func finger(i: int, f: int) -> Vector3:
	return figure.skeleton.global_transform * _pad(i, f)


## The same from the skeleton's own middle.
func _pad(i: int, f: int) -> Vector3:
	if _own:
		return own.arms.pad(i, f)
	var rig: Rig = figure.mover.rig
	var bone: int = rig.id["tips" + "RL"[i]]
	var on := rig.palm(i) * Vector3(0.045, 0.0, (f - 1.2) * 0.022)
	if bone in rig.loose: # those are only worked out when asked for
		rig._work_out(bone)
	return rig.at[bone] + rig.bent[bone] * on


## The middle of the right palm: what they throw lies there.
func hand() -> Vector3:
	return finger(0, 1).lerp(figure.mark("handR").global_position, 0.4)


## The middle of their back, between the reels.
func reels() -> Vector3:
	if _own:
		return player.head.global_transform * Vector3(0, -0.45, 0.1)
	return figure.mark("chest").global_position + figure.global_basis * Vector3(0, 0.05, 0.28)


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	_needle += dt
	for i in 2:
		_flick[i] += dt
	_whirl = maxf(0.0, _whirl - dt)
	if _own:
		_show_own(slot, phase, t, dt)
		return
	var into := _follow_act(slot, phase, t, dt, ENDS)
	if not _live(dt, _falls()):
		return
	_suffer(dt)
	var m := figure.mover
	var c := m.c
	c.fill(Vector3.ZERO)
	c[M.FI] = Vector3(0.30, 0.30, 0) if not far else Vector3(0.16, 0.16, 0)
	var hold := [LOW_R, LOW_L] # how each hand is held, by how much of it
	var much := [0.0, 0.0]
	var move: Variant = null
	var at := 0.0
	if ending != 0:
		move = ("won" if ending > 0 else "lost") + ("_far" if far else "")
		at = _end_t
		if ending > 0 and far: # swaying, never still
			c[M.TW] += Vector3(0, 0.10 * sin(_end_t * 2.6), 0.07 * sin(_end_t * 5.2)) * smoothstep(0.5, 1.0, _end_t)
			c[M.HIP] += Vector3(0.03 * sin(_end_t * 2.6), 0, 0)
	elif into >= 0.0 and SEEN.has(_clip) and (_clip != Kit.WEAPON or far):
		move = _clip
		at = into
	elif _needle < AIMING:
		var k := smoothstep(0.0, 0.06, _firing) * (1.0 - smoothstep(AIMING - 0.2, AIMING, _needle))
		much = [k, k]
		for i in 2:
			var flick := exp(-_flick[i] * 14.0)
			var n: Array = NEEDLES[i]
			hold[i] = [n[0] + Vector3(0, 0.03, -0.11) * flick, n[1] + Vector3(0, -0.36, 0) * flick, n[2], n[3] * (1.0 - flick)]
		c[M.TW] += Vector3(0, 0.12 * (exp(-_flick[1] * 10.0) - exp(-_flick[0] * 10.0)), 0)
	elif winding: # one hand winds in front of the other
		much = [1.0, 1.0]
		hold = [WINDING[0].duplicate(), WINDING[1]]
		hold[0][0] += Vector3(cos(_clock * 13.0), sin(_clock * 13.0), 0) * 0.06
		c[M.HD] += Vector3(-0.12, 0, 0)
	else:
		at = _fidget(dt, _calm(), 2.5 if far else 3.7)
		if at >= 0.0:
			move = "idle_far" if far else "idle"
	_firing = _firing + dt if _needle < AIMING else 0.0
	if winding != _was_winding or (_needle < AIMING) != _was_firing: # neither has a beginning of its own
		_ease(0.08 if _needle < AIMING else 0.16)
	_was_winding = winding
	_was_firing = _needle < AIMING
	if move != null:
		var its: Array = _seen_move(move)
		_play(c, its[2], at)
		for i in 2:
			if its[i].is_empty():
				continue
			var w: Array = its[i].w
			much[i] = smoothstep(0.0, w[0], at) * (1.0 - smoothstep(w[1], w[2], at))
			hold[i] = [its[i].at.at(at), null, null, its[i].shut.at(at).x]
			m.grips[i] = its[i].turn.at(at)
			if move is String and move == "idle_far": # shaken out
				hold[i][0] += Vector3(sin(_clock * 38.0 + i), cos(_clock * 33.0 + i), 0) * 0.018 * smoothstep(0.5, 0.8, at)
	for i in 2:
		c[M.HR + i] = hold[i][0]
		if i == 0:
			c[M.WT].x = much[i]
			c[M.FI].x = lerpf(c[M.FI].x, hold[i][3], much[i])
		else:
			c[M.WT].y = much[i]
			c[M.FI].y = lerpf(c[M.FI].y, hold[i][3], much[i])
		if hold[i][1] != null:
			m.grips[i] = m.rig.turned(i, hold[i][1], -(hold[i][2] as Vector3))
	m.step(player.head.rotation.x, dt)
	_turn_reels(dt)
	_draw_threads(into)


## A move of SEEN, ready to be read: [right hand, left hand, the body].
func _seen_move(name_: Variant) -> Array:
	if _said.has(name_):
		return _said[name_]
	var rig := figure.mover.rig # both figures have the same bones
	var its := []
	for i in 2:
		var hand: Array = SEEN[name_][i]
		if hand.is_empty():
			its.append({})
			continue
		var keys: Array = hand[1]
		its.append({"w": hand[0], "at": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z])),
				"turn": Turns.through(rig, i, keys.map(func(k: Array) -> Array: return [k[0], k[2], k[3]])),
				"shut": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[4], 0, 0]))})
	its.append(Keys.table(SEEN[name_][2]))
	_said[name_] = its
	return its


## The tape between their hands, as others see it: the strip that is wound or drawn, and the threads of Last reel.
func _draw_threads(into: float) -> void:
	var draws := into >= 0.0 and _clip == Kit.TWO and into > 0.05 and into < 0.30
	if draws or winding and into < 0.0:
		var a := _pad(1, 0)
		var b := _pad(0, 0)
		var mid := a.lerp(b, 0.5) - Vector3(0, 0.0 if draws else 0.02, 0)
		for part: Array in [[a, mid], [mid, b]]:
			_thread(part[0], part[1], 0.010, false)
			_thread(part[0] + Vector3(0, 0.0055, 0), part[1] + Vector3(0, 0.0055, 0), 0.0022, true)
	elif into > 0.25 and _clip == Kit.ULTIMATE and into < 1.5:
		for f in 4: # they cross over, faster and faster
			_thread(_pad(1, f), _pad(0, (f + int(into * into * 5.0)) % 4), 0.0042, f % 2 == 0)


## A strip from `a` to `b` for this frame, wide enough to be seen from 25 m.
func _thread(a: Vector3, b: Vector3, wide: float, bright: bool) -> void:
	if is_instance_valid(Vfx.stage) and figure.is_visible_in_tree():
		var to := figure.skeleton.global_transform
		Vfx.stage.cord(to * a, to * b, Vector2.ONE * wide * 4.0, Ink.KORDA if bright else Ink.KORDA_TAPE, 0.4 if bright else 0.0)


func _turn_reels(dt: float) -> void:
	var fast: float = SPIN[int(far)]
	if winding:
		fast = -9.0
	elif _clip == Kit.ULTIMATE and _phase == W:
		fast = -4.0 - 16.0 * _t
	_turned += (fast + _whirl * 40.0) * dt
	var sk := figure.skeleton
	for i in _reels[int(far)].size():
		var its: Array = _reels[int(far)][i]
		sk.set_bone_pose_rotation(its[0], its[1] * Quaternion(its[2], _turned * (1.0 if i == 0 else -1.0)))


# ---- their own view

func _make_hands() -> void:
	own = Own.new(self, figure, player)
	for mi: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("far"):
			mi.hide()
			_burning.append(mi)


## Their own hands carry on from where they are, whatever comes next: nothing has to be eased over.
func _ease(seconds: float) -> void:
	if not _own:
		super(seconds)


func _show_own(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, OWN_ENDS)
	if _live(dt, _falls()):
		own.show(_clip if into >= 0.0 else -1, into, far, winding, dt)
	else:
		own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))


# ---- the moves others see

## Their knees give, and they go over backwards, one reel first.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.14, 0, -0.04, 0.03], [0.45, 0, -0.36, 0.14], [0.75, 0.04, -0.62, 0.34], [1.05, 0.05, -0.74, 0.44]],
		"hips": [[0, 0, 0, 0], [0.16, -8, 0, 2], [0.45, 10, 0, 6], [0.75, 52, 8, 10], [1.05, 82, 10, 12]],
		"spine": [[0, -4, 0, 0], [0.16, -12, 0, 0], [0.5, 8, 0, 4], [0.85, 8, 0, 6], [1.1, 2, 0, 6]],
		"chest": [[0, 0, 0, 0], [0.16, -10, 0, 0], [0.5, 8, 0, -3], [0.85, 4, 0, -6], [1.1, 0, 0, -6]],
		"neck": [[0, 0, 0, 0], [0.16, 14, 0, 8], [0.55, -6, 0, 12], [0.95, 8, 0, 14], [1.2, 2, 0, 16]],
		"head": [[0, 0, 0, 0], [0.16, 12, 0, 8], [0.55, -8, 0, 14], [0.95, 6, 10, 16], [1.3, 0, 22, 16]],
		"thighR": [[0, 0, 0, 0], [0.45, 62, 0, 6], [0.75, 44, 0, 10], [1.05, 8, 0, 10]],
		"shinR": [[0, 0, 0, 0], [0.45, -96, 0, 0], [0.75, -60, 0, 0], [1.05, -14, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.45, 48, 0, -8], [0.75, 66, 0, -12], [1.05, 34, 0, -14]],
		"shinL": [[0, 0, 0, 0], [0.45, -88, 0, 0], [0.75, -84, 0, 0], [1.05, -52, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.7, -16, 0, 0], [1.05, -28, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.7, -16, 0, 0], [1.05, -28, 0, 0]],
		"upperarmR": [[0, 10, 0, 20], [0.16, 44, 0, 46], [0.45, 26, 0, 42], [0.8, 4, 0, 60], [1.1, 0, 0, 68]],
		"forearmR": [[0, 16, 0, 0], [0.16, 40, 0, 0], [0.6, 26, 0, 0], [1.1, 18, 0, 0]],
		"upperarmL": [[0, 10, 0, -20], [0.16, 44, 0, -46], [0.45, 26, 0, -38], [0.8, 4, 0, -48], [1.1, 0, 0, -52]],
		"forearmL": [[0, 16, 0, 0], [0.16, 40, 0, 0], [0.6, 30, 0, 0], [1.1, 34, 0, 0]],
	})
	return _fall
