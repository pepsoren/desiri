extends RefCounted
## Bali: one idea in every moment, the straight line. The air is cut by a long narrow blade (Kit.BLADE): thin behind,
## broad just before its point, pale as linen along its upper edge and olive below; it stands at its full length for two
## or three frames and thins out from behind. What the line passes is pressed aside: chaff, dust, crumbs of earth. The
## ground answers in the same way, with narrow cracks that run out to where it really reaches. No hoops, no glow, nothing
## that swings. His bare hands are the opposite: short, blunt and pale. What lasts is drawn by vfx/show_bali.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["bali_thrust", "bali_thrust_hit", "bali_thrust_wall", "bali_sink", "bali_leap", "bali_wake", "bali_leap_hit", "bali_slide",
		"bali_plant", "bali_spring", "bali_rise", "bali_gather", "bali_dive", "bali_land", "bali_stuck", "bali_free",
		"bali_throw", "bali_spear_in", "bali_spear_wall", "bali_grip", "bali_out", "bali_torn", "bali_home",
		"bali_fist", "bali_fist_hit", "bali_kick_hit"]

const SOIL := Color("6f6a55") # what the hill is made of
const NEAR := 3.2 # metres the landing reaches, abilities/bali_vault.gd

var on: Node3D


# ---- what all of them are made of

static func way_flat(way: Vector3) -> Vector3:
	var flat := way * Vector3(1, 0, 1)
	return flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD


## Dust the colour of the ground.
static func _ground() -> Color:
	return SOIL if MapData.terrain else Ink.DUST


## Dry stalks and scraps of leaf: thin, straight, blown along `way`.
func _chaff(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float, wide := 0.4, pull := 3.0) -> void:
	for i in Vfx.some(n):
		var v: Vector3 = on.around(way, wide) * speed * randf_range(0.35, 1.1)
		on.bit(Kit.NEEDLE, at + v * 0.02, v, Vector2(size, size * 0.6), life * randf_range(0.6, 1.15), [Ink.BALI, Ink.BALI_LINEN, Ink.BALI_OLIVE][i % 3], 0.0001 if i % 3 == 2 else 0.2,
				{"lie": Kit.ALONG, "long": randf_range(3.5, 7.0), "pull": pull, "drag": 4.5})


## The air pressed out of the line: chaff that flies off level with a disc across `way`, no two alike, so never a hoop.
func _press(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float) -> void:
	var axes := Kit.facing(way)
	for i in Vfx.some(n):
		var a := (i + randf_range(-0.4, 0.4)) * TAU / n
		var out := axes.x * cos(a) + axes.z * sin(a)
		var v := (out + way * randf_range(-0.10, 0.35)) * speed * randf_range(0.45, 1.15)
		on.bit(Kit.NEEDLE, at + out * 0.10, v, Vector2(size, size * 0.4), life * randf_range(0.6, 1.1), Ink.BALI if i % 3 else Ink.BALI_LINEN, 0.25, {"lie": Kit.ALONG, "long": randf_range(4.0, 7.0), "drag": 6.0})


## Low dust driven along `way`, in lumps that stay on the ground.
func _dust(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float, wide := 0.5, up := 0.4) -> void:
	for i in Vfx.some(n):
		var v := (way + Vector3(randf_range(-wide, wide), 0, randf_range(-wide, wide))) * speed * randf_range(0.35, 1.1) + Vector3(0, up * randf_range(0.2, 1.3), 0)
		var s := size * randf_range(0.55, 1.2)
		on.bit(Kit.PUFF + i % 2, at + Vector3(0, s * 0.2, 0) + v * 0.02, v, Vector2(s * 0.4, s), life * randf_range(0.65, 1.1), _ground(), 0.0, {"drag": 4.0, "spin": 0.6})


## Crumbs of ground.
func _crumbs(at: Vector3, way: Vector3, n: int, size: float, speed: float, wide := 0.6) -> void:
	on.rubble(at + Vector3(0, 0.05, 0), n, size, speed, SOIL.darkened(0.25) if MapData.terrain else Ink.STONE, at.y, wide, {"way": way.normalized()})


func _blade(from: Vector3, to: Vector3, wide: float, life: float, late := 0.0, color := Ink.BALI, heat := 0.5) -> void:
	on.strip(from, to, Vector2(wide, wide), life, color, heat, {"style": Kit.BLADE, "late": late})


