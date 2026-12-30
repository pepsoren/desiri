extends RefCounted
## The hand on a bot's mouse. The view never glides to what it is after: it goes there the way people do, in separate
## movements of the hand. One big quick one that lands a little off, then small ones that put it right, each begun only
## when the view is seen to be off, and not before the hand can answer again. Between them it carries on at the pace it
## believes its target to have, so whoever turns round is overshot.
##   Movements of a fifth of a second (0.18 to 0.21, spread 0.08) and 6 to 10 degrees, the next begun before the last one
##   is over: Ham and Boudaoud, Short-time wavelet-inspired mouse submovement detection, 2026, players of shooters.
##   New ones only once what is seen strays from what was expected, 0.05 to 0.25 s apart: Martin, Murray-Smith and
##   others, Intermittent control as a model of mouse movements, 2021.
##   Smooth from rest to rest, as Flash and Hogan's least jerk; longer for far and small targets, as Fitts.

enum {AIM, LOOK, FLICK}

const TICKS := 60.0
const SLOW := 0.2 # radians a second

var rng := RandomNumberGenerator.new() # the brain gives its own
var at := Vector2.ZERO # yaw and pitch, radians
var pace := 1.0 # how long its movements take, times the usual
var care := 1.0 # how far off they land, times the usual
var top := deg_to_rad(560.0) # radians a second at the quickest moment of a movement

var _tick := -1
var _wob := Vector2.ZERO # what is uneven about its pace now
var _start := [] # everything below as it was before this tick: asked twice in one tick, the last one counts
var _v := Vector2.ZERO # a second
var _a := Vector2.ZERO
var _begun := -1000
var _long := 1.0 # ticks
var _rest := 0 # tick before which no new movement begins
var _from := Vector2.ZERO
var _c := [] # what the movement is made of
var _side := Vector2.ZERO # how far it bows
var _v_after := Vector2.ZERO
var _was := Vector2.INF # what it was after a tick ago
var _drift := Vector2.ZERO # a second: the pace at which that seems to go
var _pull := Vector2.ZERO # and how much of that it goes along with
var _thought := Vector2.ZERO # where that was when the movement began
var _thought_drift := Vector2.ZERO
var _thought_at := 0
var _knows := 0.8 # share of its own steps it makes up for


func reset(yaw: float, pitch := 0.0) -> void:
	at = Vector2(yaw, pitch)
	_v = Vector2.ZERO
	_a = Vector2.ZERO
	_c = []
	_was = Vector2.INF
	_drift = Vector2.ZERO
	_v_after = Vector2.ZERO
	_rest = 0
	_tick = -1


## Before the first move of a tick: how far what it is after went across the view because of its own steps. Those it
## knows, so the hand goes along at once, if never by quite the right amount.
func along(tick: int, by: Vector2) -> void:
	if tick == _tick or by.length() > deg_to_rad(3.0):
		return
	by *= _knows
	_knows = clampf(_knows + rng.randfn(0.0, 0.02), 0.6, 0.95)
	at += by
	at.y = clampf(at.y, -1.5, 1.5)
	_from += by
	_thought += by
	if _was != Vector2.INF:
		_was += by


## One tick toward `want`, yaw and pitch. `width`: how big that looks, radians: near enough is anywhere on it.
func move(tick: int, want: Vector2, width: float, how := AIM) -> void:
	if tick == _tick:
		_restore()
	else:
		_tick = tick
		_keep()
	want.x = at.x + wrapf(want.x - at.x, -PI, PI) # the short way round
	_follow(tick, want, how)
	var t := (tick - _begun) / _long
	var busy := not _c.is_empty() and t < 1.0
	var near := maxf(width * (0.32 if how == AIM else 0.4), deg_to_rad(0.3))
	if tick >= _rest and (not busy or t > 0.72 or _surprised(tick, want, near)):
		var ahead := want + _pull * 0.05
		if (ahead - (_end(tick) if busy else at)).length() > near or _surprised(tick, want, near):
			_begin(tick, want, width, how)
	_step(tick)


func _follow(_t: int, want: Vector2, how: int) -> void:
	if _was != Vector2.INF:
		var by := want - Vector2(at.x + wrapf(_was.x - at.x, -PI, PI), _was.y)
		if by.length() > deg_to_rad(5.0): # something else
			_drift = Vector2.ZERO
			_rest = mini(_rest, _t + 3)
		else:
			_drift = _drift.lerp((by * TICKS).limit_length(6.0), 0.16 if how == AIM else 0.1)
	_was = want
	_pull = Vector2.ZERO if how == LOOK and _drift.length() < SLOW else _drift # so slow: the mouse lies still until it is worth it


## Whether what it is after is not where it was expected by now.
func _surprised(tick: int, want: Vector2, near: float) -> bool:
	var thought := _thought + _thought_drift * ((tick - _thought_at) / TICKS)
	return Vector2(wrapf(want.x - thought.x, -PI, PI), want.y - thought.y).length() > near


