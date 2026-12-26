extends RefCounted
## Reva: silver and quick. A turning blade, long thin streaks, and air closing over where they were.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["blade_throw", "blade_whirl", "blade_turn", "blade_catch", "dash", "dash_ghost", "rush", "rush_wisp", "unseen_windup", "vanish", "appear"]

var on: Node3D


## It leaves the hand. way: where it goes
func blade_throw(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var own: bool = m.get("own", false)
	var big := 0.45 if own else 1.0
	on.bit(Kit.CRESCENT, at + way * 0.2, way * 2.0, Vector2(0.3, 0.9) * big, 0.14, Ink.REVA, 0.7)
	on.slivers(at, way, 3, 6.0, 0.05 * big, 0.16, Ink.REVA, 0.8, 0.4)


## The streak it leaves while it flies.
func blade_whirl(at: Vector3, m: Dictionary) -> void:
	on.strip(m.get("from", at), at, Vector2(0.02, 0.09), 0.2, Ink.REVA, 0.55)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.62, 0.3), 0.16, Ink.REVA, 0.4)
	on.bit(Kit.CURL, at, Vector3.ZERO, Vector2(0.45, 0.15), 0.2, m.get("side", Ink.REVA), 0.25, {spin = 6.0})


## It turns round: a hard white knock. way: it came
func blade_turn(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 0.8, Ink.REVA, 0.1, Kit.STAR)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.3, 1.2), 0.18, m.get("side", Ink.REVA), 0.25)
	on.slivers(at, -(m.get("way", Vector3.FORWARD) as Vector3), 4, 5.0, 0.06, 0.2, Ink.REVA, 0.8, 0.9)


## Back in the hand.
func blade_catch(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return # the hand itself says it
	on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(0.3, 0.7), 0.09, Ink.REVA, 0.8)


## Off like a shot: streaks left where they stood. way: they go
func dash(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var own: bool = m.get("own", false)
	var side := way.cross(Vector3.UP).normalized()
	for i in Vfx.some(7):
		var off := side * randf_range(-0.55, 0.55) + Vector3(0, randf_range(-0.6, 0.6), 0)
		if own: # round the edges of their own view, not across the middle
			off = side * (0.9 if i % 2 else -0.9) * randf_range(0.8, 1.3) + Vector3(0, randf_range(-0.5, 0.9), 0)
		var from := at + off - way * randf_range(0.0, 0.5)
		on.strip(from, from + way * randf_range(1.6, 3.4), Vector2(0.015, 0.05), 0.24, Ink.REVA, 0.6, {run = 0.12})
	if not own:
		on.puffs(at - Vector3(0, 0.9, 0), 4, 0.3, 0.6, 0.4, Ink.DUST, 1.2, 0.3)
		on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 1.6), 0.18, m.side, 0.2)


## A pale after-image along the way, to those who watch.
func dash_ghost(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.SMEAR, at, Vector3.ZERO, Vector2(1.1, 0.7), 0.16, Ink.REVA, 0.2)
	on.bit(Kit.PUFF, at - Vector3(0, 0.5, 0), Vector3.ZERO, Vector2(0.3, 0.55), 0.25, m.side, 0.0, {drag = 3.0})


## Rush begins: a kick of air at the heels.
func rush(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		on.hoop(at, 1.5, 0.3, Ink.REVA, m.side)
	for i in Vfx.some(6):
		var way: Vector3 = on.around(Vector3.UP, 0.7)
		on.bit(Kit.CURL, at + Vector3(way.x, 0, way.z) * 0.6, Vector3(0, randf_range(1.5, 3.0), 0), Vector2(0.25, 0.5), 0.35, Ink.REVA, 0.4, {drag = 3.0, spin = 2.0})


## While they run.
func rush_wisp(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.CURL, at + on.around(Vector3.ZERO, 1.0) * 0.25, Vector3(0, 0.6, 0), Vector2(0.28, 0.1), 0.3, Ink.REVA, 0.35, {spin = 3.0})


## The half second before they are gone: light drawn in to them.
func unseen_windup(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var mid := at + Vector3(0, 1.0, 0)
	for i in Vfx.some(10):
		var a := i * TAU / 10.0
		var out := Vector3(cos(a), randf_range(-0.5, 0.9), sin(a)) * randf_range(1.1, 1.7) * (1.6 if own else 1.0)
		on.strip(mid + out, mid + out * (0.6 if own else 0.15), Vector2(0.05, 0.012), 0.45, Ink.REVA, 0.8, {run = 0.25, late = i * 0.012})
	on.hoop(at, 2.2, 0.45, Ink.REVA, m.side)


func vanish(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	on.pop(at, 1.3, Ink.REVA, 0.13, Kit.STAR)
	for i in Vfx.some(9):
		on.bit(Kit.SCRAP, at + on.around(Vector3.ZERO, 1.0) * 0.35, Vector3(0, randf_range(0.6, 1.8), 0) + on.around(Vector3.ZERO, 1.0) * 0.5, Vector2(0.12, 0.09), randf_range(0.3, 0.55), Ink.REVA, 0.5, {drag = 2.0, spin = 3.0})


func appear(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(1.8, 0.5), 0.18, Ink.REVA, 0.6)
	on.pop(at, 1.0, Ink.REVA, 0.1)
