extends RefCounted
## What Anka's own hands do in her own view: one steel, one stone, and a hammer as heavy as a man between them. This says
## only where the hammer is and what a hand does that has let go of it; motion/hefts.gd swings it there on springs and
## motion/haft.gd lays both hands on it. Held as in the picture of her: the right one under the head, the left
## one at the end, and in a blow the right one slides down to the left. All places in metres from the eyes.

const Kit := preload("res://abilities/kit.gd")
const Keys := preload("res://motion/curve.gd")
const Hefts := preload("res://motion/hefts.gd")
const Haft := preload("res://motion/haft.gd")

const HAMMER := "res://art/anka_hammer.glb"
const LOWER := -0.345 # where the left hand has it, on the model of it
const AHEAD := 0.040 # seconds the hammer is told early, so that it is there in time
const RISES := 0.55 # seconds until the hammer is up in a new life
const AGAIN := 1.30 # seconds: a blow within this of the last begins where that one ended

# Fingers, in degrees more than the model has them, see korda_own.gd: knuckle and middle joint of index, middle, ring and
# little finger; spread; the thumb to the index finger, under the palm, bent.
# Round the haft: one row for every slant it can lie across the palm at (SLANTS), worked out by tests/motion/grip.gd, so
# that every finger touches it and none goes through it.
const SLANTS := [-0.25, 0.0, 0.2, 0.4, 0.55]
const GRIPS := [
	[
		[75, 21, 73, 29, 64, 26, 45, 17, 0, 16, -33, 69],
		[59, 29, 67, 27, 65, 23, 55, 13, 0, 20, -37, 54],
		[47, 25, 61, 25, 65, 19, 61, 11, 0, 10, -23, 19],
		[35, 19, 51, 29, 63, 15, 67, 3, 0, 16, -26, 19],
		[27, 11, 45, 23, 59, 19, 69, 3, 0, 13, -20, 7],
	], # the right hand
	[
		[75, 15, 73, 23, 65, 19, 47, 9, 0, 13, -27, 60],
		[59, 23, 67, 21, 65, 17, 57, 5, 0, 17, -34, 51],
		[47, 21, 63, 15, 65, 13, 59, 11, 0, 10, -20, 16],
		[35, 19, 53, 17, 63, 9, 65, 3, 0, 10, -17, 4],
		[27, 11, 47, 13, 59, 11, 67, 3, 0, 13, -20, 11],
	], # the left
]
const ELBOWS := [Vector3(0.55, -0.80, 0.10), Vector3(-0.35, -0.90, 0.15)] # with the hammer on the other side, and on its own
const BLOWS := Vector3(0.45, -0.85, 0.10) # and all through a blow: low, a little out
const SEAT := 0.096 # metres from the wrist to the middle of the haft
const FIST := [72, 78, 74, 80, 76, 80, 76, 78, 0, 40, 34, 14]
const LOOSE := [22, 34, 26, 38, 32, 44, 38, 48, 4, 12, -10, 20]

