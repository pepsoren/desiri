extends "res://motion/actor.gd"
## Anka's body: the modelled figure for others, her own hands in her own view (heroes/anka_own.gd), and the hammer that
## both hold. heroes/anka_look.gd owns it and tells it what she does. How she moves: MOTION.md
##
## Every pose is said of the hammer, as in her own view: where the left fist has its end, which way its head points, and
## how far up the right fist is. motion/haft.gd lays the hands on it when the body stands.

const M := Mover
const Rig := preload("res://motion/rig.gd")
const Haft := preload("res://motion/haft.gd")
const Own := preload("res://heroes/anka_own.gd")
const HAMMER := "res://art/anka_hammer.glb"
const LOWER := Own.LOWER
const HEAD := 0.70 # metres up the haft to the middle of the head, on the model of it
const WIND := 0.38 # seconds of a blow before it lands
const LETS_GO := 0.15 # seconds from letting go of the magnet to the blast
const ENDS := {Kit.WEAPON: 1.30, Kit.ALT: 0.0, Kit.ONE: 0.0, Kit.TWO: 0.0, Kit.ULTIMATE: 0.0}
const GUARD := 3.0 # seconds the hammer stays up after she has done something

# The parts of mover.gd's pose that say where the hammer is: from the base of the neck, the way it points as in anka_own.gd,
# and x: the right fist's way up the haft, y: how far the left one has let go
const AT := M.GP
const SAID := M.GR
const FISTS := M.WT

# [x, y, z of the left fist, degrees to the right, up, rolled on, the right fist up the haft]
const STANDS := [0.250, -0.150, -0.370, 177, 36, 0, 0.02] # its weight on her steel shoulder, the stone hand free
const RUNS := [0.250, -0.175, -0.365, 176, 38, 0, 0.02]
const FIGHTS := [-0.100, -0.500, -0.330, 62, 34, 4, 0.52] # across her, the steel hand under the head

const PLATE := 0.180 # metres from the shoulder's joint to the middle of a haft that lies on its plate

static var _moves := {}
static var _turns := {}
static var _fall := {}
static var _rise := {}

var own: Own
var hammer: Node3D
var load := 0.0 ## how full the magnet is, 0 to 1
var slot_of_charge := Kit.ONE
var side := "swing"
var told := 0.0 ## which way this blow goes: 1 from her right to her left, -1 back, 0: nobody says
var restarting := -1.0 ## Seconds into turning her heart over, on the ground; -1: she is not.

var _haft: Haft
var _doing := ""

var _since := 9.0
var _far := false # the hammer has to be heaved over first
var _guard := 9.0
var _let := 9.0
var _raise := 0.0
var _go := 0.0
var _off := 0.0 # how far the left hand is away
var _free := 0.0 # how much it hangs at her side while the hammer lies on her shoulder
var _swap := 0.0 # 1: the stone hand is the upper one, see anka_own.gd
var _pose := Transform3D() # the hammer in the figure's axes
var _topple := {}
var _picks_up := 0.0
var _dt := 0.0
var _lay := Transform3D()
var _was_rising := false


func _ready() -> void:
	_make("anka")
	hammer = Figure.thing("anka", HAMMER, Desiri.FRIEND, _own, player)
	for mi: MeshInstance3D in hammer.find_children("*", "MeshInstance3D", true, false):
		if _own:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0
		else:
			mi.set_instance_shader_parameter("figure", 1.0)
	if _own:
		player.head.add_child(hammer)
		own = Own.new(figure, player, hammer)
	else:
		figure.add_child(hammer)
		var m := figure.mover
		m.fist(0, 66, 62, 26, 34)
		m.fist(1, 62, 58, 26, 34)
		_haft = Haft.new(m.rig)
		_haft.seat = [Vector2(0.074, 0.050), Vector2(0.080, 0.056)]
		m.carry = _carry
		for b: String in ["coatFR", "coatFL"]:
			m.links.add(m.rig, b, Vector3(0, -0.6, -0.08), 1.3, 0.6, 2.0, 2.0, 0.9)
		for b: String in ["coatBR", "coatBL"]:
			m.links.add(m.rig, b, Vector3(0, -0.6, 0.10), 1.0, 0.6, 2.3, 1.7, 1.0)
		for b: String in ["plateR", "plateL"]:
			m.links.add(m.rig, b, Vector3(0, -0.2, 0), 3.4, 0.30, 0.5, 1.0, 0.35)
	set_rim(Desiri.FRIEND)
	_learn()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(hammer) and not hammer.is_queued_for_deletion():
		hammer.queue_free()


func set_rim(rim: Color) -> void:
	super(rim)
	if hammer:
		Figure.rim_thing("anka", hammer, rim, _own)


## The middle of the hammer's head, in the world: what the magnet catches flies there, and the blast leaves from there.
func muzzle() -> Vector3:
	return hammer.global_transform * Vector3(0, HEAD, 0)


## The mechanical heart, in the world.
func heart() -> Vector3:
	return player.head.global_position + Vector3(0, -0.35, 0) if _own else figure.mark("chest").global_transform * Vector3(0, 0.22, -0.235)


## The hammer met something.
func struck(hard := 1.0) -> void:
	if _own:
		own.struck(hard)
	else:
		figure.mover.shove(Vector3(1.6, 0, 0) * hard, 0.12 * hard)


