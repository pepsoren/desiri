extends RefCounted
## The base as a circle, its gates, and the tunnel rooms with their doors, for crew 0's half.

const C := Terrain.CELL
const GATE_H := 4.5
const DOOR_H := 2.6
const LEAVE := 1.7 # metres outside a tunnel door that count as just outside

var base := {} # {at, radius}
var spawns := PackedVector3Array()
var gates: Array[Dictionary] = [] # {name, at, out, width, height}
var rooms: Array[Dictionary] = [] # {name, dug, spots, cells, doors: [{name, at, out, width, height, spot, face, lamp, trail}]}

var _space: PhysicsDirectSpaceState3D
var _plan := {}
var _cells: RefCounted


func _init(space: PhysicsDirectSpaceState3D, plan: Dictionary, cells: RefCounted) -> void:
	_space = space
	_plan = plan
	_cells = cells


func _floor(p: Vector3, up := 1.5, down := 4.0) -> Vector3:
	var h: Dictionary = _cells.hit(p + Vector3(0, up, 0), p - Vector3(0, down, 0))
	return h.position if h else p


# ---- the base

## A circle through the inner face of the wall round it, and the gaps in that wall.
func measure_base() -> void:
	var middle := Vector3.ZERO
	for p: Array in _plan.spawns:
		spawns.append(_floor(Terrain.vec(p)))
		middle += spawns[-1] / _plan.spawns.size()
	var known: bool = _plan.has("base") # a yard with walls of its own inside it says where its middle is
	if known:
		middle = _floor(Terrain.vec(_plan.base))
	var radius := 0.0
	for turn in 6:
		var wall := []
		for k in 180:
			var far := _reach(middle, TAU * k / 180.0, 1.5)
			if far < 30.0:
				wall.append([far, Vector3(sin(TAU * k / 180.0), 0, cos(TAU * k / 180.0))])
		var lengths := wall.map(func(w: Array) -> float: return w[0])
		lengths.sort()
		radius = lengths[lengths.size() / 2]
		if known:
			break
		var shift := Vector3.ZERO
		var n := 0
		for w: Array in wall:
			if absf(w[0] - radius) < radius * 0.45:
				shift += w[1] * (w[0] - radius)
				n += 1
		middle += shift * 2.0 / n
	middle = _floor(middle)
	base = {"at": middle, "radius": radius + 0.2}
	print("  base at %v, %.1f m round" % [middle, radius])
	for g: Dictionary in _plan.gates:
		gates.append(_framed(g) if g.get("framed", false) else _gate(g, middle, radius))


## A gate whose frame the plan knows: from post to post and up to the lintel if it has one, a little into all three.
func _framed(g: Dictionary) -> Dictionary:
	var at := Terrain.vec(g.at)
	var way := Vector3(g.out[0], 0, g.out[1]).normalized()
	var side := way.cross(Vector3.UP)
	at.y = _floor(at).y
	var reach := [0.0, 0.0]
	for k in 2:
		for h: float in [0.8, 1.6, 2.4]:
			var from := at + Vector3(0, h, 0)
			var far := from + side * (1.0 if k == 0 else -1.0) * 8.0
			var post: Dictionary = _cells.hit(from, far)
			assert(post, "gate %s has no post" % g.name)
			reach[k] = maxf(reach[k], from.distance_to(post.position))
	at += side * (reach[0] - reach[1]) / 2.0
	var width: float = reach[0] + reach[1]
	var low := INF
	var top := -INF
	for n in 9:
		var p := at + side * width * (n / 8.0 - 0.5) * 0.96
		low = minf(low, _floor(p).y)
		var lintel: Dictionary = _cells.hit(p + Vector3(0, 1.5, 0), p + Vector3(0, 9.0, 0))
		if lintel:
			top = maxf(top, lintel.position.y)
	at.y = low
	if top == -INF: # nothing over it
		top = low + GATE_H
	print("  gate %s at %v, %.2f m wide, %.2f m high" % [g.name, at, width, top - low])
	return {"name": g.name, "at": at, "out": way, "width": width + 0.1, "height": top - low + 0.05}


