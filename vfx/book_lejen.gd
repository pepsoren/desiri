extends RefCounted
## Lejen: old powder, dust and bleached straw. His shots are heavy and dirty: a hard short flash that also spits out of
## both sides of the drum, a thick line, and smoke that hangs where the gun was. Nothing of his glows or is round. What
## lasts (The walk, All hands, the count of its clicks) is drawn by vfx/show_lejen.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Gun := preload("res://player/gun.gd")
const Ines := preload("res://vfx/book_ines.gd")
const MOMENTS := ["lejen_shot", "lejen_burst", "lejen_all", "lejen_walk", "lejen_tread", "lejen_dust", "lejen_shade", "lejen_walk_end", "lejen_glance",
		"lejen_draw", "lejen_glint", "lejen_click", "lejen_hands_end", "lejen_full"]
const CLEAR := 4.0 ## no part of anyone else's shot is drawn nearer your eye than this

var on: Node3D:
	set(stage):
		on = stage
		_lines.on = stage
var _lines := Ines.new() # it knows how to leave out what passes one's face
var _turn := 1.0 # the side the next wild shot's smoke goes to


## The flash at one barrel. size: 1 a shot of the pistol. The drum leaks to both sides, as an old one does.
func _flash(at: Vector3, way: Vector3, size: float, own: bool, late := 0.0) -> void:
	var across := way.cross(Vector3.UP).normalized()
	var more := {lie = Kit.ALONG, long = 4.0, late = late}
	if own:
		on.bit(Kit.BURST, at + way * 0.06, Vector3.ZERO, Vector2(0.10, 0.25) * size, 0.055, Ink.LEJEN, 1.0, {late = late})
		on.bit(Kit.NEEDLE, at + way * 0.15, way * 5.0, Vector2(0.09, 0.03) * size, 0.07, Ink.LEJEN, 1.0, more)
		for s: float in [-1.0, 1.0]:
			on.bit(Kit.NEEDLE, at - way * 0.16, (across * s + Vector3(0, 0.25, 0)) * 1.6, Vector2(0.036, 0.012) * size, 0.07, Ink.LEJEN, 0.9, more)
		return
	var far := sqrt(on.far_big(at))
	on.bit(Kit.BURST, at + way * 0.12, Vector3.ZERO, Vector2(0.42, 0.95) * size * far, 0.085, Ink.LEJEN, 1.0, {late = late})
	on.bit(Kit.NEEDLE, at + way * 0.5, way * 4.0, Vector2(0.30, 0.08) * size * far, 0.10, Ink.LEJEN, 1.0, more)
	for s: float in [-1.0, 1.0]:
		on.bit(Kit.NEEDLE, at - way * 0.2, (across * s + Vector3(0, 0.3, 0)) * 3.0, Vector2(0.12, 0.04) * size * far, 0.09, Ink.LEJEN, 0.8, more)


## Powder smoke: it is pushed out, stops, and hangs. Before his own eyes it goes on with him (`along`: how he moves), or he
## would walk into it and wear it on his arms.
func _smoke(at: Vector3, way: Vector3, n: int, size: float, life: float, aside := 0.0, along := Vector3.ZERO) -> void:
	var across := way.cross(Vector3.UP).normalized()
	var goes := along.length() > 0.5
	for i in Vfx.some(n):
		on.bit(Kit.PUFF + i % 2, at + way * 0.06 * i, along + way * (1.6 + 1.5 * i) * size + across * (aside + randf_range(-0.12, 0.12)) + Vector3(0, randf_range(0.10, 0.22), 0),
				Vector2(0.10, randf_range(0.34, 0.48)) * size, life * randf_range(0.75, 1.1), Ink.LEJEN_SMOKE, 0.0, {lie = Kit.FACE if goes else Kit.ALONG, long = 1.0 if goes else 1.7, drag = 0.4 if goes else 5.0, late = 0.03})


func _along(m: Dictionary) -> Vector3:
	var by: Node = m.get("by")
	return by.velocity if m.get("own", false) and by else Vector3.ZERO


