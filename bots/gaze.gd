extends RefCounted
## Where a bot looks while it has nobody to aim at, one thing at a time and for as long as people look at one: along its
## way round the next bend, now and then into an opening beside it, where somebody just went out of sight, where
## somebody was said to be, at what it is to watch. It picks a spot and stays on it; the hand does the rest.

const Player := preload("res://player/player.gd")

enum {NOTHING, WAY, SIDE, LOST, HEARD, WATCH, ABOUT, BACK}

const EYE := 1.5
const AHEAD := 7.5 # metres along its way

var rng := RandomNumberGenerator.new() # the brain gives its own
var _why := NOTHING
var _at := Vector3.ZERO
var _until := 0
var _next_side := 0
var _which := -1
var _sweep := Vector2.ZERO # radians a second: eyes go over a place, they do not stare at a point of it
var _since := 0
var _lean := Vector2.ZERO # radians off the way itself: nobody holds the view dead ahead and level
var _lean_until := 0


func fresh() -> void:
	_why = NOTHING
	_until = 0
	_next_side = 0
	_lean_until = 0


## Yaw and pitch.
func want(b: RefCounted, p: Player, now: int, move: Vector3) -> Vector2:
	return _spot(b, p, now, move) + _sweep * (minf(now - _since, 90.0) / 60.0 - 0.4)


func _spot(b: RefCounted, p: Player, now: int, move: Vector3) -> Vector2:
	var eye := p.eye()
	var moving := move.length_squared() > 0.01
	if now - b._last_seen < 150 and _flat(b._last_at, eye) < 30.0:
		var first := _why != LOST
		if _new(LOST, now, 16, 60):
			_at = b._last_at + b._their_way * rng.randf_range(0.1, 0.7) + _round(0.4 if first else 0.6 + 0.045 * _flat(b._last_at, eye)) + Vector3(0, 1.2, 0)
			if not first and rng.randf() < 0.3: # or where they could come round
				var out := _opening(b, p, eye, _to(eye, b._last_at).x, 0.15, 1.1)
				if out != Vector3.INF:
					_at = out
		return _to(eye, _at)
	if now - b._hurt_at < 45 and b.hurt_from != Vector3.INF:
		if _new(BACK, now, 45, 45):
			_at = b.hurt_from + _round(1.5) + Vector3(0, 1.2, 0)
		return _to(eye, _at)
	if _why != WAY or now >= _until:
		var near := 14.0 if moving else 22.0
		var there := Vector3.INF
		for s in b.ken.foes(now, 120):
			var d: float = s.at.distance_to(p.global_position)
			if d < near:
				near = d
				there = s.at
		if there != Vector3.INF:
			if _new(HEARD, now, 28, 80):
				_at = there + _round(0.6) + Vector3(0, 1.2, 0)
				if moving and rng.randf() < 0.4: # eyes on the road again
					_begin(WAY, now, 40, 90)
			if _why == HEARD:
				return _to(eye, _at)
	if moving and (_flat(p.global_position, b._dest) > 6.0 or b.eyes.is_empty()):
		return _along(b, p, now, move, eye)
	if b.eyes:
		if _new(WATCH, now, 45, 150):
			_which = (_which + rng.randi_range(1, maxi(1, b.eyes.size() - 1))) % b.eyes.size()
			_at = _round(0.8)
			if rng.randf() < 0.2:
				_at += _round(4.0)
		return _to(eye, b.eyes[_which % b.eyes.size()] + _at + Vector3(0, 1.3, 0))
	if _new(ABOUT, now, 40, 160):
		_look_about(b, p, now, eye)
	return _to(eye, _at)


