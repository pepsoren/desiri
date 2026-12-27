extends RefCounted
## Sella: bone white and soft pink, everything round, soft and matt. Puffs, drops and rings, never a line,
## never a spark. What hangs about the things themselves is drawn in abilities/sella_view.gd and
## abilities/sella_world.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["sella_toss", "sella_trail", "sella_stick", "sella_ripe", "sella_breath", "sella_swell", "sella_pop", "sella_hit",
		"sella_wither", "sella_break", "sella_harvest", "sella_fill", "sella_full", "sella_mushroom_cast", "sella_mushroom_grow",
		"sella_mushroom_up", "sella_bounce", "sella_mushroom_hit", "sella_mushroom_break", "sella_mushroom_wither", "sella_seed_windup",
		"sella_seed_open", "sella_seed_drift", "sella_rain", "sella_seed_hit", "sella_seed_down", "sella_seed_tear", "sella_seed_land", "sella_spore"]

var on: Node3D


## A soft round puff that swells and goes.
func _puff(at: Vector3, way: Vector3, size: float, life: float, color: Color, more := {}) -> void:
	more.merge({"drag": 3.0})
	on.bit(Kit.PUFF if randf() < 0.5 else Kit.PUFF2, at, way, Vector2(size * 0.45, size), life, color, 0.0, more)


## Small round spores that hang in the air and sink.
func _spores(at: Vector3, n: int, out: float, size: float, life: float, color: Color, pull := 1.2) -> void:
	for i in Vfx.some(n):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0) * out * randf_range(0.4, 1.0)
		on.bit(Kit.DROP, at + way * 0.03, way, Vector2(size, size * 0.7) * randf_range(0.7, 1.3), life * randf_range(0.7, 1.2),
				color if i % 3 else Ink.SELLA_BONE, 0.15, {"drag": 3.5, "pull": pull})


## Leaving her hand. way: where it goes
func sella_toss(at: Vector3, m: Dictionary) -> void:
	var big := 0.45 if m.get("own", false) else 1.0
	_puff(at, m.way * 1.5, 0.3 * big, 0.25, Ink.SELLA_PALE)
	_spores(at, 5, 2.0, 0.05 * big, 0.45, Ink.SELLA)


## Behind a flying pod. from: where it was
func sella_trail(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.DROP, at.lerp(m.from, randf()) + on.around(Vector3.ZERO, 1.0) * 0.08, Vector3(0, 0.25, 0), Vector2(0.07, 0.03), 0.4, Ink.SELLA, 0.15, {"pull": 1.0})
	if randf() < 0.35:
		_puff(at.lerp(m.from, randf()), Vector3.ZERO, 0.2, 0.3, Ink.SELLA_PALE)


## It takes hold on stone or the cart. way: off the surface
func sella_stick(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	for i in Vfx.some(7):
		var side: Vector3 = way.cross(on.around(Vector3.ZERO, 1.0)).normalized()
		_puff(at + way * 0.06, side * 2.2 + way * 0.4, randf_range(0.18, 0.3), 0.35, Ink.SELLA_BONE)
	_spores(at + way * 0.15, 7, 2.2, 0.05, 0.6, Ink.SELLA)


## Grown: a slow ring and a lift of spores, seen across the hall.
func sella_ripe(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.3, 1.5), 0.45, Ink.SELLA, 0.2)
	_spores(at + Vector3(0, 0.1, 0), 10, 1.8, 0.09, 0.9, Ink.SELLA, -0.6)
	if m.get("side", Color.WHITE) != Color.WHITE:
		on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.2, 0.9), 0.35, m.side, 0.2)


## One spore off a ripe one, again and again.
func sella_breath(at: Vector3, _m: Dictionary) -> void:
	var a := randf() * TAU
	on.bit(Kit.DROP, at + Vector3(cos(a), 0, sin(a)) * 0.2, Vector3(cos(a) * 0.15, randf_range(0.45, 0.8), sin(a) * 0.15), Vector2(0.1, 0.04), 0.8,
			Ink.SELLA if randf() < 0.7 else Ink.SELLA_BONE, 0.25)