## A shot flew into the magnet.
func caught(hard := 0.4) -> void:
	if _own:
		own.caught(hard)
	else:
		figure.mover.shove(Vector3(1.1, 0, 0) * hard, 0.0)


## Her heart has turned over and she stands up. Until then `restarting` counts.
func stands_up() -> void:
	restarting = -1.0


## `keys`: [seconds, the seven of STANDS]; `body`: what is added to the body
static func _move(keys: Array, body: Dictionary) -> Array:
	return [Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1], k[2], k[3]])),
			Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[4], k[5], k[6]])),
			Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[7], 0, 0])), Keys.table(body)]


## How her feet turn on the ground in a blow, right and left: seconds, how far round on the ball, the heel up.
static func _feet_of(keys: Array) -> RefCounted:
	return Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1], k[2], 0]))


static func _learn() -> void:
	if _moves:
		return
	_turns = {
		"swing": [_feet_of([[0, 0, 0], [0.24, -0.20, 0], [0.32, 0.10, 0.30], [0.42, 0.75, 0.75], [0.98, 0.65, 0.60], [1.40, 0.0, 0.0], [1.68, 0, 0]]),
				_feet_of([[0, 0, 0], [0.22, -0.10, 0.35], [0.33, 0, 0], [0.50, 0.25, 0], [0.98, 0.20, 0], [1.40, 0, 0], [1.68, 0, 0]])],
		"back": [_feet_of([[0, 0.65, 0.60], [0.20, 0.55, 0.45], [0.36, 0.0, 0.05], [0.50, -0.25, 0], [0.98, -0.20, 0], [1.40, 0, 0], [1.60, 0, 0]]),
				_feet_of([[0, 0.20, 0], [0.24, 0.30, 0], [0.40, -0.45, 0.55], [0.60, -0.55, 0.60], [0.98, -0.45, 0.45], [1.36, 0, 0], [1.60, 0, 0]])]}
	_moves = {
		# all of her goes round with it: she winds up on her back foot, then hips, chest, and the head of the hammer last,
		# until it hangs behind her other shoulder; from there the next one comes, or its weight takes it down and she heaves it up
		"swing": _move([
			[0.000, -0.100, -0.500, -0.330, 62, 34, 4, 0.52],
			[0.120, 0.060, -0.400, -0.340, 96, 28, 2, 0.48],
			[0.250, 0.170, -0.270, -0.290, 134, 24, 0, 0.40],
			[0.300, 0.175, -0.265, -0.310, 130, 20, 0, 0.38],
			[0.345, 0.120, -0.290, -0.380, 68, 10, 0, 0.35],
			[0.383, 0.000, -0.310, -0.400, 2, 2, 0, 0.33],
			[0.420, -0.140, -0.310, -0.380, -54, -2, 0, 0.30],
			[0.490, -0.260, -0.300, -0.310, -100, 0, 0, 0.26],
			[0.620, -0.310, -0.280, -0.230, -128, 10, 0, 0.23],
			[0.980, -0.300, -0.300, -0.240, -120, 12, 0, 0.22],
			[1.140, -0.240, -0.440, -0.340, -84, -10, 0, 0.26],
			[1.280, -0.130, -0.540, -0.380, -14, -16, 0, 0.36],
			[1.440, -0.100, -0.550, -0.340, 48, 18, 2, 0.48],
			[1.580, -0.100, -0.490, -0.330, 64, 37, 4, 0.52],
			[1.680, -0.100, -0.500, -0.330, 62, 34, 4, 0.52]], {
			M.TW: [[0, 0, 0, 0], [0.12, 0.02, -0.40, 0], [0.25, 0.06, -0.98, -0.08], [0.30, 0.02, -0.96, -0.06], [0.383, -0.34, 0.10, 0.02], [0.49, -0.40, 0.88, 0.10], [0.62, -0.30, 1.10, 0.10], [0.98, -0.16, 0.92, 0.05], [1.20, -0.36, 0.40, 0], [1.44, 0.06, -0.14, 0], [1.68, 0, 0, 0]],
			M.HT: [[0, 0, 0, 0], [0.22, 0, -0.42, 0], [0.30, -0.04, -0.30, 0], [0.37, -0.10, 0.22, 0], [0.52, -0.08, 0.50, 0], [0.98, -0.03, 0.42, 0], [1.28, -0.06, 0.12, 0], [1.60, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.23, 0.10, -0.08, 0.10], [0.30, 0.07, -0.11, 0.04], [0.383, -0.04, -0.17, -0.14], [0.52, -0.09, -0.15, -0.13], [0.98, -0.07, -0.09, -0.08], [1.26, -0.02, -0.13, -0.02], [1.46, 0, -0.03, 0.03], [1.68, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.25, 0.02, 0.10, 0.04], [0.40, -0.10, 0, -0.04], [0.62, 0.02, -0.06, -0.06], [1.24, -0.10, 0, 0], [1.60, 0, 0, 0]]}),
		"back": _move([
			[0.000, -0.300, -0.300, -0.240, -120, 12, 0, 0.22],
			[0.250, -0.170, -0.270, -0.290, -134, 24, 0, 0.40],
			[0.300, -0.175, -0.265, -0.310, -130, 20, 0, 0.38],
			[0.345, -0.120, -0.290, -0.380, -68, 10, 0, 0.35],
			[0.383, 0.000, -0.310, -0.400, -2, 2, 0, 0.33],
			[0.420, 0.140, -0.310, -0.380, 54, -2, 0, 0.30],
			[0.490, 0.260, -0.300, -0.310, 100, 0, 0, 0.26],
			[0.620, 0.310, -0.280, -0.230, 128, 10, 0, 0.23],
			[0.980, 0.100, -0.400, -0.270, 112, 16, 0, 0.34],
			[1.180, -0.030, -0.500, -0.310, 86, 20, 2, 0.46],
			[1.420, -0.100, -0.505, -0.330, 63, 33, 4, 0.52],
			[1.600, -0.100, -0.500, -0.330, 62, 34, 4, 0.52]], {
			M.TW: [[0, -0.16, 0.92, 0.05], [0.14, 0.0, 1.05, 0.06], [0.25, 0.05, 1.14, 0.08], [0.30, 0.02, 1.08, 0.06], [0.383, -0.34, -0.05, -0.02], [0.49, -0.40, -0.80, -0.10], [0.62, -0.30, -0.98, -0.10], [0.98, -0.14, -0.78, -0.05], [1.22, -0.30, -0.42, 0], [1.46, 0.05, 0.05, 0], [1.60, 0, 0, 0]],
			M.HT: [[0, -0.03, 0.42, 0], [0.22, 0, 0.52, 0], [0.30, -0.04, 0.38, 0], [0.37, -0.10, -0.16, 0], [0.52, -0.08, -0.42, 0], [0.98, -0.03, -0.32, 0], [1.28, -0.05, -0.10, 0], [1.56, 0, 0, 0]],
			M.HIP: [[0, -0.07, -0.09, -0.08], [0.23, -0.10, -0.08, 0.04], [0.30, -0.07, -0.11, 0.0], [0.383, 0.03, -0.17, -0.14], [0.52, 0.09, -0.15, -0.10], [0.98, 0.07, -0.09, -0.04], [1.24, 0.05, -0.13, 0], [1.46, 0, -0.03, 0.03], [1.60, 0, 0, 0]],
			M.HD: [[0, 0, 0, 0], [0.25, 0.02, -0.10, -0.04], [0.40, -0.10, 0, 0.04], [0.62, 0.02, 0.06, 0.06], [1.24, -0.10, 0, 0], [1.56, 0, 0, 0]]}),
		# planted behind it, the two faces of the magnet to them
		"magnet": _move([
			[0.00, -0.100, -0.500, -0.330, 62, 34, 4, 0.52],
			[0.09, -0.170, -0.520, -0.330, 66, 34, 2, 0.47],
			[0.19, -0.250, -0.450, -0.490, 64, 48, 0, 0.47],
			[0.30, -0.250, -0.470, -0.470, 64, 46, 0, 0.47]], {
			M.TW: [[0, 0, 0, 0], [0.19, -0.12, 0.10, 0], [0.30, -0.10, 0.10, 0]],
			M.HIP: [[0, 0, 0, 0], [0.20, 0, -0.09, 0.05], [0.30, 0, -0.08, 0.05]],
			M.HD: [[0, 0, 0, 0], [0.20, -0.06, 0, 0]]}),
		"blast": _move([
			[0.00, -0.250, -0.470, -0.470, 64, 46, 0, 0.47],
			[0.085, -0.210, -0.460, -0.330, 74, 54, 0, 0.47],
			[0.150, -0.230, -0.430, -0.580, 54, 36, 0, 0.44],
			[0.220, -0.230, -0.430, -0.590, 53, 33, 0, 0.44],
			[0.360, -0.170, -0.450, -0.420, 60, 38, 4, 0.46],
			[0.750, -0.100, -0.500, -0.330, 62, 34, 4, 0.52]], {
			M.TW: [[0, -0.10, 0.10, 0], [0.085, 0.10, -0.14, 0], [0.150, -0.22, 0.24, 0], [0.24, -0.22, 0.22, 0], [0.36, 0.06, 0.06, 0], [0.90, 0, 0, 0]],
			M.HIP: [[0, 0, -0.08, 0.05], [0.085, 0, -0.06, 0.10], [0.150, 0, -0.10, -0.10], [0.24, 0, -0.10, -0.08], [0.40, 0, -0.03, 0.03], [0.90, 0, 0, 0]],
			M.HD: [[0, -0.06, 0, 0], [0.16, -0.02, -0.08, 0], [0.90, 0, 0, 0]]}),
		# the stone shoulder first, her head down behind it, the hammer trailing
		"charge": _move([
			[0.00, -0.100, -0.500, -0.330, 62, 34, 4, 0.52],
			[0.14, 0.060, -0.400, -0.330, 112, 6, 18, 0.44],
			[0.28, 0.130, -0.420, -0.110, 138, -16, 30, 0.40],
			[1.20, 0.130, -0.420, -0.110, 138, -16, 30, 0.40]], {
			M.TW: [[0, 0, 0, 0], [0.12, 0.10, -0.35, 0], [0.28, -0.42, -0.88, 0.10], [1.20, -0.42, -0.88, 0.10]],
			M.HT: [[0, 0, 0, 0], [0.28, 0, -0.30, 0]],
			M.HIP: [[0, 0, 0, 0], [0.12, 0, -0.10, 0.08], [0.28, 0, -0.12, -0.10], [1.20, 0, -0.12, -0.10]],
			M.HD: [[0, 0, 0, 0], [0.28, -0.10, 0.10, 0.06]]}),
		# she hitches it up on her shoulder, looks round, and rolls the stone one
		"idle": _move([
			[0.000, 0.250, -0.150, -0.370, 177, 36, 0, 0.02],
			[0.350, 0.250, -0.180, -0.365, 177, 33, 0, 0.02],
			[0.580, 0.245, -0.100, -0.375, 174, 42, 0, 0.02],
			[0.800, 0.250, -0.165, -0.365, 177, 34, 0, 0.02],
			[1.050, 0.250, -0.150, -0.370, 177, 36, 0, 0.02],
			[4.000, 0.250, -0.150, -0.370, 177, 36, 0, 0.02]], {
			M.HD: [[0, 0, 0, 0], [0.4, -0.04, -0.16, 0], [1.3, -0.02, 0.34, 0.04], [2.0, 0.02, 0.40, 0.08], [2.7, -0.02, -0.18, -0.08], [3.3, 0, -0.08, 0], [4.0, 0, 0, 0]],
			M.TW: [[0, 0, 0, 0], [0.35, -0.05, 0, -0.03], [0.58, 0.06, 0, 0.05], [0.80, -0.03, 0, -0.02], [1.6, 0.04, 0.10, 0.03], [2.5, 0.04, -0.06, -0.07], [3.1, 0, 0, 0], [4.0, 0, 0, 0]],
			M.HIP: [[0, 0, 0, 0], [0.35, 0, -0.035, 0], [0.58, 0, 0.0, 0], [0.80, 0, -0.03, 0], [1.05, 0, 0, 0], [2.4, 0.02, 0, 0], [4.0, 0, 0, 0]]}),
	}


