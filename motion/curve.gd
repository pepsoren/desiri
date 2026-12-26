extends RefCounted
## A move, drawn through a few points in time: smooth, and never past a point unless a point says so.
## A Move is a table of them: which part of the pose (see Mover) -> its curve.

var _t := PackedFloat32Array()
var _p := PackedVector3Array()
var _m := PackedVector3Array()


## [[seconds, x, y, z], ...]
static func through(keys: Array) -> RefCounted:
	var c: RefCounted = load("res://motion/curve.gd").new()
	for k: Array in keys:
		c._t.append(k[0])
		c._p.append(Vector3(k[1], k[2], k[3]))
	var n: int = c._t.size()
	c._m.resize(n)
	for i in range(1, n - 1):
		var a: Vector3 = (c._p[i] - c._p[i - 1]) / maxf(0.001, c._t[i] - c._t[i - 1])
		var b: Vector3 = (c._p[i + 1] - c._p[i]) / maxf(0.001, c._t[i + 1] - c._t[i])
		var m := Vector3.ZERO
		for x in 3:
			if a[x] * b[x] > 0.0:
				m[x] = 2.0 * a[x] * b[x] / (a[x] + b[x])
		c._m[i] = m
	return c


static func table(of: Dictionary) -> Dictionary:
	var out := {}
	for part: Variant in of:
		out[part] = through(of[part])
	return out


## How long the longest of a table lasts.
static func length(of: Dictionary) -> float:
	var most := 0.0
	for part: Variant in of:
		most = maxf(most, of[part]._t[-1])
	return most


func at(t: float) -> Vector3:
	var n := _t.size()
	if t <= _t[0]:
		return _p[0]
	if t >= _t[n - 1]:
		return _p[n - 1]
	var i := 0
	while t > _t[i + 1]:
		i += 1
	var h := _t[i + 1] - _t[i]
	var s := (t - _t[i]) / h
	var s2 := s * s
	var s3 := s2 * s
	return _p[i] * (2.0 * s3 - 3.0 * s2 + 1.0) + _m[i] * ((s3 - 2.0 * s2 + s) * h) + _p[i + 1] * (3.0 * s2 - 2.0 * s3) + _m[i + 1] * ((s3 - s2) * h)