## The line of a heavy ball: a pale core for an instant, the crew's colour torn round it, and its smoke, which stays.
func _line(from: Vector3, to: Vector3, m: Dictionary, wide: float, smoke: float) -> void:
	var own: bool = m.get("own", false)
	var parts := [[from, to]] if own else _lines._past(from, to, CLEAR)
	for part: Array in parts:
		var a: Vector3 = part[0]
		var b: Vector3 = part[1]
		if a.distance_to(b) < 0.3:
			continue
		var near := wide * (0.35 if own else 1.0)
		if smoke > 0.0:
			on.strip(a, b, Vector2(near * 1.1, wide * 1.5) if own else Vector2(near, wide) * 0.75, smoke, Ink.LEJEN_SMOKE, 0.0, {wave = 0.03, late = 0.05})
		on.strip(a, b, Vector2(near * 1.9, wide * 1.9), 0.17, m.side, 0.2, {wave = 0.015})
		on.strip(a, b, Vector2(near, wide), 0.085, Ink.LEJEN, 0.9, {style = Kit.SOLID})


## Where it stops. In stone it leaves a hole with cracks round it and knocks pieces out; in somebody of theirs his own
## eyes see it land at once (what it did comes from the server and is drawn by vfx/people.gd).
func _stop(at: Vector3, way: Vector3, m: Dictionary, size: float) -> void:
	var by: Node = m.get("by")
	if m.get("own", false) and by:
		for q: Node in Session.players.values():
			if q.crew != by.crew and q.view.visible and Gun.body_hit(at - way * 60.0, at + way * 0.05, q.view.global_position, q.hero.body_radius + 0.03, q.hero.body_height) >= 0.0 \
					and absf(at.distance_to(q.view.global_position + Vector3(0, q.hero.body_height * 0.5, 0))) < 1.5:
				on.pop(at - way * 0.05, 0.9 * size, Ink.LEJEN, 0.09)
				return
	var ray := PhysicsRayQueryParameters3D.create(at - way * 0.15, at + way * 0.25, Gun.WORLD_LAYER)
	var hit: Dictionary = on.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or Session.cart.is_here() and Session.cart.blocks(at - way * 0.3, at + way * 0.6, NetworkTime.tick) >= 0.0:
		return
	var out: Vector3 = hit.normal
	on.mark_on(Kit.CRACKS, hit.position, out, 0.42 * size, 1.5, {tint = Ink.LEJEN_SMOKE})
	on.rubble(hit.position + out * 0.05, roundi(4 * size), 0.07 * size, 4.5, Ink.STONE, on.floor_at(at).y, 0.6, {way = out})
	on.bit(Kit.PUFF, hit.position + out * 0.12, out * 1.4, Vector2(0.2, 0.85) * size, 0.8, Ink.LEJEN_SMOKE, 0.0, {drag = 3.5, spin = 0.3})