func _reach(middle: Vector3, angle: float, height: float) -> float:
	var from := middle + Vector3(0, height, 0)
	var h: Dictionary = _cells.hit(from, from + Vector3(sin(angle), 0, cos(angle)) * 40.0)
	return from.distance_to(h.position) if h else 40.0


## The gap in the wall nearest to where the plan has a gate, straight across it.
func _gate(g: Dictionary, middle: Vector3, radius: float) -> Dictionary:
	var d := Terrain.vec(g.at) - middle
	var towards := atan2(d.x, d.z)
	var ends := [0.0, 0.0]
	for side in 2:
		var turn := 0.0
		while turn < 1.2:
			var angle := towards + turn * (1 if side == 0 else -1)
			var shut := 0
			for h: float in [1.0, 1.6, 2.2]:
				shut += int(_reach(middle, angle, h) < radius * 1.25)
			if shut >= 2:
				break
			turn += 0.01
		ends[side] = towards + turn * (1 if side == 0 else -1)
	var out := radius + 0.5
	var a := middle + Vector3(sin(ends[0]), 0, cos(ends[0])) * out
	var b := middle + Vector3(sin(ends[1]), 0, cos(ends[1])) * out
	var at := (a + b) / 2.0
	var way := (at - middle).normalized()
	var floor_y := INF
	for n in range(1, 8):
		floor_y = minf(floor_y, _floor(a.lerp(b, n / 8.0)).y)
	at.y = floor_y
	print("  gate %s at %v, %.1f m wide" % [g.name, at, a.distance_to(b)])
	return {"name": g.name, "at": at, "out": Vector3(way.x, 0, way.z), "width": a.distance_to(b) + 0.6, "height": GATE_H}


# ---- the tunnel rooms

func find_rooms() -> void:
	for r: Dictionary in _plan.rooms:
		rooms.append(_room(r))
	for i: int in _cells.ys.size():
		var p: Vector3 = _cells.middle(i)
		if _in_base(p):
			_cells.marks[i] |= Terrain.BASE0
		if _in_base(MapData.rotate_point(p)):
			_cells.marks[i] |= Terrain.BASE1
	for r in rooms:
		if not r.dug:
			continue
		for c: Vector2i in r.cells:
			var p := Vector3((c.x + 0.5) * C, r.cells[c], (c.y + 0.5) * C)
			for q: Vector3 in [p, MapData.rotate_point(p)]:
				var i: int = _cells.at(q, 0.4, 0.4)
				if i >= 0:
					_cells.marks[i] |= Terrain.ROOM


func _in_base(p: Vector3) -> bool:
	return Vector2(p.x - base.at.x, p.z - base.at.z).length() < base.radius and absf(p.y - base.at.y) < 3.0


func _room(r: Dictionary) -> Dictionary:
	var out := {"name": r.name, "dug": true, "doors": [], "cells": {}, "spots": PackedVector3Array()}
	var corners := PackedVector2Array()
	var middle := Vector3.ZERO
	for p: Array in r.poly:
		corners.append(Vector2(p[0], p[1]))
		middle += Vector3(p[0], r.floor, p[1]) / r.poly.size()
	for d: Dictionary in r.doors:
		var way := Vector3(d.out[0], 0, d.out[1]).normalized()
		out.doors.append({"name": d.name, "at": Terrain.vec(d.at), "out": way, "width": float(d.width), "height": DOOR_H})
	var start: int = _cells.near(middle, 4)
	var inside := {}
	if start >= 0 and absf(_cells.ys[start] - r.floor) < 1.0:
		inside = _flood(start, out.doors)
	for d: Dictionary in out.doors:
		if not _touches(inside, d):
			out.dug = false
	if inside.is_empty() or inside.size() > 1600:
		out.dug = false
	if out.dug:
		for i: int in inside:
			var p: Vector3 = _cells.middle(i)
			out.cells[Vector2i(floori(p.x / C), floori(p.z / C))] = p.y
		_widen(out.cells)
	else:
		_as_planned(out, corners, middle, r.floor)
	for d: Dictionary in out.doors:
		if out.dug:
			_fit(d)
		d.spot = _floor(d.at + d.out * LEAVE)
		d.at.y = _floor(d.at + d.out * 0.3).y if not out.dug else d.at.y
		d.lamp = d.at + Vector3(0, d.height + 0.15, 0) - d.out * 0.5
	_furnish(out, inside, middle)
	print("  %s: %s, %d cells%s" % [r.name, "dug" if out.dug else "NOT DUG, as planned", out.cells.size(), "" if out.dug else ", flood %d, doors reached %s" % [inside.size(), out.doors.map(func(d: Dictionary) -> bool: return _touches(inside, d))]])
	return out


