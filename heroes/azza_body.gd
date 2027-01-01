extends "res://motion/actor.gd"
## Azza's body: the modelled figure for others, both hands in her own view, and the staff with the black fire at
## its head. Slow certainty: she draws breath, then lets go. heroes/azza_look.gd owns it and tells it what she
## does and how full the fire is. How she moves: MOTION.md
##
## Every pose is said of the staff: where the grip is, which way its head points and which way the knuckles of the
## hand round it go. The hands follow from that, so that no hand is ever left with the turn of an old clip.

const Ink := preload("res://abilities/azza_ink.gd")
const Parts := preload("res://abilities/parts.gd")
const M := Mover
const Rig := preload("res://motion/rig.gd")
const STAFF := "res://art/azza_staff.glb" # stands along y, the fist closes round its middle
const FLAME := "res://art/azza_flame.glb" # its foot at 0
const FLAME_AT := 0.738 # metres up the staff from the grip
const HEART := 0.095 # the middle of the flame, over its foot
const FOOT := 1.255 # and from the grip to the lower end
const IN_FIST := Vector3(0.062, 0.030, 0.0) # the staff in a hand: along the fingers, into the palm, to the little finger
const CURL := [72.0, 80.0, 60.0, 34.0] # a fist round it, degrees, see rig.gd
const LEFT_CURL := [80.0, 98.0, 92.0, 62.0] # the other hand's: seen from its back, the thumb has further to go
const ENDS := {Kit.WEAPON: 0.95, Kit.ALT: 1.0, Kit.ONE: 1.05, Kit.ULTIMATE: 2.3}
const GUARD := 3.0 # seconds the staff stays up after she has done something

# What a pose is made of besides the parts of mover.gd: G the grip (from the eyes in her own view, from the base of
# the neck for others), S where the head of the staff points, K the knuckles of the right hand; L the left wrist,
# LA its knuckles, LD its little finger, F its fingers, their tips and the thumb in degrees; and U: how much of G, S, K; how much of L, LA, LD; how much the left holds
# the staff too.
enum { G = 100, S, K, L, LA, LD, F, U }
const LEFT_ON := -0.21 # where on the staff the left hand takes hold, metres up from the right one in her own view
const UP_STAFF := 0.32 # in her own view the right hand has it this much higher: a walking stick, its foot on the ground

const OWN := {
	G: Vector3(0.385, -0.245, -0.600), S: Vector3(-0.030, 1.0, -0.060), K: Vector3(-0.62, 0.02, -0.78),
	L: Vector3(-0.320, -0.560, -0.380), LA: Vector3(0.25, 0.02, -0.97), LD: Vector3(-0.25, -0.97, 0.0), F: Vector3(30, 38, -10)}
# Walking she sets it down before her once in two steps and goes by it. Shares of that: on the ground until STANDS
const STANDS := 0.56
const OWN_ON := {LA: Vector3(0.74, 0.10, -0.66)} # the left hand's knuckles while it holds the staff
const FREE_ARM := Vector3(-0.34, -0.50, 0.02) # where her left arm begins, and while it reaches over to the staff
const REACHING := Vector3(-0.16, -0.66, -0.12)
const CARRY := {G: Vector3(0.40, -0.22, -0.28), K: Vector3(-0.25, -0.10, -1.0)}
const TOUCHES := 0.24 # of two steps: how long its foot is on the ground as others see her go; she is quick, it is soon behind her
const AHEAD := 0.36 # how far it leans when it comes down before her, and how far when it leaves the ground behind her
const RAISED := {G: Vector3(0.39, -0.27, -0.34), S: Vector3(-0.12, 0.92, -0.36), K: Vector3(-0.35, -0.10, -0.95)}
const PLANTED := {G: Vector3(0.415, 1.262, -0.235), S: Vector3(0.03, 1.0, -0.02), K: Vector3(-0.30, 0.0, -1.0)} # from her feet

static var _seen_moves := {}
static var _own_moves := {}
static var _fall := {}

var full := 1.0 ## How much of the fire is back, 0 just after a ball has left.

var _staff: Node3D
var _fire: Node3D # the flame, scaled about its foot
var _ball: MeshInstance3D # what grows round it before Blackfire leaves
var _heart: Node3D # where everything of hers leaves
var _hand: Transform3D # the staff on the bone of her right hand
var _size := 1.0
var _flare := 0.0
var _guard := 9.0 # seconds since she last did something
var _raise := 0.0
var _going := 0.0
var _paces := 0.0 # steps, in her own view
var _fingers := Vector4.ZERO # of her left hand in her own view, and what they were as a move was cut off
var _fingers_from := Vector4.ZERO
var _reach := 0.0 # how far that arm reaches over to the staff
var _reach_from := 0.0
var _turning := 0.0
var _leftward := 0.0
var _yaw := INF
var _grips := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _from := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _easing := 0.0
var _ease_time := 0.1
var _cape: Array[int] = []
var _walk := 0.0 # how much of her walking the staff goes along with
var _stood := false # its foot is on the ground
var _topple := {} # the staff on its way down, once nobody holds it


