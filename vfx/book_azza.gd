extends RefCounted
## Azza: black fire with a white-hot edge, and white frost. A black bit over a pale one a little larger
## reads as black with an edge on dark ground and bright.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["azza_fire", "azza_fire_burst", "azza_drain", "azza_drain_hit", "azza_drain_back", "azza_black", "azza_black_windup",
		"azza_black_burst", "azza_trail", "azza_light_trail", "azza_frost_mist", "azza_ember", "azza_full"]

var on: Node3D


## Out of the staff's head. way: where it goes
func azza_fire(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var big := 0.4 if m.get("own", false) else 1.0
	_black(at, way * 1.5, 0.42 * big, 0.13)
	on.slivers(at, way, 4, 5.0, 0.05 * big, 0.16, Ink.EDGE, 1.0, 0.5, 0.0)


## A ball bursts: a two-metre clap of black, its edge thrown out.
func azza_fire_burst(at: Vector3, m: Dictionary) -> void:
	_black(at, Vector3.ZERO, 1.3, 0.16)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 4.0), 0.2, Ink.EDGE, 1.0)
	on.slivers(at, Vector3.ZERO, 9, 9.0, 0.08, 0.22, Ink.EDGE, 1.0)
	for i in Vfx.some(8):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0)
		_black(at + way * 0.25, way * 4.0, randf_range(0.25, 0.5), randf_range(0.25, 0.4), {drag = 6.0, pull = -1.5})
	on.flash(at, Ink.EDGE, 1.2, 4.0, 0.12)


func azza_drain(at: Vector3, m: Dictionary) -> void:
	var big := 0.4 if m.get("own", false) else 1.0
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.1, 0.2) * big, 0.22, Ink.EDGE, 1.0)
	on.slivers(at, -(m.way as Vector3), 5, 3.0, 0.05 * big, 0.2, Ink.EDGE, 1.0, 0.8, 0.0)


## The orb takes: everything drawn inward.
func azza_drain_hit(at: Vector3, _m: Dictionary) -> void:
	_black(at, Vector3.ZERO, 0.8, 0.22)
	for i in Vfx.some(9):
		var out: Vector3 = on.around(Vector3.ZERO, 1.0) * randf_range(0.7, 1.3)
		on.strip(at + out, at + out * 0.1, Vector2(0.05, 0.01), 0.3, Ink.EDGE, 1.0, {run = 0.18, late = i * 0.012})


func azza_drain_back(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.5, 0.4), 0.25, Ink.EDGE, 1.0)
	for i in Vfx.some(6):
		on.bit(Kit.PLUS, at + on.around(Vector3.ZERO, 1.0) * 0.4, Vector3(0, randf_range(0.8, 1.6), 0), Vector2(0.14, 0.1), 0.5, Ink.EDGE, 1.0, {spin = -1.0})


## The great orb leaves her.
func azza_black(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	_black(at, (m.way as Vector3) * 2.0, 0.8 if own else 1.9, 0.22)
	on.bit(Kit.RING, at + (m.way as Vector3) * 0.5, Vector3.ZERO, Vector2(0.6, 3.0) * (0.5 if own else 1.0), 0.25, Ink.EDGE, 1.0)
	on.jolt(at, 0.5)


## The long wind-up, every few ticks: black drawn into the head of her staff. way: nothing
func azza_black_windup(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var far := 0.5 if own else 1.6
	var size := 0.5 if own else 1.5
	if not own: # the warning, to be seen from across a street: a ring closing on a knot of her fire
		on.bit(Kit.RING, at, Vector3.ZERO, Vector2(2.6, 0.5), 0.22, Ink.EDGE, 1.0)
		_black(at, Vector3.ZERO, 0.75, 0.14)
	for i in Vfx.some(3 if own else 5):
		var out: Vector3 = on.around(Vector3.ZERO, 1.0) * far * randf_range(0.7, 1.4)
		on.strip(at + out, at + out * 0.12, Vector2(0.015, 0.05) * size, 0.3, Ink.EDGE, 1.0, {run = 0.2})
		on.bit(Kit.PUFF, at + out, -out * 2.6, Vector2(0.22, 0.06) * size, 0.32, Ink.BLACK, 0.0)


## The burst of Blackfire, seven metres of it.
func azza_black_burst(at: Vector3, m: Dictionary) -> void:
	var wide: float = m.radius
	for late: float in [0.0, 0.08]:
		on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.0, wide * 2.0) * (1.0 - late * 2.0), 0.35, Ink.EDGE, 1.0, {late = late})
	on.hoop(Vector3(at.x, m.floor, at.z), wide, 0.4, Ink.EDGE, m.side)
	_black(at, Vector3.ZERO, 4.0, 0.28)
	for i in Vfx.some(40):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0)
		_black(at + way * 0.5, way * wide * randf_range(2.0, 3.6), randf_range(0.6, 1.4), randf_range(0.35, 0.6), {drag = 5.0, pull = -1.0})
	on.slivers(at, Vector3.ZERO, 24, wide * 3.0, 0.14, 0.32, Ink.EDGE, 1.0)
	on.flash(at + Vector3(0, 0.6, 0), Ink.EDGE, 3.0, wide * 1.4, 0.25)
	on.jolt(at, 1.0, wide * 2.5)


