extends RefCounted
## Everything that swings. The same at any frame rate: Spring is solved exactly for whatever time has passed,
## Links and Rope take as many equal small steps as the frame needs (at most H long).

const H := 1.0 / 100.0
const MOST := 8
const FALL := 12.0


## Something pulled to a goal that may swing past it. `rate` swings a second, `damp` 1 does not overshoot.
class Spring:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var rate := 3.0
	var damp := 0.5

	func _init(swings := 3.0, damping := 0.5) -> void:
		rate = swings
		damp = minf(damping, 0.999)

	func step(goal: Vector3, dt: float) -> Vector3:
		var w := TAU * rate
		var wd := w * sqrt(1.0 - damp * damp)
		var e := exp(-damp * w * dt)
		var c := cos(wd * dt)
		var s := sin(wd * dt) / wd
		var y := x - goal
		x = goal + (y * c + (v + y * (damp * w)) * s) * e
		v = (v * c - (v * (damp * w) + y * (w * w)) * s) * e
		return x

	func stop() -> void:
		x = Vector3.ZERO
		v = Vector3.ZERO


## Bones that hang: bell, coat, hair, cloth, lanterns, sign. Each is a weight on a stick that its bone turns
## with: pulled back to how the pose holds it, down by its weight and back by the air.
class Links:
	var _bone := PackedInt32Array()
	var _tip := PackedVector3Array() # in the model, from the bone's start
	var _long := PackedFloat32Array()
	var _hold := PackedFloat32Array() # pull to the pose, as swings a second
	var _weight := PackedFloat32Array() # share of falling
	var _air := PackedFloat32Array() # how much air stops it, 1/s
	var _rub := PackedFloat32Array() # and its own joint
	var _most := PackedFloat32Array() # cosine of the widest angle off the pose
	var _front := PackedFloat32Array() # how far its tip may come to the front, as a share of its length, 9 = any
	var _was := PackedVector3Array() # tip, in the world
	var _head := PackedVector3Array()
	var _v := PackedVector3Array()
	var knock := 0.0 ## how hard the first one has just hit what stops it, m/s
	var floor_ := -INF ## nothing hangs lower than this
	var push := {} ## bone -> a pull on it this frame, m/s2 in the world

	func add(rig: RefCounted, bone: String, tip: Vector3, hold: float, weight: float, air: float, rub: float, widest: float, front := 9.0) -> void:
		var b: int = rig.id[bone]
		_bone.append(b)
		_tip.append(tip.normalized())
		_long.append(tip.length())
		_hold.append(pow(TAU * hold, 2.0))
		_weight.append(weight)
		_air.append(air)
		_rub.append(rub)
		_most.append(cos(widest))
		_front.append(front)
		_was.append(Vector3.INF)
		_head.append(Vector3.ZERO)
		_v.append(Vector3.ZERO)

	func reset() -> void:
		_was.fill(Vector3.INF)

	func step(rig: RefCounted, world: Transform3D, dt: float) -> void:
		var n := clampi(ceili(dt / H), 1, MOST)
		var h := dt / n
		var turned := world.basis.get_rotation_quaternion()
		var back := turned.inverse()
		var at: PackedVector3Array = rig.at
		knock = 0.0
		for i in _bone.size():
			var b := _bone[i]
			var p: int = rig.up[b]
			var over: Quaternion = rig.bent[p]
			var held: Quaternion = over * rig.turn[b]
			var head: Vector3 = world * (rig.at[p] + over * rig.stem[b])
			var way := turned * (held * _tip[i])
			var far := _long[i]
			if _was[i] == Vector3.INF or _head[i].distance_squared_to(head) > 4.0:
				_was[i] = head + way * far
				_head[i] = head
				_v[i] = Vector3.ZERO
			var x := _was[i]
			var v := _v[i]
			var from := _head[i]
			var going := (head - from) / dt
			var k := _hold[i]
			var pull := Vector3(0, -FALL * _weight[i], 0) + (push.get(b, Vector3.ZERO) as Vector3)
			var slow_air := exp(-_air[i] * h)
			var slow_rub := exp(-_rub[i] * h)
			var ahead := turned * Vector3.FORWARD
			for j in n:
				var root := from.lerp(head, float(j + 1) / n)
				v += ((root + way * far - x) * k + pull) * h
				v *= slow_air
				v = going + (v - going) * slow_rub
				var old := x
				x += v * h
				var d := (x - root).normalized()
				var c := d.dot(way)
				if c < _most[i]: # no wider than this
					var side := (d - way * c).normalized()
					d = way * _most[i] + side * sqrt(1.0 - _most[i] * _most[i])
				if _front[i] < 2.0:
					var f := d.dot(ahead)
					if f > _front[i]: # the back it hangs on
						d = (d - ahead * (f - _front[i])).normalized()
						var into := (v - going).dot(ahead)
						if into > 0.0:
							knock = maxf(knock, into)
							v -= ahead * into * 1.45
							x = root + d * far
							continue
				x = root + d * far
				if x.y < floor_:
					x.y = floor_
				v = (x - old) / h
			_was[i] = x
			_v[i] = v
			_head[i] = head
			var q := Quaternion(way, (x - head).normalized())
			rig.bent[b] = (back * q * turned * held).normalized()
			rig.at[b] = rig.at[p] + over * rig.stem[b]