func _ease(seconds: float) -> void:
	if not _own:
		figure.mover.ease_in(seconds)


## What she does now, out of what everyone is told: "" for nothing.
func _what(slot: int, phase: int, t: float, dt: float) -> void:
	var pace := 1.0 # with attack speed the way back is shorter
	if _doing == "swing" and _t > WIND and player.get("kit"):
		pace = player.kit.pace_shown(Kit.WEAPON)
	_since += dt * pace
	_let += dt
	_t += dt * pace
	var was := _doing
	var goes := ""
	if slot == Kit.WEAPON and phase != 0:
		goes = "swing"
	elif slot == Kit.ALT and phase in [W, A]:
		goes = "magnet"
	elif slot == slot_of_charge and phase in [W, A]:
		goes = "charge"
	if goes == "swing" and (was != "swing" or phase == W and t < _t - 0.12 and _t > 0.5): # the next one
		_far = _since > Own.AGAIN and told < 0.0
		side = ("swing" if told > 0.0 else "back") if told != 0.0 else "back" if _since < Own.AGAIN and side == "swing" else "swing"
		_since = 0.0
		_t = t if phase == W else WIND + t
		_begins()
	elif goes != "" and goes != was and goes != "swing":
		_t = t if phase == W else t + (0.2 if goes == "magnet" else 0.3)
		_begins()
	elif goes == "" and was == "magnet":
		goes = "blast"
		_let = 0.0
		_t = 0.0
		_begins()
	elif goes == "" and was != "":
		var long: float = {"swing": 1.68, "blast": 0.90, "charge": 0.0}[was]
		if _t < long and not (was == "swing" and _t < WIND - 0.06): # or it was stopped before it came
			goes = was
		else:
			_ease(0.30)
	_doing = goes