## It draws breath: everything round it pulled in.
func sella_swell(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(12):
		var out: Vector3 = on.around(Vector3.ZERO, 1.0) * randf_range(0.6, 1.1)
		on.bit(Kit.DROP, at + out, -out * 2.4, Vector2(0.1, 0.07), 0.4, Ink.SELLA if i % 2 else Ink.SELLA_BONE, 0.25)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(2.0, 0.3), 0.4, Ink.SELLA, 0.25)
	on.flash(at, Ink.SELLA, 0.6, 2.5, 0.4)


## It bursts, `wide` metres round. floor: the height under it, side: its crew's colour
func sella_pop(at: Vector3, m: Dictionary) -> void:
	var wide: float = m.wide
	_puff(at, Vector3.ZERO, wide * 0.7, 0.22, Ink.SELLA_PALE)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, wide * 2.0), 0.3, Ink.SELLA, 0.15)
	for i in Vfx.some(int(10 + wide * 5.0)):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0)
		_puff(at + way * 0.2, way * wide * randf_range(1.6, 3.0), randf_range(0.25, 0.5) * wide / 2.0, randf_range(0.35, 0.6),
				Ink.SELLA if i % 2 else Ink.SELLA_BONE, {"pull": -0.4})
	_spores(at, int(14 + wide * 6.0), wide * 3.0, 0.08, 1.1, Ink.SELLA)
	if at.y - float(m.floor) < wide:
		on.hoop(Vector3(at.x, m.floor, at.z), wide, 0.35, Ink.SELLA, m.side)
	on.flash(at, Ink.SELLA_PALE, 0.7, wide + 1.5, 0.14)
	on.jolt(at, 0.3 * wide / 3.0, wide * 2.0)


## It has struck somebody.
func sella_hit(at: Vector3, _m: Dictionary) -> void:
	_puff(at, Vector3.ZERO, 0.7, 0.2, Ink.SELLA_PALE)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.3, 1.1), 0.2, Ink.SELLA, 0.2)
	_spores(at, 8, 3.0, 0.07, 0.5, Ink.SELLA)


## Grown old, or pushed out by a ninth: it sags and drops its dust.
func sella_wither(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(4):
		_puff(at + on.around(Vector3.ZERO, 1.0) * 0.1, Vector3(0, -0.4, 0), 0.3, 0.6, Ink.SELLA_BONE.darkened(0.25))
	_spores(at, 6, 0.6, 0.05, 0.8, Ink.SELLA_PALE.darkened(0.2), 4.0)


## Shot: a dry little burst, plainly not a pop.
func sella_break(at: Vector3, _m: Dictionary) -> void:
	_puff(at, Vector3.ZERO, 0.45, 0.2, Ink.SELLA_BONE)
	for i in Vfx.some(6):
		var way: Vector3 = on.around(Vector3.UP, 1.0)
		on.bit(Kit.CHIP, at, way * randf_range(2.0, 4.0), Vector2(0.09, 0.05), 0.45, Ink.SELLA_BONE, 0.0, {"pull": 12.0, "spin": 6.0})


## Harvest: a breath out from her. own: seen from her eyes
func sella_harvest(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.2, 1.8 if not own else 0.5), 0.35, Ink.SELLA, 0.25)
	_spores(at, 6 if own else 14, 3.0 if not own else 1.0, 0.08 if not own else 0.03, 0.6, Ink.SELLA, -1.0)


## The bag being filled: spores gathering into it.
func sella_fill(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	for i in Vfx.some(5):
		var out: Vector3 = on.around(Vector3.ZERO, 1.0) * (0.2 if own else 0.5)
		on.bit(Kit.DROP, at + out, -out * 1.6, Vector2(0.03, 0.02) if own else Vector2(0.07, 0.05), 0.6, Ink.SELLA, 0.2, {"late": i * 0.1})


func sella_full(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.05, 0.2) if own else Vector2(0.2, 0.7), 0.25, Ink.SELLA_PALE, 0.2)


