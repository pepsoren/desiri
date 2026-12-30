extends RefCounted
## The cart as something solid: where it stands at any tick, what it stops, and how it moves people aside.
## The rules decide its way (sim/round_rules.gd); the body goes the same way NOTICE ticks later, so every machine
## knows each start, stop and turn before it counts and applies it to its own player on the same command.
##
##   blocks(from, to, time, radius)   what other abilities ask: does the cart stop this, and after how many metres
##   covers(at, radius, height, time) whether something round standing there would touch it
## `time` is a tick. For anything judged by what a player saw, use picture(command).

const NOTICE := 12 # ticks: covers a one-way trip of 200 ms
const LAYER := 16 # of its body in the physics world: only players look for it
const REPEAT := 10 # ticks between repeats when nothing changes
const KEEP := 60 # ticks of the past that are sent along and remembered
const ON_POINT := 6 # a path number: before anyone has it. Else crew * 3 + route
const LEG_BYTES := 8
const BOXES := [ # middle and half size, from the floor under it. Forward is -z; both are the same front and back
	[Vector3(0, Tuning.CART_BED.y / 2, 0), Tuning.CART_BED / 2],
	[Vector3(0, Tuning.CART_LOAD.y / 2, 0), Tuning.CART_LOAD / 2],
]


## A stretch in which it goes evenly along one path, or stands.
class Leg:
	var from := 0 # tick
	var path := ON_POINT
	var way := 0 # 1 out, -1 back to the point, 0 standing
	var s := 0.0 # metres along the path at `from`


var notice := NOTICE ## Tests lower it to prove they notice.
var _legs: Array[Leg] = []
var _poses := {} # tick -> Transform3D
var _body: RID # made when first needed
var _body_at := Transform3D()
var _shapes: Array[BoxShape3D] = []
static var _paths := {} # path number -> [points, length], of the map that was up at `_edition`
static var _edition := -1


# ---- server

## Every tick, after the rules have moved it.
func follow(rules: RoundRules, now: int) -> void:
	var at := now + notice
	var path := ON_POINT if rules.path_crew < 0 else rules.path_crew * 3 + rules.routes[rules.path_crew]
	var last: Leg = _legs[-1] if _legs else null
	if last and last.path == path and absf(_metres(last, at) - rules.cart_s) < 0.001:
		return
	var leg := Leg.new()
	leg.from = at if last else now
	leg.path = path
	leg.way = 0 if not rules.cart_moving else 1 if rules.path_crew == rules.holder else -1
	leg.s = PackedFloat32Array([rules.cart_s])[0] # as it will arrive
	while _legs and _legs[-1].from >= leg.from:
		_legs.pop_back()
	_legs.append(leg)
	while _legs.size() > 1 and _legs[1].from < now - 3 * KEEP:
		_legs.pop_front()
	_poses.clear()


func clear() -> void:
	_legs.clear()
	_poses.clear()


func write(now: int) -> PackedByteArray:
	var b := PackedByteArray([0])
	if _legs.is_empty() or now - (_legs[-1].from - notice) > NOTICE + 3 and now % REPEAT != 0:
		return b
	for i in _legs.size():
		var leg := _legs[i]
		if i + 1 < _legs.size() and _legs[i + 1].from < now - KEEP or b[0] == 255:
			continue
		var o := b.size()
		b[0] += 1
		b.resize(o + LEG_BYTES)
		b.encode_s16(o, clampi(leg.from - now, -32768, 32767)) # only a standing one gets that old
		b[o + 2] = leg.path
		b.encode_s8(o + 3, leg.way)
		b.encode_float(o + 4, leg.s)
	return b


# ---- client

## Returns where the block ends, or -1 if it makes no sense.
func read(b: PackedByteArray, o: int, tick: int, latest: bool) -> int:
	if o < 0 or o >= b.size() or o + 1 + b[o] * LEG_BYTES > b.size():
		return -1
	var end := o + 1 + b[o] * LEG_BYTES
	if latest and b[o] > 0:
		_legs.clear()
		_poses.clear()
		for at in range(o + 1, end, LEG_BYTES):
			var leg := Leg.new()
			leg.from = tick + b.decode_s16(at)
			leg.path = clampi(b[at + 2], 0, ON_POINT)
			leg.way = clampi(b.decode_s8(at + 3), -1, 1)
			leg.s = b.decode_float(at + 4)
			_legs.append(leg)
	return end


