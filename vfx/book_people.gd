extends RefCounted
## What happens to people, walls, water and the cart, whoever did it.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["hit", "kill", "death", "heal", "spawn", "wall_hit", "cart_hit", "splash", "wade", "captured", "stolen", "hurt_thing", "swing_hit",
		"land", "jump", "step", "cart_rolls", "cart_ember"]

var on: Node3D


## Someone is hurt. side: their colour, way: where the blow came from, big: 0..1. A white crack at the spot, a
## ring jumping off it and their colour thrown out behind them. A beam's many small ones are only a spatter.
func hit(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.ZERO)
	var side: Color = m.get("side", Ink.BONE)
	var big: float = m.get("big", 0.4)
	var far: float = on.far_big(at)
	if big < 0.2:
		on.pop(at, 0.5, Ink.BONE, 0.08)
		on.slivers(at, way, 3, 6.0, 0.07 * far, 0.2, side, 0.5, 0.9)
		return
	on.pop(at, 0.85 + 0.9 * big, Ink.BONE, 0.11)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.35, 1.2 + 0.9 * big) * far, 0.18, side, 0.3)
	for i in Vfx.some(3 + roundi(4 * big)): # through them and out behind
		on.bit(Kit.SMEAR, at + way * 0.25, on.around(way, 0.5) * randf_range(5.0, 11.0), Vector2(0.16, 0.05) * far, randf_range(0.16, 0.30), side, 0.35, {lie = Kit.ALONG, long = 3.2, drag = 6.0})
	on.slivers(at, -way, 3 + roundi(4 * big), 6.5, 0.07 * far, 0.22, Ink.BONE, 0.8, 0.9)
	for i in Vfx.some(2 + roundi(4 * big)):
		on.bit(Kit.SPLAT + i % 2, at, on.around(way * 0.6 + Vector3(0, 0.7, 0), 0.7) * randf_range(1.5, 4.0), Vector2(0.14, 0.09) * far, randf_range(0.35, 0.6), side, 0.2, {pull = 10.0, drag = 0.8})
	if big > 0.6:
		on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(1.0, 2.1) * far, 0.12, Ink.BONE, 1.0, {seed = 0.0})


## The blow that ends someone: a tall cross of light, two rings, their colour thrown far.
func kill(at: Vector3, m: Dictionary) -> void:
	var side: Color = m.get("side", Ink.BONE)
	var way: Vector3 = m.get("way", Vector3.ZERO)
	var far: float = on.far_big(at)
	on.bit(Kit.STAR, at, Vector3.ZERO, Vector2(1.8, 4.2) * far, 0.24, Ink.BONE, 1.0, {seed = 0.0})
	on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(1.0, 2.3) * far, 0.16, side, 0.8)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 2.6) * far, 0.30, side, 0.3)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.4, 3.8) * far, 0.42, side, 0.1, {late = 0.07})
	on.slivers(at, Vector3.ZERO, 12, 10.0, 0.11 * far, 0.45, side, 0.5)
	for i in Vfx.some(9):
		on.bit(Kit.SMEAR, at, on.around(way + Vector3(0, 0.25, 0), 0.7) * randf_range(6.0, 13.0), Vector2(0.24, 0.06) * far, randf_range(0.25, 0.5), side, 0.35, {lie = Kit.ALONG, long = 3.4, drag = 5.0})
	for i in Vfx.some(6):
		on.chunk(at, on.around(way * 0.5 + Vector3(0, 1.0, 0), 0.8) * randf_range(2.5, 6.0), randf_range(0.05, 0.11), randf_range(0.8, 1.3), side, on.floor_at(at).y, {glow = 0.6})
	on.flash(at, side, 3.5, 6.0, 0.2)
	on.jolt(at, 0.3, 14.0)


