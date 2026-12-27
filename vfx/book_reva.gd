extends RefCounted
## Reva: silver and quick. A turning blade, long thin streaks, and air closing over where they were.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const VEIN := Color("a64dff") # what runs under his skin
const MOMENTS := ["blade_throw", "blade_whirl", "blade_turn", "blade_catch", "dash", "dash_ghost", "dash_air", "dash_bump", "rush", "rush_wisp", "rush_air", "unseen_windup", "vanish", "appear"]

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
	if own:
		on.bit(Kit.RING, at + Vector3(0, 0.5, 0) + way * 3.2, -way * 6.0, Vector2(0.9, 3.4), 0.2, Ink.REVA, 0.35)
	else:
		on.puffs(at - Vector3(0, 0.9, 0), 7, 0.35, 0.7, 0.45, Ink.DUST, 1.6, 0.4)
		on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 1.6), 0.18, m.side, 0.2)


## The air torn open behind him, to those who watch: one ribbon at the shoulders, a thinner one at the knees in his
## crew's colour. from: where the last piece ended
func dash_ghost(at: Vector3, m: Dictionary) -> void:
	var from: Vector3 = m.get("from", at)
	if from.distance_to(at) > 4.0:
		return
	from -= (at - from) * 0.9 # each piece runs thin at its ends: laid half over each other they are one
	on.strip(from + Vector3(0, 0.25, 0), at + Vector3(0, 0.25, 0), Vector2(0.16, 0.24), 0.26, Ink.REVA, 0.55)
	on.strip(from + Vector3(0, -0.05, 0), at + Vector3(0, -0.05, 0), Vector2(0.05, 0.08), 0.34, VEIN, 0.6)
	on.strip(from + Vector3(0, -0.6, 0), at + Vector3(0, -0.6, 0), Vector2(0.05, 0.08), 0.22, m.side, 0.3)


## Their own, while it lasts: the air torn into lines towards the point they fly at. way: they go
func dash_air(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var side := way.cross(Vector3.UP).normalized()
	var up := side.cross(way)
	for i in Vfx.some(3):
		var a := randf() * TAU
		var from := at + (side * cos(a) * 1.35 + up * sin(a) * 0.95) * randf_range(0.8, 1.25) + way * randf_range(3.5, 6.5)
		on.strip(from, from - way * randf_range(1.6, 3.0), Vector2(0.008, 0.045), 0.16, VEIN if randf() < 0.2 else Ink.REVA, 0.65, {run = 0.08})


## It ended against something: a hard knock where it did, what was loose there comes off it, and dust from under
## his feet. way: he came, wall: it is one, else only the knock; feet
func dash_bump(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var own: bool = m.get("own", false)
	if own: # a hand's breadth before their eyes everything is ten times as big
		on.bit(Kit.RING, at - way * 0.03, Vector3.ZERO, Vector2(0.15, 1.1), 0.16, Ink.REVA, 0.35)
		on.slivers(at, -way, 6, 3.0, 0.02, 0.2, Ink.REVA, 0.8, 1.3)
		if m.get("wall", false):
			on.rubble(at - way * 0.04, 9, 0.012, 1.3, Ink.STONE, (m.feet as Vector3).y, 1.1)
			on.puffs(at + Vector3(0, -0.25, 0) - way * 0.05, 5, 0.22, 0.16, 0.4, Ink.DUST, 0.7, 0.2)
		on.jolt(at, 0.8)
		return
	on.pop(at, 1.1, Ink.REVA, 0.1, Kit.STAR)
	on.bit(Kit.RING, at - way * 0.05, Vector3.ZERO, Vector2(0.25, 1.5), 0.22, Ink.REVA, 0.5)
	on.slivers(at, -way, 7, 5.5, 0.05, 0.24, Ink.REVA, 0.8, 1.1)
	if m.get("wall", false):
		on.rubble(at - way * 0.05, 7, 0.06, 2.6, Ink.STONE, (m.feet as Vector3).y, 0.9)
		on.puffs(at - way * 0.1, 6, 0.25, 0.65, 0.5, Ink.DUST, 1.4, 0.3)
	on.puffs(m.feet + way * 0.2, 5, 0.3, 0.5, 0.45, Ink.DUST, 1.3, 0.2)


## Rush begins: it goes through his veins and out at the heels.
func rush(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	for i in Vfx.some(9):
		var a := i * TAU / 9.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var from := at + out * (0.9 if own else 0.35) + Vector3(0, randf_range(0.5, 1.7), 0)
		on.strip(from, from + out * randf_range(0.4, 0.9) + Vector3(0, randf_range(0.3, 0.9), 0), Vector2(0.09, 0.012), 0.34, VEIN, 0.8, {run = 0.1, late = 0.1 + i * 0.008})
	if not own:
		on.hoop(at, 1.9, 0.32, Ink.REVA, m.side)
		on.puffs(at + Vector3(0, 0.1, 0), 5, 0.3, 0.55, 0.4, Ink.DUST, 1.8, 0.2)
	for i in Vfx.some(6):
		var way: Vector3 = on.around(Vector3.UP, 0.7)
		on.bit(Kit.CURL, at + Vector3(way.x, 0, way.z) * 0.6, Vector3(0, randf_range(1.5, 3.0), 0), Vector2(0.25, 0.5), 0.35, Ink.REVA, 0.4, {drag = 3.0, spin = 2.0})


## While they run.
func rush_wisp(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.CURL, at + on.around(Vector3.ZERO, 1.0) * 0.25, Vector3(0, 0.6, 0), Vector2(0.28, 0.1), 0.3, Ink.REVA, 0.35, {spin = 3.0})


## Their own, while they run: the air goes by at the edges of the view. way: they run
func rush_air(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var side := way.cross(Vector3.UP).normalized()
	var off := side * (1.0 if randf() < 0.5 else -1.0) * randf_range(0.9, 1.5) + Vector3(0, randf_range(-0.7, 0.8), 0)
	var from := at + off + way * randf_range(1.6, 3.2)
	on.strip(from, from - way * randf_range(0.9, 1.8), Vector2(0.006, 0.028), 0.18, VEIN if randf() < 0.3 else Ink.REVA, 0.4, {run = 0.1})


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