## A chain with a weight at its end, from a hand to a lump of iron.
class Rope:
	const N := 9
	var at := PackedVector3Array()
	var length := 1.0
	var floor_ := -INF ## the iron and the chain lie on it
	var iron := 0.1 ## half the size of the iron
	var body := Vector3.ZERO ## whom it does not pass through: the foot of an upright round thing
	var body_radius := 0.0
	var body_height := 1.0
	var legs := PackedVector3Array() ## knee, foot, knee, foot: the end of the chain goes round them on the outside
	var out := Vector3.RIGHT ## which way that is
	var thud := 0.0 ## how hard the iron has just met the floor
	var most := 9.0 ## m/s: the iron, loose, never moves faster than this against the hand
	var ride := Vector3(0, 0.5, 0) ## share of the hand's own way the whole chain is simply carried along, or it floats up in every jump
	var rub := 1.0 ## how fast a loose iron comes to rest against the hand, 1/s
	var _v := PackedVector3Array()

	func _init() -> void:
		at.resize(N)
		_v.resize(N)
		at[0] = Vector3.INF

	func reset(hand: Vector3) -> void:
		for i in N:
			at[i] = hand + Vector3(0, -length * i / (N - 1.0), 0)
			_v[i] = Vector3.ZERO

	## `led` 1: the iron is taken along to `to` instead of hanging.
	func step(hand: Vector3, dt: float, to := Vector3.ZERO, led := 0.0) -> void:
		if at[0] == Vector3.INF or at[0].distance_squared_to(hand) > 9.0:
			reset(hand)
		var n := clampi(ceili(dt / H), 1, MOST)
		var h := dt / n
		var by := (hand - at[0]) * ride
		for i in N:
			at[i] += by
		var from := at[0]
		var iron_from := at[N - 1]
		var part := length / (N - 1)
		var air := exp(-1.5 * h)
		var heavy := exp(-0.8 * h)
		thud = 0.0
		for s in n:
			var was := at.duplicate()
			at[0] = from.lerp(hand, float(s + 1) / n)
			for i in range(1, N):
				_v[i] = (_v[i] + Vector3(0, -17.0 * h, 0)) * (air if i < N - 1 else heavy)
				at[i] += _v[i] * h
			if led > 0.0:
				at[N - 1] = at[N - 1].lerp(iron_from.lerp(to, float(s + 1) / n), led)
			for k in 5:
				for i in N - 1:
					var d := at[i + 1] - at[i]
					var l := d.length()
					if l <= part or l < 0.0001:
						continue
					var fix := d * ((l - part) / l)
					var a := 0.0 if i == 0 else 0.5
					var b := 1.0 if i == 0 else 0.5
					if i == N - 2: # the iron is far heavier than the chain
						a = 0.88 if N > 2 else 0.0
						b = 0.12
						if led > 0.5:
							a = 1.0
							b = 0.0
					at[i] += fix * a
					at[i + 1] -= fix * b
			for i in range(1, N):
				var low := floor_ + (iron if i == N - 1 else 0.02)
				var p := at[i]
				if body_radius > 0.0 and p.y < body.y + body_height and led < 0.5:
					var side := Vector3(p.x - body.x, 0, p.z - body.z)
					var l := side.length()
					if l < body_radius and l > 0.001:
						p += side * ((body_radius - l) / l)
				if i >= N - 3 and led < 0.5:
					var by_leg := _round_legs(p, 0.27 if i == N - 1 else 0.13, 5.0 * h)
					p += by_leg
					was[i] += by_leg * 0.7 # it is led round, not struck
				if p.y < low:
					if i == N - 1 and _v[i].y < -0.8:
						thud = maxf(thud, -_v[i].y)
					p.y = low
					p = Vector3(lerpf(p.x, was[i].x, minf(1.0, 5.0 * h)), low, lerpf(p.z, was[i].z, minf(1.0, 5.0 * h))) # it drags
					was[i].y = maxf(was[i].y, low) # the floor stops it, it does not throw it
				at[i] = p
			for i in range(1, N):
				_v[i] = ((at[i] - was[i]) / h).limit_length(40.0)
			if led <= 0.0:
				var along := (hand - from) / dt
				_v[N - 1] = along + (_v[N - 1] - along).limit_length(most) * exp(-rub * h)
		if led > 0.99:
			at[N - 1] = to

	func _round_legs(p: Vector3, room: float, most_: float) -> Vector3:
		var need := 0.0
		for k in range(0, legs.size(), 2):
			var knee := legs[k]
			var foot := legs[k + 1]
			if p.y > knee.y + room:
				continue
			var d := p - knee.lerp(foot, clampf((knee.y - p.y) / maxf(knee.y - foot.y, 0.05), 0.0, 1.0))
			var side := d.dot(out)
			var along := (d - out * side - Vector3(0, d.y, 0)).length() / (room + 0.22) # begins before they touch
			if along < 1.0 and side > -0.45:
				need = maxf(need, room * sqrt(1.0 - along * along) - side)
		return out * minf(need, most_)