## They come apart (their own figure falls by itself, see motion/actor.gd). `hero`: their hero's colour
func death(at: Vector3, m: Dictionary) -> void:
	var side: Color = m.get("side", Ink.BONE)
	var hero: Color = m.get("hero", Ink.BONE)
	for i in Vfx.some(12):
		on.bit(Kit.SPLAT + i % 2, at + Vector3(randf_range(-0.35, 0.35), randf_range(-0.7, 0.7), randf_range(-0.35, 0.35)), Vector3(randf_range(-1, 1), randf_range(0.6, 2.4), randf_range(-1, 1)),
				Vector2(0.10, randf_range(0.18, 0.42)), randf_range(0.5, 0.95), side if i % 3 else hero, 0.25, {drag = 1.6, late = randf() * 0.25})
	var floor_: Vector3 = on.floor_at(at)
	on.puffs(floor_, 6, 0.4, 0.8, 0.9, Color("4a4658"), 1.1, 0.5)
	on.mark(Kit.SPLASH, floor_, 1.1, 2.6, {tint = side})


## Pluses rising round somebody. color: the healer's
func heal(at: Vector3, m: Dictionary) -> void:
	var color: Color = m.get("color", Ink.MERJENSY)
	for i in (1 if m.get("own", false) else 2):
		var a := randf() * TAU
		var r := 0.55 if not m.get("own", false) else 0.9
		on.bit(Kit.PLUS, at + Vector3(cos(a) * r, randf_range(-0.6, 0.3), sin(a) * r), Vector3(0, randf_range(1.0, 1.5), 0), Vector2(0.10, 0.20), 0.75, color, 0.45, {spin = -1.0, seed = 0.0})
	if m.get("own", false):
		return
	on.strip(at + Vector3(randf_range(-0.4, 0.4), -0.7, randf_range(-0.4, 0.4)), at + Vector3(randf_range(-0.4, 0.4), 0.5, randf_range(-0.4, 0.4)), Vector2(0.05, 0.01), 0.4, color, 0.5, {run = 0.2})


## Back in the fight: a shaft comes down, a ring goes out.
func spawn(at: Vector3, m: Dictionary) -> void:
	var side: Color = m.get("side", Ink.BONE)
	if not m.get("own", false):
		on.sheet("shaft", Transform3D(Basis.from_scale(Vector3(0.75, 7.0, 0.75)), at), 0.55, {tint = side, full = 0.42, tile = Vector2(2.0, 0.4), heat = 0.3}, func(p: Kit.Piece, f: float) -> void:
			p.at(Transform3D(Basis.from_scale(Vector3(0.85 - 0.6 * f, 7.0, 0.85 - 0.6 * f)), at)))
		on.bit(Kit.STAR, at + Vector3(0, 1.0, 0), Vector3.ZERO, Vector2(0.6, 2.4), 0.22, side, 1.0, {seed = 0.0})
	on.hoop(at, 2.2, 0.5, side)
	on.puffs(at, 6, 0.6, 0.5, 0.5, Ink.DUST, 2.4, 0.2)


## A shot stops at stone: a crack of light, a ring running over the wall, chips and dust thrown out of it.
## way: out of the wall, color: the shot's
func wall_hit(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.get("way", Vector3.UP)
	var color: Color = m.get("color", Ink.BONE)
	var far: float = on.far_big(at)
	on.pop(at + out * 0.08, 0.75, color, 0.10)
	on.sheet("ring", Transform3D(_facing(out), at + out * 0.03), 0.22, {tint = color, full = 0.7, tile = Vector2(3, 1), heat = 0.4}, func(p: Kit.Piece, f: float) -> void:
		p.at(Transform3D(_facing(out).scaled_local(Vector3.ONE * (0.15 + 0.55 * far * (1.0 - (1.0 - f) ** 3))), at + out * 0.03)))
	for i in Vfx.some(4): # a cone of dust, the furthest smallest
		on.bit(Kit.PUFF + i % 2, at + out * 0.1, on.around(out, 0.5) * (1.0 + 1.3 * i), Vector2(0.18, 0.75 - 0.11 * i) * sqrt(far), 0.42 + 0.10 * i, Ink.DUST, 0.0, {drag = 4.5, spin = 0.6})
	var floor_: float = on.floor_at(at).y
	for i in Vfx.some(7):
		on.chunk(at + out * 0.06, on.around(out + Vector3(0, 0.3, 0), 0.7) * randf_range(2.0, 5.5), randf_range(0.03, 0.09), randf_range(0.7, 1.2), Ink.STONE, floor_)
	on.slivers(at, out, 5, 8.0, 0.06 * far, 0.18, color, 0.8, 0.8)


static func _facing(out: Vector3) -> Basis:
	var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, out, x.cross(out))