# The hammer: [seconds, the lower grip x, y, z, the way its head points: degrees to the right of ahead, degrees up, rolled on,
# metres from the left hand up to the right one]
# At rest it lies aslant before her: the stone hand at the end of it, low in the middle, the steel one up near the head on
# her right. Both hands and the haft between them are in sight, or nobody sees how she holds it.
const REST := [-0.115, -0.335, -0.420, 61, 9, -8, 0.50]
const MOVES := {
	# From her right to her left. The stone hand is the hinge, near her belly; the steel one drives, and slides down to it as
	# the head goes by: her fists end side by side, one palm down and one up. The hands never leave the view, so that one can
	# follow where it is while the head is out of sight on either side. Then it hangs there for the next blow, or goes home.
	"swing": [
		[0.000, -0.115, -0.335, -0.420, 61, 9, -8, 0.50],
		[0.100, 0.030, -0.300, -0.400, 84, 9, -4, 0.48],
		[0.190, 0.165, -0.255, -0.385, 107, 10, 0, 0.42],
		[0.265, 0.205, -0.245, -0.370, 115, 13, 0, 0.38],
		[0.310, 0.165, -0.265, -0.330, 97, 13, 0, 0.35],
		[0.348, 0.080, -0.310, -0.240, 50, 10, 0, 0.34],
		[0.383, 0.000, -0.335, -0.180, 0, 6, 0, 0.32],
		[0.418, -0.080, -0.325, -0.225, -48, 4, 0, 0.30],
		[0.455, -0.130, -0.305, -0.310, -80, 2, 0, 0.26],
		[0.530, -0.150, -0.300, -0.380, -98, 0, 0, 0.22],
		[0.720, -0.115, -0.325, -0.410, -82, 2, 0, 0.20],
		[1.000, -0.075, -0.350, -0.420, -64, 8, 0, 0.20],
		[1.140, -0.050, -0.410, -0.400, -38, -4, 0, 0.24],
		[1.270, -0.030, -0.440, -0.380, 8, -8, 0, 0.34],
		[1.410, -0.100, -0.375, -0.410, 48, 2, -5, 0.46],
		[1.540, -0.117, -0.330, -0.420, 63, 11, -9, 0.50],
		[1.680, -0.115, -0.335, -0.420, 61, 9, -8, 0.50]],
	# The next one is the same blow with the other hand: she changes hands on it while it hangs at her left (SWAPS), the stone
	# one drives it and the steel one is the hinge. On her right she changes back.
	"back": [
		[0.000, -0.075, -0.350, -0.420, -64, 8, 0, 0.22],
		[0.080, -0.090, -0.325, -0.410, -80, 8, 0, 0.32],
		[0.190, -0.165, -0.255, -0.385, -107, 10, 0, 0.42],
		[0.265, -0.205, -0.245, -0.370, -115, 13, 0, 0.38],
		[0.310, -0.165, -0.265, -0.330, -97, 13, 0, 0.35],
		[0.348, -0.080, -0.310, -0.240, -50, 10, 0, 0.34],
		[0.383, 0.000, -0.335, -0.180, 0, 6, 0, 0.32],
		[0.418, 0.080, -0.325, -0.225, 48, 4, 0, 0.30],
		[0.455, 0.130, -0.305, -0.310, 80, 2, 0, 0.26],
		[0.530, 0.150, -0.300, -0.380, 98, 0, 0, 0.22],
		[0.720, 0.105, -0.325, -0.410, 86, 2, -2, 0.26],
		[0.980, -0.080, -0.342, -0.420, 68, 6, -7, 0.48],
		[1.200, -0.115, -0.333, -0.420, 62, 10, -8, 0.50],
		[1.600, -0.115, -0.335, -0.420, 61, 9, -8, 0.50]],
	# up before her, a face of the magnet to them
	"magnet": [
		[0.00, -0.115, -0.335, -0.420, 61, 9, -8, 0.50],
		[0.11, -0.190, -0.385, -0.480, 64, 27, -3, 0.48],
		[0.22, -0.250, -0.410, -0.490, 68, 41, 0, 0.45],
		[0.32, -0.265, -0.415, -0.525, 70, 39, 0, 0.45]],
	# drawn in and thrust out at them with all that was caught, the same face first
	"blast": [
		[0.00, -0.265, -0.415, -0.525, 70, 39, 0, 0.45],
		[0.090, -0.230, -0.388, -0.400, 75, 42, 0, 0.45],
		[0.175, -0.262, -0.385, -0.560, 61, 34, 0, 0.43],
		[0.240, -0.262, -0.385, -0.575, 60, 32, 0, 0.43],
		[0.360, -0.215, -0.330, -0.440, 66, 34, 5, 0.43],
		[0.700, -0.115, -0.335, -0.420, 61, 9, -8, 0.50]],
	# trailed behind her in one hand
	"charge": [
		[0.00, -0.115, -0.335, -0.420, 61, 9, -8, 0.50],
		[0.12, 0.020, -0.380, -0.430, 84, 6, 4, 0.46],
		[0.24, 0.170, -0.440, -0.400, 112, -2, 20, 0.42],
		[0.38, 0.200, -0.460, -0.440, 138, -14, 30, 0.42],
		[1.20, 0.200, -0.460, -0.440, 140, -14, 30, 0.42]],
	# weighed in both hands, and the upper one finds its place again
	"idle": [
		[0.00, -0.115, -0.335, -0.420, 61, 9, -8, 0.50],
		[0.42, -0.175, -0.355, -0.415, 63, 10, 14, 0.43],
		[0.78, -0.180, -0.300, -0.430, 60, 25, -8, 0.40],
		[0.98, -0.178, -0.298, -0.430, 60, 26, -11, 0.34],
		[1.24, -0.170, -0.365, -0.415, 64, 9, 4, 0.31],
		[1.60, -0.168, -0.325, -0.420, 62, 16, 12, 0.31],
		[2.30, -0.170, -0.328, -0.420, 62, 15, 10, 0.44],
		[2.70, -0.115, -0.335, -0.420, 61, 9, -8, 0.50]],
}
# how much of a move: in by, out from, gone by; and until when it is quick
const TIMES := {
	"swing": [0.07, 1.50, 1.68, 0.60], "back": [0.07, 1.42, 1.60, 0.60], "magnet": [0.05, 99.0, 99.5, 0.24],
	"blast": [0.01, 0.55, 0.90, 0.36], "charge": [0.06, 99.0, 99.5, 0.34], "idle": [0.20, 2.35, 2.70, 0.0]}