## All that can be walked to from the middle without passing a door.
func _flood(start: int, doors: Array) -> Dictionary:
	var seen := {start: true}
	var next := [start]
	while next and seen.size() < 2000:
		var i: int = next.pop_back()
		var p: Vector3 = _cells.middle(i)
		for k in 8:
			if _cells.bits[i] & 1 << k == 0:
				continue
			var j: int = _cells.beside(i, Terrain.STEPS[k], p.y, 0.9, 0.9)
			if j < 0 or seen.has(j) or doors.any(func(d: Dictionary) -> bool: return _through(d, p, _cells.middle(j))):
				continue
			seen[j] = true
			next.append(j)
	return seen


func _through(d: Dictionary, a: Vector3, b: Vector3) -> bool:
	var before: float = (a - d.at).dot(d.out)
	var after: float = (b - d.at).dot(d.out)
	if (before > 0.0) == (after > 0.0):
		return false
	var p := a.lerp(b, before / (before - after))
	var side: float = absf((p - d.at).cross(d.out).y)
	return side < d.width / 2 + 0.5 and absf(p.y - d.at.y) < 2.0


func _touches(inside: Dictionary, d: Dictionary) -> bool:
	return inside.keys().any(func(i: int) -> bool:
		var off: Vector3 = _cells.middle(i) - d.at
		return absf(off.y) < 1.5 and Vector2(off.x, off.z).length() < 1.3)


## A person's middle never comes nearer to a wall than their own half width: that rim belongs to the room too.
static func _widen(cells: Dictionary) -> void:
	for c: Vector2i in cells.keys():
		for s in Terrain.STEPS:
			if not cells.has(c + s):
				cells[c + s] = cells[c]


## The walls beside a door and the lintel over it, as they are.
func _fit(d: Dictionary) -> void:
	var side: Vector3 = d.out.cross(Vector3.UP)
	d.at.y = _floor(d.at, 1.2, 1.5).y
	var reach := [0.0, 0.0]
	for k in 2:
		var way := side * (1.0 if k == 0 else -1.0)
		var least := 2.5
		for h: float in [0.6, 1.2, 1.8]:
			var from: Vector3 = d.at + Vector3(0, h, 0)
			var hit: Dictionary = _cells.hit(from, from + way * 2.5)
			least = minf(least, from.distance_to(hit.position) if hit else 2.5)
		reach[k] = least
	d.at += side * (reach[0] - reach[1]) / 2.0
	d.width = reach[0] + reach[1] + 0.1
	var up: Dictionary = _cells.hit(d.at + Vector3(0, 0.5, 0), d.at + Vector3(0, 4.0, 0))
	d.height = up.position.y - d.at.y + 0.05 if up else DOOR_H
	print("    door %s: %.1f wide, %.1f high" % [d.name, d.width, d.height])