## Behind a ball on its way.
func azza_trail(at: Vector3, m: Dictionary) -> void:
	var from: Vector3 = m.from
	var wide: float = m.radius * clampf(on.eye().distance_to(at) / 5.0, 0.35, 1.0) # smaller right before an eye, which it would fill
	on.strip(from, at, Vector2(wide * 0.15, wide * 0.7), 0.18, Ink.EDGE, 1.0)
	_black(at.lerp(from, 0.5) + on.around(Vector3.ZERO, 1.0) * wide * 0.5, Vector3(0, 0.7, 0), wide * randf_range(1.0, 1.7), 0.28)
	if wide > 0.4:
		_black(at + on.around(Vector3.ZERO, 1.0) * wide, on.around(Vector3.UP, 0.6) * 1.2, wide * 0.8, 0.45)
	if m.get("cold", false):
		on.bit(Kit.NEEDLE, at, on.around(Vector3.ZERO, 1.0), Vector2(0.08, 0.02), 0.3, Ink.FROST, 1.0, {spin = 4.0})


func azza_light_trail(at: Vector3, m: Dictionary) -> void:
	on.strip(m.from, at, Vector2(0.03, 0.14), 0.35, Ink.EDGE, 1.0)


## Low white breath off the frost.
func azza_frost_mist(at: Vector3, m: Dictionary) -> void:
	var wide: float = m.radius
	for i in Vfx.some(5):
		var a := randf() * TAU
		var spot := at + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * wide
		spot = on.floor_at(spot + Vector3(0, 0.8, 0), 2.6)
		on.bit(Kit.PUFF, spot + Vector3(0, 0.15, 0), Vector3(randf_range(-0.2, 0.2), 0.25, randf_range(-0.2, 0.2)), Vector2(0.15, 0.55), 0.8, Ink.FROST, 0.3, {drag = 1.0})
		on.bit(Kit.STAR, spot + Vector3(0, randf_range(0.05, 0.4), 0), Vector3.ZERO, Vector2(0.12, 0.02), 0.3, Ink.FROST, 1.0)


func azza_ember(at: Vector3, m: Dictionary) -> void:
	var a := randf() * TAU
	var spot := at + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * float(m.radius)
	_black(spot + Vector3(0, 0.3, 0), Vector3(0, randf_range(1.0, 2.0), 0), randf_range(0.2, 0.45), 0.6)


## The core of her staff is full again: one small star, for those who watch her.
func azza_full(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.55, 0.1), 0.18, Ink.EDGE, 1.0)


## A black shape inside a pale one: her fire.
func _black(at: Vector3, way: Vector3, size: float, life: float, more := {}) -> void:
	var seed_ := randf()
	var drawn := more.merged({"seed": seed_})
	on.bit(Kit.PUFF, at, way, Vector2(size * 0.75, size * 1.22), life, Ink.EDGE, 1.0, drawn)
	var towards: Vector3 = (on.eye() - at).normalized() * size * 0.35
	on.bit(Kit.PUFF, at + towards, way, Vector2(size * 0.62, size * 0.98), life, Ink.BLACK, 0.0, drawn)
