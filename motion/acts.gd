extends RefCounted
## What the heroes who play their own hands with motion/arms.gd have in common (Reva, Sella): holds, moves drawn
## through a few of them, moves laid over each other in the order they began, and whatever is cut off carried on from.
## A hold: [wrist, where the knuckles point, where the thumb's side points, fingers, elbow out], in metres from the eyes.
## Fingers, in degrees: knuckle and middle joint of index, middle, ring and little finger, how far they are spread,
## and the thumb: to the index finger, under the palm, bent.

const Kit := preload("res://abilities/kit.gd")
const Keys := preload("res://motion/curve.gd")
const Turns := preload("res://motion/turns.gd")
const Rig := preload("res://motion/rig.gd")
const Springs := preload("res://motion/springs.gd")
const Arms := preload("res://motion/arms.gd")

const AHEAD := 0.043 # seconds a wrist is told early, so that it is there in time
const TURNED := 0.012 # and a hand's turn, so that it comes a little after
const CLOSED := -0.004 # and its fingers: later still
const OVER := 60.0 # seconds: long past

var arms: Arms
var clock := 0.0
var rest_t := 0.0 ## Seconds of nothing at all.
var lands := 1.0 ## How hard a landing drives his hands down.
var since := {} ## move -> seconds since it began

var _body: Node3D
var _player: Node
var _said := {}
var _lasts := {}
var _order: Array = [] # the moves that play, the newest last
var _soft := {}
var _alive := false
var _cut := false
var _over := [Vector3.ZERO, Vector3.ZERO] # what is left of where a hand was as something cut in
var _over_turn := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _over_bends := [[], []]
var _over_t := 9.0
var _over_for := 0.10
var _was_grounded := true
var _fell := 0.0


func _init(body: Node3D, figure: Node3D, player: Node, hero: String) -> void:
	_body = body
	_player = player
	arms = Arms.new(figure, hero)
	figure.hands = arms


# ---- learning them

func hold(called: String, both: Array) -> void:
	for i in 2:
		_said[[called, i]] = _learn(i, both[i])


## move -> for each hand [[in by, out from, gone by], quick until, [[seconds, wrist, knuckles, thumb, fingers, elbow], ...]].
## A hand it says nothing of ([]) goes on with what it does.
func teach(moves: Dictionary) -> void:
	for move: Variant in moves:
		since[move] = OVER
		_lasts[move] = 0.0
		for i in 2:
			var its: Array = moves[move][i]
			if its.is_empty():
				continue
			var keys: Array = its[2]
			_lasts[move] = maxf(_lasts[move], its[0][2])
			_said[[move, i]] = {"w": its[0], "quick": its[1], "keys": keys,
					"at": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z])),
					"lift": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[5], 0, 0])),
					"turn": Turns.through(arms.rig, i, keys.map(func(k: Array) -> Array: return [k[0], k[2], k[3]]))}


func _learn(i: int, how: Array) -> Array:
	return [how[0], arms.rig.turned(i, how[1], -(how[2] as Vector3)), how[3], how[4]]


# ---- mixing them

static func mix(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var out := []
	for n in a.size():
		out.append(lerpf(a[n], b[n], k))
	return out


## `a` on the way to `b`.
static func between(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0:
		return a
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Quaternion).slerp(b[1], k), mix(a[2], b[2], k), lerpf(a[3], b[3], k)]


static func fingers_at(keys: Array, t: float) -> Array:
	if t <= keys[0][0]:
		return keys[0][4]
	for n in range(1, keys.size()):
		if t < keys[n][0]:
			return mix(keys[n - 1][4], keys[n][4], smoothstep(keys[n - 1][0], keys[n][0], t))
	return keys[-1][4]


## Hand `i` at `t` seconds of a move, on top of how it is held otherwise.
func in_move(move: Variant, i: int, t: float, held: Array) -> Array:
	var its: Variant = _said.get([move, i])
	if its == null:
		return held
	var w: Array = its.w
	var k := smoothstep(0.0, maxf(w[0], _soft.get(move, 0.0)), t + 0.012) * (1.0 - smoothstep(w[1], w[2], t + 0.012))
	if k <= 0.0:
		return held
	arms.quick[i] = maxf(arms.quick[i], 1.0 - smoothstep(its.quick, its.quick + 0.12, t))
	return between(held, [its.at.at(t + AHEAD), its.turn.at(t + TURNED), fingers_at(its.keys, t + CLOSED), its.lift.at(t + AHEAD * 2.0).x], k)


# ---- playing them

## A move begins, `t` seconds in. `soft`: seconds it takes over in, where an arm at full speed has to turn round first.
func start(move: Variant, t := 0.0, over := 0.10, soft := 0.0) -> void:
	since[move] = t
	_soft[move] = soft
	_order.erase(move)
	_order.append(move)
	_cut = true
	_over_for = over


