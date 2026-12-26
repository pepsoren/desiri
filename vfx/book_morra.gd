extends RefCounted
## Morra: air and old electricity. Short pale-blue sparks with bent arcs, long soft curls of wind, scraps of cloth.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["bolt_fire", "bolt_hit", "kite_open", "kite_hit", "kite_down", "kite_folds", "stake", "peg_break", "ride", "ride_go", "cloth_wind", "cloth", "cloth_over"]

var on: Node3D


## A charge leaves the rails. at: the muzzle, charge: 0..1 how much the kite has gathered
func bolt_fire(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var own: bool = m.get("own", false)
	var big := (0.36 if own else 1.0) * (1.0 + 0.4 * float(m.get("charge", 0.0)))
	on.bit(Kit.BURST, at + way * 0.10, Vector3.ZERO, Vector2(0.5, 1.0) * big, 0.075, Ink.MORRA, 1.0)
	on.bit(Kit.RING, at + way * 0.18, way * 1.0, Vector2(0.25, 1.15) * big, 0.16, Ink.MORRA, 0.7)
	for i in Vfx.some(4): # arcs that jump off the rails
		var to: Vector3 = at + on.around(way, 1.1) * randf_range(0.3, 0.7) * (0.45 if own else 1.0)
		on.strip(at, to, Vector2(0.05, 0.01) * (0.4 if own else 1.0), 0.12, Ink.MORRA, 1.0, {wave = 0.06 if own else 0.12, late = i * 0.012})
	on.bit(Kit.PUFF, at + way * 0.1, way * 1.2 + Vector3(0, 0.5, 0), Vector2(0.1, 0.35) * big, 0.35, Color("8fa3ad"), 0.0, {drag = 4.0})


## It lands: a round flash, bent arcs crawling out, a ring. way: it flew
func bolt_hit(at: Vector3, m: Dictionary) -> void:
	var back: Vector3 = -(m.get("way", Vector3.DOWN) as Vector3)
	var big := 1.0 + 0.35 * float(m.get("charge", 0.0))
	on.pop(at, 1.25 * big, Ink.MORRA, 0.12)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.4, 1.7 * big), 0.22, m.get("side", Ink.MORRA), 0.25)
	for i in Vfx.some(6):
		var way: Vector3 = on.around(back, 1.2)
		var mid := at + way * randf_range(0.3, 0.5) * big
		on.strip(at, mid, Vector2(0.09, 0.06), 0.16, Ink.MORRA, 1.0, {wave = 0.10})
		on.strip(mid, mid + on.around(way, 0.9) * randf_range(0.3, 0.6) * big, Vector2(0.06, 0.01), 0.2, Ink.MORRA, 1.0, {wave = 0.10, late = 0.02})
	on.slivers(at, back, 5, 6.0, 0.06, 0.24, Ink.MORRA, 0.9, 0.9)


func kite_open(at: Vector3, m: Dictionary) -> void:
	for i in Vfx.some(7):
		var a := i * TAU / 7.0
		var out := Vector3(cos(a), 0.2, sin(a))
		on.bit(Kit.CURL, at + out * 0.5, out * 3.5, Vector2(0.5, 0.9), 0.4, Ink.CLOTH, 0.3, {drag = 5.0, spin = 1.5})
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.8, 3.0), 0.28, m.side, 0.2, {lie = Kit.FLAT})


func kite_hit(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 1.1, Ink.BONE, 0.10)
	_scraps(at, 4, 0.6, m.side)


func _scraps(at: Vector3, n: int, wide: float, side: Color) -> void:
	for i in Vfx.some(n):
		on.bit(Kit.SCRAP, at + on.around(Vector3.ZERO, 1.0) * wide, on.around(Vector3(0, 0.4, 0), 1.0) * randf_range(1.0, 3.0), Vector2(0.34, 0.24), randf_range(0.9, 1.7), Ink.CLOTH if i % 3 else side, 0.0, {pull = 1.6, drag = 2.0, spin = 2.4})


## Shot down: it bursts into scraps and drops.
func kite_down(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 2.6, Ink.BONE, 0.13)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.8, 3.6), 0.3, m.side, 0.2)
	_scraps(at, 18, 1.0, m.side)
	on.slivers(at, Vector3.ZERO, 8, 7.0, 0.10, 0.35, Ink.MORRA, 0.8)
	on.puffs(at, 6, 0.6, 1.0, 0.7, Color("8d8b86"), 1.6, 0.3)