const SWAPS := [0.0, 0.17, 0.60, 0.88] # seconds into the blow from her left: the stone hand goes up the haft, and down again
const UP_BY := {"magnet": 0.28, "charge": 0.24} # seconds until it is where these want it

# The stone arm in a charge: [seconds, wrist, knuckles, thumb's side, elbow out]
const RAM := [
	[0.00, Vector3(-0.170, -0.330, -0.420), Vector3(0.70, 0.10, -0.70), Vector3(0.10, 0.95, 0.20), 0.3],
	[0.15, Vector3(-0.260, -0.300, -0.300), Vector3(0.55, 0.45, -0.70), Vector3(-0.30, 0.90, 0.35), 0.6],
	[0.28, Vector3(0.035, -0.225, -0.470), Vector3(0.93, 0.34, 0.06), Vector3(-0.30, 0.93, -0.20), 1.0],
	[1.20, Vector3(0.045, -0.215, -0.480), Vector3(0.93, 0.34, 0.06), Vector3(-0.30, 0.93, -0.20), 1.0]]

var arms: Hefts
var hammer: Node3D
var load := 0.0 ## how full the magnet is, 0 to 1
var side := "swing" ## which way the last blow went
var told := 0.0 ## and which way this one goes, if somebody knows: 1 from her right to her left, -1 back

var _player: Node
var _curves := {}
var _ram_at: RefCounted
var _ram_turn: RefCounted
var _ram_up: RefCounted
var _clock := 0.0
var _alive := false
var _short := false # the hammer is not at rest as a move begins that takes it from there
var _doing := ""
var _was := ""
var _into := 0.0
var _since := 9.0 # seconds since the last blow began
var _let := 9.0 # since the magnet let go
var _rest_t := 0.0
var _over := Vector3.ZERO # what is left of where the hammer was as one move was cut off by the next
var _over_turn := Quaternion.IDENTITY
var _over_up := 0.0
var _coast := Vector3.ZERO # and how fast it was going, metres a second
var _spot_was := Vector3.ZERO
var _up_was := 0.43
var _over_t := 9.0
var _over_for := 0.1
var _ram := 0.0 # how much the left hand is away from it
var _low := 0.0
var _floats := 0.0
var _high := 0.0 # how much the elbows are where a blow has them
var _swap := 0.0 # 1: the stone hand is the upper one
var up_from := 9.0 # seconds since it was taken up: a new life, or her own again
var _was_grounded := true
var _fell := 0.0


func _init(figure: Node3D, player: Node, thing: Node3D) -> void:
	_player = player
	hammer = thing
	arms = Hefts.new(figure, "anka")
	figure.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -player.hero.eye, 0.04))
	arms.thing = thing
	for i in 2:
		arms.haft.seat[i].x = SEAT
	arms.zero = LOWER
	arms.pump = 0.030
	arms.regrip = 7.0
	arms.middle = [Vector3(0.18, -0.28, -0.42), Vector3(-0.18, -0.28, -0.42)]
	for move: String in MOVES:
		var keys: Array = MOVES[move]
		_curves[move] = [Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1], k[2], k[3]])),
				Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[4], k[5], k[6]])),
				Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[7], 0, 0]))]
	_ram_at = Keys.through(RAM.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z]))
	_ram_turn = preload("res://motion/turns.gd").through(arms.rig, 1, RAM.map(func(k: Array) -> Array: return [k[0], k[2], k[3]]))
	_ram_up = Keys.through(RAM.map(func(k: Array) -> Array: return [k[0], k[4], 0, 0]))