func stop(move: Variant, over := 0.25) -> void:
	if playing(move):
		since[move] = OVER
		_order.erase(move)
		_cut = true
		for i in 2: # nothing hurries any more
			arms.quick[i] *= 0.4
		_over_for = over


func playing(move: Variant) -> bool:
	return move in _order


## First thing every frame.
func tick(dt: float) -> void:
	clock += dt
	if not _alive: # a new life begins at rest
		_alive = true
		arms.settle()
		_order.clear()
		_cut = false
		_over_t = 9.0
		rest_t = 0.0
		_new_life()
	for move: Variant in since:
		since[move] = minf(OVER, since[move] + dt)
	for move: Variant in _order.duplicate():
		if since[move] > _lasts[move]:
			_order.erase(move)
	arms.fresh()
	_over_t += dt
	_land()
	for i in 2:
		arms.quick[i] = move_toward(arms.quick[i], 0.0, dt * 7.0)
	var still: bool = _order.is_empty() and arms.going < 0.05 and _player.grounded
	rest_t = rest_t + dt if still else 0.0


func _new_life() -> void:
	pass


## All moves that play, on top of `held`.
func acted(i: int, held: Array) -> Array:
	for move: Variant in _order:
		held = in_move(move, i, since[move], held)
	return held


## How far the hands swing with the steps: it has died away by the time the steps' clock goes back to nought.
func swing_by(metres: float) -> void:
	arms.pump = metres * smoothstep(0.05, 0.30, arms.going)


## Hand `i` goes there. What the last picture had it do is carried over for a moment where something cut in.
func give(i: int, held: Array) -> void:
	if _cut:
		_over[i] = (arms.goal[i] as Vector3) - (held[0] as Vector3)
		_over_bends[i] = []
		for n in Arms.FINGERS:
			_over_bends[i].append(arms.fingers[i][n] - held[2][n])
		_over_turn[i] = ((arms.facing[i] as Quaternion) * (held[1] as Quaternion).inverse()).normalized()
		if i == 1:
			_over_t = 0.0
			_cut = false
	if _cut or _over_t < _over_for:
		var left := 1.0 if _cut else 1.0 - smoothstep(0.0, _over_for, _over_t)
		held = held.duplicate()
		held[0] = (held[0] as Vector3) + (_over[i] as Vector3) * left
		held[2] = (held[2] as Array).duplicate()
		for n in (_over_bends[i] as Array).size():
			held[2][n] += _over_bends[i][n] * left
		held[1] = Quaternion.IDENTITY.slerp(_over_turn[i], left) * (held[1] as Quaternion)
	arms.goal[i] = held[0]
	arms.facing[i] = held[1]
	for n in Arms.FINGERS:
		arms.fingers[i][n] = held[2][n]
	arms.lift[i] = held[3]


## Down, and dying.
func fall(dt: float, dying: float) -> void:
	_alive = false
	arms.step(_player, dt, dying)


## Leaving the ground pulls them down, landing drives them down and they swing up again.
func _land() -> void:
	var down: bool = _player.grounded
	var v: float = (_player.velocity as Vector3).y
	if down and not _was_grounded:
		var hard := clampf(_fell, 0.0, 14.0) * lands
		for i in 2:
			arms.shove(i, Vector3((0.012 - 0.024 * i) * hard, -0.045 * hard, -0.02 * hard), Vector3(-0.22 * hard, 0, 0))
	elif not down and _was_grounded and v > 3.0:
		for i in 2:
			arms.shove(i, Vector3(0, -0.45, 0.10), Vector3(-1.6, 0, 0))
	_was_grounded = down
	_fell = maxf(0.0, -v) if not down else 0.0


## A hand that does nothing is never quite still: breath, one finger after another, and floating in the air.
## `small`: how much of it.
func breathing(i: int, home: Array, small := 1.0, busy_fingers := 1.0) -> Array:
	var right := 1.0 - 2.0 * i
	var t := clock + i * 1.9
	var by := Vector3(sin(t * 0.83) * 0.0040, sin(t * 1.31 + i) * 0.0050, sin(t * 0.67 + 1.0) * 0.0045) * small
	var turn := Vector3(sin(t * 1.1) * 0.032, sin(t * 0.71 + 0.6) * 0.036, sin(t * 0.93 + 2.0) * 0.040) * small
	if not _player.grounded:
		var up := clampf(-(_player.velocity as Vector3).y * 0.10 + 0.35, 0.0, 1.0)
		by += Vector3(right * 0.040, 0.034, 0.030) * up
		turn += Vector3(0.22, 0, -right * 0.20) * up
	var its: Array = (home[2] as Array).duplicate()
	for f in 4:
		var wave := sin(clock * 2.0 - f * 0.85 + i * 2.4) * busy_fingers
		its[f * 2] += wave * 3.4
		its[f * 2 + 1] += wave * 4.4
	its[10] += 3.0 * sin(clock * 2.1 + i) * busy_fingers
	return [(home[0] as Vector3) + by, Quaternion.from_euler(turn) * (home[1] as Quaternion), its, home[3]]