func _ready() -> void:
	_make("azza")
	_staff = Figure.thing("azza", STAFF, Desiri.FRIEND, _own, player)
	_fire = Figure.thing("azza", FLAME, Desiri.FRIEND, _own, player)
	_fire.position.y = FLAME_AT
	_heart = Node3D.new()
	_heart.position.y = FLAME_AT + HEART
	_staff.add_child(_fire)
	_staff.add_child(_heart)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	_ball = Parts.add(_heart, ball, Vector3.ZERO, Ink.burning(0.42, 0.08))
	_ball.hide()
	var rig: Rig = figure.hands.rig if _own else figure.mover.rig
	# the hand as modelled: fingers, into the palm, little finger. The staff's head is on the side of the thumb
	var palm := rig.palm(0)
	_hand = Transform3D(Basis(rig.rest[rig.id["handR"]].inverse()) * Basis(palm.y, -palm.z, palm.y.cross(-palm.z)), rig.on_hand(0, IN_FIST))
	figure.mark("handR").add_child(_staff)
	if _own:
		_hand.origin = rig.on_hand(0, IN_FIST + Vector3(0, 0, UP_STAFF))
	_staff.transform = _hand
	for mi: MeshInstance3D in _staff.find_children("*", "MeshInstance3D", true, false):
		var lit := _fire.is_ancestor_of(mi) or mi == _ball
		if _own or lit:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _own:
			mi.extra_cull_margin = 4.0
		else:
			mi.set_instance_shader_parameter("figure", 1.0)
	if _own:
		var h := figure.hands
		h.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
		h.fist(0, CURL[0], CURL[1], CURL[2], CURL[3])
		h.firm = [1.0, 1.0]
		h.shoulders = [Vector3(0.34, -0.50, 0.02), FREE_ARM]
		h.elbows = [Vector3(0.9, -0.45, 0.3), Vector3(-0.9, -0.55, 0.3)]
	else:
		var m := figure.mover
		m.fist(0, CURL[0], CURL[1], CURL[2], CURL[3])
		m.fist(1, LEFT_CURL[0], LEFT_CURL[1], LEFT_CURL[2], LEFT_CURL[3])
		m.links.add(m.rig, "plait", Vector3(0, -0.40, -0.01), 1.3, 0.5, 1.6, 2.0, 0.55)
		var long := [0.42, 0.45, 0.46]
		for i in 3: # the cape, each length later than the one it hangs on
			var bone := "cape%d" % (i + 1)
			_cape.append(m.rig.id[bone])
			m.links.add(m.rig, bone, Vector3(0, -long[i], 0.09), [1.05, 0.75, 0.60][i], [0.55, 0.60, 0.65][i], [1.5, 1.6, 1.8][i], [2.2, 1.9, 1.7][i], [0.65, 0.40, 0.35][i], -0.02)
		for b: String in ["coatFR", "coatFL"]:
			m.links.add(m.rig, b, Vector3(0, -0.6, -0.08), 1.4, 0.6, 1.8, 2.0, 0.9)
		for b: String in ["coatBR", "coatBL"]:
			m.links.add(m.rig, b, Vector3(0, -0.6, 0.10), 1.05, 0.6, 2.2, 1.6, 1.0)
	set_rim(Desiri.FRIEND)
	_learn()


## A move of two tables: what is added to the body, and what the staff and the hands do.
static func _move(body: Dictionary, staff: Dictionary) -> Array:
	return [Keys.table(body), Keys.table(staff)]