func _begins() -> void:
	_ease(0.24 if _doing_far() else 0.10)


func _doing_far() -> bool:
	return _far and _since == 0.0


func show_act(slot: int, phase: int, t: float, dt: float) -> void:
	_clock += dt
	_what(slot, phase, t, dt)
	_guard = 0.0 if _doing != "" else _guard + dt
	if not _own and restarting >= 0.0:
		_rising(dt)
		return
	if not _live(dt, _falls()):
		_doing = ""
		if _own:
			own.fall(dt, clampf(_fallen * 2.0, 0.0, 1.0))
		else:
			_drop(dt)
		return
	if _own:
		own.load = load
		own.told = told
		own.show(_doing, _t, dt)
		return
	_seen(dt)


func _seen(dt: float) -> void:
	_suffer(dt)
	var m := figure.mover
	var c := m.c
	c.fill(Vector3.ZERO)
	_go = lerpf(_go, 1.0 if m.gait.going > 0.12 or not m.grounded else 0.0, 1.0 - exp(-7.0 * dt))
	_raise = move_toward(_raise, 1.0 if _guard < GUARD else 0.0, dt * (6.0 if _guard < GUARD else 1.0))
	var held := _between(_between(STANDS, RUNS, _go), FIGHTS, smoothstep(0.0, 1.0, _raise))
	var at := Vector3(held[0], held[1], held[2])
	var said := Vector3(held[3], held[4], held[5])
	var up_it: float = held[6]
	var ph: float = TAU * m.gait.clock
	var g: float = m.gait.going
	at += Vector3(sin(ph) * 0.020, -absf(cos(ph)) * 0.026 + 0.013, cos(ph) * 0.016) * g
	said += Vector3(sin(ph - 0.5) * 5.0, cos(ph * 2.0 - 0.8) * 4.5, sin(ph) * 3.0) * g
	at.y += sin(_clock * TAU * 0.20 - 0.5) * 0.008 * (1.0 - g)
	said.y += sin(_clock * TAU * 0.20 - 1.0) * 1.3 * (1.0 - g)
	var move := _doing if _doing != "swing" else side
	var t := _t
	if move == "":
		var quiet := _fidget(dt, _calm_here() and _guard > GUARD, 4.0)
		if quiet >= 0.0:
			move = "idle"
			t = quiet
	if move != "":
		var its: Array = _moves[move]
		var k := 1.0
		if move in ["swing", "back"]:
			k = 1.0 - smoothstep(1.45, 1.66, t) if move == "swing" else 1.0 - smoothstep(1.38, 1.58, t)
		elif move == "blast":
			k = 1.0 - smoothstep(0.55, 0.90, t)
		at = at.lerp(its[0].at(t), k)
		said = said.lerp(its[1].at(t), k)
		up_it = lerpf(up_it, its[2].at(t).x, k)
		_play(c, its[3], t)
	for i in 2:
		var on: Vector2 = Vector2.ZERO
		if _turns.has(move):
			var its: Vector3 = _turns[move][i].at(t)
			on = Vector2(its.x, maxf(0.0, its.y))
		m.gait.pivot[i] = (m.gait.pivot[i] as Vector2).lerp(on, 1.0 - exp(-40.0 * dt))
	if move == "magnet":
		var pull := load * load
		at += Vector3(sin(_clock * 47.0), sin(_clock * 59.0), sin(_clock * 41.0)) * 0.006 * pull + Vector3(0, 0, 0.05) * load
		c[M.TW].x += 0.10 * load
	_swap = move_toward(_swap, smoothstep(Own.SWAPS[0], Own.SWAPS[1], t) * (1.0 - smoothstep(Own.SWAPS[2], Own.SWAPS[3], t)) if move == "back" else 0.0, dt * 9.0)
	_off = move_toward(_off, 1.0 if _doing == "charge" else 0.0, dt * (9.0 if _doing == "charge" else 4.0))
	if ending != 0:
		var k := smoothstep(0.0, 1.0, clampf(_end_t / 1.0, 0.0, 1.0))
		if ending > 0: # it goes up on one arm's length, and comes to rest on her shoulder
			var high := smoothstep(0.0, 0.45, _end_t) * (1.0 - smoothstep(1.5, 2.2, _end_t))
			at = at.lerp(Vector3(STANDS[0], STANDS[1], STANDS[2]).lerp(Vector3(0.30, 0.10, -0.24), high), k)
			said = said.lerp(Vector3(STANDS[3], STANDS[4], 0).lerp(Vector3(177, 84, 0), high), k)
			up_it = lerpf(up_it, STANDS[6], k)
			c[M.TW] += Vector3(0.06 + 0.10 * high, 0.10, 0) * k
			c[M.HD] += Vector3(0.06 + 0.12 * high, 0.05, 0) * k
		else: # its head stands on the ground and she leans on the end of it
			at = at.lerp(Vector3(0.07, -0.545, -0.52), k)
			var over := sin(PI * k) # lifted off her shoulder, round, and down: not through her arm
			at += Vector3(0.02, 0.10, -0.12) * over
			said = Vector3(lerpf(said.x, 20, pow(k, 0.7)), lerpf(said.y, -84, pow(k, 1.8)) + 22.0 * over, said.z * (1.0 - k))
			up_it = lerpf(up_it, 0.12, k)
			c[M.TW] += Vector3(-0.22, 0, 0) * k
			c[M.HD] += Vector3(-0.42, 0.05, 0.04) * k
			c[M.HIP] += Vector3(0, -0.03, 0.02) * k
	c[AT] = at
	c[SAID] = said
	_free = 1.0 - smoothstep(0.15, 0.75, _raise) if _doing == "" else 0.0
	if ending != 0: # one hand is enough to hold it up, and it takes both to lean on
		_free = lerpf(_free, 1.0 if ending > 0 else 0.0, smoothstep(0.0, 0.7, _end_t))
	c[FISTS] = Vector3(up_it, _off, _free)
	c[M.FI] = Vector3(1, 1.0 - 0.55 * _free, 0)
	_dt = dt
	m.step(player.head.rotation.x, dt)
	if _picks_up > 0.0:
		_picks_up = maxf(0.0, _picks_up - dt)
		_pose = _pose.interpolate_with(_lay, smoothstep(0.0, 0.4, _picks_up))
	hammer.transform = _pose * Transform3D(Basis.IDENTITY, Vector3(0, -LOWER, 0))


