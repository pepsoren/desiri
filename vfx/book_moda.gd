extends RefCounted
## Moda: straight and hard. Upright slats of pale lime light, grit off the ground, white steam.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const MOMENTS := ["moda_steam", "moda_wall_up", "moda_wall_hit", "moda_wall_break", "moda_wall_gone", "moda_rally_on"]
const STEAM := Color("dfe6e2")

var on: Node3D


## Off the barrels while they cool. own: his own, kept smaller
func moda_steam(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	for i in Vfx.some(2):
		var off := Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08))
		on.bit(Kit.PUFF, at + off, Vector3(randf_range(-0.2, 0.2), randf_range(0.7, 1.3), randf_range(-0.2, 0.2)),
				Vector2(0.06, 0.24) if own else Vector2(0.12, 0.5), 0.7 if own else 0.8, STEAM, 0.0, {drag = 1.0})


## It slams down: grit along its foot and light running up it. place: its foot
func moda_wall_up(_at: Vector3, m: Dictionary) -> void:
	var place: Transform3D = m.place
	for i in 9:
		var side := i / 4.0 - 1.0
		var foot: Vector3 = place * Wall.point(side)
		on.strip(foot, foot + Vector3(0, Wall.TALL + 0.3, 0), Vector2(0.14, 0.02), 0.3, Ink.MODA, 0.8, {run = 0.12, late = absf(side) * 0.06})
		if i % 2 == 0:
			on.puffs(foot + Vector3(0, 0.1, 0), 2, 0.3, 0.45, 0.45, Ink.DUST, 1.4, 0.3)
	on.jolt(place.origin, 0.5, 8.0)


## way: out from the wall
func moda_wall_hit(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 0.45, Ink.MODA, 0.09)
	on.slivers(at, (m.get("way", Vector3.UP) as Vector3).normalized(), 4, 4.0, 0.06, 0.2, m.get("side", Ink.MODA), 0.6)


## Broken: it falls in pieces.
func moda_wall_break(_at: Vector3, m: Dictionary) -> void:
	var place: Transform3D = m.place
	for i in Vfx.some(28):
		var at: Vector3 = place * Wall.point(randf_range(-1.0, 1.0), randf_range(0.2, Wall.TALL))
		var way: Vector3 = on.around(Vector3.UP, 1.2)
		on.bit(Kit.CRESCENT, at, way * randf_range(0.5, 2.5), Vector2(0.4, 0.14), randf_range(0.3, 0.6), Ink.MODA if i % 4 else m.side, 0.5, {pull = 8.0, spin = 5.0})
	on.flash(place.origin + Vector3(0, 1.2, 0), Ink.MODA, 2.0, 7.0, 0.2)


## Its time is up: it goes out from the top down.
func moda_wall_gone(_at: Vector3, m: Dictionary) -> void:
	var place: Transform3D = m.place
	for i in 9:
		var foot: Vector3 = place * Wall.point(i / 4.0 - 1.0)
		on.strip(foot + Vector3(0, Wall.TALL, 0), foot, Vector2(0.02, 0.1), 0.35, Ink.MODA, 0.4, {run = 0.25})


## The roar reaches someone: a hoop off their feet and light going up.
func moda_rally_on(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 1.8, 0.45, Ink.MODA, m.side)
	if m.get("own", false):
		return # nothing in one's own eyes
	for i in Vfx.some(8):
		var a := i * TAU / 8.0
		var off := Vector3(cos(a), 0, sin(a)) * 0.6
		on.strip(at + off, at + off + Vector3(0, 2.2 + randf() * 0.6, 0), Vector2(0.09, 0.01), 0.45, Ink.MODA, 0.7, {run = 0.2, late = randf() * 0.1})
