extends RefCounted
## A sheet of sailcloth of n by n points, much too slow to work out while somebody plays: see tools/crate/bake.gd.

const BIN := 0.15

var n: int
var gap: float ## between two points, metres
var at := PackedVector3Array()
var was := PackedVector3Array()
var wind := Vector3.ZERO
var weight := 3.2
var slip := 0.35 ## how much it holds on to what it lies on
var box := Vector3.ZERO ## walls round it: half width and half depth
var pins := {} ## point -> where it is held
var plinth := Vector3.ZERO ## the floor of the crate: half width, height, half depth
var _bins := {}


func _init(size: float, points: int) -> void:
	n = points
	gap = size / (n - 1)
	at.resize(n * n)


## Spheres it cannot go through: Vector4(x, y, z, radius).
func collide(balls: Array[Vector4]) -> void:
	_bins.clear()
	for b in balls:
		for k in range(floori((b.y - b.w) / BIN), floori((b.y + b.w) / BIN) + 1):
			var those: PackedVector4Array = _bins.get(k, PackedVector4Array())
			those.append(b)
			_bins[k] = those


## Over the middle at this height, what sticks out of the box folded down.
func lay(y: float) -> void:
	for j in n:
		for i in n:
			var x := (i - (n - 1) / 2.0) * gap
			var z := (j - (n - 1) / 2.0) * gap
			var over := Vector2(maxf(0.0, absf(x) - box.x), maxf(0.0, absf(z) - box.z))
			x = clampf(x, -box.x, box.x) * (1.0 - 0.04 * minf(1.0, over.y * 3.0))
			z = clampf(z, -box.z, box.z) * (1.0 - 0.04 * minf(1.0, over.x * 3.0))
			at[j * n + i] = Vector3(x + randf_range(-0.004, 0.004), y - over.length() + randf_range(-0.002, 0.002), z + randf_range(-0.004, 0.004))
	was = at.duplicate()


func step(dt: float) -> void:
	var push := (wind - Vector3(0, weight, 0)) * dt * dt
	var most := Vector3.ONE * 0.12
	for i in at.size():
		var p := at[i]
		at[i] = p + ((p - was[i]) * 0.988).clamp(-most, most) + push
		was[i] = p
	for round in 7:
		for y in n:
			for x in n:
				var i := y * n + x
				if x < n - 1:
					_link(i, i + 1, gap)
				if y < n - 1:
					_link(i, i + n, gap)
				if round == 6:
					if x < n - 2:
						_stiff(i, i + 2, gap * 2.0, 0.12)
					if y < n - 2:
						_stiff(i, i + 2 * n, gap * 2.0, 0.12)
				if round & 1 and x < n - 1 and y < n - 1:
					_stiff(i, i + n + 1, gap * 1.414, 0.5)
					_stiff(i + 1, i + n, gap * 1.414, 0.5)
		if round & 1:
			_touch()
		for i: int in pins:
			at[i] = pins[i]
	_touch()


func _link(a: int, b: int, rest: float) -> void:
	var d := at[b] - at[a]
	var l := maxf(d.length(), 1e-6)
	d *= (l - rest) / l * 0.5
	at[a] += d
	at[b] -= d


func _stiff(a: int, b: int, rest: float, much: float) -> void:
	var d := at[b] - at[a]
	var l := maxf(d.length(), 1e-6)
	if l > rest:
		return
	d *= (l - rest) / l * 0.5 * much
	at[a] += d
	at[b] -= d


func _touch() -> void:
	for i in at.size():
		var p := at[i]
		var w := was[i]
		for b: Vector4 in _bins.get(floori(p.y / BIN), PackedVector4Array()):
			var d := p - Vector3(b.x, b.y, b.z)
			var l2 := d.length_squared()
			if l2 < b.w * b.w:
				var l := maxf(sqrt(l2), 1e-5)
				p += d * ((b.w - l) / l)
				w += (p - w) * slip
		if box:
			p.x = clampf(p.x, -box.x, box.x)
			p.z = clampf(p.z, -box.z, box.z)
		var floor_at := plinth.y + 0.012 if absf(p.x) < plinth.x and absf(p.z) < plinth.z else 0.014
		if p.y < floor_at:
			p.y = floor_at
			w.x += (p.x - w.x) * 0.7
			w.z += (p.z - w.z) * 0.7
		at[i] = p
		was[i] = w