func _calm_here() -> bool:
	var m := figure.mover
	return _doing == "" and ending == 0 and m.grounded and m.gait.going < 0.05 and m.daze + m.stuck < 0.01 and _clock - _nudge > 1.5


static func _between(a: Array, b: Array, k: float) -> Array:
	var out := []
	for n in a.size():
		out.append(lerpf(a[n], b[n], k))
	return out


## Both arms, once the body stands: see mover.gd.
func _carry(m: Mover, pitch: float) -> void:
	var rig: Rig = m.rig
	var c := m.c
	# how much of looking up and down the hammer goes along with: all of a blow, little of just carrying it
	var aims := 0.75 if _doing != "" and _doing != "charge" else 0.35 * (1.0 - float(ending != 0))
	var by := Quaternion(Vector3.RIGHT, pitch * aims)
	var said: Vector3 = c[SAID]
	var turn := by * Rig.euler(m._unsteady) * Own.turned(said)
	var up := turn * Vector3.UP
	var low: Vector3 = rig.at[3] + by * (c[AT] as Vector3) + Vector3(m._unsteady.y * -0.10, m._unsteady.x * 0.16, 0)
	# its head never goes into the floor
	var under := (low + up * (HEAD - LOWER)).y - 0.19
	if under < 0.0 and ending >= 0:
		low.y -= under * 0.6
	for i in 2: # and it lies on her shoulders, not in them
		var lean := _over(low, up, rig.at[m._arms[i][0]])
		turn = lean * turn
		up = lean * up
	_pose = Transform3D(Basis(turn), low)
	var back := clampf(up.z, 0.0, 1.0)
	for i in 2:
		var side_ := 1.0 if i == 0 else -1.0
		var root: int = m._arms[i][0]
		var grip := low + up * c[FISTS].x * (1.0 - _swap if i == 0 else _swap)
		if i == 0: # the steel one goes over the other as they change
			grip += Vector3(0, 0.07, 0.10) * sin(PI * _swap)
		var free: float = c[FISTS].z if i == 1 else 0.0
		if free >= 1.0: # it hangs as the body has it, and takes hold anew
			_haft.clear(1)
			continue
		var to_it := up.x * side_ > 0.0
		var pole := Vector3(0.80 * side_, -0.55, 0.45).lerp(Vector3(0.95 * side_, -0.05, 0.35), back * (1.0 if to_it else 0.35))
		if _doing == "swing": # the elbow of the hand at the end comes up, or the end of the haft goes into its forearm
			var hinge := 1.0 - _swap if i == 1 else _swap
			pole = pole.lerp(Vector3(0.95 * side_, 0.35, 0.10), hinge * smoothstep(0.10, 0.25, _t) * (1.0 - smoothstep(0.50, 0.80, _t)))
		# the shoulder goes along
		var full: float = m._arms[i][3] + m._arms[i][4]
		var way := grip - rig.at[root]
		rig.at[root] += way.normalized() * clampf(way.length() - full * 0.97, 0.0, 0.10) * (1.0 - free)
		var its := _haft.take(i, grip, up, m._arms[i], rig.at[root], pole, _dt, 7.0)
		var hand: int = m._hands[i]
		var goal: Vector3 = its[0]
		var held: Quaternion = its[1]
		var off: float = c[FISTS].y if i == 1 else 0.0
		if off > 0.0: # the ram: the stone forearm across before her
			var k := smoothstep(0.0, 1.0, off)
			goal = goal.lerp(rig.at[3] + Quaternion(Vector3.UP, 0.25) * Vector3(0.02, -0.20, -0.44), k)
			held = held.slerp(rig.turned(1, Vector3(0.90, 0.25, -0.20), Vector3(0.20, -0.95, -0.10)), k)
			pole = pole.lerp(Vector3(-0.90, 0.10, -0.50), k)
		if free > 0.0:
			goal = goal.lerp(rig.at[hand], free)
			held = held.slerp(rig.bent[hand], free)
			pole = pole.lerp(Vector3(-0.7, -0.2, 0.7), free)
		rig.limb(m._arms[i], goal, pole)
		rig.bent[hand] = held.normalized()
		rig.wring(m._arms[i][1], hand, 0.5)
		rig.below(hand)


