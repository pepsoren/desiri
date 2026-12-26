extends RefCounted
## Merjensy: soft round flame. Licks, drops and embers that rise; pale in the heart, green at the edge.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["beam_touch", "lamp_throw", "lamp_on", "lamp_break", "lamp_away", "lamp_fed", "overload_start", "overload_warn", "overload_burst", "every_light_rise", "every_light", "lamp_grows"]

var on: Node3D


## Sparks where the beam ends, said every 1/16 s while it burns. way: back along it, feeding: into her own lamp
func beam_touch(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.UP)
	if m.get("feeding", false):
		on.bit(Kit.DROP, at + on.around(Vector3.UP, 1.0) * 0.2, Vector3(randf_range(-0.7, 0.7), randf_range(1.2, 2.4), randf_range(-0.7, 0.7)), Vector2(0.16, 0.05), 0.5, Ink.MERJENSY, 0.8, {lie = Kit.ALONG, long = 1.5})
		return
	on.slivers(at, way + Vector3(0, 0.5, 0), 2, 5.0, 0.06, 0.26, Ink.MERJENSY, 0.8, 0.9)
	on.bit(Kit.PUFF, at + way * 0.1, way * 0.8 + Vector3(0, 1.0, 0), Vector2(0.10, 0.32), 0.45, Color("5d6e62"), 0.0, {drag = 2.0})


func lamp_throw(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		on.bit(Kit.RING, at + Vector3(0, 1.2, 0), Vector3.ZERO, Vector2(0.3, 1.0), 0.2, Ink.MERJENSY, 0.4)


## It stands and takes light: a slam, a ring that runs to the edge of its light, a tongue of flame.
func lamp_on(at: Vector3, m: Dictionary) -> void:
	var far: float = m.get("size", 6.0)
	on.hoop(at, far, 0.45, Ink.MERJENSY, m.side)
	on.puffs(at, 7, 0.25, 0.55, 0.5, Ink.DUST, 2.4, 0.2)
	on.bit(Kit.BURST, at + Vector3(0, 0.5, 0), Vector3.ZERO, Vector2(0.7, 1.9), 0.13, Ink.MERJENSY, 1.0)
	on.blast("wall", at, Vector2(0.25, 0.4), Vector2(0.55, 1.5), 0.36, {tint = Ink.MERJENSY, full = 0.66, tile = Vector2(2, 1), heat = 0.9})
	_licks(at + Vector3(0, 0.4, 0), 9, 0.3, 2.6, 0.24)
	on.flash(at + Vector3(0, 0.8, 0), Ink.MERJENSY_PALE, 3.0, far, 0.35)


func _licks(at: Vector3, n: int, wide: float, up: float, size: float, color := Ink.MERJENSY) -> void:
	for i in Vfx.some(n):
		var a := randf() * TAU
		var r := sqrt(randf()) * wide
		on.bit(Kit.DROP, at + Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a) * r * 1.5, up * randf_range(0.5, 1.2), sin(a) * r * 1.5), Vector2(size, size * 0.3), randf_range(0.3, 0.6), color, 0.85, {lie = Kit.ALONG, long = 1.7, pull = -2.0, drag = 1.0})


## Broken: glass, the frame, and the flame let out.
func lamp_break(at: Vector3, m: Dictionary) -> void:
	on.pop(at + Vector3(0, 0.45, 0), 1.5, Ink.MERJENSY, 0.12)
	for i in Vfx.some(12):
		var v: Vector3 = on.around(Vector3(0, 0.7, 0), 0.9) * randf_range(2.0, 4.8)
		on.chunk(at + Vector3(0, 0.45, 0), v, randf_range(0.05, 0.12), randf_range(0.8, 1.4), Ink.MERJENSY if i % 2 else Ink.IRON, at.y, {thin = 0.25, glow = 0.9 if i % 2 else 0.0})
	_licks(at + Vector3(0, 0.3, 0), 6, 0.2, 2.2, 0.26)
	on.puffs(at + Vector3(0, 0.3, 0), 5, 0.2, 0.7, 0.9, Color("4c5650"), 0.7, 1.4)
	on.mark(Kit.SPLASH, at, 0.9, 2.4, {tint = Ink.MERJENSY})
	on.hoop(at, 1.8, 0.3, m.side)


## Taken up again by her: it goes out quietly.
func lamp_away(at: Vector3, _m: Dictionary) -> void:
	_licks(at + Vector3(0, 0.4, 0), 4, 0.15, 1.6, 0.16)


func lamp_fed(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, m.get("size", 6.0), 0.5, Ink.MERJENSY, m.side)