## Without the holes in the ground: the room of the plan, and a straight way to each door.
func _as_planned(out: Dictionary, corners: PackedVector2Array, middle: Vector3, floor_y: float) -> void:
	for x in range(-200, 1):
		for z in range(-120, 120):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, z + 0.5) * C, corners):
				out.cells[Vector2i(x, z)] = floor_y
	for d: Dictionary in out.doors:
		var side: Vector3 = d.out.cross(Vector3.UP)
		var steps := ceili(middle.distance_to(d.at) / 0.25)
		for n in steps + 1:
			var p := middle.lerp(d.at, float(n) / steps)
			for w in range(-int(d.width * 2), int(d.width * 2) + 1):
				var q := p + side * w * 0.25
				if (q - d.at).dot(d.out) <= 0.0:
					var c := Vector2i(floori(q.x / C), floori(q.z / C))
					if not out.cells.has(c):
						out.cells[c] = p.y


## Five places to come back at, out of sight of the doors, and the way from there to each door.
func _furnish(out: Dictionary, inside: Dictionary, middle: Vector3) -> void:
	if not out.dug:
		for k in 5:
			out.spots.append(middle + Vector3(cos(k * TAU / 5), 0, sin(k * TAU / 5)) * 1.6)
		for d: Dictionary in out.doors:
			d.face = d.at
			d.trail = PackedVector3Array([middle, d.at])
		return
	var away := {} # cell -> [parent on the way to the door], for each door
	var all := inside.keys()
	for d: Dictionary in out.doors:
		away[d.name] = _toward(d, inside)
	var scored := []
	for i: int in all:
		var p: Vector3 = _cells.middle(i)
		var seen := 0
		for d: Dictionary in out.doors:
			for h: float in [0.5, 1.6]:
				seen += int(_cells.hit(p + Vector3(0, h, 0), d.at + Vector3(0, 1.4, 0) - d.out * 0.2).is_empty())
		if _cells.bits[i] != 255: # not in a corner
			continue
		scored.append([seen * 100.0 + p.distance_to(middle), p])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for wide: float in [1.6, 1.2, 0.9]:
		out.spots.clear()
		for s: Array in scored:
			if out.spots.size() < 5 and not Array(out.spots).any(func(q: Vector3) -> bool: return q.distance_to(s[1]) < wide):
				out.spots.append(s[1])
		if out.spots.size() == 5:
			break
	if scored[0][0] >= 100.0:
		print("    every place in %s is in sight of a door" % out.name)
	var from: int = _cells.near(out.spots[0], 1)
	for d: Dictionary in out.doors:
		var way := PackedVector3Array([out.spots[0]])
		var parent: Dictionary = away[d.name]
		var i := from
		while parent.has(i) and parent[i] >= 0:
			i = parent[i]
			way.append(_cells.middle(i))
		way.append(d.at)
		d.trail = _pulled(way)
		d.face = d.trail[1]
		for p: Vector3 in d.trail: # the farthest corner seen from the middle of the places
			if p != d.trail[0] and _cells.hit(out.spots[0] + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0)).is_empty():
				d.face = p


## For every cell of a room the next one on the shortest way to a door.
func _toward(d: Dictionary, inside: Dictionary) -> Dictionary:
	var start := -1
	var off := INF
	for i: int in inside:
		var far: float = _cells.middle(i).distance_to(d.at)
		if far < off:
			off = far
			start = i
	var parent := {start: -1}
	var next := [start]
	while next:
		var i: int = next.pop_front()
		for k: int in [0, 2, 4, 6, 1, 3, 5, 7]:
			var j: int = _cells.beside(i, Terrain.STEPS[k], _cells.ys[i], 0.9, 0.9)
			if j >= 0 and inside.has(j) and not parent.has(j) and _cells.bits[j] & 1 << ((k + 4) % 8):
				parent[j] = i
				next.append(j)
	return parent


## The same way with only its corners.
func _pulled(way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([way[0]])
	var i := 0
	while i < way.size() - 1:
		var far := i + 1
		for j in range(i + 1, way.size()):
			var clear := true
			var side := (way[j] - way[i]).cross(Vector3.UP).normalized() * 0.35
			for s: float in [-1.0, 1.0]:
				clear = clear and _cells.hit(way[i] + side * s + Vector3(0, 0.5, 0), way[j] + side * s + Vector3(0, 0.5, 0)).is_empty()
			if clear:
				far = j
		out.append(way[far])
		i = far
	return out