## What the point splits open: a few long narrow splinters of different lengths, thrown out round the line. lean: 1 all of them
## along it, 0 flat across it, below 0 back towards him, which is where his own eyes see them past the body.
func _split(at: Vector3, way: Vector3, n: int, long: float, wide: float, life: float, lean: float) -> void:
	var axes := Kit.facing(way)
	var turn := randf() * TAU
	n = Vfx.some(n)
	for i in n:
		var a := turn + (i + randf_range(-0.32, 0.32)) * TAU / n
		var to := (axes.x * cos(a) + axes.z * sin(a) + way * (lean + randf_range(-0.12, 0.12))).normalized()
		var far := long * (randf_range(0.85, 1.1) if i % 2 else randf_range(0.35, 0.65))
		_blade(at + to * far * 0.12, at + to * far, wide * randf_range(0.7, 1.1), life * randf_range(0.75, 1.1), 0.0, Ink.BALI, 0.5)


## Right through and out behind along one line: a single big splinter with a smaller one on each side. From his own eyes that
## line would lie behind the body, so there it goes on the way his spear comes into the picture: from low right to high left.
func _through(at: Vector3, way: Vector3, own: bool, long: float, wide: float, life: float) -> void:
	var to := way
	if own:
		var right := way.cross(Vector3.UP).normalized()
		to = (way * 0.28 - right * 0.78 + right.cross(way) * 0.50).normalized()
	var over := to.cross(at - on.eye()).normalized()
	_blade(at - to * long * 0.25, at + to * long * (1.0 if own else 0.85), wide * (1.45 if own else 1.2), life, 0.0, Ink.BALI, 0.7)
	for i in 2:
		var off := (to + over * (0.20 if i else -0.17)).normalized()
		_blade(at + off * long * 0.06, at + off * long * (0.50 if i else 0.36), wide * 0.38, life * 0.8, 0.0, Ink.BALI, 0.5)


## Blades that stand out of the ground one behind the other along `way`, lower and lower: where something heavy went through.
func _row(at: Vector3, way: Vector3, n: int, step: float, high: float, wide: float, life: float) -> void:
	way = (way * Vector3(1, 0, 1)).normalized()
	var across := way.cross(Vector3.UP)
	n = Vfx.some(n)
	for i in n:
		var side_ := (0.30 if i % 2 else -0.30) * randf_range(0.6, 1.2)
		var foot: Vector3 = on.floor_at(at + way * step * (i + 0.6) + across * side_ + Vector3(0, 0.6, 0), 3.0)
		var tall := high * (1.0 - 0.6 * i / n) * randf_range(0.85, 1.1)
		_blade(foot, foot + (Vector3.UP + way * lerpf(0.8, 1.7, i / float(n)) + across * side_ * 0.8).normalized() * tall, wide, life, 0.018 * i)


## Metres against how far off it is, for what he himself has to see at the far end of a throw.
func _own_big(at: Vector3) -> float:
	return clampf(at.distance_to(on.eye()) / 6.0, 1.0, 3.8)


# ---- left click