## The turn of a hammer whose head points so: degrees to the right of ahead, up, and rolled on.
static func turned(said: Vector3) -> Quaternion:
	var yaw := deg_to_rad(said.x)
	var up := deg_to_rad(said.y)
	return Haft.swept(Vector3(sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up)), deg_to_rad(said.z)).get_rotation_quaternion()


## The middle of the head, from the eyes.
func head() -> Vector3:
	return arms.pose * Vector3(0, 0.70 - LOWER, 0)


## A blow landed, or a wall was run into: it stops in her hands.
func struck(hard := 1.0) -> void:
	var back := -arms._at.v.limit_length(4.0) * 0.55 * hard
	arms.strike(back + Vector3(0, 0.25, 0.7) * hard, Vector3(1.6, 0.0, 0.0) * hard - arms._turned.v * 0.45 * hard)
	arms.kick(Vector3(0, -0.10, 0.30) * hard, Vector3(0.7, 0, 0) * hard)


## Something flew into the magnet, `from` the eyes; `hard` 0 to 1.
func caught(hard := 0.4) -> void:
	arms.strike(Vector3(0.0, 0.25, 1.5) * hard, Vector3(2.4, 1.2 * sin(_clock * 37.0), 1.8 * sin(_clock * 53.0)) * hard)