func _begin(tick: int, want: Vector2, width: float, how: int) -> void:
	var gap := (want - at).length()
	var deg := rad_to_deg(gap)
	var wide := maxf(rad_to_deg(width), 0.8)
	var secs := 0.0
	match how:
		AIM:
			secs = 0.085 + 0.05 * log(1.0 + deg / wide) / log(2.0)
		FLICK:
			secs = 0.09 + 0.045 * log(1.0 + deg / 12.0) / log(2.0)
		LOOK:
			secs = 0.24 + 0.115 * log(1.0 + deg / 8.0) / log(2.0)
	secs *= pace * rng.randf_range(0.85, 1.2)
	secs = maxf(secs, gap * 1.9 / top)
	var toward := _v.dot((want - at).normalized()) if gap > 0.0001 else 0.0
	if toward > 0.3: # still on the way there: it brakes in time, or it would run past every time
		secs = minf(secs, 2.3 * gap / toward)
	_long = maxf(4.0, secs * TICKS)
	# where it lands: mostly a little short, sometimes past, and to one side
	var to := want + _pull * secs * rng.randf_range(0.8, 1.08)
	var way := to - at
	var far := way.length()
	if far > 0.0001:
		var dir := way / far
		var short := rng.randfn(0.0, 0.08)
		if deg > 12.0: # a swipe: the quicker, the further past
			short = rng.randfn(-0.02, 0.085)
		elif deg > 2.5:
			short = rng.randfn(-0.035, 0.05)
		to += dir * far * clampf(short * care, -0.2, 0.17) + dir.orthogonal() * far * clampf(rng.randfn(0.0, 0.035) * care, -0.09, 0.09)
	to += Vector2(rng.randfn(), rng.randfn() * 0.7) * deg_to_rad(0.09) * care
	to.y = clampf(to.y, -1.5, 1.5)
	_v_after = _pull * rng.randf_range(0.82, 1.02)
	if how == LOOK: # the hand never stops dead: it goes on a little, any way but mostly sideways
		_v_after += _on_a_little(way)
	_from = at
	_side = (to - at).orthogonal() * clampf(rng.randfn(0.0, 0.055), -0.12, 0.12) # an arm turns about its elbow: wide swipes are never level
	_begun = tick
	_rest = tick + int(rng.randf_range(7.0, 14.0) * (1.0 if how != LOOK else 1.5) * pace)
	_thought = want
	_thought_drift = _pull
	_thought_at = tick
	# least jerk from how it moves now to how it will then
	var n := _long / TICKS
	var d := to - at
	var v0 := _v * n
	var a0 := (_a * n * n).limit_length(d.length() * 4.0 + 0.02)
	var v1 := _v_after * n
	_c = [v0, a0 / 2.0,
		d * 10.0 - v0 * 6.0 - v1 * 4.0 - a0 * 1.5,
		d * -15.0 + v0 * 8.0 + v1 * 7.0 + a0 * 1.5,
		d * 6.0 - (v0 + v1) * 3.0 - a0 * 0.5]


func _on_a_little(way: Vector2) -> Vector2:
	return way.limit_length(0.05) * rng.randf_range(-0.6, 1.4) + Vector2(rng.randfn(0.0, 0.05), rng.randfn(0.0, 0.03))


func _on(s: float) -> Vector2:
	var bow := s * (1.0 - s)
	return _from + s * (_c[0] + s * (_c[1] + s * (_c[2] + s * (_c[3] + s * _c[4])))) + _side * 16.0 * bow * bow


## Where the view will be when the movement is over, seen from what it is after now.
func _end(tick: int) -> Vector2:
	return _on(1.0) - _pull * maxf(0.0, _long - (tick - _begun)) / TICKS


func _step(tick: int) -> void:
	var to := at
	var s := (tick + 1 - _begun) / _long
	_wob = _wob.lerp(Vector2(rng.randfn(), rng.randfn()), 0.3)
	if _c and s <= 1.0:
		to = _on(s) + _wob * minf(_v.length(), 4.0) * 0.005
	else:
		_v_after = _v_after.lerp(_pull, 0.02)
		to = at + (_v_after + _wob * _v_after.length() * 0.5) / TICKS
	to.y = clampf(to.y, -1.5, 1.5)
	var v := (to - at) * TICKS
	_a = (v - _v) * TICKS
	_v = v
	at = to
	if absf(at.x) > PI:
		var round_ := TAU * signf(at.x)
		at.x -= round_
		_from.x -= round_


func _keep() -> void:
	_start = [at, _v, _a, _begun, _long, _rest, _from, _c, _side, _v_after, _was, _drift, _thought, _thought_drift, _thought_at]


func _restore() -> void:
	at = _start[0]
	_v = _start[1]
	_a = _start[2]
	_begun = _start[3]
	_long = _start[4]
	_rest = _start[5]
	_from = _start[6]
	_c = _start[7]
	_side = _start[8]
	_v_after = _start[9]
	_was = _start[10]
	_drift = _start[11]
	_thought = _start[12]
	_thought_drift = _start[13]
	_thought_at = _start[14]