func _along(b: RefCounted, p: Player, now: int, move: Vector3, eye: Vector3) -> Vector2:
	var way := _ahead(b, p, move)
	var heading := atan2(-move.x, -move.z)
	if _why == SIDE and now >= _until and rng.randf() < 0.3: # and on to the next one
		var other := _opening(b, p, eye, heading, 0.3, 1.9)
		if other != Vector3.INF:
			_begin(SIDE, now, 28, 60)
			_at = other
	if _why == SIDE and now < _until and absf(wrapf(_to(eye, _at).x - heading, -PI, PI)) < 2.3:
		return _to(eye, _at)
	if _why != WAY and _why != SIDE:
		_next_side = now + rng.randi_range(30, 120)
	if _why != WAY:
		_begin(WAY, now, 1, 2)
		_lean_until = 0
	if now >= _lean_until:
		_lean_until = now + rng.randi_range(12, 55)
		_since = now
		_sweep = Vector2(rng.randfn(0.0, 0.14), rng.randfn(0.0, 0.05))
		_lean = Vector2(rng.randfn(0.0, 0.085), clampf(rng.randfn(-0.035, 0.055), -0.18, 0.12))
	if now >= _next_side and now - b._last_seen > 300: # not with somebody just seen
		_next_side = now + rng.randi_range(130, 420)
		var out := _opening(b, p, eye, heading, 0.5, 1.9)
		if out != Vector3.INF:
			_begin(SIDE, now, 28, 62)
			_at = out
			return _to(eye, _at)
	var to := _to(eye, way)
	to.x = heading + _lean.x + clampf(wrapf(to.x - heading, -PI, PI), -1.2, 1.2) # never so far round the bend that it cannot see its feet
	to.y = clampf(to.y * 0.6 + _lean.y, -0.5, 0.5)
	return to


## A place on its way some metres on.
func _ahead(b: RefCounted, p: Player, move: Vector3) -> Vector3:
	var left := AHEAD
	var at := p.global_position
	for stop: Vector3 in b._path:
		var far := at.distance_to(stop)
		if far >= left:
			return at.lerp(stop, left / far) + Vector3(0, EYE, 0)
		left -= far
		at = stop
	if at.distance_to(p.global_position) < 2.5:
		return p.global_position + move.normalized() * AHEAD + Vector3(0, EYE, 0)
	return at + (at - p.global_position).normalized() * left + Vector3(0, EYE, 0)


## Some way that is open, between `least` and `most` radians off `yaw`, or INF: the further one sees the better, and
## better toward where they come from.
func _opening(b: RefCounted, p: Player, eye: Vector3, yaw: float, least: float, most: float) -> Vector3:
	var best := Vector3.INF
	var score := 7.0
	var front := (Vector3(-p.global_position.x, 0, 0)).normalized()
	for k in 5:
		var way := Basis(Vector3.UP, yaw + rng.randf_range(least, most) * (1.0 if rng.randf() < 0.5 else -1.0)) * Vector3.FORWARD
		var open := 0.0
		for far: float in [5.0, 10.0, 18.0]:
			if not b.clear(eye, eye + way * far):
				break
			open = far
		var value := open + 3.0 * way.dot(front) + rng.randf_range(0.0, 7.0)
		if open > 0.0 and value > score:
			score = value
			best = eye + way * open + Vector3(0, rng.randfn(-0.01, 0.06) * open, 0)
	return best


## Standing with nothing to watch: mostly toward where they would come from, sometimes elsewhere.
func _look_about(b: RefCounted, p: Player, now: int, eye: Vector3) -> void:
	var toward := Vector3(-signf(p.global_position.x) if absf(p.global_position.x) > 3.0 else (1.0 if p.crew == 0 else -1.0), 0, 0)
	if MapData.terrain:
		toward = -p.global_position if _flat(p.global_position, Vector3.ZERO) > 9.0 else -MapData.homeward(p.crew, p.global_position)
	if Session.cart.is_here() and rng.randf() < 0.3 and _flat(Session.cart.at(now).origin, eye) < 9.0:
		_at = Session.cart.at(now).origin + Vector3(0, 1.4, 0)
		return
	var yaw := atan2(-toward.x, -toward.z)
	var out := _opening(b, p, eye, yaw, 0.0, 1.2 if rng.randf() < 0.8 else 2.6)
	_at = out if out != Vector3.INF else eye + Basis(Vector3.UP, yaw + rng.randfn(0.0, 0.5)) * Vector3(0, -0.2, -8.0)


func _begin(why: int, now: int, least: int, most: int) -> void:
	_why = why
	_since = now
	_sweep = Vector2(rng.randfn(0.0, 0.2), rng.randfn(0.0, 0.05))
	_until = now + rng.randi_range(least, most)


## True when it is time for another spot; then that is noted.
func _new(why: int, now: int, least: int, most: int) -> bool:
	if _why == why and now < _until:
		return false
	_begin(why, now, least, most)
	return true


func _round(by: float) -> Vector3:
	return Vector3(rng.randfn(0.0, by), rng.randfn(0.0, by * 0.2), rng.randfn(0.0, by))


static func _to(eye: Vector3, at: Vector3) -> Vector2:
	var d := at - eye
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.normalized().y, -0.95, 0.95)))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
