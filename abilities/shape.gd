extends RefCounted
## The geometry of bells and rings: pure functions, the same on every machine.
## A bell is an upright cylinder, solid as a shell. Someone is under it or not by where the middle of
## their body is, so everybody is always clearly on one side.

const T := preload("res://sim/tuning.gd")

const BELOW := 1.0 # metres it reaches under its floor point, for slopes
const EASE := 3.0 # metres per second at which someone caught on the edge slides to their side
const TICK := 1.0 / 60.0


static func inside(feet: Vector3, base: Vector3, radius: float, height: float) -> bool:
	return Vector2(feet.x - base.x, feet.z - base.z).length() < radius and feet.y >= base.y - BELOW and feet.y < base.y + height - 0.01


## Changes a wished-for velocity so that this tick does not carry anyone through the shell. It only ever
## takes movement away, so it cannot push somebody into a wall.
static func limit(feet: Vector3, velocity: Vector3, base: Vector3, radius: float, height: float) -> Vector3:
	var under := inside(feet, base, radius, height)
	if under:
		var room := base.y + height - T.PLAYER_HEIGHT - feet.y
		if velocity.y > 0.0 and velocity.y * TICK > room:
			velocity.y = maxf(0.0, room / TICK)
	elif feet.y + T.PLAYER_HEIGHT < base.y - BELOW:
		return velocity
	var from := Vector2(feet.x - base.x, feet.z - base.z)
	var to := from + Vector2(velocity.x, velocity.z) * TICK
	if not under and feet.y >= base.y + height - 0.01: # on top of it, or over it
		if to.length() < radius + T.PLAYER_RADIUS and feet.y + velocity.y * TICK < base.y + height:
			velocity.y = (base.y + height - feet.y) / TICK
		return velocity
	var edge := maxf(radius - T.PLAYER_RADIUS - 0.05, from.length()) if under else minf(radius + T.PLAYER_RADIUS, from.length())
	if to.length() > edge if under else to.length() < edge:
		to = to.normalized() * edge if to.length() > 0.001 else from
		velocity.x = (to.x - from.x) / TICK
		velocity.z = (to.y - from.y) / TICK
	return velocity


static func on_top(feet: Vector3, base: Vector3, radius: float, height: float) -> bool:
	return absf(feet.y - base.y - height) < 0.02 and Vector2(feet.x - base.x, feet.z - base.z).length() < radius + T.PLAYER_RADIUS


## Whether going from `a` to `b` broke the rule after all, because a wall turned the movement.
static func broken(a: Vector3, b: Vector3, base: Vector3, radius: float, height: float) -> bool:
	var under := inside(a, base, radius, height)
	if not under and (a.y >= base.y + height - 0.01 or a.y + T.PLAYER_HEIGHT < base.y - BELOW):
		return false
	var was := Vector2(a.x - base.x, a.z - base.z).length()
	var now := Vector2(b.x - base.x, b.z - base.z).length()
	if under:
		return now > maxf(radius - T.PLAYER_RADIUS - 0.05, was) + 0.0005
	return now < minf(radius + T.PLAYER_RADIUS, was) - 0.0005


## The small step for someone the shell came down on: toward the side they are on.
static func ease(feet: Vector3, base: Vector3, radius: float, height: float) -> Vector3:
	var from := Vector2(feet.x - base.x, feet.z - base.z)
	var far := from.length()
	var way := 0.0
	if inside(feet, base, radius, height):
		way = minf(0.0, radius - T.PLAYER_RADIUS - 0.05 - far)
	elif feet.y < base.y + height - 0.01 and feet.y + T.PLAYER_HEIGHT > base.y - BELOW:
		way = maxf(0.0, radius + T.PLAYER_RADIUS - far)
	if absf(way) < 0.001:
		return Vector3.ZERO
	var out := from.normalized() if far > 0.001 else Vector2.RIGHT
	out *= clampf(way, -EASE * TICK, EASE * TICK)
	return Vector3(out.x, 0, out.y)


## Metres along from->to at which it crosses the shell, from either side, or -1.
static func cross_bell(from: Vector3, to: Vector3, base: Vector3, radius: float, height: float) -> float:
	var length := from.distance_to(to)
	if length < 0.0001:
		return -1.0
	var d := (to - from) / length
	var enter := 0.0
	var leave := length
	# the slab between bottom and top
	var low := base.y - BELOW - from.y
	var high := base.y + height - from.y
	if absf(d.y) < 0.00001:
		if low > 0.0 or high < 0.0:
			return -1.0
	else:
		enter = maxf(enter, minf(low / d.y, high / d.y))
		leave = minf(leave, maxf(low / d.y, high / d.y))
	# the round wall
	var f := Vector2(from.x - base.x, from.z - base.z)
	var g := Vector2(d.x, d.z)
	var a := g.length_squared()
	var k := f.length_squared() - radius * radius
	if a < 0.0000001:
		if k > 0.0:
			return -1.0
	else:
		var b := f.dot(g)
		var root := b * b - a * k
		if root <= 0.0:
			return -1.0
		root = sqrt(root)
		enter = maxf(enter, (-b - root) / a)
		leave = minf(leave, (-b + root) / a)
	if enter >= leave:
		return -1.0
	if enter > 0.0:
		return enter
	return leave if leave < length - 0.0001 else -1.0


## Metres along from->to at which it enters the ball from outside, or -1. From inside nothing stops it.
static func enter_ball(from: Vector3, to: Vector3, middle: Vector3, radius: float) -> float:
	var length := from.distance_to(to)
	var f := from - middle
	var k := f.length_squared() - radius * radius
	if k <= 0.0 or length < 0.0001:
		return -1.0
	var b := f.dot((to - from) / length)
	var root := b * b - k
	if root <= 0.0:
		return -1.0
	var at := -b - sqrt(root)
	return at if at >= 0.0 and at <= length else -1.0


## Metres along from->to at which it enters a solid upright cylinder around `centre`, 0 from inside, or -1.
static func cylinder(from: Vector3, to: Vector3, centre: Vector3, radius: float, height: float) -> float:
	var length := from.distance_to(to)
	if length < 0.0001:
		return -1.0
	var d := (to - from) / length
	var enter := 0.0
	var leave := length
	var low := centre.y - height / 2.0 - from.y
	var high := centre.y + height / 2.0 - from.y
	if absf(d.y) < 0.00001:
		if low > 0.0 or high < 0.0:
			return -1.0
	else:
		enter = maxf(enter, minf(low / d.y, high / d.y))
		leave = minf(leave, maxf(low / d.y, high / d.y))
	var f := Vector2(from.x - centre.x, from.z - centre.z)
	var g := Vector2(d.x, d.z)
	var a := g.length_squared()
	var k := f.length_squared() - radius * radius
	if a < 0.0000001:
		if k > 0.0:
			return -1.0
	else:
		var b := f.dot(g)
		var root := b * b - a * k
		if root <= 0.0:
			return -1.0
		root = sqrt(root)
		enter = maxf(enter, (-b - root) / a)
		leave = minf(leave, (-b + root) / a)
	return enter if enter < leave else -1.0