## The pistol: one slow heavy shot from `at` to `to`.
func lejen_shot(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (m.to - at).normalized()
	var own: bool = m.get("own", false)
	_flash(at, way, 1.0, own)
	_smoke(at, way, 3, 0.32 if own else 1.0, 0.75 if own else 1.0, 0.0, _along(m))
	_line(at, m.to, m, 0.085, 0.42)
	_stop(m.to, way, m, 1.0)
	if not own:
		on.flash(at + way * 0.3, Ink.LEJEN, 2.5, 5.0, 0.1)


## One of the six of Empty the gun. Thinner and shorter in everything, or six of them would stand before his eyes.
func lejen_burst(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (m.to - at).normalized()
	var own: bool = m.get("own", false)
	_turn = -_turn
	_flash(at, way.rotated(Vector3.UP, randf_range(-0.12, 0.12)), randf_range(0.6, 0.85), own)
	_smoke(at, way, 1, 0.24 if own else 0.8, 0.36 if own else 0.7, 0.5 * _turn, _along(m))
	_line(at, m.to, m, 0.05, 0.0)
	_stop(m.to, way, m, 0.6)


## All hands: one shot, from three barrels, and the three lines meet where he looks.
func lejen_all(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var own: bool = m.get("own", false)
	var by: Node = m.get("by")
	var from: Array[Vector3] = [at]
	if by:
		from = on.muzzles(by, at, 3, own)
	for i in from.size():
		var way := (to - from[i]).normalized()
		_flash(from[i], way, 0.85, own, 0.0)
		_smoke(from[i], way, 2, 0.26 if own else 0.85, 0.6 if own else 0.95, 0.0, _along(m))
		_line(from[i], to, m, 0.075, 0.34)
	var way := (to - at).normalized()
	_stop(to, way, m, 1.5)
	var meet := to - way * 0.12
	on.bit(Kit.BURST, meet, Vector3.ZERO, Vector2(0.7, 1.5) * on.far_big(to), 0.11, Ink.LEJEN, 1.0)
	on.slivers(meet, -way, 9, 9.0, 0.10, 0.28, m.side, 0.5, 0.9)
	if own:
		on.jolt(at, 0.22, 9.0)
	else:
		on.flash(at + way * 0.3, Ink.LEJEN, 4.0, 7.0, 0.12)
		on.jolt(at, 0.3, 8.0)


## Dust that stays on the ground: long and flat, it creeps along `way` and never rises. size: metres long at last
func _low(at: Vector3, way: Vector3, size: float, life: float, late := 0.0) -> void:
	on.bit(Kit.PUFF + randi() % 2, at, way, Vector2(size * 0.14, size * 0.42), life, Ink.LEJEN_DUST, 0.0, {lie = Kit.ALONG, long = 2.4, drag = 2.6, late = late})


## He sets out: he comes down on his heel, the dust jumps in a low hard ring and shreds of straw drop off the brim.
func lejen_walk(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	on.hoop(at, 1.9, 0.38, Ink.LEJEN_DUST, m.side)
	on.mark(Kit.CRACKS, at, 0.8, 1.2, {tint = Ink.LEJEN_SMOKE})
	var far := sqrt(on.far_big(at))
	for i in Vfx.some(6 if own else 12):
		var a := i * TAU / (6.0 if own else 12.0) + randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		_low(at + out * 0.4 + Vector3(0, 0.10, 0), out * randf_range(2.6, 3.8), (0.8 if own else 1.5) * far, randf_range(0.6, 0.9))
	if own:
		return
	for i in Vfx.some(9):
		var a := i * TAU / 9.0 + randf()
		var out := Vector3(cos(a), 0, sin(a))
		on.bit(Kit.NEEDLE, at + out * randf_range(0.3, 0.45) + Vector3(0, randf_range(1.5, 1.85), 0), out * 0.7 + Vector3(0, 0.3, 0), Vector2(0.06, 0.035) * sqrt(on.far_big(at)), randf_range(0.6, 0.9), Ink.LEJEN, 0.2, {lie = Kit.ALONG, long = 4.0, pull = 3.4, drag = 1.2})


## One step of it. way: where he goes. The foot breaks the ground a little and drags its dust along.
func lejen_tread(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var own: bool = m.get("own", false)
	var far := sqrt(on.far_big(at))
	on.mark(Kit.CRACKS, at, 0.42, 0.9, {tint = Ink.LEJEN_SMOKE})
	if own:
		return
	var across := way.cross(Vector3.UP)
	for i in Vfx.some(6): # to both sides and behind, never up
		var s := 1.0 if i % 2 else -1.0
		_low(at + Vector3(0, 0.09, 0), across * s * randf_range(0.5, 1.5) - way * randf_range(0.6, 1.6), randf_range(1.0, 1.5) * far, randf_range(0.8, 1.25))
	on.rubble(at + Vector3(0, 0.03, 0), 3, 0.05 * far, 2.0, Ink.STONE, at.y, 0.8)


## What stays about his ankles all the while. Many times a second.
func lejen_dust(at: Vector3, m: Dictionary) -> void:
	var a := randf() * TAU
	var out := Vector3(cos(a), 0, sin(a))
	_low(at + out * randf_range(0.15, 0.40) + Vector3(0, randf_range(0.06, 0.16), 0), -(m.way as Vector3) * 0.8 + out * 0.5, randf_range(0.7, 1.1) * sqrt(on.far_big(at)), randf_range(0.5, 0.8))


## The dark he drags behind him in the walk: torn ribbons off his shoulders, his back and the hem of his poncho, and now
## and then a piece that comes loose and climbs. from: where the last piece ended. own: seen from behind himself, where it
## comes towards the eye: lower, shorter and thinner.
func lejen_shade(at: Vector3, m: Dictionary) -> void:
	var from: Vector3 = m.get("from", at)
	var gone := at - from
	if gone.length() > 1.5:
		return
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var across := way.cross(Vector3.UP)
	var far := sqrt(on.far_big(at))
	from -= gone * 1.1 # each piece runs thin at its ends: laid half over each other they are one
	var now := Time.get_ticks_msec() * 0.001
	for r: Array in [[-0.26, 1.30, 0.0], [0.24, 0.80, 2.1], [-0.12, 0.45, 4.2]]: # threads that wander up and down
		if own and r[1] > 1.2:
			continue
		var off: Vector3 = across * r[0] + Vector3(0, r[1] + 0.09 * sin(now * 5.0 + r[2]), 0) - way * 0.2
		on.strip(from + off + Vector3(0, 0.05, 0), at + off, Vector2(0.03, 0.085) * far, (0.26 if own else 0.44) * randf_range(0.7, 1.2), Ink.LEJEN_SHADE, 0.0, {wave = 0.09})
	for i in Vfx.some(1 if own else 2): # and smoke, thinning out as it is left behind
		var off := across * randf_range(-0.28, 0.28) + Vector3(0, randf_range(0.25, 0.8 if own else 1.45), 0) - way * 0.28
		on.bit(Kit.PUFF + randi() % 2, at + off, way * 0.9 + Vector3(0, randf_range(0.10, 0.35), 0), Vector2(0.30, 0.16) * far * (0.6 if own else 1.0), randf_range(0.35, 0.65), Ink.LEJEN_SHADE, 0.0, {lie = Kit.ALONG, long = 1.7, drag = 2.2})


## It is over: the ring runs in, not out, and the dust falls off him.
func lejen_walk_end(at: Vector3, m: Dictionary) -> void:
	on.mark(Kit.SOUND, at, 1.5, 0.4, {tint = Ink.LEJEN_DUST, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", 1.0 - f * 0.85))
	if m.get("own", false):
		return
	for i in Vfx.some(9):
		var a := i * TAU / 9.0
		on.bit(Kit.PUFF + i % 2, at + Vector3(cos(a) * 0.32, randf_range(0.3, 1.1), sin(a) * 0.32), Vector3(cos(a) * 0.35, 0.1, sin(a) * 0.35), Vector2(0.10, 0.36) * sqrt(on.far_big(at)), randf_range(0.5, 0.8), Ink.LEJEN_DUST, 0.0, {pull = 2.2, drag = 1.5, spin = 0.4})


## A shot that did half: in place of the white crack of a hit a dull chip, and the ball goes off to the side.
func lejen_glance(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.FORWARD)
	var far: float = on.far_big(at)
	var across := way.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
	var off := (across + Vector3(0, randf_range(0.35, 0.8), 0) + way * 0.35).normalized()
	on.bit(Kit.CHIP, at, Vector3.ZERO, Vector2(0.22, 0.40) * far, 0.10, Ink.LEJEN_SMOKE, 0.12, {spin = 0.0})
	on.strip(at, at + off * 1.9 * far, Vector2(0.10, 0.03) * far, 0.20, Ink.LEJEN, 0.4, {run = 0.06})
	for i in Vfx.some(3):
		on.bit(Kit.SHARD, at, on.around(off, 0.7) * randf_range(2.0, 4.0), Vector2(0.10, 0.05) * far, randf_range(0.22, 0.38), Ink.IRON, 0.1, {pull = 10.0, spin = 6.0})
	on.bit(Kit.PUFF, at, -way * 0.6 + Vector3(0, 0.2, 0), Vector2(0.12, 0.44) * far, 0.4, Ink.LEJEN_DUST, 0.0, {drag = 4.0})


## One of the three guns is out. A hard glint on its steel.
func lejen_draw(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.05, 0.13), 0.16, Ink.LEJEN, 1.0, {seed = 0.06})
		return
	var far: float = on.far_big(at)
	on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.35, 0.95) * far, 0.20, Ink.LEJEN, 1.0, {seed = 0.06})
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.15, 0.7) * far, 0.18, m.side, 0.2)


## While they are up the light goes over them, one after the other.
func lejen_glint(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(0.12, 0.38) * on.far_big(at), 0.15, Ink.LEJEN, 0.9, {seed = 0.06})


## One stroke of the count over him is spent: it snaps off and falls. size: how large the count is drawn
func lejen_click(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.NEEDLE, at, Vector3(randf_range(-0.6, 0.6), 1.3, randf_range(-0.6, 0.6)), Vector2(0.09, 0.04) * m.size, 0.4, Ink.LEJEN, 0.3, {pull = 9.0, lie = Kit.ALONG, long = 3.0})


## The guns go down, all three smoking.
func lejen_hands_end(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	for from: Vector3 in m.get("from", [at]):
		for i in Vfx.some(2):
			on.bit(Kit.PUFF + i, from, Vector3(randf_range(-0.1, 0.1), 0.45 + 0.25 * i, randf_range(-0.1, 0.1)), Vector2(0.03, 0.11) if own else Vector2(0.10, 0.42), 0.7, Ink.LEJEN_SMOKE, 0.0, {drag = 1.6, spin = 0.4, late = 0.08 * i})


## A kill has filled his gun. Drawn by vfx/show_lejen.gd where his gun is; the name is here for the sound.
func lejen_full(_at: Vector3, _m: Dictionary) -> void:
	pass