func overload_start(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		on.bit(Kit.STAR, at + Vector3(0, 1.6, 0), Vector3.ZERO, Vector2(0.4, 1.5), 0.25, Ink.MERJENSY, 1.0, {seed = 0.0})


## Each flare of a lamp that is about to burst. share: of the wait
func overload_warn(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	on.bit(Kit.BURST, at + Vector3(0, 0.55, 0), Vector3.ZERO, Vector2(0.7 + 0.5 * f, 1.2 + 1.0 * f), 0.10, Ink.MERJENSY, 1.0)
	_licks(at + Vector3(0, 0.4, 0), 4 + int(5 * f), 0.25, 3.0 + 2.0 * f, 0.22 + 0.12 * f)
	on.slivers(at + Vector3(0, 0.6, 0), Vector3.UP, 3 + int(4 * f), 6.0, 0.07, 0.3, Ink.MERJENSY, 0.9, 0.8)


## The burst: a white instant, a bowl of flame out to its reach, licks and glass thrown, smoke, scorched ground.
func overload_burst(at: Vector3, m: Dictionary) -> void:
	var r: float = m.get("reach", 4.0)
	on.bit(Kit.BURST, at + Vector3(0, 0.7, 0), Vector3.ZERO, Vector2(2.6, 5.6), 0.13, Ink.MERJENSY, 1.0)
	on.bit(Kit.STAR, at + Vector3(0, 0.7, 0), Vector3.ZERO, Vector2(3.0, 7.0), 0.17, Ink.MERJENSY, 1.0, {seed = 0.0})
	on.blast("bowl", at, Vector2(0.8, 1.6), Vector2(r * 0.72, 1.9), 0.38, {tint = Ink.MERJENSY, lip = Color(m.side, 0.08), full = 0.74, tile = Vector2(6, 1), heat = 0.95})
	on.blast("wall", at, Vector2(0.5, 1.0), Vector2(1.6, 3.2), 0.42, {tint = Ink.MERJENSY, full = 0.62, tile = Vector2(3, 1), heat = 1.0}, 0.03)
	on.hoop(at, r, 0.32, Ink.MERJENSY, m.side)
	for i in Vfx.some(20):
		var a := i * TAU / 20.0 + randf() * 0.25
		var way := Vector3(cos(a), 0, sin(a))
		on.bit(Kit.DROP, at + way * 0.5 + Vector3(0, 0.3, 0), way * randf_range(5.0, 11.0) + Vector3(0, randf_range(1.0, 5.0), 0), Vector2(0.5, 0.12), randf_range(0.3, 0.6), Ink.MERJENSY, 0.9, {lie = Kit.ALONG, long = 2.0, drag = 3.0, pull = 5.0})
	on.puffs(at, 12, 1.4, 1.5, 1.0, Color("46524b"), 4.2, 1.3)
	for i in Vfx.some(10):
		on.chunk(at + Vector3(0, 0.4, 0), on.around(Vector3(0, 0.6, 0), 1.0) * randf_range(4.0, 8.0), randf_range(0.06, 0.14), 1.2, Ink.MERJENSY if i % 2 else Ink.IRON, at.y, {thin = 0.3, glow = 0.9 if i % 2 else 0.0})
	on.mark(Kit.SPLASH, at, r * 0.72, 3.5, {tint = Ink.MERJENSY})
	on.flash(at + Vector3(0, 0.8, 0), Ink.MERJENSY_PALE, 7.0, r * 2.4, 0.3)


## Every light: she fills with it. share: of the wind-up
func every_light_rise(at: Vector3, m: Dictionary) -> void:
	on.mark(Kit.SOUND, at, 2.6, 0.35, {tint = Ink.MERJENSY, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", 1.0 - f * 0.8))
	if not m.get("own", false):
		_licks(at + Vector3(0, 0.2, 0), 8, 0.7, 4.0, 0.22)


func every_light(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 9.0, 0.7, Ink.MERJENSY, m.side)
	on.blast("wall", at, Vector2(0.7, 2.0), Vector2(4.0, 0.4), 0.5, {tint = Ink.MERJENSY, lip = Color(m.side, 0.08), full = 0.6, tile = Vector2(5, 1), heat = 0.9})
	if not m.get("own", false):
		on.bit(Kit.STAR, at + Vector3(0, 1.6, 0), Vector3.ZERO, Vector2(1.6, 5.0), 0.24, Ink.MERJENSY, 1.0, {seed = 0.0})
		_licks(at + Vector3(0, 0.6, 0), 14, 0.9, 5.0, 0.34)
	on.flash(at + Vector3(0, 1.6, 0), Ink.MERJENSY_PALE, 5.0, 12.0, 0.4)


## One of her lamps flares up to its great size: a pillar and a ring out to the new edge.
func lamp_grows(at: Vector3, m: Dictionary) -> void:
	on.sheet("shaft", Transform3D(Basis.from_scale(Vector3(0.7, 8.0, 0.7)), at), 0.7, {tint = Ink.MERJENSY, full = 0.66, tile = Vector2(1, 0.5), heat = 0.9})
	on.hoop(at, m.get("size", 9.0), 0.6, Ink.MERJENSY, m.side)
	_licks(at + Vector3(0, 0.4, 0), 10, 0.4, 4.5, 0.34)
	on.flash(at + Vector3(0, 1.0, 0), Ink.MERJENSY_PALE, 4.0, 10.0, 0.45)