## A shot against the cart: hot metal, its own amber.
func cart_hit(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.get("way", Vector3.UP)
	on.pop(at + out * 0.05, 1.0, Ink.CART, 0.10)
	for i in Vfx.some(14):
		var v: Vector3 = on.around(out + Vector3(0, 0.4, 0), 0.7) * randf_range(3.0, 8.0)
		on.bit(Kit.SMEAR if i % 2 else Kit.NEEDLE, at + out * 0.05, v, Vector2(0.17, 0.07) * sqrt(on.far_big(at)), randf_range(0.3, 0.65), Ink.CART, 0.9, {lie = Kit.ALONG, long = 4.0, pull = 14.0, drag = 1.0})


## A shot or a jump into the canal: a crown of water, drops thrown over it, rings running out. size: 0..1
func splash(at: Vector3, m: Dictionary) -> void:
	var size: float = m.get("size", 0.4)
	var far: float = sqrt(on.far_big(at))
	on.blast("bowl", at, Vector2(0.15, 0.3), Vector2(0.35 + 0.75 * size, 0.55 + 1.1 * size) * far, 0.45, {tint = Ink.WATER, full = 0.62, tile = Vector2(3, 1), heat = 0.75})
	for i in Vfx.some(7 + roundi(13 * size)):
		var a := randf() * TAU
		on.bit(Kit.DROP, at, Vector3(cos(a) * randf_range(0.4, 2.4), randf_range(2.4, 5.0) * (0.6 + 0.6 * size), sin(a) * randf_range(0.4, 2.4)), Vector2(0.13, 0.07) * far, randf_range(0.45, 0.8), Ink.WATER, 0.6, {pull = 11.0, lie = Kit.ALONG, long = 1.7})
	for i in 2:
		on.bit(Kit.RING, at + Vector3(0, 0.03, 0), Vector3.ZERO, Vector2(0.3, 1.4 + 2.4 * size + 0.9 * i), 0.8 + 0.3 * i, Ink.WATER, 0.1, {lie = Kit.FLAT, late = 0.14 * i})


## A step through shallow water.
func wade(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.RING, at + Vector3(0, 0.03, 0), Vector3.ZERO, Vector2(0.25, 1.1), 0.7, Ink.WATER, 0.0, {lie = Kit.FLAT})
	for i in 2:
		on.bit(Kit.DROP, at, Vector3(randf_range(-1, 1), randf_range(1.2, 2.2), randf_range(-1, 1)), Vector2(0.07, 0.04), 0.35, Ink.WATER, 0.6, {pull = 11.0, lie = Kit.ALONG, long = 1.6})


## The cart is somebody's now. side: the crew's colour
func captured(at: Vector3, m: Dictionary) -> void:
	var side: Color = m.get("side", Ink.BONE)
	on.hoop(at, 9.0, 0.9, Ink.CART, side)
	on.blast("wall", at, Vector2(1.6, 2.2), Vector2(4.6, 0.5), 0.7, {tint = Ink.CART, lip = Color(side, 0.10), full = 0.5, tile = Vector2(4, 1), heat = 0.6})
	on.sheet("shaft", Transform3D(Basis.from_scale(Vector3(1.5, 12.0, 1.5)), at), 0.8, {tint = side, full = 0.5, tile = Vector2(2, 0.4), heat = 0.7})
	on.slivers(at + Vector3(0, 1.4, 0), Vector3.UP, 16, 9.0, 0.10, 0.7, Ink.CART, 0.7, 0.9)
	on.flash(at + Vector3(0, 2, 0), Ink.CART, 5.0, 11.0, 0.4)


func stolen(at: Vector3, m: Dictionary) -> void:
	captured(at, m)
	var side: Color = m.get("side", Ink.BONE)
	for i in 3:
		on.hoop(at, 5.0 + i * 2.5, 0.7, side, side, 0.12 * i)
	on.puffs(at, 12, 1.8, 1.5, 0.9, Color("5a5148"), 3.2, 0.5)


## A lamp, a kite, a peg or the bell is struck. color: what it is made of
func hurt_thing(at: Vector3, m: Dictionary) -> void:
	var color: Color = m.get("color", Ink.IRON)
	on.pop(at, 0.8, Ink.BONE, 0.10)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.3, 1.2), 0.18, color, 0.3)
	on.slivers(at, m.get("way", Vector3.ZERO), 8, 7.0, 0.08, 0.26, color, 0.6)