## `doing`: "", "swing", "magnet", "blast" or "charge"; `into`: seconds into it.
func show(doing: String, into: float, dt: float) -> void:
	_clock += dt
	_since += dt
	_let += dt
	if not _alive:
		_alive = true
		arms.settle()
		_was = ""
		_since = 9.0
		_ram = 0.0
		up_from = 0.0
	var began := doing != _was or into < _into - 0.02
	if doing == "swing":
		if began:
			side = ("swing" if told > 0.0 else "back") if told != 0.0 else "back" if _since < AGAIN and side == "swing" else "swing"
			_since = 0.0
		doing = side
	_was = doing if doing != "back" else "swing"
	_into = into
	arms.fresh()
	if began and doing in ["magnet", "charge"]: # its way up is one from her right; from elsewhere it goes straight there
		_short = arms.spot.distance_to(Vector3(REST[0], REST[1], REST[2])) > 0.25
	var fast := 0.0
	var still: bool = doing == "" and arms.going < 0.05 and _player.grounded
	_rest_t = _rest_t + dt if still else 0.0
	var idle := fmod(_rest_t, 12.0) - 4.5
	var move := doing if doing != "" else "idle" if idle > 0.0 else ""
	var t := into if doing != "" else idle
	var at := Vector3(REST[0], REST[1], REST[2])
	var said := Vector3(REST[3], REST[4], REST[5])
	var up_it: float = REST[6]
	_live(dt)
	# at a run it lies closer and lower, its head further back
	var run := smoothstep(0.1, 1.0, arms.going)
	_low = lerpf(_low, run, 1.0 - exp(-6.0 * dt))
	at += Vector3(0.010, -0.020, 0.020) * _low
	said += Vector3(8, 6, 0) * _low
	at += Vector3(sin(_clock * 0.9) * 0.004, sin(_clock * 1.25) * 0.006, 0)
	said += Vector3(sin(_clock * 0.7) * 0.8, sin(_clock * 1.25 - 0.6) * 1.2, sin(_clock * 0.8) * 1.5)
	# in the air it floats, and comes down after her
	var up_there := 0.0 if _player.grounded else clampf(-(_player.velocity as Vector3).y * 0.09 + 0.3, 0.0, 1.0)
	_floats = lerpf(_floats, up_there, 1.0 - exp(-10.0 * dt))
	at += Vector3(0, 0.038, 0.01) * _floats
	said += Vector3(0, 7, 0) * _floats
	if move != "":
		var w: Array = TIMES[move]
		var k := (1.0 if doing != "" else smoothstep(0.0, w[0], t + 0.012)) * (1.0 - smoothstep(w[1], w[2], t))
		var c: Array = _curves[move]
		var s := maxf(t, UP_BY[move]) if _short and UP_BY.has(move) else t
		at = at.lerp(c[0].at(s + AHEAD), k)
		said = said.lerp(c[1].at(s + AHEAD), k)
		up_it = lerpf(up_it, c[2].at(s + AHEAD).x, k)
		fast = 1.0 - smoothstep(w[3], w[3] + 0.22, t)
	if move == "magnet": # the more it holds the harder it pulls at her
		var pull := load * load
		at += Vector3(sin(_clock * 7.3) * 0.5, sin(_clock * 9.1 + 0.6), sin(_clock * 6.1)) * 0.004
		said += Vector3(sin(_clock * 5.7), sin(_clock * 7.9), 0) * 0.9
		at += Vector3(sin(_clock * 47.0), sin(_clock * 59.0 + 1.0), sin(_clock * 41.0)) * 0.0045 * pull + Vector3(0, -0.012, 0.040) * load
		said += Vector3(sin(_clock * 43.0), sin(_clock * 51.0 + 2.0), sin(_clock * 37.0)) * 1.7 * pull
		fast = maxf(fast, 0.35)
	if move == "charge" and into > 0.3:
		at.y += sin(_clock * 19.0) * 0.012
	arms.speed = move_toward(arms.speed, fast, dt * (6.5 if fast > arms.speed else 5.0))
	var turn := turned(said)
	var cut := move != _doing
	_doing = move
	_over_t = 0.0 if cut else _over_t + dt
	if cut:
		_over = arms.spot - at
		_coast = ((arms.spot - _spot_was) / maxf(dt, 0.004)).limit_length(5.0) if up_from >= RISES else Vector3.ZERO
		_over_up = _up_was - up_it
		_over_turn = (arms.way * turn.inverse()).normalized()
		# the further it is from where the next move has it, the longer it takes
		_over_for = clampf(maxf(_over.length() / 2.0, _over_turn.get_angle() / 8.0), 0.08, 0.36) * (1.4 if move == "charge" else 1.35 if move == "magnet" else 1.0) # and with these it only has to be out of the way
		if doing == "swing" or doing == "back": # and be there before it strikes
			_over_for = minf(_over_for, 0.25)
		if doing == "":
			_over_for = maxf(_over_for, 0.42)
	if _over_t < _over_for:
		var left := 1.0 - smoothstep(0.0, _over_for, _over_t)
		at += (_over + _coast * _over_t * exp(-_over_t / 0.06)) * left
		up_it += _over_up * left
		# from one side to the other it goes low, not through what she looks at
		at += Vector3(0, -0.16, 0.03) * sin(PI * left) * smoothstep(0.9, 2.0, _over_turn.get_angle()) if doing != "" else Vector3.ZERO
		turn = Quaternion.IDENTITY.slerp(_over_turn, left) * turn
	var blow := move in ["swing", "back"]
	# they stay so all through it: a fist turns round the haft when its elbow moves
	var arms_up := 0.0
	if blow:
		arms_up = maxf(_high, smoothstep(0.02, 0.14, t)) if t < 0.5 else 1.0 - smoothstep(0.96, 1.30, t)
	_high = move_toward(_high, arms_up, dt * 8.0)
	arms.sink = Vector3.ZERO
	if up_from < RISES: # heaved up from below
		up_from += dt
		var low := 1.0 - smoothstep(0.0, RISES, up_from)
		arms.sink += Vector3(0.06, -0.50, 0.10) * low
		turn = Quaternion(Vector3.RIGHT, -0.5 * low) * turn
	if dt > 0.0:
		_spot_was = arms.spot
	arms.spot = at
	arms.way = turn
	_up_was = up_it
	# as it goes over from one side to the other the fists are together
	var to_right := (turn * Vector3.UP).x
	var steel := minf(up_it, lerpf(0.24, 0.80, smoothstep(-0.25, 0.30, to_right)))
	var stone := minf(up_it, lerpf(0.24, 0.80, smoothstep(-0.25, 0.30, -to_right)))
	_swap = move_toward(_swap, smoothstep(SWAPS[0], SWAPS[1], t) * (1.0 - smoothstep(SWAPS[2], SWAPS[3], t)) if move == "back" else 0.0, dt * 9.0)
	arms.on[0] = steel * (1.0 - _swap)
	arms.on[1] = stone * _swap
	arms.off[0] = Vector3(0.0, 0.075, 0.095) * sin(PI * _swap) # the steel one goes over the other
	_hands(move, t, dt)
	arms.step(_player, dt)