## How a haft from `low` to `up` has to lean to go by a shoulder at `joint`: its plate is as good as a ball round that.
static func _over(low: Vector3, up: Vector3, joint: Vector3) -> Quaternion:
	var way := joint - low
	var on := way.dot(up)
	if on < 0.05 or on > HEAD - LOWER:
		return Quaternion.IDENTITY
	var off := up * on - way # from the joint to the haft
	if off.y < 0.0: # over it, never under the arm
		off.y *= 0.2
	var far := maxf(way.length(), PLATE + 0.01)
	var least := asin(PLATE / far)
	var now := asin(clampf((up * on - way).length() / far, 0.0, 1.0))
	if now >= least:
		return Quaternion.IDENTITY
	var out := (off - way.normalized() * off.dot(way.normalized())).normalized()
	var to := way.normalized() * cos(least) + out * sin(least)
	return Quaternion(up, to.normalized())


# ---- down, and up again

func _on_down() -> void:
	var at := hammer.global_transform.orthonormalized()
	hammer.top_level = true
	hammer.global_transform = at
	_topple = {"v": Vector3.UP * 0.6 + figure.global_basis * Vector3(1.3, 0, -0.5), "spin": figure.global_basis * Vector3(-1.2, 0.8, -2.2), "lies": false}


## Nobody holds it: it drops, its head first, and lies where it fell.
func _drop(dt: float) -> void:
	if _topple.is_empty() or _topple.lies:
		return
	var floor_: float = figure.global_position.y
	var at := hammer.global_transform
	_topple.v += Vector3.DOWN * 16.0 * dt
	at.origin += _topple.v * dt
	var spin: Vector3 = _topple.spin
	at.basis = Basis(spin.normalized(), spin.length() * dt) * at.basis if spin.length() > 0.001 else at.basis
	var head := at * Vector3(0, HEAD, 0)
	var foot := at * Vector3(0, -0.54, 0)
	var low := head.y - floor_ - 0.19
	if low < 0.0: # the head is on the ground: it stays there, the haft comes down round it
		var hard := absf(_topple.v.y)
		at.origin.y -= low
		_topple.v = Vector3(_topple.v.x * 0.35, 0.18 * hard if hard > 1.5 else 0.0, _topple.v.z * 0.35)
		var up := at.basis.y
		var flat := Vector3(up.x, 0, up.z)
		flat = flat.normalized() if flat.length() > 0.05 else figure.global_basis.x
		_topple.spin = flat.cross(Vector3.UP) * (3.0 + 5.0 * maxf(0.0, up.y)) * -signf(foot.y - head.y + 0.12) + Vector3.UP * 0.2
	if low < 0.02 and foot.y < floor_ + 0.05:
		_topple.lies = true
	hammer.global_transform = at.orthonormalized()


