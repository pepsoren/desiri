extends RefCounted
## Ines: thin, straight, sharp. Needles, long strokes and four-pointed stars in pink-white.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["shot", "shot_hang", "recall", "recall_loose", "bolt_home", "reel", "reel_go", "finale", "finale_beat", "finale_loose"]
const CLEAR := 5.0 ## no part of anyone else's shot is drawn nearer your eye than this

var on: Node3D


## A shot from a gun: the flash at the barrel (`at`) and its line to `to`. own: from one's own eyes
func shot(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var way := (to - at).normalized()
	var side: Color = m.side
	var own: bool = m.get("own", false)
	var color: Color = m.get("color", Ink.INES)
	if own:
		on.bit(Kit.BURST, at + way * 0.10, Vector3.ZERO, Vector2(0.14, 0.34), 0.065, color, 1.0)
		on.bit(Kit.NEEDLE, at + way * 0.25, way * 5.0, Vector2(0.09, 0.03), 0.07, color, 1.0, {lie = Kit.ALONG, long = 5.0})
		for i in 2:
			on.bit(Kit.PUFF + i, at + way * 0.05, way * 1.4 + Vector3(0.15 - 0.3 * i, 0.35, 0), Vector2(0.05, 0.16), 0.34, Color("9c8f9e"), 0.0, {drag = 5.0, spin = 0.8})
		_line(at, to, way, side, color, 0.02, 0.075)
		return
	on.bit(Kit.STAR, at + way * 0.10, Vector3.ZERO, Vector2(0.5, 0.95), 0.08, color, 1.0, {seed = 0.0})
	on.bit(Kit.NEEDLE, at + way * 0.5, way * 4.0, Vector2(0.24, 0.06), 0.09, color, 1.0, {lie = Kit.ALONG, long = 5.0})
	on.bit(Kit.PUFF, at + way * 0.2, way * 1.6 + Vector3(0, 0.4, 0), Vector2(0.10, 0.34), 0.4, Color("9c8f9e"), 0.0, {drag = 4.0})
	# one passing close to your face would fill the screen: that stretch is cut out
	var along := to - at
	var off: Vector3 = at - on.eye()
	var a := along.length_squared()
	var b := off.dot(along)
	var inside := b * b - a * (off.length_squared() - CLEAR * CLEAR)
	if a < 0.01 or inside <= 0.0:
		_line(at, to, way, side, color, 0.06, 0.075)
		return
	var enter := (-b - sqrt(inside)) / a
	var leave := (-b + sqrt(inside)) / a
	if enter > 0.0:
		_line(at, at + along * minf(enter, 1.0), way, side, color, 0.06, 0.06)
	if leave < 1.0:
		_line(at + along * maxf(leave, 0.0), to, way, side, color, 0.06, 0.075)


## A hot core for an instant, then a torn stroke in the crew's colour that comes apart.
func _line(a: Vector3, b: Vector3, way: Vector3, side: Color, color: Color, from: float, to: float) -> void:
	if a.distance_to(b) < 0.3:
		return
	on.strip(a, b, Vector2(from * 2.0, to * 2.0), 0.22, side, 0.25, {wave = 0.02})
	on.strip(a, b, Vector2(from, to), 0.085, color, 1.0, {style = Kit.SOLID, late = 0.0})
	for i in Vfx.some(mini(5, int(a.distance_to(b) / 5.0))): # flecks left along it
		var at := a.lerp(b, randf_range(0.15, 0.95))
		on.bit(Kit.SHARD, at, way * 2.0 + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.6), randf_range(-0.4, 0.4)), Vector2(0.09, 0.03), randf_range(0.2, 0.4), color, 0.6, {drag = 3.0, spin = 2.0})


## A miss stops in the air: everything runs together into one point.
func shot_hang(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.5, 0.4), 0.2, m.side, 0.3)
	on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.7, 1.5), 0.13, Ink.INES, 1.0, {seed = 0.0})
	on.slivers(at, Vector3.ZERO, 5, 3.0, 0.06, 0.25, Ink.INES, 0.8)


## She calls them back. (The lines are drawn by heroes/ines_effects.gd as long as they last.)
func recall(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(2.2, 0.5), 0.4, Ink.INES, 0.4)
	on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.4, 1.4), 0.25, Ink.INES, 1.0, {seed = 0.0})


## One of them lets go of the air.
func recall_loose(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.UP)
	on.pop(at, 0.9, Ink.INES, 0.10)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.4, 1.3), 0.22, m.side, 0.2)
	on.slivers(at, -way, 4, 4.0, 0.06, 0.2, Ink.INES, 0.8)


## Where a returning shot ends: at her, or at what stopped it.
func bolt_home(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.UP)
	on.pop(at, 0.4 if m.get("own", false) else 0.75, Ink.INES, 0.10)
	on.slivers(at, way, 4, 5.0, 0.06, 0.2, Ink.INES, 0.8, 0.8)


func reel(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.4, 1.3), 0.22, Ink.INES, 1.0, {seed = 0.0})


## She is off along the line.
func reel_go(at: Vector3, m: Dictionary) -> void:
	on.hoop(on.floor_at(at), 1.8, 0.35, Ink.INES, m.side)
	on.puffs(on.floor_at(at), 6, 0.3, 0.6, 0.5, Ink.DUST, 2.4, 0.3)
	if not m.get("own", false):
		on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(0.8, 1.8), 0.12, Ink.INES, 1.0)


func finale(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 2.6, 0.5, Ink.INES, m.side)
	if not m.get("own", false):
		on.bit(Kit.STAR, at + Vector3(0, 1.2, 0), Vector3.ZERO, Vector2(1.2, 3.4), 0.3, Ink.INES, 1.0, {seed = 0.0})
		on.flash(at + Vector3(0, 1.2, 0), Ink.INES, 3.0, 6.0, 0.35)


## Every third of a second while she calls: a ring closes in on her, tighter each time.
func finale_beat(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	on.mark(Kit.SOUND, at, 3.0, 0.32, {tint = Ink.INES, crew = m.side}, func(p: Kit.Piece, a: float) -> void:
		p.put("fill", 1.0 - a * 0.8))
	if not m.get("own", false):
		on.slivers(at + Vector3(0, 0.4, 0), Vector3.UP, 4 + int(5 * f), 5.0, 0.08, 0.35, Ink.INES, 0.8, 0.5, -2.0)


## All of them at once.
func finale_loose(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 5.0, 0.4, Ink.INES, m.side)
	on.blast("wall", at, Vector2(0.6, 1.6), Vector2(3.0, 0.3), 0.32, {tint = Ink.INES, lip = Color(m.side, 0.10), full = 0.6, tile = Vector2(5, 1), heat = 0.8})
	if not m.get("own", false):
		on.bit(Kit.BURST, at + Vector3(0, 1.2, 0), Vector3.ZERO, Vector2(1.4, 3.2), 0.15, Ink.INES, 1.0)
	on.flash(at + Vector3(0, 1.2, 0), Ink.INES, 4.0, 8.0, 0.25)