## What each hand does: both are on the hammer, but in a charge the stone one is the ram.
func _hands(move: String, t: float, dt: float) -> void:
	var ramming := move == "charge"
	_ram = move_toward(_ram, 1.0 if ramming else 0.0, dt * (8.0 if ramming else 3.6))
	arms.hold[1] = 1.0 - _ram
	var gone := smoothstep(0.0, 0.5, _ram)
	for i in 2:
		var its := _round(i, arms.haft.lies[i])
		var tight := 3.0 * arms.speed + 2.0 * sin(_clock * 1.25 + i)
		for n in Hefts.FINGERS:
			var goal: float = its[n] + (tight if n < 8 else 0.0)
			if i == 0:
				goal = lerpf(goal, LOOSE[n], sin(PI * _swap))
			if i == 1:
				goal = lerpf(goal, FIST[n], gone)
				if _ram > 0.0 and _ram < 1.0 and not ramming: # it opens as it comes back to the haft
					goal = lerpf(goal, LOOSE[n], sin(PI * _ram))
			arms.fingers[i][n] = goal
	arms.quick[1] = move_toward(arms.quick[1], 0.0, dt * 6.0)
	if ramming:
		arms.quick[1] = 0.75 - 0.3 * smoothstep(0.32, 0.6, t)
	if _ram > 0.0:
		var s := t if ramming else 0.6
		arms.goal[1] = (_ram_at.at(s + AHEAD) as Vector3) + (Vector3(sin(_clock * 21.0) * 0.004, absf(sin(_clock * 9.5)) * 0.022, 0) if ramming and t > 0.3 else Vector3.ZERO)
		arms.facing[1] = _ram_turn.at(s + 0.012)
		arms.lift[1] = _ram_up.at(s).x
	else:
		arms.goal[1] = arms.spot
	arms.goal[0] = arms.spot
	for i in 2:
		arms.wings[i] = elbow(i, arms.way * Vector3.UP).lerp(BLOWS, smoothstep(0.0, 1.0, _high))


## Where the elbow of arm `i` points while the head of the hammer is that way, said of the right arm: tucked in under a
## hammer on its own side, out for one on the other, so that no forearm is wrung like a cloth.
static func elbow(i: int, up: Vector3) -> Vector3:
	return ELBOWS[0].lerp(ELBOWS[1], 0.5 + 0.5 * up.x * (1.0 if i == 0 else -1.0))


## The fingers of hand `i` round a haft that lies so far aslant across its palm.
static func _round(i: int, lies: float) -> Array:
	var k := 0
	while k < SLANTS.size() - 2 and lies > SLANTS[k + 1]:
		k += 1
	var s := clampf((lies - SLANTS[k]) / (SLANTS[k + 1] - SLANTS[k]), 0.0, 1.0)
	var out := []
	for n in Hefts.FINGERS:
		out.append(lerpf(GRIPS[i][k][n], GRIPS[i][k + 1][n], s))
	return out


func fall(dt: float, dying: float) -> void:
	_alive = false
	_rest_t = 0.0
	arms.step(_player, dt, dying)


func _live(_dt: float) -> void:
	var down: bool = _player.grounded
	var v: float = (_player.velocity as Vector3).y
	if down and not _was_grounded:
		var hard := clampf(_fell, 0.0, 14.0)
		arms.strike(Vector3(0, -0.002 * hard, -0.001 * hard), Vector3(-0.01 * hard, 0, 0.012 * hard))
	elif not down and _was_grounded and v > 3.0:
		arms.strike(Vector3(0, -0.16, 0.02), Vector3(-0.36, 0, 0))
	_was_grounded = down
	_fell = maxf(0.0, -v) if not down else 0.0