# ---- where it is

## False where there is no game, as in some tests.
func is_here() -> bool:
	return not _legs.is_empty()


static func _path(number: int) -> Array:
	if _edition != MapData.edition:
		_edition = MapData.edition
		_paths.clear()
	if not _paths.has(number):
		var points := MapData.route_path(number / 3, mini(number % 3, MapData.route_count() - 1))
		_paths[number] = [points, MapData.path_length(points)]
	return _paths[number]


static func _metres(leg: Leg, tick: int) -> float:
	if leg.way == 0:
		return leg.s
	var length: float = _path(leg.path)[1]
	return clampf(leg.s + leg.way * length / (Tuning.HAUL_TIME * 60.0) * maxi(0, tick - leg.from), 0.0, length)


## Its place at a tick: the floor under its middle, -z forward.
func at(tick: int) -> Transform3D:
	if _poses.has(tick):
		return _poses[tick]
	var leg := _legs[0]
	for next in _legs:
		if next.from <= tick:
			leg = next
	var pose := Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))
	if leg.path != ON_POINT:
		pose = MapData.cart_pose(_path(leg.path)[0], _metres(leg, tick))
	if _poses.size() > 400:
		_poses.clear()
	_poses[tick] = pose
	return pose


## The same between two ticks.
func at_time(time: float) -> Transform3D:
	var a := at(floori(time))
	var f := time - floorf(time)
	if f < 0.0005:
		return a
	var b := after(a, at(floori(time) + 1))
	return a if a == b else a.interpolate_with(b, f) if a.origin.distance_to(b.origin) < 1.0 else b


## `b` turned round if it faces the other way than `a`: the front changes ends on the point, the body does not turn.
static func after(a: Transform3D, b: Transform3D) -> Transform3D:
	if a.basis.z.dot(b.basis.z) < 0.0:
		b.basis = Basis(-b.basis.x, b.basis.y, -b.basis.z)
	return b


## The moment at which the player who gave this command saw the cart: their own, not the past in which they see people.
static func picture(c: RefCounted) -> float:
	return c.tick - 2.0 + c.frac


# ---- what it stops

## Metres along from->to at which the cart stops something `radius` thick, 0 if it starts within it, or -1.
func blocks(from: Vector3, to: Vector3, time: float, radius := 0.0) -> float:
	return meet(from, to, time, radius)[0]


## The same with the side it hits: [metres or -1, normal].
func meet(from: Vector3, to: Vector3, time: float, radius := 0.0) -> Array:
	var out := [-1.0, Vector3.ZERO]
	if _legs.is_empty():
		return out
	var length := from.distance_to(to)
	var pose := at_time(time)
	var back := pose.affine_inverse()
	var a := back * from
	var d := (back * to - a) / maxf(length, 0.00001)
	for box: Array in BOXES:
		var half: Vector3 = box[1] + Vector3.ONE * radius
		var p: Vector3 = a - box[0]
		var enter := -INF
		var leave := INF
		var side := Vector3.ZERO
		for i in 3:
			if absf(d[i]) < 0.000001:
				if absf(p[i]) > half[i]:
					leave = -INF
				continue
			var near := (-half[i] * signf(d[i]) - p[i]) / d[i]
			if near > enter:
				enter = near
				side = Vector3.ZERO
				side[i] = -signf(d[i])
			leave = minf(leave, (half[i] * signf(d[i]) - p[i]) / d[i])
		if enter > leave or leave < 0.0 or enter > length:
			continue
		enter = maxf(enter, 0.0)
		if out[0] < 0.0 or enter < out[0]:
			out = [enter, pose.basis * side]
	return out


## True if something round and upright, `radius` and `height` big and standing at `at`, would touch it.
func covers(spot: Vector3, radius: float, height: float, time: float) -> bool:
	if _legs.is_empty():
		return false
	var pose := at_time(time)
	for box: Array in BOXES:
		if _gap(spot, pose, box, radius, maxf(height, radius * 2.0))[0] < 0.0:
			return true
	return false