func _on_back() -> void:
	if _haft:
		_haft.clear()
	if not _topple.is_empty() and hammer.top_level:
		_lay = figure.global_transform.affine_inverse() * hammer.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, LOWER, 0))
		hammer.top_level = false
		_picks_up = 0.4 if _was_rising else 0.0
	_topple = {}
	if _was_rising:
		figure.mover.wake(0.42)
	_was_rising = false
	_guard = 9.0
	_doing = ""


## Her heart turns over: two blows shake her where she lies, then an arm, a knee, and she is up.
func _rising(dt: float) -> void:
	var m := figure.mover
	if not _was_rising:
		_was_rising = true
		m.die(_rises())
	figure.visible = true
	_drop(dt)
	m.die_step(dt)
	restarting += dt
	figure.set_glow(1.0 + 1.6 * absf(sin(restarting * 9.0)) * smoothstep(0.0, 1.6, restarting))


## She drops to her knees, is held there for a moment by the weight of her, and goes over on her back: the heart to the sky.
static func _falls() -> Dictionary:
	if _fall:
		return _fall
	_fall = Keys.table({
		"place": [[0, 0, 0, 0], [0.20, 0, -0.12, 0.02], [0.46, 0, -0.50, 0.02], [0.60, 0, -0.47, 0.03], [0.98, 0.02, -0.80, 0.20], [1.10, 0.02, -0.77, 0.22], [1.26, 0.02, -0.82, 0.22]],
		"hips": [[0, 0, 0, 0], [0.20, 6, 0, 0], [0.46, 4, 0, 0], [0.62, 12, 3, 0], [0.98, 80, 6, 0], [1.10, 76, 6, 0], [1.26, 84, 6, 0]],
		"spine": [[0, 0, 0, 0], [0.20, 8, 0, 0], [0.46, -12, 0, 0], [0.66, 4, 0, 0], [0.98, 6, 0, 0], [1.26, 2, 0, 0]],
		"chest": [[0, 0, 0, 0], [0.18, 14, 0, 0], [0.46, -14, 0, 0], [0.68, 8, 0, 0], [0.98, 8, 0, 0], [1.26, 3, 0, 0]],
		"neck": [[0, 0, 0, 0], [0.18, 12, 0, 0], [0.48, -16, 0, 0], [0.75, 10, 0, 0], [1.00, -10, 0, 0], [1.26, -4, 6, 0]],
		"head": [[0, 0, 0, 0], [0.18, 12, 0, 0], [0.50, -20, 0, 0], [0.78, 14, 0, 0], [1.02, -8, 0, 0], [1.30, 2, 26, 0]],
		"thighR": [[0, 0, 0, 0], [0.20, 24, 0, 0], [0.46, 4, 0, 4], [0.62, 0, 0, 4], [0.98, 34, 0, 8], [1.26, 30, 0, 12]],
		"shinR": [[0, 0, 0, 0], [0.20, -52, 0, 0], [0.46, -104, 0, 0], [0.62, -104, 0, 0], [0.98, -70, 0, 0], [1.26, -62, 0, 0]],
		"thighL": [[0, 0, 0, 0], [0.20, 30, 0, 0], [0.46, 8, 0, -6], [0.62, 4, 0, -6], [0.98, 10, 0, -10], [1.26, 4, 0, -12]],
		"shinL": [[0, 0, 0, 0], [0.20, -60, 0, 0], [0.46, -106, 0, 0], [0.62, -106, 0, 0], [0.98, -34, 0, 0], [1.26, -8, 0, 0]],
		"footR": [[0, 0, 0, 0], [0.46, -40, 0, 0], [1.26, -10, 0, 0]],
		"footL": [[0, 0, 0, 0], [0.46, -40, 0, 0], [1.26, -26, 0, 0]],
		"upperarmR": [[0, 40, 0, 10], [0.20, 24, 0, 16], [0.50, 4, 0, 10], [0.80, 30, 0, 40], [1.02, 6, 0, 62], [1.26, 0, 0, 66]],
		"forearmR": [[0, 60, 0, 0], [0.50, 12, 0, 0], [0.90, 34, 0, 0], [1.26, 16, 0, 0]],
		"upperarmL": [[0, 40, 0, -10], [0.20, 20, 0, -16], [0.50, 4, 0, -10], [0.80, 24, 0, -34], [1.02, 6, 0, -46], [1.26, 0, 0, -42]],
		"forearmL": [[0, 60, 0, 0], [0.50, 14, 0, 0], [0.90, 30, 0, 0], [1.26, 22, 0, 0]],
		"coatFR": [[0, 0, 0, 0], [0.46, 30, 0, 0], [0.98, 30, 0, 0], [1.26, 24, 0, 0]], "coatFL": [[0, 0, 0, 0], [0.46, 30, 0, 0], [0.98, 16, 0, 0], [1.26, 4, 0, 0]],
		"coatBR": [[0, 0, 0, 0], [0.46, -30, 0, 0], [1.26, 0, 0, 0]], "coatBL": [[0, 0, 0, 0], [0.46, -30, 0, 0], [1.26, 0, 0, 0]],
	})
	return _fall