## The point is out. at: where the shaft leaves his hands, to: its end, as far as it truly reaches. way, side, own, free: it
## met nothing
func bali_thrust(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var way := (to - at).normalized()
	var own: bool = m.own
	if own:
		on.strip(at, to, Vector2(0.10, clampf(0.11 * at.distance_to(to), 0.12, 0.32)), 0.18, Ink.BALI, 0.6, {"style": Kit.GUST})
		if m.free:
			_chaff(to - way * 0.3, way, 2, 2.6, 0.012, 0.22, 0.5)
		return
	var far: float = on.far_big(to)
	_blade(at, to, 0.34 * far, 0.21)
	var low := Vector3(0, -0.07 * far, 0) # whose it is: a hair beside it
	_blade(at.lerp(to, 0.30) + low, at.lerp(to, 0.93) + low, 0.07 * far, 0.15, 0.0, m.side, 0.0)
	_chaff(at.lerp(to, 0.75), way, 4, 3.4, 0.032 * far, 0.30, 0.8)


## In somebody or something: straight through, and out behind along the same line. own: from his own eyes, me: into one's own body
func bali_thrust_hit(at: Vector3, m: Dictionary) -> void:
	if m.me:
		return
	var way: Vector3 = m.way
	var far: float = on.far_big(at)
	var thin := 0.6 if m.own else 1.0
	if m.own: # nothing that goes off to a side: what he does goes straight ahead, and it opens round that
		_split(at - way * 0.35, way, 7, 0.72, 0.085, 0.18, -0.15)
	else:
		_through(at, way, false, 2.0 * far, 0.28 * far, 0.22)
		_split(at, way, 5, 0.95 * far, 0.13 * far, 0.20, 1.1)
	_chaff(at + way * 0.5, way, 5, 7.5, 0.045 * far * thin, 0.34, 0.28)


## Stopped by a wall, the ground or the cart. way: out of it, came: the way he struck, iron: it is metal
func bali_thrust_wall(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.way
	var far: float = sqrt(on.far_big(at)) * m.get("heavy", 1.0)
	var thin := 0.7 if m.own else 1.0
	on.bit(Kit.BURST, at + out * 0.05, Vector3.ZERO, Vector2(0.12, 0.34) * far * thin, 0.07, Ink.BALI_LINEN, 0.7)
	_split(at + out * 0.03, out, 4, 0.75 * far, 0.10 * far * thin, 0.18, 0.25) # what the blade pressed aside
	if m.iron:
		on.slivers(at, out, 11, 8.5, 0.07 * far, 0.30, Ink.IRON, 0.8, 0.7, 12.0)
		_chaff(at + out * 0.05, out, 5, 5.0, 0.035 * far, 0.3, 0.8)
		return
	on.mark_on(Kit.SPLIT, at, out, 0.36 * m.get("heavy", 1.0), 1.8, {"tint": Ink.BALI, "fill": 0.0})
	_crumbs(at + out * 0.05, out + Vector3(0, 0.2, 0), 5, 0.045, 3.2)
	for i in Vfx.some(3):
		on.bit(Kit.PUFF + i % 2, at + out * 0.08, on.around(out, 0.35) * (0.8 + 1.1 * i), Vector2(0.12, 0.44 - 0.08 * i) * far * thin, 0.34 + 0.07 * i, _ground(), 0.0, {"drag": 4.5, "spin": 0.5})


# ---- right click

## He sinks: everything loose on the ground is pressed away from under him. at: his feet. way: where he looks, own
func bali_sink(at: Vector3, m: Dictionary) -> void:
	var far: float = sqrt(on.far_big(at))
	for i in Vfx.some(14):
		var a := (i + randf_range(-0.35, 0.35)) * TAU / 14.0
		var out := Vector3(cos(a), 0.06, sin(a))
		on.bit(Kit.NEEDLE, at + out * 0.35 + Vector3(0, 0.05, 0), out * randf_range(3.5, 7.5), Vector2(0.05, 0.03) * far, randf_range(0.22, 0.36), Ink.BALI if i % 2 else Ink.BALI_LINEN, 0.15, {"lie": Kit.ALONG, "long": randf_range(4.0, 7.0), "drag": 6.0})
		if i % 2:
			on.bit(Kit.PUFF + i % 4 / 2, at + out * 0.3 + Vector3(0, 0.08, 0), out * randf_range(2.0, 4.2), Vector2(0.16, 0.48) * far, randf_range(0.35, 0.5), _ground(), 0.0, {"drag": 5.0, "spin": 0.5})


## Off the ground. at: his feet, way: where to, own, kick
func bali_leap(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (m.way * Vector3(1, 0, 1)).normalized()
	var across := way.cross(Vector3.UP)
	var far: float = sqrt(on.far_big(at))
	for i in 2: # both feet tear at the ground
		var foot := at + across * (0.13 if i else -0.13) + Vector3(0, 0.04, 0)
		on.strip(foot + way * 0.15, foot - way * (0.95 + 0.3 * i), Vector2(0.13, 0.02), 0.6, Ink.BALI_OLIVE, 0.0, {"run": 0.05})
	_dust(at - way * 0.2, -way, 8, 5.5, 0.75 * far, 0.55, 0.28, 0.5)
	_crumbs(at, Vector3.UP * 0.6 - way, 7, 0.055, 4.4, 0.4)
	_chaff(at + Vector3(0, 0.15, 0), -way + Vector3(0, 0.25, 0), 7, 5.5, 0.05 * far, 0.45, 0.35)
	on.jolt(at, 0.22, 5.0)


## In flight, many times a second. at: the point (or his feet if he kicks), way, own
func bali_wake(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var axes := Kit.facing(way)
	var a := randf() * TAU
	var out := axes.x * cos(a) + axes.z * sin(a)
	if m.own: # past the edges of his view, level with it, never before what he looks at
		if absf(out.y) > 0.75:
			out = (out * Vector3(1, 0.4, 1)).normalized()
		for i in Vfx.some(2): # what lay about is torn along; the air itself is drawn by show_bali.gd
			var by: Vector3 = on.eye() + out * randf_range(1.1, 1.9) * (1.0 if i else -1.0) + way * randf_range(4.0, 6.0)
			on.bit(Kit.NEEDLE, by, -way * randf_range(4.0, 9.0), Vector2(0.05, 0.04), 0.28, [Ink.BALI, Ink.BALI_LINEN, Ink.BALI_OLIVE][randi() % 3], 0.15, {"lie": Kit.ALONG, "long": randf_range(4.0, 7.0)})
		return
	var far: float = on.far_big(at)
	var from := at + out * randf_range(0.10, 0.42) - way * randf_range(0.6, 2.2)
	on.strip(from - way * randf_range(0.8, 1.9), from, Vector2(0.02, 0.11) * far, 0.24, Ink.BALI, 0.3, {"style": Kit.GUST})
	_chaff(at - way * 1.2, out, 1, 1.6, 0.034 * far, 0.35, 0.3)


## The point meets somebody in full flight: his strongest ordinary hit. way, side, own, me
func bali_leap_hit(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var far: float = on.far_big(at)
	if m.me:
		on.jolt(at, 0.6, 6.0)
		return
	var thin := 0.65 if m.own else 1.0
	var big: float = _own_big(at) if m.own else far
	var heavy: float = m.get("heavy", 1.0)
	_through(at, way, m.own, (3.6 if m.own else 4.2) * big * heavy, (0.34 if m.own else 0.55) * big * heavy, 0.32)
	_split(at, way, 7, (1.6 if m.own else 1.7) * big * heavy, 0.17 * big * thin, 0.28, -0.12 if m.own else 0.75)
	_press(at, way, 13, 10.5, 0.07 * big * thin, 0.32)
	_chaff(at + way * 0.8, way, 9, 11.0, 0.06 * far * thin, 0.42, 0.25)
	var floor_: Vector3 = on.floor_at(at, 3.0)
	_dust(floor_ + way * 0.3, (way * Vector3(1, 0, 1)).normalized(), 6, 5.0, 0.7 * sqrt(far), 0.5, 0.35)
	on.jolt(at, 0.5, 8.0)


## Down again, sliding. at: his feet, way
func bali_slide(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (m.way * Vector3(1, 0, 1)).normalized()
	var across := way.cross(Vector3.UP)
	for i in 2:
		var foot := at + across * (0.15 if i else -0.15) + Vector3(0, 0.04, 0)
		on.strip(foot - way * 0.3, foot + way * (0.6 + 0.35 * i), Vector2(0.02, 0.12), 0.6, Ink.BALI_OLIVE, 0.0, {"run": 0.12})
	_dust(at + way * 0.2, way, 6, 3.6, 0.55, 0.5, 0.35, 0.3)
	_crumbs(at, way + Vector3(0, 0.6, 0), 5, 0.04, 3.0, 0.4)


# ---- the vault

## The butt of the spear goes into the ground. at: there, way: where he will go
func bali_plant(at: Vector3, m: Dictionary) -> void:
	var far: float = sqrt(on.far_big(at))
	on.mark(Kit.SPLIT, at, 0.85, 2.6, {"tint": Ink.BALI, "fill": 1.0}, func(p: Kit.Piece, f: float) -> void: p.put("fill", 1.0 - f * 6.0))
	_blade(at, at + Vector3(0, 2.7, 0) * far, 0.15 * far, 0.30)
	on.bit(Kit.BURST, at + Vector3(0, 0.1, 0), Vector3.ZERO, Vector2(0.25, 0.8) * far, 0.08, Ink.BALI_LINEN, 0.8)
	_crumbs(at, Vector3.UP - m.way * 0.3, 10, 0.075, 4.2, 0.6)
	for i in Vfx.some(8):
		var a := (i + randf() * 0.7) * TAU / 8.0
		_dust(at, Vector3(cos(a), 0, sin(a)), 1, 3.4, 0.6 * far, 0.55, 0.1, 0.5)
	on.jolt(at, 0.35, 7.0)


## Behind him on the way up, many times a second. at: his feet
func bali_rise(at: Vector3, m: Dictionary) -> void:
	var off := Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var far: float = on.far_big(at)
	on.strip(at + off - Vector3(0, randf_range(0.8, 1.5), 0), at + off + Vector3(0, 0.3, 0), Vector2(0.02, 0.13) * far, 0.24, Ink.BALI, 0.3, {"style": Kit.GUST})
	if m.early:
		on.bit(Kit.PUFF, at + off * 1.5, Vector3(0, 1.6, 0), Vector2(0.2, 0.55), 0.45, _ground(), 0.0, {"drag": 3.0, "spin": 0.6})
	_chaff(at + off, Vector3.UP, 1, 2.0, 0.032 * far, 0.5, 0.5, 5.0)


## The butt lets go of the ground and the pole springs straight: a tall blade of air up along his way. at: where it stood,
## to: how high he will come, way: level, where he goes
func bali_spring(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var far: float = on.far_big(at)
	var up := (to - at).normalized()
	_blade(at, to, 0.62 * far, 0.42, 0.0, Ink.BALI, 0.7)
	var across: Vector3 = up.cross(on.eye() - at).normalized()
	for i in 2:
		var off := across * (0.42 if i else -0.36) * far
		_blade(at + off * 0.5 + up * 0.3, at + off + up * at.distance_to(to) * (0.62 if i else 0.48), 0.26 * far, 0.32, 0.02, Ink.BALI, 0.4)
	_crumbs(at, up, 7, 0.07, 6.0, 0.3)
	_chaff(at + up * 0.4, up, 10, 9.0, 0.055 * far, 0.55, 0.25)
	_dust(at, -m.way, 5, 3.2, 0.7 * sqrt(far), 0.5, 0.6, 0.6)


## Something is drawn into the line of the shaft: at the top of the vault and before the throw. at: a place on it, way: along it
func bali_gather(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var axes := Kit.facing(way)
	var far: float = on.far_big(at) * (0.45 if m.own else 1.0)
	var a := randf() * TAU
	var out := axes.x * cos(a) + axes.z * sin(a)
	on.strip(at + out * (0.60 if m.own else 1.25) * far - way * (0.25 if m.own else 1.5), at + out * 0.06, Vector2(0.02, 0.11) * far, 0.18, Ink.BALI, 0.5, {"style": Kit.GUST})


## Over, and down. at: where he sets off, to: where the point comes down, seconds, side
func bali_dive(at: Vector3, m: Dictionary) -> void:
	var to: Vector3 = m.to
	var far: float = on.far_big(at.lerp(to, 0.7))
	# the whole line at once, thin: where, and that it is now
	on.strip(at, to, Vector2(0.012, 0.030) * far, m.seconds + 0.08, m.side, 0.0, {"style": Kit.SOLID})
	_press(at, (to - at).normalized(), 8, 5.0, 0.05 * far, 0.35)


## The point is in the ground. at: there, way: the way it came, hit: it went through somebody, side, own, stuck: seconds he stays
func bali_land(at: Vector3, m: Dictionary) -> void:
	var far: float = sqrt(on.far_big(at))
	var way: Vector3 = m.way
	var lit: float = 0.22 if m.hit else m.stuck
	on.mark(Kit.SPLIT, at, NEAR, 1.8, {"tint": Ink.BALI, "fill": 1.0}, func(p: Kit.Piece, f: float) -> void: p.put("fill", 1.0 - f * 1.8 / lit))
	var n := 14
	var turn := randf()
	for i in n: # earth thrown out along the ground, as far as it hurts and no further
		var a := (i + turn + randf_range(-0.25, 0.25)) * TAU / n
		var out := Vector3(cos(a), 0, sin(a))
		var foot: Vector3 = at + out * NEAR
		if MapData.terrain:
			foot = on.floor_at(foot + Vector3(0, 0.9, 0), 3.0)
			foot = at + (foot - at).limit_length(NEAR)
		if i % 2 == 0 or not Vfx.reduced:
			_blade(at + Vector3(0, 0.14, 0), foot + Vector3(0, 0.10, 0), 0.21 * far, randf_range(0.24, 0.36))
		if i % 2:
			_dust(at + out * 0.3, out, 1, 10.0, randf_range(0.7, 1.25) * far, 0.55, 0.15, 0.6)
		_crumbs(at + out * 0.2, out * 1.1 + Vector3(0, 0.8, 0), 2, 0.085, 5.4, 0.2)
	for i in Vfx.some(7): # and some back up the way he came
		var up := (-way + Vector3(0, 0.8, 0)).normalized()
		on.bit(Kit.PUFF + i % 2, at + up * 0.2, on.around(up, 0.22) * (1.5 + 1.5 * i), Vector2(0.3, 1.05 - 0.08 * i) * far, randf_range(0.45, 0.8), _ground(), 0.0, {"drag": 3.6, "spin": 0.5, "pull": 2.0})
	_crumbs(at, -way + Vector3(0, 1.0, 0), 7 if m.hit else 10, 0.10, 6.5, 0.4)
	_chaff(at + Vector3(0, 0.3, 0), Vector3.UP, 12, 5.0, 0.055 * far, 0.7, 0.8, 5.0)
	on.jolt(at, 1.0 if m.hit else 0.8, 16.0)
	if m.hit:
		var chest := at + Vector3(0, 1.0, 0)
		_split(chest, way, 9, 2.0 * far, 0.24 * far, 0.32, 0.2)
		_blade(chest - way * 2.6, at, 0.42 * far, 0.32)
		_press(chest, way, 16, 11.0, 0.075 * far, 0.36)


## The point does not come out: earth keeps falling off the shaft, many times a second. at: the foot of it
func bali_stuck(at: Vector3, _m: Dictionary) -> void:
	var off := Vector3(randf_range(-0.5, 0.5), randf_range(0.7, 1.7), randf_range(-0.5, 0.5))
	on.bit(Kit.PUFF + randi() % 2, at + off, Vector3(0, -0.5, 0), Vector2(0.10, 0.30), 0.4, _ground(), 0.0, {"pull": 2.0, "spin": 0.5})
	_crumbs(at + off * Vector3(0.5, 0.9, 0.5), Vector3.UP, 1, 0.03, 0.6)


## Out of the ground again. at, way: out of it
func bali_free(at: Vector3, m: Dictionary) -> void:
	_crumbs(at, m.way + Vector3(0, 0.5, 0), 6, 0.06, 3.6, 0.35)
	_dust(at, Vector3(m.way.x, 0, m.way.z), 3, 1.6, 0.5, 0.45)
	_blade(at, at + m.way * 1.3, 0.07, 0.16)


# ---- the spear out of his hands

## It leaves. at: the point as it goes, way, side, own, feet
func bali_throw(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	if m.own:
		_chaff(at + way * 1.5, way, 5, 9.0, 0.02, 0.22, 0.35)
		# the whole line at once, thick from beside his head to where it goes, and it thins out from behind
		var far_off: float = at.distance_to(m.to)
		var line: Vector3 = m.to - m.from # in two pieces, or the part that fills his view would be gone at once
		var first: Vector3 = m.from + line.normalized() * minf(4.0, line.length() * 0.5)
		on.strip(m.from, first + line.normalized() * 0.8, Vector2(0.15, 0.24), 0.30, Ink.BALI, 0.8, {"style": Kit.GUST})
		on.strip(first - line.normalized() * 0.6, m.to, Vector2(0.22, clampf(0.035 * far_off, 0.14, 0.80)), 0.42, Ink.BALI, 0.8, {"style": Kit.GUST})
		var axes := Kit.facing(way)
		for i in Vfx.some(4): # the air closes behind it: gusts that run away from him beside its way
			var a := i * TAU / 4.0 + randf_range(-0.3, 0.3)
			var off := (axes.x * cos(a) + axes.z * sin(a)) * randf_range(0.35, 0.6)
			on.strip(at + off + way * (1.6 + i * 0.7), at + off * 0.5 + way * (8.0 + 2.0 * i), Vector2(0.03, 0.14), 0.26, Ink.BALI, 0.3, {"run": 0.10, "style": Kit.GUST})
		on.jolt(at, 0.3, 6.0)
		return
	var far: float = on.far_big(at)
	var axes := Kit.facing(way)
	for i in Vfx.some(6): # torn open where it left his hand
		var a := (i + randf_range(-0.3, 0.3)) * TAU / 6.0
		var out := axes.x * cos(a) + axes.z * sin(a)
		on.strip(at + out * 0.2 * far, at + (out * 0.75 + way * 1.1) * randf_range(1.5, 2.6) * far, Vector2(0.05, 0.24) * far, 0.26, Ink.BALI, 0.5, {"style": Kit.GUST})
	_press(at, way, 14, 9.0, 0.08 * far, 0.36)
	_chaff(at, way, 10, 13.0, 0.07 * far, 0.40, 0.25)
	var flat := (way * Vector3(1, 0, 1)).normalized()
	_dust(m.feet, -flat, 7, 5.0, 0.9 * sqrt(far), 0.55)
	_dust(m.feet, flat, 6, 9.0, 0.8 * sqrt(far), 0.5, 0.15)
	on.jolt(at, 0.35, 9.0)


## Into somebody, and they stand where they are. at, way, feet: theirs, side: his crew's, me: into oneself, seconds: how long held
func bali_spear_in(at: Vector3, m: Dictionary) -> void:
	bali_leap_hit(at, m.merged({"heavy": 1.4}))
	on.mark(Kit.POINTS, m.feet, 0.95, m.seconds, {"tint": Ink.BALI, "crew": m.side}, func(p: Kit.Piece, f: float) -> void: p.put("fill", minf(1.0, f * 6.0) * 0.72))
	_crumbs(m.feet, Vector3.UP, 8, 0.08, 4.2, 0.8)
	var far: float = on.far_big(at)
	_row(m.feet, way_flat(m.way), 7, 0.75 * sqrt(far), 3.0 * far, 0.40 * far, 0.42)
	if m.me:
		on.jolt(at, 0.8, 6.0)
		return
	if not m.own: # the air it brought with it goes on through them, torn wide open
		var way: Vector3 = m.way
		var axes := Kit.facing(way)
		var n := Vfx.some(7)
		for i in n:
			var a := (i + randf_range(-0.3, 0.3)) * TAU / n
			var out := axes.x * cos(a) + axes.z * sin(a)
			on.strip(at + out * 0.25 * far - way * 0.3, at + (out * randf_range(0.8, 1.1) + way * 0.75) * randf_range(1.8, 3.0) * far, Vector2(0.08, 0.36) * far, randf_range(0.30, 0.42), Ink.BALI, 0.6, {"style": Kit.GUST})
	on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(0.9, 2.2) * far, 0.10, Ink.BALI_LINEN, 0.7)
	on.flash(at, Ink.BALI_LINEN, 2.0, 7.0, 0.18)
	_dust(m.feet, way_flat(m.way), 8, 7.5, 0.95 * sqrt(far), 0.6, 0.35)
	on.mark(Kit.SPLIT, m.feet, 1.5, m.seconds, {"tint": Ink.BALI, "fill": 1.0}, func(p: Kit.Piece, f: float) -> void: p.put("fill", 1.0 - f * 4.0))


## Into a wall, the ground or the cart. at, way: out of it, came, iron
func bali_spear_wall(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.way
	var far: float = on.far_big(at)
	on.bit(Kit.BURST, at + out * 0.1, Vector3.ZERO, Vector2(0.35, 0.95) * far, 0.08, Ink.BALI_LINEN, 0.8)
	_split(at + out * 0.05, out, 8, 1.7 * far, 0.24 * far, 0.32, 0.35)
	_press(at + out * 0.1, out, 12, 8.0, 0.07 * far, 0.34)
	on.jolt(at, 0.45, 9.0)
	if m.iron:
		on.slivers(at, out, 14, 9.0, 0.07 * far, 0.4, Ink.IRON, 0.7, 0.7, 12.0)
		return
	on.mark_on(Kit.SPLIT, at, out, 1.25, 4.0, {"tint": Ink.BALI, "fill": 1.0}, func(p: Kit.Piece, f: float) -> void: p.put("fill", 1.0 - f * 12.0))
	_crumbs(at + out * 0.06, out + Vector3(0, 0.3, 0), 11, 0.075, 4.6)
	for i in Vfx.some(6):
		on.bit(Kit.PUFF + i % 2, at + out * 0.1, on.around(out, 0.45) * (0.9 + 1.1 * i), Vector2(0.2, 0.75 - 0.07 * i) * sqrt(far), randf_range(0.4, 0.7), _ground(), 0.0, {"drag": 4.5, "spin": 0.5})


## His hand closes on the shaft. at: there
func bali_grip(at: Vector3, m: Dictionary) -> void:
	_press(at, m.way, 5, 2.6, 0.03, 0.22)


## Out again by hand. at: where it was in, way: towards him, from: somebody it hurts, own, me
func bali_out(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	if not m.from:
		_crumbs(at, way + Vector3(0, 0.3, 0), 6, 0.06, 3.4, 0.4)
		_dust(at, way * 0.6, 3, 1.5, 0.45, 0.4)
		return
	if m.me:
		on.jolt(at, 0.6, 6.0)
		return
	var far: float = on.far_big(at)
	var thin := 0.55 if m.own else 1.0
	if m.own: # out of them and along the shaft to his hand
		on.strip(at - way * 0.2, m.to, Vector2(0.34, 0.14), 0.26, Ink.BALI, 0.7, {"style": Kit.GUST})
	else:
		_blade(at + way * 0.1, at + way * 2.6, 0.30 * far, 0.28)
	_split(at, way, 8, 1.5 if m.own else 1.4 * far, 0.12 * far * thin, 0.28, 0.1 if m.own else 0.8)
	_press(at, way, 11, 8.5, 0.06 * far * thin, 0.30)
	_chaff(at, way + Vector3(0, 0.35, 0), 9, 7.0, 0.055 * far * thin, 0.45, 0.4)


## The cord goes tight and tears it loose. at: the point, from: his bracer, tied: where the cord is tied, out: of what it was in
func bali_torn(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (m.from - m.tied).normalized()
	on.strip(m.from, m.tied, Vector2(0.03, 0.05), 0.10, Ink.BALI_LINEN, 0.3, {"style": Kit.SOLID})
	_crumbs(at, way + Vector3(0, 0.6, 0), 7, 0.06, 4.0, 0.4)
	_dust(at, way * 0.5, 4, 2.0, 0.55, 0.45)
	_press(at, way, 7, 4.5, 0.045 * sqrt(on.far_big(at)), 0.28)


## Back in his hand. at: the hand, way: the way it came, own
func bali_home(at: Vector3, m: Dictionary) -> void:
	if m.own:
		_chaff(at, m.way, 3, 3.0, 0.012, 0.2, 0.6)
		return
	_press(at, m.way, 7, 4.0, 0.04 * on.far_big(at), 0.24)


# ---- bare hands: short, blunt, pale, no point anywhere

## A blow is out. at: where fist or foot is, way, kick, side, own
func bali_fist(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var big: float = 1.55 if m.kick else 1.0
	var far: float = 0.42 if m.own else on.far_big(at)
	# the air before the knuckles: a short broad press that goes as far as the blow does, from the side it comes from
	on.strip(m.from, m.to, (Vector2(0.10, 0.26) if m.own else Vector2(0.10, 0.30) * far) * (1.5 if m.kick else 1.0), 0.15, Ink.BALI, 0.35, {"style": Kit.PRESS})
	if m.own:
		return
	var on_way: Vector3 = (m.to - at).normalized()
	var low := Vector3(0, -0.13 * big * far, 0) # whose it is: a short needle under it
	_blade(at + low + on_way * 0.05, (m.to as Vector3) + low, 0.07 * big * far, 0.13, 0.0, m.side, 0.0)
	if m.kick:
		_dust(at, way, 2, 2.0, 0.4, 0.3, 0.3)


## A fist lands. at, way, own, me
func bali_fist_hit(at: Vector3, m: Dictionary) -> void:
	if m.me:
		return
	_thump(at, m.way, 1.0, m.own, m.get("aside", 1.0))


## A foot lands, and they go back. at, way, own, me, feet: theirs
func bali_kick_hit(at: Vector3, m: Dictionary) -> void:
	if m.me:
		on.jolt(at, 0.5, 6.0)
		return
	var way: Vector3 = m.way
	if m.get("fly", false): # all his weight is behind it
		on.strip(at - way * 1.9, at - way * 0.25, Vector2(0.10, 0.52) * on.far_big(at), 0.20, Ink.BALI, 0.4, {"style": Kit.PRESS})
	_thump(at, way, 1.7, m.own)
	var flat := (way * Vector3(1, 0, 1)).normalized()
	var floor_: Vector3 = on.floor_at(at, 3.0)
	_dust(floor_ + flat * 0.3, flat, 6, 5.0, 0.6, 0.5, 0.25)
	for i in 2: # their heels
		var heel := floor_ + flat.cross(Vector3.UP) * (0.15 if i else -0.15) + Vector3(0, 0.04, 0)
		on.strip(heel, heel + flat * 1.2, Vector2(0.12, 0.03), 0.6, Ink.BALI_OLIVE, 0.0, {"run": 0.15})
	on.jolt(at, 0.4, 7.0)


## Something blunt: cloth and dust beaten out flat across the blow.
func _thump(at: Vector3, way: Vector3, big: float, own: bool, aside := 0.0) -> void:
	var far: float = on.far_big(at) * (0.8 if own else 1.0)
	at -= way * 0.32 # before their clothes, not in them
	on.bit(Kit.SPLAT, at, Vector3.ZERO, Vector2(0.18, 0.34) * big * far, 0.09, Ink.BALI_LINEN, 0.25)
	var axes := Kit.facing(way)
	# short thick stubs, cut off square: what the spear's splinters are not. They fan out to the side the blow was going,
	# left hand to the right and right hand to the left; a foot drives them up. The middle one is the longest.
	var flat := (way * Vector3(1, 0, 1)).normalized()
	var to := (flat.cross(Vector3.UP) * -signf(aside) + Vector3(0, 0.25, 0)).normalized() if aside else Vector3.UP
	var over := to.cross(way).normalized()
	for i in 3:
		var step := i - 1.0
		var out := (to + over * step * (0.5 if aside else 0.75) - way * 0.15).normalized()
		var near := (0.42 if aside else 0.40) * far
		var long := near * (1.62 - 0.22 * absf(step)) * randf_range(0.95, 1.05)
		on.strip(at + out * near, at + out * long, Vector2(0.045, 0.075) * sqrt(big) * far, 0.12, Ink.BALI_LINEN if int(step) % 2 else Ink.BALI, 0.0, {"style": Kit.SOLID})
	var n := roundi(6 * big)
	for i in Vfx.some(n):
		var a := (i + randf_range(-0.3, 0.3)) * TAU / n
		var out := axes.x * cos(a) + axes.z * sin(a)
		on.bit(Kit.PUFF + i % 2, at + out * 0.10, out * randf_range(2.4, 4.6) * sqrt(big) + way * 0.6, Vector2(0.10, 0.18 if i % 2 else 0.28) * big * far, randf_range(0.18, 0.32), Ink.BALI_LINEN if i % 2 else _ground().lightened(0.15), 0.1 if i % 2 else 0.0, {"drag": 6.0, "spin": 2.0})