func kite_folds(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(4):
		on.bit(Kit.CURL, at + on.around(Vector3.ZERO, 1.0) * 0.9, Vector3(0, -1.0, 0), Vector2(0.6, 0.3), 0.35, Ink.CLOTH, 0.2, {spin = 2.0})


## The peg goes in: a knock, cracks, chips; sparks run up the line. top: where the kite is
func stake(at: Vector3, m: Dictionary) -> void:
	on.mark(Kit.CRACKS, at, 1.1, 4.0, {tint = Ink.MORRA, fill = 1.0}, func(p: Kit.Piece, f: float) -> void:
		p.put("age", clampf((f - 0.7) / 0.3, 0.0, 1.0)))
	on.pop(at + Vector3(0, 0.25, 0), 1.2, Ink.BONE, 0.11)
	on.rubble(at, 9, 0.13, 4.2, Ink.STONE, at.y, 0.6)
	on.puffs(at, 7, 0.25, 0.8, 0.6, Ink.DUST, 2.4, 0.3)
	on.hoop(at, 2.0, 0.35, Ink.MORRA, m.side)
	if m.has("top"):
		on.strip(at + Vector3(0, 0.7, 0), m.top, Vector2(0.10, 0.10), 0.35, Ink.MORRA, 1.0, {run = 0.18, wave = 0.10})
	on.jolt(at, 0.3, 6.0)


func peg_break(at: Vector3, m: Dictionary) -> void:
	on.pop(at + Vector3(0, 0.4, 0), 1.2, Ink.BONE, 0.11)
	on.rubble(at, 6, 0.10, 4.0, Ink.IRON, at.y, 0.7)
	on.puffs(at, 5, 0.2, 0.7, 0.5, Ink.DUST, 1.8, 0.4)
	on.hoop(at, 1.6, 0.3, m.side)


func ride(at: Vector3, m: Dictionary) -> void:
	on.mark(Kit.SOUND, at, 2.0, 0.4, {tint = Ink.MORRA, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", 1.0 - f * 0.8))
	for i in Vfx.some(6):
		var a := i * TAU / 6.0
		on.bit(Kit.CURL, at + Vector3(cos(a), 0.15, sin(a)) * 0.9, Vector3(-sin(a) * 2.0, 1.6, cos(a) * 2.0), Vector2(0.3, 0.6), 0.5, Ink.CLOTH, 0.2, {spin = 1.4, drag = 1.0})


## The floor lets go of her.
func ride_go(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 2.8, 0.4, Ink.CLOTH, m.side)
	on.puffs(at, 10, 0.4, 1.2, 0.7, Ink.DUST, 3.4, 0.3)
	on.blast("wall", at, Vector2(0.5, 1.8), Vector2(1.2, 2.8), 0.32, {tint = Ink.MORRA, full = 0.5, tile = Vector2(3, 0.6), heat = 0.6})


## Each haul on the line while Full cloth comes. share: of the wait
func cloth_wind(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	var top: Vector3 = m.get("top", at + Vector3(0, 4, 0))
	for i in Vfx.some(5): # the air runs in under it
		var a := randf() * TAU
		var from := top + Vector3(cos(a), -0.3, sin(a)) * (3.2 + 2.0 * f)
		on.strip(from, from.lerp(top, 0.75), Vector2(0.03, 0.16), 0.36, Ink.CLOTH if i % 2 else Ink.MORRA, 0.4, {run = 0.2, wave = 0.12})
	on.bit(Kit.RING, top, Vector3.ZERO, Vector2(4.5, 1.4), 0.34, m.side, 0.2, {lie = Kit.FLAT})


## It opens to its whole size: a clap of air down to the floor and out to the edge of its circle.
func cloth(at: Vector3, m: Dictionary) -> void:
	var r: float = m.get("size", 8.0)
	var top: Vector3 = m.get("top", at + Vector3(0, 4, 0))
	on.bit(Kit.BURST, top, Vector3.ZERO, Vector2(2.5, 5.5), 0.14, Ink.MORRA, 1.0)
	on.bit(Kit.RING, top, Vector3.ZERO, Vector2(2.0, 7.0), 0.34, m.side, 0.3, {lie = Kit.FLAT})
	var high := maxf(1.0, top.y - at.y)
	on.sheet("shaft", Transform3D(Basis.from_scale(Vector3(2.6, high, 2.6)), at), 0.45, {tint = Ink.CLOTH, full = 0.52, tile = Vector2(5, 0.6), heat = 0.5, thin = 1.0}, func(p: Kit.Piece, f: float) -> void:
		var s := lerpf(1.4, 4.2, 1.0 - (1.0 - f) ** 2)
		p.at(Transform3D(Basis.from_scale(Vector3(s, high, s)), at)))
	on.blast("wall", at, Vector2(1.5, 1.6), Vector2(r, 0.5), 0.5, {tint = Ink.MORRA, lip = Color(m.side, 0.08), full = 0.52, tile = Vector2(8, 1), heat = 0.6, thin = 1.0}, 0.06)
	on.hoop(at, r, 0.5, Ink.MORRA, m.side, 0.06)
	for i in Vfx.some(16):
		var a := i * TAU / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		on.bit(Kit.CURL if i % 2 else Kit.PUFF, at + out * 1.5 + Vector3(0, 0.3, 0), out * randf_range(7.0, 12.0) + Vector3(0, 0.6, 0), Vector2(0.5, 1.2), randf_range(0.5, 0.8), Ink.CLOTH if i % 2 else Ink.DUST, 0.3 if i % 2 else 0.0, {drag = 2.6, spin = 1.0, late = 0.05})
	on.flash(top, Ink.MORRA_PALE, 5.0, 14.0, 0.35)
	on.jolt(at, 0.6, r * 1.5)


func cloth_over(at: Vector3, m: Dictionary) -> void:
	kite_folds(at, m)