static func _rises() -> Dictionary:
	if _rise:
		return _rise
	_rise = Keys.table({
		"place": [[0, 0.02, -0.82, 0.22], [0.30, 0.02, -0.82, 0.22], [0.36, 0.02, -0.77, 0.21], [0.50, 0.02, -0.82, 0.22], [0.86, 0.02, -0.75, 0.21], [1.02, 0.02, -0.82, 0.22], [1.25, 0.02, -0.80, 0.20], [1.55, 0.02, -0.72, 0.16], [1.82, 0.02, -0.46, 0.06], [2.00, 0.02, -0.42, 0.02]],
		"hips": [[0, 84, 6, 0], [0.30, 84, 6, 0], [0.36, 80, 6, 0], [0.50, 84, 6, 0], [0.86, 76, 4, 0], [1.02, 84, 6, 0], [1.25, 74, 4, 0], [1.55, 34, 0, 0], [1.82, -10, -6, 0], [2.00, -14, -8, 0]],
		"spine": [[0, 2, 0, 0], [0.36, 14, 0, 0], [0.50, 0, 0, 0], [0.86, 18, 0, 0], [1.02, 0, 0, 0], [1.30, -14, 0, 0], [1.55, -20, 0, 0], [1.82, -14, 0, 0], [2.00, -10, 0, 0]],
		"chest": [[0, 3, 0, 0], [0.36, 22, 0, 0], [0.50, 0, 0, 0], [0.86, 28, 0, 0], [1.02, 0, 0, 0], [1.30, -16, 0, 0], [1.55, -20, 10, 0], [1.82, -16, 8, 0], [2.00, -8, 4, 0]],
		"neck": [[0, -4, 6, 0], [0.36, 12, 0, 0], [0.50, -4, 0, 0], [0.86, 14, 0, 0], [1.02, -4, 0, 0], [1.30, -22, 0, 0], [1.60, -12, 0, 0], [2.00, 6, 0, 0]],
		"head": [[0, 2, 26, 0], [0.36, 12, 10, 0], [0.50, 0, 10, 0], [0.86, 14, 0, 0], [1.02, -4, 0, 0], [1.30, -26, 0, 0], [1.60, -10, 0, 0], [2.00, 16, 0, 0]],
		"thighR": [[0, 30, 0, 12], [1.02, 30, 0, 12], [1.30, 56, 0, 8], [1.55, 84, 0, 6], [1.82, 84, 0, 4], [2.00, 78, 0, 4]],
		"shinR": [[0, -62, 0, 0], [1.02, -62, 0, 0], [1.30, -96, 0, 0], [1.55, -104, 0, 0], [1.82, -82, 0, 0], [2.00, -74, 0, 0]],
		"thighL": [[0, 4, 0, -12], [1.02, 4, 0, -12], [1.30, 30, 0, -14], [1.55, 44, 0, -10], [1.82, 8, 0, -4], [2.00, 6, 0, -4]],
		"shinL": [[0, -8, 0, 0], [1.02, -8, 0, 0], [1.30, -60, 0, 0], [1.55, -110, 0, 0], [1.82, -96, 0, 0], [2.00, -92, 0, 0]],
		"footR": [[0, -10, 0, 0], [1.55, 0, 0, 0], [2.00, 6, 0, 0]],
		"footL": [[0, -26, 0, 0], [1.55, -30, 0, 0], [2.00, -40, 0, 0]],
		"upperarmR": [[0, 0, 0, 66], [0.36, 8, 0, 60], [0.50, 0, 0, 66], [0.86, 10, 0, 58], [1.02, 0, 0, 64], [1.30, -30, 0, 40], [1.55, -36, 0, 26], [1.82, 40, 0, 18], [2.00, 56, 0, 14]],
		"forearmR": [[0, 16, 0, 0], [0.36, 36, 0, 0], [0.50, 16, 0, 0], [0.86, 40, 0, 0], [1.02, 18, 0, 0], [1.55, 10, 0, 0], [1.82, 50, 0, 0], [2.00, 62, 0, 0]],
		"upperarmL": [[0, 0, 0, -42], [0.36, 10, 0, -36], [0.50, 0, 0, -42], [0.86, 40, 0, -20], [1.10, 62, 0, 4], [1.30, 40, 0, 0], [1.55, 30, 0, -14], [1.82, 50, 0, -8], [2.00, 58, 0, -6]],
		"forearmL": [[0, 22, 0, 0], [0.36, 40, 0, 0], [0.50, 22, 0, 0], [0.86, 84, 0, 0], [1.10, 112, 0, 0], [1.30, 90, 0, 0], [1.55, 30, 0, 0], [1.82, 34, 0, 0], [2.00, 44, 0, 0]],
		"coatFR": [[0, 24, 0, 0], [1.02, 24, 0, 0], [1.55, 70, 0, 0], [2.00, 60, 0, 0]], "coatFL": [[0, 4, 0, 0], [1.02, 4, 0, 0], [1.55, 40, 0, 0], [2.00, 12, 0, 0]],
		"coatBR": [[0, 0, 0, 0], [1.55, 0, 0, 0], [2.00, 6, 0, 0]], "coatBL": [[0, 0, 0, 0], [1.55, 0, 0, 0], [2.00, -30, 0, 0]],
	})
	return _rise
