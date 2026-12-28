extends RefCounted
## Moves of hands on springs (motion/arms.gd), read from tables, for any hero: what heroes/korda_own.gd does for Korda.
## A hand's pose is [wrist, turn, fingers, elbow out]: metres from the eyes (right, up, back), a Quaternion, twelve
## numbers (see arms.gd) and 0..1. A move is, for each hand, nothing or
##   [[in by, out from, gone by], quick until, [[seconds, wrist, knuckles, thumb's side, fingers, elbow out], ...]]
## Whoever plays works out each hand's pose every frame, from rest up through everything it does, and hands it to go().

const Keys := preload("res://motion/curve.gd")
const Turns := preload("res://motion/turns.gd")
const Arms := preload("res://motion/arms.gd")
const AHEAD := 0.043 # seconds a wrist is told early, so that it is there in time
const TURNED := 0.012 # and a hand's turn, so that it comes a little after
const CLOSED := -0.004 # and its fingers: later still

var arms: Arms

var longest := 0.60 ## seconds a hand may take to leave what was cut off: less for a blow that has to be there in time

var _said := {}
var _over := [Vector3.ZERO, Vector3.ZERO] # where a hand was as one thing was cut off by the next: it fades
var _over_v := [Vector3.ZERO, Vector3.ZERO] # and of the way it was going
var _over_lift := [0.0, 0.0]
var _went := [Vector3.ZERO, Vector3.ZERO]
var _over_turn := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _over_t := [9.0, 9.0]
var _over_for := [0.1, 0.1]
var _doing: Array = [null, null]
var _into := [0.0, 0.0]


func _init(its: Arms, moves: Dictionary) -> void:
	arms = its
	for move: Variant in moves:
		for i in 2:
			if moves[move][i]:
				_said[[move, i]] = _table(i, moves[move][i])


func _table(i: int, of: Array) -> Dictionary:
	var keys: Array = of[2]
	return {"w": of[0], "quick": of[1], "keys": keys,
		"at": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[1].x, k[1].y, k[1].z])),
		"lift": Keys.through(keys.map(func(k: Array) -> Array: return [k[0], k[5], 0, 0])),
		"turn": Turns.through(arms.rig, i, keys.map(func(k: Array) -> Array: return [k[0], k[2], k[3]]))}


## The pose of hand `i` with its wrist here, its knuckles and its thumb's side that way.
func pose(i: int, how: Array) -> Array:
	return [how[0], arms.rig.turned(i, how[1], -(how[2] as Vector3)), how[3], how[4]]


## For the left hand what is written down for the right one.
static func mirrored(how: Array) -> Array:
	var out := how.duplicate()
	for n in 3:
		out[n] = Vector3(-how[n].x, how[n].y, how[n].z)
	return out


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


static func fingers_at(keys: Array, t: float, of: int) -> Array:
	if t <= keys[0][0]:
		return keys[0][of]
	for n in range(1, keys.size()):
		if t < keys[n][0]:
			return mix(keys[n - 1][of], keys[n][of], smoothstep(keys[n - 1][0], keys[n][0], t))
	return keys[-1][of]


static func weight(w: Array, t: float) -> float:
	return smoothstep(0.0, w[0], t) * (1.0 - smoothstep(w[1], w[2], t))


func has(move: Variant, i: int) -> bool:
	return _said.has([move, i])


## How much of hand `i` a move has at `t` seconds.
func share(move: Variant, i: int, t: float) -> float:
	return weight(_said[[move, i]].w, t + 0.012) if has(move, i) else 0.0


## Hand `i` at `t` seconds of a move, on top of how it is held otherwise. `within`: what the table is counted from,
## instead of the eyes.
func in_move(move: Variant, i: int, t: float, held: Array, within := Transform3D(), times := 1.0) -> Array:
	var k := share(move, i, t) * times
	if k <= 0.0:
		return held
	var its: Dictionary = _said[[move, i]]
	arms.quick[i] = maxf(arms.quick[i], smoothstep(-0.03, its.w[0], t) * (1.0 - smoothstep(its.quick, its.quick + 0.12, t)))
	var turn: Quaternion = within.basis.get_rotation_quaternion() * (its.turn.at(t + TURNED) as Quaternion)
	return between(held, [within * (its.at.at(t + AHEAD) as Vector3), turn, fingers_at(its.keys, t + CLOSED, 4), its.lift.at(t + AHEAD * 2.0).x], k)


## Hand `i` is told where to be. `doing` and `into`: what it does and for how long, so that whatever cuts it off
## goes on from where it was.
func go(i: int, held: Array, doing: Variant, into: float, dt: float, back := 0.30) -> void:
	var before: Variant = _doing[i]
	var cut: bool = typeof(before) != TYPE_NIL and (typeof(before) != typeof(doing) or before != doing or into < float(_into[i]) - 0.0001)
	_doing[i] = doing
	_into[i] = into
	_over_t[i] = 0.0 if cut else float(_over_t[i]) + dt
	var place: Vector3 = held[0]
	var turn: Quaternion = held[1]
	var out: float = held[3]
	if cut:
		_over[i] = arms.goal[i]
		var far := (arms.goal[i] as Vector3).distance_to(place)
		_over_for[i] = 0.0 if far < 0.03 else back if typeof(doing) == TYPE_STRING and doing == "rest" else clampf(far * 2.0, 0.10, longest)
		_over_v[i] = (_went[i] as Vector3).limit_length(1.6)
		_over_lift[i] = arms.lift[i]
		_over_turn[i] = arms.facing[i]
	if _over_t[i] < _over_for[i]:
		var left := 1.0 - smoothstep(0.0, _over_for[i], _over_t[i])
		place = place.lerp(_over[i], left) + (_over_v[i] as Vector3) * float(_over_t[i]) * (1.0 - smoothstep(0.0, minf(0.30, _over_for[i]), _over_t[i]))
		turn = turn.slerp(_over_turn[i], left)
		out = lerpf(out, _over_lift[i], left)
	_went[i] = Vector3.ZERO if dt <= 0.0 else (place - (arms.goal[i] as Vector3)) / dt
	arms.goal[i] = place
	arms.facing[i] = turn
	for n in Arms.FINGERS:
		arms.fingers[i][n] = held[2][n]
	arms.lift[i] = out


## Nothing done before counts: a new life.
func forget() -> void:
	_doing = [null, null]
	_over_t = [9.0, 9.0]
	_went = [Vector3.ZERO, Vector3.ZERO]
	arms.settle()