static func _learn() -> void:
	if _seen_moves:
		return
	_seen_moves = {
		# the fire is brought to bear and let go; her weight goes after it, and comes back slowly
		Kit.WEAPON: _move({
			M.TW: [[0, 0, 0, 0], [0.10, -0.08, 0.16, 0], [0.22, -0.13, 0.22, 0], [0.50, -0.04, 0.08, 0], [0.95, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.18, 0, -0.03, -0.05], [0.95, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.2, 0.05, -0.12, 0], [0.95, 0, 0, 0]],
		}, {
			U: [[0, 0, 0, 0], [0.09, 1, 0, 0], [0.45, 1, 0, 0], [0.95, 0, 0, 0]],
			G: [[0, 0.39, -0.27, -0.34], [0.10, 0.33, -0.19, -0.54], [0.20, 0.31, -0.18, -0.57], [0.55, 0.36, -0.24, -0.44], [0.95, 0.39, -0.27, -0.34]],
			S: [[0, -0.12, 0.92, -0.36], [0.10, -0.20, 0.66, -0.75], [0.20, -0.22, 0.56, -0.83], [0.55, -0.17, 0.80, -0.60], [0.95, -0.12, 0.92, -0.36]],
			K: [[0, -0.55, -0.10, -0.84]]}),
		# lifts the whole staff, and sets its foot down on the ground: the cold goes out from there
		Kit.ALT: _move({
			M.HIP: [[0, 0, 0, 0], [0.24, 0, 0.02, 0], [0.42, 0, -0.07, 0], [0.60, 0, -0.06, 0], [1.0, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.24, 0.10, 0, 0], [0.42, -0.14, 0, 0], [0.62, -0.12, 0, 0], [1.0, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.24, 0.06, 0, 0], [0.44, -0.14, 0, 0], [1.0, 0, 0, 0]],
		}, {
			U: [[0, 0, 0, 0], [0.18, 1, 1, 0], [0.62, 1, 1, 0], [1.0, 0, 0, 0]],
			G: [[0, 0.40, -0.32, -0.30], [0.24, 0.36, 0.04, -0.40], [0.29, 0.36, 0.04, -0.40], [0.41, 0.37, -0.36, -0.44], [0.62, 0.37, -0.35, -0.44], [1.0, 0.40, -0.32, -0.30]],
			S: [[0, 0.03, 1, -0.05], [0.24, 0.02, 1.0, 0.06], [0.41, 0.02, 1.0, -0.10], [1.0, 0.03, 1, -0.05]],
			K: [[0, -0.35, 0, -0.94]],
			L: [[0, -0.32, -0.44, -0.12], [0.24, -0.29, -0.10, -0.40], [0.41, -0.31, -0.38, -0.36], [0.62, -0.31, -0.38, -0.36], [1.0, -0.32, -0.46, -0.10]],
			LA: [[0, -0.25, -0.30, -0.90], [0.24, -0.30, 0.10, -0.95], [0.41, -0.25, -0.20, -0.95], [1.0, -0.2, -0.6, -0.7]],
			LD: [[0, -0.95, 0.0, 0.2]]}),
		# levels the staff at them; the other hand reaches out for what is theirs and draws it in
		Kit.ONE: _move({
			M.TW: [[0, 0, 0, 0], [0.18, 0.02, -0.30, 0], [0.34, -0.12, 0.22, 0], [0.60, -0.08, 0.18, 0], [1.05, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.18, 0, -0.04, 0.03], [0.36, 0, -0.08, -0.06], [1.05, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.2, 0, 0.12, 0], [0.4, 0, -0.14, 0], [1.05, 0, 0, 0]],
		}, {
			U: [[0, 0, 0, 0], [0.14, 1, 1, 0], [0.65, 1, 1, 0], [1.05, 0, 0, 0]],
			G: [[0, 0.38, -0.30, -0.24], [0.17, 0.35, -0.25, -0.22], [0.31, 0.27, -0.20, -0.52], [0.60, 0.29, -0.22, -0.48], [1.05, 0.38, -0.30, -0.24]],
			S: [[0, 0.05, 0.92, -0.34], [0.17, -0.10, 0.34, -0.93], [0.31, -0.08, 0.30, -0.95], [0.60, -0.06, 0.42, -0.90], [1.05, 0.05, 0.92, -0.34]],
			K: [[0, -0.86, -0.20, -0.40]],
			L: [[0, -0.30, -0.40, -0.10], [0.17, -0.22, -0.10, -0.52], [0.24, -0.22, -0.10, -0.53], [0.42, -0.16, -0.24, -0.26], [0.65, -0.17, -0.26, -0.25], [1.05, -0.32, -0.46, -0.08]],
			LA: [[0, 0.1, -0.2, -0.95], [0.20, 0.10, 0.10, -0.98], [0.42, 0.66, 0.20, -0.70], [1.05, 0, -0.6, -0.7]],
			LD: [[0, -0.8, -0.55, 0.0], [0.20, -0.88, 0.30, 0.0], [0.42, -0.50, -0.80, 0.0], [1.05, -0.9, 0, 0]]}),
		# both hands: the staff goes up over her with the fire growing on it, a breath, and it comes down at them
		Kit.ULTIMATE: _move({
			M.HIP: [[0, 0, 0, 0], [0.40, 0, -0.04, 0.02], [1.02, 0, 0.03, 0.05], [1.12, 0, 0.03, 0.05], [1.32, 0, -0.08, -0.08], [1.70, 0, -0.07, -0.06], [2.3, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.40, -0.04, 0, 0], [1.02, 0.20, 0, 0], [1.12, 0.22, 0, 0], [1.32, -0.22, 0.08, 0], [1.70, -0.18, 0.06, 0], [2.3, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.40, 0.10, 0, 0], [1.0, 0.24, 0, 0], [1.28, 0.02, 0, 0], [2.3, 0, 0, 0]],
		}, {
			U: [[0, 0, 0, 0], [0.30, 1, 1, 1], [1.62, 1, 1, 1], [2.0, 0.7, 0, 0], [2.3, 0, 0, 0]],
			G: [[0, 0.38, -0.28, -0.32], [0.40, 0.26, -0.06, -0.38], [1.02, 0.24, 0.32, -0.24], [1.12, 0.24, 0.33, -0.23], [1.31, 0.25, 0.06, -0.54], [1.50, 0.26, -0.08, -0.56], [1.75, 0.28, -0.10, -0.52], [2.3, 0.39, -0.27, -0.34]],
			S: [[0, -0.06, 0.95, -0.2], [0.40, -0.10, 1.0, -0.06], [1.02, -0.08, 0.98, 0.12], [1.12, -0.08, 0.97, 0.14], [1.31, -0.20, 0.72, -0.69], [1.50, -0.24, 0.52, -0.85], [1.75, -0.22, 0.62, -0.78], [2.3, -0.12, 0.92, -0.36]],
			K: [[0, -0.5, 0, -0.86]],
			LA: [[0, 0.62, 0.05, -0.78]]}),
		# brings the fire near her face, holds her hand to it, breathes it in and lets it go
		"idle": _move({
			M.HD: [[0, 0, 0, 0], [1.2, -0.06, -0.30, -0.08], [2.6, -0.10, -0.32, -0.10], [3.4, 0.12, -0.16, -0.04], [4.2, 0.06, 0, 0], [5.2, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [1.2, -0.02, -0.10, 0], [2.6, 0.05, -0.10, 0], [3.4, -0.03, -0.04, 0], [5.2, 0, 0, 0]],
		}, {
			U: [[0, 0, 0, 0], [1.1, 1, 1, 0], [3.4, 1, 1, 0], [5.0, 0, 0, 0]],
			G: [[0, 0.40, -0.32, -0.24], [1.2, 0.30, -0.62, -0.36], [2.6, 0.30, -0.61, -0.36], [5.0, 0.40, -0.32, -0.24]],
			S: [[0, 0.03, 1, -0.02], [1.2, -0.10, 0.99, -0.12], [2.6, -0.10, 0.99, -0.12], [5.0, 0.03, 1, -0.02]],
			K: [[0, -0.40, 0, -0.9]],
			L: [[0, -0.30, -0.44, -0.10], [1.3, -0.02, 0.0, -0.38], [2.6, -0.01, 0.02, -0.37], [3.6, -0.14, -0.16, -0.36], [5.0, -0.30, -0.46, -0.08]],
			LA: [[0, 0, -0.7, -0.7], [1.3, 0.55, 0.66, -0.50], [2.6, 0.55, 0.66, -0.50], [5.0, 0, -0.7, -0.7]],
			LD: [[0, -0.9, 0, 0], [1.3, -0.62, 0.05, -0.75], [2.6, -0.62, 0.05, -0.75], [5.0, -0.9, 0, 0]]}),
	}
	# Where the head of the staff is as something leaves it: abilities/azza_ink.gd, muzzle()
	_own_moves = {
		# the staff stays where it stands and tips at them: back a little, over, and upright again in its own time
		Kit.WEAPON: _move({}, {
			G: [[0, 0.385, -0.245, -0.600], [0.035, 0.392, -0.222, -0.565], [0.10, 0.325, -0.225, -0.680], [0.17, 0.315, -0.235, -0.695], [0.42, 0.378, -0.248, -0.615], [0.60, 0.388, -0.242, -0.592], [0.95, 0.385, -0.245, -0.600]],
			S: [[0, -0.030, 1.0, -0.060], [0.035, 0.010, 1.0, 0.090], [0.10, -0.110, 0.800, -0.590], [0.17, -0.130, 0.740, -0.670], [0.42, -0.040, 0.985, -0.160], [0.60, -0.025, 1.0, -0.020], [0.95, -0.030, 1.0, -0.060]],
			L: [[0, -0.320, -0.560, -0.380], [0.12, -0.330, -0.575, -0.370], [0.95, -0.320, -0.560, -0.380]]}),
		# up with all of it, her other hand over it, and down: its foot strikes the ground and the cold goes out
		Kit.ALT: _move({}, {
			G: [[0, 0.385, -0.245, -0.600], [0.17, 0.365, -0.050, -0.560], [0.27, 0.355, 0.000, -0.540], [0.31, 0.355, 0.000, -0.540], [0.405, 0.345, -0.345, -0.630], [0.47, 0.345, -0.300, -0.620], [0.62, 0.350, -0.308, -0.620], [1.0, 0.385, -0.245, -0.600]],
			S: [[0, -0.030, 1.0, -0.060], [0.27, -0.060, 1.0, 0.120], [0.405, -0.090, 1.0, -0.290], [0.62, -0.080, 1.0, -0.240], [1.0, -0.030, 1.0, -0.060]],
			L: [[0, -0.320, -0.560, -0.380], [0.17, -0.250, -0.100, -0.450], [0.28, -0.225, -0.010, -0.450], [0.31, -0.225, -0.010, -0.450], [0.405, -0.200, -0.205, -0.560], [0.62, -0.205, -0.195, -0.555], [1.0, -0.320, -0.560, -0.380]],
			LA: [[0, 0.25, 0.02, -0.97], [0.20, 0.10, 0.90, -0.42], [0.31, 0.10, 0.92, -0.38], [0.405, 0.16, 0.14, -0.98], [0.62, 0.16, 0.16, -0.98], [1.0, 0.25, 0.02, -0.97]],
			LD: [[0, -0.25, -0.97, 0.0], [0.18, -0.98, -0.10, -0.10], [0.66, -0.98, -0.15, 0], [1.0, -0.25, -0.97, 0.0]],
			F: [[0, 30, 38, -10], [0.20, 12, 18, -22], [0.405, 2, 6, -28], [0.62, 6, 10, -24], [1.0, 30, 38, -10]]}),
		# drawn back, then thrust at them level while the other hand flies out and tears what is theirs back to her
		Kit.ONE: _move({}, {
			G: [[0, 0.385, -0.245, -0.600], [0.15, 0.420, -0.130, -0.410], [0.30, 0.235, -0.175, -0.680], [0.58, 0.260, -0.185, -0.640], [1.05, 0.385, -0.245, -0.600]],
			S: [[0, -0.030, 1.0, -0.060], [0.15, 0.260, 0.930, 0.200], [0.30, -0.150, 0.520, -0.840], [0.58, -0.120, 0.620, -0.770], [1.05, -0.030, 1.0, -0.060]],
			L: [[0, -0.320, -0.560, -0.380], [0.14, -0.290, -0.200, -0.330], [0.27, -0.165, -0.055, -0.600], [0.35, -0.160, -0.050, -0.610], [0.48, -0.165, -0.170, -0.350], [0.70, -0.170, -0.185, -0.340], [1.05, -0.320, -0.560, -0.380]],
			LA: [[0, 0.25, 0.02, -0.97], [0.14, 0.20, 0.45, -0.86], [0.27, 0.15, 0.22, -0.96], [0.35, 0.15, 0.24, -0.96], [0.48, 0.84, 0.28, -0.46], [0.70, 0.84, 0.24, -0.46], [1.05, 0.25, 0.02, -0.97]],
			LD: [[0, -0.25, -0.97, 0.0], [0.14, -0.90, -0.40, 0], [0.35, -0.90, -0.40, 0], [0.48, -0.10, -1.0, 0.10], [0.70, -0.10, -1.0, 0.10], [1.05, -0.25, -0.97, 0.0]],
			F: [[0, 30, 38, -10], [0.24, 2, 6, -28], [0.35, 10, 14, -26], [0.47, 74, 84, 40], [0.70, 70, 78, 34], [1.05, 30, 38, -10]]}),
		# both hands: up over her with the fire growing on it, a last breath, and all of it down at them
		Kit.ULTIMATE: _move({}, {
			U: [[0, 1, 1, 0], [0.30, 1, 1, 1], [1.66, 1, 1, 1], [1.98, 1, 1, 0]],
			G: [[0, 0.385, -0.245, -0.600], [0.38, 0.190, -0.235, -0.460], [0.95, 0.140, -0.135, -0.560], [1.17, 0.145, -0.075, -0.500], [1.30, 0.200, -0.200, -0.690], [1.42, 0.200, -0.260, -0.720], [1.75, 0.210, -0.255, -0.690], [2.3, 0.385, -0.245, -0.600]],
			S: [[0, -0.030, 1.0, -0.060], [0.38, 0.020, 1.0, -0.220], [0.95, -0.050, 1.0, -0.340], [1.17, -0.050, 1.0, -0.100], [1.30, -0.010, 0.460, -0.880], [1.42, 0.000, 0.330, -0.940], [1.75, 0.000, 0.480, -0.870], [2.3, -0.030, 1.0, -0.060]],
			LA: [[0, 0.25, 0.02, -0.97]]}),
	}


func set_rim(rim: Color) -> void:
	super(rim)
	if _staff:
		Figure.rim_thing("azza", _staff, rim, _own)


## Where the fire is, in the world: everything of hers leaves from there.
func muzzle() -> Vector3:
	return _ball.global_position if _ball.visible else _heart.global_position


func _ease(seconds: float) -> void:
	super(seconds)
	_from = _grips.duplicate()
	_fingers_from = _fingers
	_reach_from = _reach
	_easing = seconds
	_ease_time = seconds


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	var into := _follow_act(slot, phase, t, dt, ENDS)
	_guard = 0.0 if into >= 0.0 else _guard + dt
	_burn(slot, phase, t, dt)
	if not _live(dt, _falls()):
		if _own:
			figure.hands.step(player, dt, clampf(_fallen * 2.0, 0.0, 1.0))
		else:
			_drop(dt)
		return
	_easing = maxf(0.0, _easing - dt)
	var c := figure.hands.c if _own else figure.mover.c
	c.fill(Vector3.ZERO)
	if _own:
		_draw_own(c, into, dt)
	else:
		_seen(c, into, dt)


## The fire: gone as a ball leaves, growing again until the next one is ready, and swelling for Blackfire.
func _burn(slot: int, phase: int, t: float, dt: float) -> void:
	var alive := _is_alive()
	var winding := phase == W
	var goal := lerpf(0.12, 0.92, smoothstep(0.0, 1.0, full)) if full < 1.0 else 1.0
	if winding and slot == Kit.ONE:
		goal = 1.25
	elif winding and slot == Kit.ALT:
		goal = 0.7 # what goes out of it as cold
	elif ending > 0:
		goal = 1.35
	elif ending < 0:
		goal = 0.55
	var big := 0.0
	if winding and slot == Kit.ULTIMATE:
		big = clampf(t / 1.3, 0.0, 1.0)
		goal = 1.0 + 0.9 * big
	if not alive:
		goal = 0.0
	if goal < _size - 0.5 and full < 0.2 or not winding and slot == Kit.ULTIMATE:
		_size = minf(_size, 0.12) # it has left with the ball
	_size = lerpf(_size, goal, 1.0 - exp(-(16.0 if alive else 5.0) * dt))
	_fire.visible = _size > 0.03
	var tongue := int(_clock * 12.0) # drawn on twos, like all her fire
	_fire.scale = Vector3(_size, _size * (1.0 + 0.10 * sin(tongue * 2.4)), _size)
	_fire.rotation = Vector3(0.05 * sin(tongue * 1.7), tongue * 0.9, 0.05 * cos(tongue * 2.1))
	_ball.visible = big > 0.25 and alive
	if _ball.visible:
		var wide := smoothstep(0.2, 1.0, big) * (0.36 if _own else 0.95)
		_ball.position.y = wide * 0.30 # it swells up out of the claws
		_ball.scale = Vector3.ONE * maxf(0.01, wide) * (1.0 + 0.04 * sin(_clock * 31.0))
		_ball.rotation = Vector3(_clock * 1.7, _clock * 3.0, 0)


## Which way hand `i` is turned: its knuckles `along`, its little finger to `down`. After a move was cut off it
## comes over from how it was.
func _turned(i: int, along: Vector3, down: Vector3) -> Quaternion:
	var rig: Rig = figure.hands.rig if _own else figure.mover.rig
	var goal := rig.turned(i, along, down)
	if _easing > 0.0:
		goal = goal.slerp(_from[i], smoothstep(0.0, 1.0, _easing / _ease_time))
	_grips[i] = goal
	return goal


## `v` made square to `to`.
static func _square(v: Vector3, to: Vector3) -> Vector3:
	return (v - to * v.dot(to)).normalized()


## From the wrist of a hand to the middle of what it holds: `along` its knuckles, the staff to `up`.
static func _to_grip(i: int, along: Vector3, up: Vector3) -> Vector3:
	var palm := along.cross(-up) * (1.0 if i == 0 else -1.0)
	return along * IN_FIST.x + palm * IN_FIST.y


static func _of(move: Array, part: int, t: float, else_: Vector3) -> Vector3:
	return (move[1][part] as Keys).at(t) if not move.is_empty() and move[1].has(part) else else_


func _draw_own(c: PackedVector3Array, into: float, dt: float) -> void:
	var move: Array = _own_moves.get(_clip, []) if into >= 0.0 else []
	var h := figure.hands
	var up := _of(move, S, into, OWN[S]).normalized()
	var along := _square(_of(move, K, into, OWN[K]), up)
	var grip := _of(move, G, into, OWN[G])
	if into < 0.0:
		var strides := _strides(h, dt)
		grip += strides[0]
		up = (up + (strides[1] as Vector3)).normalized()
	else:
		_walk = 0.0
	along = _square(along, up)
	c[M.HR] = grip - _to_grip(0, along, up)
	h.grips[0] = _turned(0, along, -up)
	var on := smoothstep(0.0, 1.0, _of(move, U, into, Vector3.ZERO).z)
	var la := _of(move, LA, into, OWN[LA]).normalized()
	var ld := _of(move, LD, into, OWN[LD])
	var at := _of(move, L, into, OWN[L])
	if on > 0.0:
		var round_ := _square(OWN_ON[LA], up)
		at = at.lerp(grip + up * LEFT_ON - _to_grip(1, round_, up), on)
		var held := h.rig.turned(1, la, ld).slerp(h.rig.turned(1, round_, -up), on)
		h.grips[1] = _over(1, held)
	else:
		h.grips[1] = _turned(1, la, ld)
	c[M.HL] = at
	h.bound = on
	var shut := smoothstep(0.55, 1.0, on)
	var f := _of(move, F, into, OWN[F]).lerp(Vector3(LEFT_CURL[0], LEFT_CURL[1], LEFT_CURL[2]), shut)
	_fingers = Vector4(f.x, f.y, f.z, LEFT_CURL[3] * shut)
	if _easing > 0.0:
		_fingers = _fingers.lerp(_fingers_from, smoothstep(0.0, 1.0, _easing / _ease_time))
		on = lerpf(on, _reach_from, smoothstep(0.0, 1.0, _easing / _ease_time))
	_reach = on
	h.shoulders[1] = FREE_ARM.lerp(REACHING, on)
	h.fist(1, _fingers.x, _fingers.y, _fingers.z, _fingers.w)
	c[M.FI] = Vector3(1, 1, 0)
	h.step(player, dt)


## What walking and looking up and down do to the staff in her own view: [added to the grip, added to its up].
func _strides(h: RefCounted, dt: float) -> Array:
	_walk = lerpf(_walk, h.going, 1.0 - exp(-7.0 * dt))
	if h.going > 0.05: # that clock starts anew as she stops: the staff does not
		_paces = h.clock
	var f := fposmod(_paces, 1.0)
	var stands: bool = f < STANDS and h.going > 0.15
	if stands and not _stood: # its foot comes down
		h.kick(Vector3(0, -0.16, 0.05) * _walk, Vector3(-0.16, 0, 0) * _walk)
	_stood = stands
	var lean := 0.0
	var lift := 0.0
	if f < STANDS: # she goes by it: it leans back to her, then after her
		var k := f / STANDS
		lean = lerpf(0.20, -0.24, k)
		lift = 0.012 * sin(k * PI)
	else: # and it swings round to the front, clear of the ground
		var k := (f - STANDS) / (1.0 - STANDS)
		lean = lerpf(-0.24, 0.20, smoothstep(0.0, 1.0, k))
		lift = 0.050 * sin(k * PI)
	# it stands in the world, not in her eye: looking down she sees more of it from above
	var pitch := clampf(player.head.rotation.x, -1.0, 0.8)
	return [Vector3(0.012 * lean, lift, -lean * 0.24) * _walk, Vector3(0, 0, lean * _walk - sin(pitch) * 0.38)]


func _over(i: int, goal: Quaternion) -> Quaternion:
	if _easing > 0.0:
		goal = goal.slerp(_from[i], smoothstep(0.0, 1.0, _easing / _ease_time))
	_grips[i] = goal
	return goal


func _seen(c: PackedVector3Array, into: float, dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var rig: Rig = m.rig
	var move: Array = []
	var t := into
	if into >= 0.0 and _seen_moves.has(_clip):
		move = _seen_moves[_clip]
	else:
		t = _fidget(dt, _calm() and _guard > GUARD, 5.2)
		if t >= 0.0:
			move = _seen_moves.idle
	if not move.is_empty():
		_play(c, move[0], t)
	# standing, the staff's foot is on the ground beside her; walking it is carried, and up while there is a fight
	var yaw: float = figure.global_rotation.y
	var spin := 0.0 if _yaw == INF else absf(angle_difference(_yaw, yaw)) / maxf(dt, 0.001)
	_yaw = yaw
	_turning = lerpf(_turning, clampf(spin * 0.8, 0.0, 1.0), 1.0 - exp(-8.0 * dt))
	_going = lerpf(_going, 1.0 if m.gait.going > 0.12 or not m.grounded else 0.0, 1.0 - exp(-7.0 * dt))
	_raise = move_toward(_raise, 1.0 if _guard < GUARD else 0.0, dt * (6.0 if _guard < GUARD else 1.2))
	var ph: float = TAU * m.gait.clock
	var neck := rig.at[3]
	var walk := smoothstep(0.0, 1.0, _going)
	var planted: Vector3 = PLANTED[G] - neck + Vector3(0, 0.07 * _turning, 0)
	# she goes by it: down before her with the left foot, back past her, up and round to the front again
	var f := fposmod(m.gait.clock + 0.5, 1.0)
	var lean := lerpf(AHEAD, -AHEAD, f / TOUCHES) if f < TOUCHES else lerpf(-AHEAD, AHEAD, smoothstep(0.0, 1.0, (f - TOUCHES) / (1.0 - TOUCHES)))
	var clear := 0.0 if f < TOUCHES else 0.13 * sin((f - TOUCHES) / (1.0 - TOUCHES) * PI)
	lean *= clampf(m.gait.going * 1.3, 0.0, 1.0)
	var grip := planted.lerp((CARRY[G] as Vector3) + Vector3(0.010 * sin(ph), 0.0, -0.30 * lean), walk)
	var up: Vector3 = (PLANTED[S] as Vector3).lerp(Vector3(-0.07, 1.0, lean), walk)
	var along: Vector3 = (PLANTED[K] as Vector3).lerp(CARRY[K], walk)
	# going to her left the cape blows across to the staff: it is held upright there, in front of the cloth
	var left_ := smoothstep(0.15, 0.7, -m.speed.x / 7.0)
	_leftward = lerpf(_leftward, left_ * walk, 1.0 - exp(-10.0 * dt))
	up = up.lerp(Vector3(-0.10, 1.0, -0.06), _leftward)
	grip = grip.lerp(Vector3(0.42, -0.24, -0.34), _leftward)
	var raised := smoothstep(0.0, 1.0, _raise) * (1.0 - 0.8 * _leftward)
	grip = grip.lerp(RAISED[G], raised)
	up = up.lerp(RAISED[S], raised)
	along = along.lerp(RAISED[K], raised)
	var u := Vector3.ZERO if move.is_empty() else _of(move, U, t, Vector3.ZERO)
	var left := _of(move, L, t, Vector3(-0.32, -0.46, -0.10))
	var la := _of(move, LA, t, Vector3(0, -0.7, -0.7)).normalized()
	var ld := _of(move, LD, t, Vector3(-0.9, 0, 0))
	if u.x > 0.0:
		grip = grip.lerp(_of(move, G, t, grip), u.x)
		up = up.lerp(_of(move, S, t, up), u.x)
		along = along.lerp(_of(move, K, t, along), u.x)
	var aim := maxf(u.x if into >= 0.0 else 0.0, raised * 0.5) # how much of looking up and down the staff goes along with
	if _clip == Kit.ALT and into >= 0.0: # that one goes to the ground whatever she looks at
		aim = 0.0
	if ending != 0:
		var k := smoothstep(0.0, 1.0, clampf(_end_t / 1.1, 0.0, 1.0))
		_end_pose(c, k)
		grip = grip.lerp((PLANTED[G] as Vector3) - neck + (Vector3(-0.02, 0, -0.06) if ending > 0 else Vector3(-0.27, -0.20, -0.16)), k)
		up = up.lerp(Vector3(0.02, 1, -0.02) if ending > 0 else Vector3(0.0, 1, 0.02), k)
		along = along.lerp(Vector3(-0.3, 0, -1) if ending > 0 else Vector3(-0.6, 0.25, -0.8), k)
		if ending > 0: # the free hand opens at her side, slowly
			u = Vector3(1, k, 0)
			left = Vector3(-0.36, -0.52 + 0.012 * sin(_end_t * 1.1), -0.28)
			la = Vector3(-0.42, 0.10, -0.90).normalized()
			ld = Vector3(0.80, -0.50, -0.30)
		else:
			u = Vector3(1, k, k)
			la = Vector3(0.70, 0.10, -0.70).normalized()
			aim = 0.0
	up = up.normalized()
	along = _square(along, up)
	var pitch: float = player.head.rotation.x
	# its foot stands on the ground or is held clear of it, however low she runs or bends
	var foot := neck.y + (Quaternion(Vector3.RIGHT, pitch * 0.75 * aim) * (grip - up * FOOT)).y
	var goes := walk * (1.0 - raised) * (1.0 - _leftward) * (1.0 - u.x) if ending == 0 else 0.0
	var want := 0.007 + lerpf(0.07 * walk * (1.0 - raised * 0.5), clear, goes)
	grip.y += lerpf(maxf(0.0, want - foot), want - foot, goes)
	var by := Quaternion(Vector3.RIGHT, pitch * 0.75) # what mover.gd turns the arms with
	var to := by.inverse() * Quaternion(Vector3.RIGHT, pitch * 0.75 * aim)
	c[M.HR] = to * (grip - _to_grip(0, along, up))
	c[M.WT].x = 1.0
	m.grips[0] = to * _turned(0, along, -up)
	c[M.FI] = Vector3(1, 0.15, 0)
	m.elbows[0] = Vector3(0.85, -0.55, 0.45)
	if u.y > 0.0:
		var on := smoothstep(0.0, 1.0, u.z)
		var hold := grip + up * (-0.27 if ending >= 0 else 0.13)
		var round_ := _square(la, up)
		var at := left.lerp(hold - _to_grip(1, round_, up), on)
		var held := rig.turned(1, la, ld).slerp(rig.turned(1, round_, -up), on)
		c[M.HL] = to * at
		c[M.WT].y = u.y
		c[M.FI].y = lerpf(0.15, 1.0, smoothstep(0.5, 1.0, on))
		m.grips[1] = to * _over(1, held)
		m.elbows[1] = Vector3(-0.45, -0.95, 0.35).lerp(Vector3(-0.85, -0.55, 0.30), on)
	else:
		m.grips[1] = null
		_grips[1] = rig.bent[rig.id["handL"]]
	_hang_cape(m)
	m.step(pitch, dt)


## How the cape means to hang: out behind her as she goes, and never where her heels are.
func _hang_cape(m: Mover) -> void:
	var g: float = m.gait.going
	var kick := 0.0
	for f in m.gait.feet: # a leg that goes back takes it along
		var hip: Vector3 = m.rig.at[f.joint[0]]
		for b: int in [f.joint[1], f.joint[2]]:
			var d: Vector3 = m.rig.at[b] - hip
			kick = maxf(kick, atan2(d.z, maxf(0.2, -d.y)))
	kick = clampf(kick, 0.0, 0.9) if m.grounded else minf(kick, 0.25)
	var lift := maxf(0.10 * g, kick * 0.45)
	m.rig.turn[_cape[0]] = Quaternion(Vector3.RIGHT, -lift)
	m.rig.turn[_cape[1]] = Quaternion(Vector3.RIGHT, -0.08 * g - kick * 0.30)
	m.rig.turn[_cape[2]] = Quaternion(Vector3.RIGHT, -0.06 * g - kick * 0.15)


## Won: the staff stands beside her, her head comes up and her free hand opens. Lost: both hands on the staff, and
## her head goes down.
func _end_pose(c: PackedVector3Array, k: float) -> void:
	if ending > 0:
		c[M.TW] += Vector3(0.05, 0.06, 0) * k
		c[M.HD] += Vector3(0.12 + 0.02 * sin(_end_t * 1.1), 0.12, 0) * k
	else:
		c[M.TW] += Vector3(-0.22, 0, 0) * k
		c[M.HD] += Vector3(-0.44, 0.06, 0.05) * k
		c[M.HIP] += Vector3(0, -0.05, 0.03) * k


func _on_down() -> void:
	var at := _staff.global_transform.orthonormalized()
	_staff.top_level = true
	_staff.global_transform = at
	# it goes over to the side it leans to, away from her
	var way := figure.global_basis.x + at.basis.y * Vector3(1, 0, 1) * 1.5 - figure.global_basis.z * 0.35
	_topple = {"way": (way * Vector3(1, 0, 1)).normalized(), "lean": acos(clampf(at.basis.y.y, -1.0, 1.0)), "speed": 0.5,
			"foot": at * Vector3(0, -FOOT, 0), "sink": 0.0, "turn": at.basis, "head": at.basis.y}


## Nobody holds the staff any more: its foot drops to the ground and it falls over like a tree.
func _drop(dt: float) -> void:
	if _topple.is_empty():
		return
	var floor_: float = figure.global_position.y
	var most := PI / 2.0 - 0.055 # it comes to lie on its foot and its claws
	_topple.sink += dt * 9.0
	_topple.foot.y = maxf(floor_ + 0.027, _topple.foot.y - _topple.sink * dt)
	_topple.speed += sin(minf(_topple.lean, most)) * 9.0 * dt
	_topple.lean += _topple.speed * dt
	if _topple.lean > most:
		_topple.lean = most
		_topple.speed = -_topple.speed * 0.22 if _topple.speed > 0.6 else 0.0
	var up: Vector3 = Vector3.UP * cos(_topple.lean) + _topple.way * sin(_topple.lean)
	_topple.head = (_topple.head as Vector3).slerp(up, 1.0 - exp(-14.0 * dt)).normalized()
	var turn := Basis(Quaternion((_topple.turn as Basis).y.normalized(), _topple.head)) * (_topple.turn as Basis)
	_staff.global_transform = Transform3D(turn, (_topple.foot as Vector3) + (_topple.head as Vector3) * FOOT)


func _on_back() -> void:
	_topple = {}
	_guard = 9.0
	_size = 1.0
	if _staff.top_level:
		_staff.top_level = false
		_staff.transform = _hand


## She goes down on her knees, upright, bows, and lies over on her left side.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.22, 0, -0.10, 0.04], [0.58, 0, -0.50, -0.04], [0.70, 0, -0.48, -0.05], [1.10, -0.02, -0.51, -0.06], [1.65, -0.24, -0.88, -0.14], [1.78, -0.25, -0.85, -0.14], [1.95, -0.26, -0.90, -0.14]],
		"hips": [[0, 0, 0, 0], [0.22, 8, 0, 0], [0.58, 0, 0, 0], [1.10, -10, -4, 6], [1.65, -8, -16, 82], [1.78, -8, -16, 77], [1.95, -8, -16, 85]],
		"spine": [[0, 0, 0, 0], [0.20, 8, 0, 0], [0.58, -10, 0, 0], [1.10, -14, 0, 0], [1.65, -10, -4, -2]],
		"chest": [[0, 0, 0, 0], [0.20, 10, 0, 0], [0.58, -8, 0, 0], [1.10, -16, 0, 0], [1.65, -8, -6, -4]],
		"neck": [[0, 0, 0, 0], [0.20, 8, 0, 0], [0.58, -10, 0, 0], [1.10, -20, 0, 0], [1.65, -14, 0, 8], [2.0, -12, 0, 12]],
		"head": [[0, 0, 0, 0], [0.20, 12, 0, 0], [0.58, -8, 0, 0], [1.10, -24, 0, 0], [1.65, -12, -6, 10], [2.0, -10, -6, 14]],
		"thighR": [[0, 0, 0, 0], [0.22, 28, 0, 0], [0.58, 16, 4, 0], [1.10, 22, 4, 0], [1.65, 26, 0, -4]],
		"shinR": [[0, 0, 0, 0], [0.22, -56, 0, 0], [0.58, -108, 0, 0], [1.10, -108, 0, 0], [1.70, -44, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.22, 24, 0, 0], [0.58, 12, -4, 0], [1.10, 20, -4, 0], [1.65, 46, 0, -4]],
		"shinL": [[0, 0, 0, 0], [0.22, -50, 0, 0], [0.58, -108, 0, 0], [1.10, -108, 0, 0], [1.70, -72, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.58, -48, 0, 0], [1.65, -36, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.58, -48, 0, 0], [1.65, -36, 0, 0]],
		"upperarmR": [[0, 40, 0, 20], [0.22, 30, 0, 22], [0.58, 10, 0, 16], [1.10, 14, 0, 12], [1.65, 34, 0, -44]],
		"forearmR": [[0, 40, 0, 0], [0.58, 22, 0, 0], [1.10, 26, 0, 0], [1.65, 48, 0, 0]],
		"upperarmL": [[0, 10, 0, -14], [0.22, 22, 0, -20], [0.58, 10, 0, -14], [1.10, 18, 0, -14], [1.50, 70, 0, 20], [1.70, 84, 0, 34]],
		"forearmL": [[0, 16, 0, 0], [0.58, 22, 0, 0], [1.10, 28, 0, 0], [1.65, 40, 0, 0]],
		"cape1": [[0, 0, 0, 0], [0.45, -10, 0, 0], [0.70, -24, 0, 0], [1.10, -24, 0, 0], [1.65, 0, 0, 0]], "cape2": [[0, 0, 0, 0]], "cape3": [[0, 0, 0, 0]],
	})
	return _fall