## Her hand brings it up out of the ground.
func sella_mushroom_cast(at: Vector3, m: Dictionary) -> void:
	_spores(at, 5 if m.get("own", false) else 9, 1.2, 0.04 if m.get("own", false) else 0.07, 0.6, Ink.SELLA, -1.5)


## Coming up out of the floor, every few ticks.
func sella_mushroom_grow(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(3):
		var a := randf() * TAU
		var spot := at + Vector3(cos(a), 0.1, sin(a)) * randf_range(0.5, 0.9)
		_puff(spot, Vector3(cos(a) * 0.6, randf_range(0.4, 1.0), sin(a) * 0.6), randf_range(0.2, 0.35), 0.4, Ink.SELLA_BONE)


## Grown: ready to throw.
func sella_mushroom_up(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 0.95, 0.35, Ink.SELLA, m.side)
	_spores(at + Vector3(0, 0.85, 0), 10, 2.0, 0.07, 0.7, Ink.SELLA, -0.5)


## Someone is thrown off it.
func sella_bounce(at: Vector3, m: Dictionary) -> void:
	on.hoop(at + Vector3(0, 0.05, 0), 1.3, 0.3, Ink.SELLA_PALE, m.side)
	for i in Vfx.some(10):
		var a := i * TAU / 10.0
		_puff(at + Vector3(cos(a) * 0.6, 0.6, sin(a) * 0.6), Vector3(cos(a) * 2.5, 0.6, sin(a) * 2.5), 0.35, 0.35, Ink.SELLA_BONE)
	for i in Vfx.some(9):
		on.bit(Kit.DROP, at + Vector3(0, 0.8, 0) + on.around(Vector3.ZERO, 1.0) * 0.5, Vector3(0, randf_range(4.0, 8.0), 0), Vector2(0.11, 0.05), 0.55,
				Ink.SELLA, 0.2, {"drag": 2.0})


func sella_mushroom_hit(at: Vector3, m: Dictionary) -> void:
	_puff(at, m.way * 1.5, 0.35, 0.25, Ink.SELLA_BONE)
	_spores(at, 3, 2.0, 0.05, 0.4, Ink.SELLA)


## Shot to bits.
func sella_mushroom_break(at: Vector3, m: Dictionary) -> void:
	var middle := at + Vector3(0, 0.5, 0)
	for i in Vfx.some(14):
		var way: Vector3 = on.around(Vector3.UP, 1.2)
		_puff(middle + way * 0.3, way * randf_range(2.0, 4.0), randf_range(0.35, 0.7), 0.5, Ink.SELLA_BONE if i % 3 else Ink.SELLA)
	on.rubble(middle, 8, 0.12, 3.5, Ink.SELLA_BONE, m.get("floor", at.y), 0.6)
	_spores(middle, 16, 4.0, 0.08, 1.0, Ink.SELLA)


## Its time is up: it lets its spores go and sinks.
func sella_mushroom_wither(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(8):
		var a := randf() * TAU
		_puff(at + Vector3(cos(a) * 0.5, randf_range(0.3, 0.8), sin(a) * 0.5), Vector3(0, -0.5, 0), 0.5, 0.8, Ink.SELLA_BONE.darkened(0.2))
	_spores(at + Vector3(0, 0.6, 0), 10, 0.8, 0.06, 1.2, Ink.SELLA_PALE, 2.0)


## The long wind-up, every few ticks: spores drawn up over her head.
func sella_seed_windup(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var far := 1.0 if own else 1.6
	for i in Vfx.some(4):
		var a := randf() * TAU
		var spot := at + Vector3(cos(a) * far, randf_range(-1.0, 0.2) if not own else randf_range(-0.2, 0.6), sin(a) * far)
		on.bit(Kit.DROP, spot, (at + Vector3(0, 0.6, 0) - spot) * 2.0, Vector2(0.11, 0.05) * (0.45 if own else 1.0), 0.45, Ink.SELLA if i % 2 else Ink.SELLA_BONE, 0.2)


## The head opens over her.
func sella_seed_open(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.6, 5.0), 0.45, Ink.SELLA, 0.2)
	for i in Vfx.some(20):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0)
		_puff(at + way * 0.5, way * randf_range(3.0, 6.0), randf_range(0.4, 0.8), 0.55, Ink.SELLA_BONE if i % 2 else Ink.SELLA_PALE)
	_spores(at, 24, 6.0, 0.1, 1.4, Ink.SELLA)
	on.flash(at, Ink.SELLA_PALE, 1.0, 5.0, 0.2)
	if not m.get("own", false):
		on.jolt(at, 0.3)


## Spores falling from it as it floats.
func sella_seed_drift(at: Vector3, m: Dictionary) -> void:
	var a := randf() * TAU
	var far := randf_range(0.5, 1.1)
	on.bit(Kit.DROP, at + Vector3(cos(a) * far, randf_range(-0.3, 0.2), sin(a) * far), Vector3(cos(a) * 0.3, -0.8, sin(a) * 0.3),
			Vector2(0.09, 0.05) * (0.5 if m.get("own", false) else 1.0), 1.1, Ink.SELLA if randf() < 0.6 else Ink.SELLA_BONE, 0.2)


## One rained pod let go.
func sella_rain(at: Vector3, m: Dictionary) -> void:
	_puff(at, m.way * 2.0, 0.3 if m.get("own", false) else 0.45, 0.25, Ink.SELLA_PALE)


## A shot finds her in the air: petals off the head.
func sella_seed_hit(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(6):
		on.bit(Kit.CHIP, at + on.around(Vector3.ZERO, 1.0) * 0.4, on.around(Vector3.ZERO, 1.0) * 2.0, Vector2(0.14, 0.09), 0.8, Ink.SELLA_BONE, 0.0, {"pull": 5.0, "spin": 5.0, "drag": 2.0})


## Letting itself down.
func sella_seed_down(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(8):
		var a := i * TAU / 8.0
		_puff(at + Vector3(cos(a), 0, sin(a)) * 0.8, Vector3(cos(a), 0.8, sin(a)), 0.4, 0.5, Ink.SELLA_BONE)


## Torn apart: it comes to pieces round her.
func sella_seed_tear(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.0, 4.0), 0.3, Ink.SELLA_BONE, 0.2)
	for i in Vfx.some(30):
		var way: Vector3 = on.around(Vector3.ZERO, 1.0)
		on.bit(Kit.CHIP if i % 2 else Kit.SCRAP, at + way * 0.8, way * randf_range(2.0, 5.0), Vector2(0.2, 0.14), randf_range(0.9, 1.5),
				Ink.SELLA_BONE if i % 3 else Ink.SELLA, 0.0, {"pull": 4.0, "spin": 5.0, "drag": 1.5})
	_spores(at, 20, 4.0, 0.1, 1.2, Ink.SELLA)


## Feet on the ground again, soft.
func sella_seed_land(at: Vector3, m: Dictionary) -> void:
	on.hoop(at + Vector3(0, 0.05, 0), 1.4, 0.45, Ink.SELLA_PALE, m.side)
	for i in Vfx.some(9):
		var a := i * TAU / 9.0
		_puff(at + Vector3(cos(a) * 0.4, 0.15, sin(a) * 0.4), Vector3(cos(a) * 2.2, 0.3, sin(a) * 2.2), 0.45, 0.6, Ink.SELLA_BONE)


## The one she reaches for when nothing is happening.
func sella_spore(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.DROP, at, m.way, Vector2(0.025, 0.02) if m.get("own", false) else Vector2(0.06, 0.05), m.get("life", 0.3), Ink.SELLA_PALE, 0.5)
