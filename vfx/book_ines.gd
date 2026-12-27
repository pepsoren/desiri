extends RefCounted
## Ines: thin, straight, sharp. Needles, long strokes and four-pointed stars in pink-white.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Gun := preload("res://player/gun.gd")
const MOMENTS := ["shot", "shot_hang", "recall", "recall_loose", "bolt_home", "reel", "reel_go", "bore_plant", "bore"]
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
	for part: Array in _past(at, to):
		_line(part[0], part[1], way, side, color, 0.06, 0.075 if part[1] == to else 0.06)


## A line passing close to your face would fill the screen: that stretch is cut out. [[from, to], ...]
func _past(at: Vector3, to: Vector3, clear := CLEAR) -> Array:
	var along := to - at
	var off: Vector3 = at - on.eye()
	var a := along.length_squared()
	var b := off.dot(along)
	var inside := b * b - a * (off.length_squared() - clear * clear)
	if a < 0.01 or inside <= 0.0:
		return [[at, to]]
	var enter := (-b - sqrt(inside)) / a
	var leave := (-b + sqrt(inside)) / a
	var out := []
	if enter > 0.0:
		out.append([at, at + along * enter if enter < 1.0 else to])
	if leave < 1.0:
		out.append([at + along * maxf(leave, 0.0), to])
	return out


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


## She plants her feet for the three blasts.
func bore_plant(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 2.6, 0.5, Ink.INES, m.side)
	on.puffs(at, 8, 0.5, 0.5, 0.5, Ink.DUST, 2.0, 0.2)
	if not m.get("own", false):
		on.bit(Kit.STAR, at + Vector3(0, 1.2, 0), Vector3.ZERO, Vector2(1.0, 2.8), 0.25, Ink.INES, 1.0, {seed = 0.0})
		on.flash(at + Vector3(0, 1.2, 0), Ink.INES, 3.0, 6.0, 0.3)


## A little nearer the eye: of two lines in one place the one meant to be on top is on top.
func _nearer(at: Vector3, by: float) -> Vector3:
	return at.move_toward(on.eye(), by)


## Where it ends or goes through somebody: a round burst of light with two hoops running out of it.
func _burst(at: Vector3, side: Color) -> void:
	on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(2.4, 4.0), 0.20, Ink.INES, 0.5)
	on.bit(Kit.PUFF, _nearer(at, 0.2), Vector3.ZERO, Vector2(1.3, 2.7), 0.24, Ink.INES, 1.0)
	on.bit(Kit.PUFF2, _nearer(at, 0.4), Vector3.ZERO, Vector2(1.0, 1.9), 0.17, Color.WHITE, 1.0)
	on.bit(Kit.RING, _nearer(at, 0.1), Vector3.ZERO, Vector2(0.6, 4.6), 0.34, Ink.INES, 0.6)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.4, 3.0), 0.42, side, 0.3, {late = 0.05})


## One of the three: a white-hot bar through everything, torn crew colour round it, and a blow at both ends.
func bore(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var way := (to - at).normalized()
	var side: Color = m.side
	var own: bool = m.get("own", false)
	var by: Node = m.get("by")
	var size := 2.0 if own else 0.62 if by and by.is_local else 1.0 # from behind her the muzzle is close and must not hide what it hits
	on.bit(Kit.STAR, at + way * 0.2, Vector3.ZERO, Vector2(2.6, 4.2) * size, 0.10, Ink.INES, 1.0, {seed = 0.0})
	on.bit(Kit.BURST, at + way * 0.15, Vector3.ZERO, Vector2(1.6, 2.8) * size, 0.14, Ink.INES, 1.0)
	on.bit(Kit.RING, at + way * 0.3, way * 3.0, Vector2(0.5, 2.6) * minf(size, 1.4), 0.24, side, 0.3)
	for i in 3:
		on.bit(Kit.NEEDLE, at + way * (0.4 + 0.3 * i), way * (7.0 + 3.0 * i), Vector2(0.40, 0.10) * size, 0.13, Ink.INES, 1.0, {lie = Kit.ALONG, long = 5.0})
	var across := way.cross(Vector3.UP).normalized()
	for i in Vfx.some(6): # smoke driven out to both sides
		var out := across * (1.0 if i % 2 else -1.0) * randf_range(1.6, 3.4) + way * randf_range(0.4, 2.0) + Vector3(0, randf_range(0.0, 0.8), 0)
		on.bit(Kit.PUFF + i % 2, at + way * 0.1, out * (0.6 if own else 1.0), Vector2(0.14, 0.62) * (0.35 if own else 1.0), randf_range(0.4, 0.65), Color("9c8f9e"), 0.0, {drag = 4.0, spin = 0.8, late = 0.12})
	for part: Array in ([[at, to]] if own else _past(at, to, 1.8)):
		var a: Vector3 = part[0]
		var b: Vector3 = part[1]
		if a.distance_to(b) < 0.3:
			continue
		var thin := 0.45 if own else 1.0 # it leaves right beside her own eyes
		var full := a.move_toward(b, minf(1.8, a.distance_to(b) * 0.4)) # it opens out of the narrow barrel
		for piece: Array in [[a, full, 0.08, thin], [full, b, thin, 1.15]]:
			var c: Vector3 = piece[0]
			var d: Vector3 = piece[1]
			var wide := Vector2(piece[2], piece[3])
			on.strip(c, d, wide * 1.15, 0.45, side, 0.2, {wave = 0.05})
			on.strip(_nearer(c, 0.05), _nearer(d, 0.05), wide * 0.85, 0.30, Ink.INES, 0.5, {style = Kit.SOLID})
			on.strip(_nearer(c, 0.1), _nearer(d, 0.1), wide * 0.5, 0.18, Ink.INES, 1.0, {style = Kit.SOLID})
		var long := a.distance_to(b)
		for i in Vfx.some(mini(6, int(long / 5.0))): # hoops of air it has punched through
			var on_it := a + way * (3.0 + i * 5.0)
			if a.distance_to(on_it) < long:
				on.bit(Kit.RING, on_it, Vector3.ZERO, Vector2(0.7, 2.8), 0.34, Ink.INES, 0.4, {late = 0.012 * i})
		for i in Vfx.some(mini(16, int(long))):
			on.bit(Kit.SHARD, a.lerp(b, randf()), way * 3.0 + Vector3(randf_range(-1, 1), randf_range(-0.3, 1.2), randf_range(-1, 1)), Vector2(0.13, 0.04), randf_range(0.3, 0.6), Ink.INES, 0.7, {drag = 3.0, spin = 2.0})
	_burst(to - way * 0.25, side)
	if by: # and in everybody it goes through
		for q: Node in Session.players.values():
			if q.crew != by.crew and q.alive and q.view.visible:
				var d := Gun.body_hit(at, to, q.view.global_position - Vector3(0, 0.35, 0), q.hero.body_radius + 0.35, q.hero.body_height + 0.7)
				if d >= 0.0 and d < at.distance_to(to) - 0.5:
					_burst(at + way * maxf(d - 0.2, 0.0), side)
	on.slivers(to - way * 0.1, -way, 14, 11.0, 0.13, 0.4, Ink.INES, 0.8, 0.9)
	on.puffs(to - way * 0.3, 6, 0.3, 0.8, 0.7, Ink.DUST, 2.2, 0.5)
	on.flash(at + way * 0.4, Ink.INES, 9.0, 14.0, 0.2)
	on.flash(to - way * 0.4, Ink.INES, 4.0, 8.0, 0.2)
	on.jolt(at, 0.8, 9.0)
	on.jolt(to, 0.8, 9.0)
