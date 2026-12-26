extends RefCounted
## How a hand is turned through a move, drawn through a few points in time like curve.gd: where its knuckles
## point and where the thumb's side of the fist points. From the eyes, or in the figure's axes for others.

var _t := PackedFloat32Array()
var _q: Array[Quaternion] = []


## [[seconds, knuckles, thumb], ...] of hand `i` (0 right, 1 left)
static func through(rig: RefCounted, i: int, keys: Array) -> RefCounted:
	var c: RefCounted = load("res://motion/turns.gd").new()
	for k: Array in keys:
		var q: Quaternion = rig.turned(i, k[1], -(k[2] as Vector3))
		if not c._q.is_empty() and c._q[-1].dot(q) < 0.0:
			q = -q
		c._t.append(k[0])
		c._q.append(q)
	return c


func at(t: float) -> Quaternion:
	var n := _t.size()
	if t <= _t[0]:
		return _q[0]
	if t >= _t[n - 1]:
		return _q[n - 1]
	var i := 0
	while t > _t[i + 1]:
		i += 1
	var a := maxi(0, i - 1)
	var b := mini(n - 1, i + 2)
	var from := _t[i]
	var h := _t[i + 1] - from
	var before := _t[a] - from if a < i else -h
	var after := _t[b] - from if b > i + 1 else h * 2.0
	return _q[i].spherical_cubic_interpolate_in_time(_q[i + 1], _q[a], _q[b], (t - from) / h, h, before, after).normalized()