## A blow by hand, on whatever it met: heavier than any shot.
func swing_hit(at: Vector3, m: Dictionary) -> void:
	var color: Color = m.get("color", Ink.SUNDAY)
	var way: Vector3 = m.get("way", Vector3.ZERO)
	on.pop(at, 1.5, color, 0.13)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 2.0), 0.20, color, 0.4)
	on.slivers(at, way, 11, 9.5, 0.11, 0.30, color, 0.8, 0.9)
	if m.get("own", false):
		on.jolt(at, 0.35, 8.0)


## Down on the floor after a fall. size: 0..1, how hard
func land(at: Vector3, m: Dictionary) -> void:
	var size: float = m.get("size", 0.4)
	on.puffs(at, 5 + roundi(5 * size), 0.25, 0.35 + 0.5 * size, 0.38 + 0.25 * size, Ink.DUST, 2.4 + 2.6 * size, 0.25)
	if size > 0.45:
		on.hoop(at, 0.9 + 1.2 * size, 0.24, Ink.DUST)
		on.rubble(at, 5, 0.05 + 0.05 * size, 2.6, Ink.STONE, at.y, 0.9)


func jump(at: Vector3, _m: Dictionary) -> void:
	on.puffs(at, 4, 0.15, 0.4, 0.35, Ink.DUST, 1.6, 0.2)


## Dust kicked up behind a running foot.
func step(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.ZERO)
	for i in 2:
		on.bit(Kit.PUFF + i, at + Vector3(randf_range(-0.12, 0.12), 0.06, randf_range(-0.12, 0.12)), -way * randf_range(0.3, 0.9) + Vector3(0, randf_range(0.3, 0.6), 0), Vector2(0.08, randf_range(0.22, 0.34)), randf_range(0.28, 0.42), Ink.DUST, 0.0, {drag = 3.0, spin = 0.8})
	if m.get("heavy", false): # steel boots: grit jumps
		on.bit(Kit.PUFF, at + Vector3(0, 0.08, 0), -way * 0.5 + Vector3(0, 0.4, 0), Vector2(0.15, 0.5), 0.5, Ink.DUST, 0.0, {drag = 3.0, spin = 0.6})
		on.rubble(at + Vector3(0, 0.03, 0), 3, 0.045, 1.9, Ink.STONE, at.y, 0.8)


## The cart rolls. way: where to
func cart_rolls(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.FORWARD)
	on.bit(Kit.PUFF + randi() % 2, at, -way * randf_range(0.3, 0.9) + Vector3(0, randf_range(0.25, 0.6), 0), Vector2(0.18, randf_range(0.45, 0.75)), randf_range(0.6, 0.95), Ink.DUST, 0.0, {drag = 2.2, spin = 0.5})
	if randf() < 0.35:
		on.chunk(at, (-way + Vector3(randf_range(-0.6, 0.6), 1.2, randf_range(-0.6, 0.6))) * randf_range(0.8, 1.8), randf_range(0.02, 0.05), 0.6, Ink.STONE, at.y - 0.05)


## Its load glows: now and then a spark gets away. Amber, the cart's own.
func cart_ember(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.CHIP, at, Vector3(randf_range(-0.35, 0.35), randf_range(0.5, 1.3), randf_range(-0.35, 0.35)), Vector2(0.075, 0.02), randf_range(1.2, 2.2), Ink.CART, 0.75, {spin = 2.0, drag = 0.3, pull = -0.15})