## The floor point nearest to `spot` that is at least `margin` metres clear of its sides. For those who walk round it.
func outside(spot: Vector3, margin: float, time: float) -> Vector3:
	if _legs.is_empty():
		return spot
	var pose := at_time(time)
	var p := pose.affine_inverse() * spot
	var x := Tuning.CART_BED.x / 2 + margin - absf(p.x)
	var z := Tuning.CART_BED.z / 2 + margin - absf(p.z)
	if x <= 0.0 or z <= 0.0:
		return spot
	if x < z:
		p.x += x * (signf(p.x) if p.x else 1.0)
	else:
		p.z += z * (signf(p.z) if p.z else 1.0)
	var out := pose * p
	return Vector3(out.x, spot.y, out.z)


# ---- people

## Metres between a person and one of its boxes (negative: that far into it) and the way out of it.
static func _gap(feet: Vector3, pose: Transform3D, box: Array, radius := Tuning.PLAYER_RADIUS, height := Tuning.PLAYER_HEIGHT) -> Array:
	var half: Vector3 = box[1]
	var middle: Vector3 = box[0]
	var a := pose.affine_inverse() * (feet + Vector3(0, radius, 0)) - middle
	var d := pose.basis.inverse() * Vector3(0, height - 2.0 * radius, 0)
	# the nearest point of the line up through the body: halve towards it
	var low := 0.0
	var high := 1.0
	for i in 10:
		var t := (low + high) / 2.0
		var slope := (a + d * t - (a + d * t).clamp(-half, half)).dot(d)
		if slope >= 0.0:
			high = t
		if slope <= 0.0:
			low = t
	var p := a + d * (0.0 if low == 0.0 else 1.0 if high == 1.0 else (low + high) / 2.0)
	var off := p - p.clamp(-half, half)
	var far := off.length()
	if far > 0.0001:
		return [far - radius, pose.basis * (off / far)]
	# the middle of the body is inside: out by the nearest side
	var x := half.x - absf(p.x)
	var z := half.z - absf(p.z)
	if x < z:
		return [-x - radius, pose.basis * Vector3(signf(p.x) if p.x else 1.0, 0, 0)]
	return [-z - radius, pose.basis * Vector3(0, 0, signf(p.z) if p.z else 1.0)]


## False if someone there cannot be touching it, whatever way it faces.
static func close_to(feet: Vector3, pose: Transform3D) -> bool:
	return absf(feet.x - pose.origin.x) < 4.0 and absf(feet.z - pose.origin.z) < 4.0 and absf(feet.y - pose.origin.y) < 5.0


## How far someone is into it or nearer than `gap`, and the way out: [metres or 0, normal].
static func press(feet: Vector3, pose: Transform3D, gap := 0.0) -> Array:
	var out := [0.0, Vector3.ZERO]
	for box: Array in BOXES:
		var found := _gap(feet, pose, box)
		if gap - found[0] > out[0]:
			out = [gap - found[0], found[1]]
	return out


## True if someone there stands on it.
static func carries(feet: Vector3, pose: Transform3D) -> bool:
	if close_to(feet, pose):
		for box: Array in BOXES:
			var gap := _gap(feet, pose, box)
			if gap[0] < 0.04 and gap[1].y > 0.7:
				return true
	return false


## Puts its body where it is at `tick`, for the player who moves next.
func put(tick: int, space: RID) -> void:
	var pose := at(tick)
	if not _body.is_valid():
		_body = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(_body, LAYER)
		PhysicsServer3D.body_set_collision_mask(_body, 0)
		for box: Array in BOXES:
			var shape := BoxShape3D.new()
			shape.size = box[1] * 2.0
			shape.margin = 0.0 # sharp edges, as in press() and blocks()
			_shapes.append(shape)
			PhysicsServer3D.body_add_shape(_body, shape.get_rid(), Transform3D(Basis.IDENTITY, box[0]))
	if PhysicsServer3D.body_get_space(_body) != space:
		PhysicsServer3D.body_set_space(_body, space)
		_body_at = Transform3D()
	if pose != _body_at:
		_body_at = pose
		PhysicsServer3D.body_set_state(_body, PhysicsServer3D.BODY_STATE_TRANSFORM, pose)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _body.is_valid():
		PhysicsServer3D.free_rid(_body)
