extends RefCounted
## Anka: dark scrap metal and thin cold arcs of mint between magnet and iron, stone chips and grey dust from her left
## arm. Heavy: the ground answers. The light is always a jagged line or runs in a crack, never a glow and never round.
## What lasts (the field, the scrap on her hammer, the 2 s she lies there) is in vfx/show_anka.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["anka_swing", "anka_hit", "anka_wall", "anka_break",
		"anka_lift", "anka_hook", "anka_full", "anka_blast", "anka_puff", "anka_drop",
		"anka_lower", "anka_run", "anka_grab", "anka_drag", "anka_slam", "anka_stop", "anka_aside",
		"anka_falls", "anka_beat", "anka_restart", "anka_turns", "anka_rise"]
const REACH := 3.8 # metres, as abilities/anka_hammer.gd
const CONE := 20.0 # degrees to each side, as abilities/anka_magnet.gd
const FAR := 11.0

var on: Node3D


## One jagged arc that is there for a moment. wide: metres in its middle, jag: how far it strays, of its length
func _arc(a: Vector3, b: Vector3, wide: float, life: float, jag := 0.16, pieces := 4, late := 0.0, near := false, color := Ink.ANKA) -> void:
	var long := a.distance_to(b)
	var from := a
	for i in pieces:
		var f := (i + 1.0) / pieces
		var to := b if i == pieces - 1 else a.lerp(b, f) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * jag * long
		on.strip(from, to, Vector2(wide * sin(PI * lerpf(0.18, 0.92, float(i) / pieces)), wide * sin(PI * lerpf(0.18, 0.92, f))), life * randf_range(0.8, 1.2), color, 0.75, {"style": Kit.NEAR if near else Kit.SOLID, "late": late})
		from = to


## Arcs jumping out of a point, `long` metres, along `way` or all round when it is zero.
func _jumps(at: Vector3, way: Vector3, n: int, long: float, wide: float, life := 0.13, spread := 0.9, near := false) -> void:
	for i in Vfx.some(n):
		var out: Vector3 = on.around(way, spread if way != Vector3.ZERO else 1.0)
		_arc(at + out * long * 0.08, at + out * long * randf_range(0.55, 1.0), wide, life, 0.17, 4, randf() * 0.05, near)


## Plates, bolts, bars and shavings flying off.
func _junk(at: Vector3, way: Vector3, n: int, speed: float, size: float, floor_y: float, life := 1.3, wide := 0.8, more := {}) -> void:
	for i in Vfx.some(n):
		var v: Vector3 = on.around(way, wide if way != Vector3.ZERO else 1.0) * speed * randf_range(0.5, 1.1)
		on.scrap(i % 4, at + v * 0.02, v, size * randf_range(0.6, 1.3), life * randf_range(0.7, 1.2), Ink.ANKA_IRON, floor_y, more)


func _cracks(at: Vector3, radius: float, life: float, out := Vector3.UP, late := 0.0) -> void:
	var set_ := {"tint": Ink.ANKA}
	var change := func(p: Kit.Piece, f: float) -> void:
		p.put("fill", minf(1.0, 0.30 + f * life * 9.0))
		p.put("age", clampf((f - 0.55) / 0.45, 0.0, 1.0))
	if out == Vector3.UP:
		on.mark(Kit.CRACKS, at, radius, life, set_, change, late)
	else:
		on.mark_on(Kit.CRACKS, at, out, radius, life, set_, change, late)


# ---- the hammer

## The blow, exactly as wide and as far as it hits. place: her eyes, turn: 1 from her right to her left, -1 back
func anka_swing(_at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var turn: float = m.get("turn", 1.0)
	var place: Transform3D = m.place
	var low := -0.62 if own else -0.42
	var lean := Basis(Vector3.BACK, -0.12 * turn) * Basis.from_scale(Vector3(turn, 1, 1))
	var goes := func(p: Kit.Piece, f: float) -> void: # as it lands it is halfway round, then the tail lets go
		p.put("span", Vector2(clampf((f - 0.24) * 1.35, 0.0, 0.94), clampf(0.55 + f * 2.6, 0.0, 1.0) + 0.02))
		p.put("age", clampf((f - 0.30) / 0.70, 0.0, 1.0))
	var set_ := {"tint": Ink.ANKA_DARK, "lip": Color(Ink.ANKA, 0.03), "full": 0.55 if own else 0.92, "tile": Vector2(1.3, 0.9), "heat": -2.0, "thin": -1.0 if own else 0.0}
	on.sheet("heavy_own" if own else "heavy", place * Transform3D(lean * Basis.from_scale(Vector3.ONE * REACH), Vector3(0, low, 0)), 0.30 if own else 0.36, set_, goes)
	# a second stroke under it, whose edge says whose it is
	on.sheet("heavy_own" if own else "heavy", place * Transform3D(lean * Basis.from_scale(Vector3.ONE * REACH * 0.80), Vector3(0, low - 0.10, 0)), 0.26,
			{"tint": Ink.ANKA_IRON, "lip": Color(m.side, 0.035), "full": 0.35 if own else 0.62, "tile": Vector2(1.8, 1.3), "heat": -2.0, "thin": -1.0 if own else 0.0}, goes, 0.02)
	var feet: Vector3 = on.floor_at(place.origin)
	for i in 5: # the ground is swept along under it
		var a := deg_to_rad(lerpf(42.0, -50.0, i / 4.0)) * turn
		var out: Vector3 = (place.basis * Vector3(sin(a), 0, -cos(a)) * Vector3(1, 0, 1)).normalized()
		var along: Vector3 = out.cross(Vector3.UP) * -turn
		on.bit(Kit.PUFF + i % 2, feet + out * 3.0 + Vector3(0, 0.12, 0), along * 2.2 + out * 0.8 + Vector3(0, 0.4, 0), Vector2(0.2, 0.42 if own else 0.75), 0.45, Ink.DUST, 0.0, {"drag": 3.2, "spin": 0.5, "late": 0.02 * i})
	var end: Vector3 = place * Vector3(-0.75 * REACH * turn, low, -0.62 * REACH)
	for i in Vfx.some(2 if own else 5):
		on.scrap(Kit.SHAVING, end, on.around(place.basis * Vector3(-1.0 * turn, 0.15, 0.2), 0.4) * randf_range(3.0, 6.0), 0.10 if own else 0.18, 0.8, Ink.ANKA_IRON, feet.y, {"glow": 0.8})


## It meets somebody. at: on them, way: where the blow goes, own: she herself sees it
func anka_hit(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.FORWARD)
	var own: bool = m.get("own", false)
	var far: float = on.far_big(at)
	var k := 0.7 if own else 1.0
	on.pop(at, 0.9 * k, Ink.BONE, 0.10)
	for i in Vfx.some(6): # the weight goes through them
		on.bit(Kit.SMEAR, at + way * 0.2, on.around(way, 0.35) * randf_range(7.0, 13.0), Vector2(0.24, 0.10) * far * k, randf_range(0.18, 0.30), Ink.ANKA_IRON if i % 3 else m.get("side", Ink.BONE), 0.0 if i % 3 else 0.3, {"lie": Kit.ALONG, "long": 3.4, "drag": 6.0})
	_jumps(at, Vector3.ZERO, 7, 1.15 * k * sqrt(far), 0.040 * sqrt(far), 0.18)
	var feet: Vector3 = on.floor_at(at)
	_junk(at, way + Vector3(0, 0.4, 0), 4, 5.0, 0.13 * k, feet.y, 1.0)
	on.puffs(feet, 6, 0.45, 0.65 * k, 0.5, Ink.DUST, 2.4, 0.3)
	if own:
		on.jolt(at, 0.45, 8.0)


## It goes through a wall or into the floor. at: where it bites deepest, way: out of the wall, line: the places it tears along
func anka_wall(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.get("way", Vector3.UP)
	var own: bool = m.get("own", false)
	var line: Array = m.get("line", [])
	var far: float = sqrt(on.far_big(at))
	_cracks(at, 1.35, 2.6, out)
	for i in line.size() - 1: # the furrow, and the light that is still in it for a moment
		var deep := sin(PI * (i + 0.5) / line.size())
		var stray := out.cross(line[i + 1] - line[i]).normalized() * randf_range(-0.09, 0.09)
		on.strip(line[i].lerp(line[i + 1], -0.35) + out * 0.025 + stray, line[i].lerp(line[i + 1], randf_range(1.0, 1.5)) + out * 0.025 - stray, Vector2(0.16, 0.12) * deep, 1.5, Color("1b1f22"), 0.0)
		_arc(line[i] + out * 0.05, line[i + 1] + out * 0.05, 0.030 * far, 0.20, 0.10, 3)
	on.pop(at + out * 0.1, 0.9 if own else 1.3, Ink.BONE, 0.10)
	var floor_: float = on.floor_at(at + out * 0.3).y
	for i in Vfx.some(15):
		on.chunk((line[randi() % line.size()] if line and i % 2 else at) + out * 0.1, on.around(out + Vector3(0, 0.35, 0), 0.7) * randf_range(2.0, 6.0), randf_range(0.06, 0.22), randf_range(0.8, 1.4), Ink.STONE, floor_)
	for i in Vfx.some(9):
		var from: Vector3 = line[randi() % line.size()] if line and i % 2 else at
		on.bit(Kit.PUFF + i % 2, from + out * 0.15, on.around(out, 0.8) * randf_range(1.2, 3.4), Vector2(0.25, randf_range(0.5, 0.95)) * far, randf_range(0.45, 0.8), Ink.DUST, 0.0, {"drag": 3.4, "spin": 0.5})
	if own:
		on.jolt(at, 0.5, 7.0)


## Something built breaks open under it. at: its middle, on its near side
func anka_break(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.FORWARD)
	var own: bool = m.get("own", false)
	var far: float = on.far_big(at)
	var k := 0.75 if own else 1.0
	on.pop(at, 2.6 * k, Ink.BONE, 0.14)
	var across := way.cross(Vector3.UP).normalized()
	for s: float in [-1.0, 1.0]: # it splits, from corner to corner
		var half := (across * s * 0.9 + Vector3(0, 0.75, 0)) * 0.95 * k
		_arc(at - half - way * 0.1, at + half - way * 0.1, 0.11 * sqrt(far) * k, 0.26, 0.09, 6)
	var feet: Vector3 = on.floor_at(at)
	_junk(at, -way * 0.7 + Vector3(0, 0.8, 0), 9, 6.0, 0.28 * k, feet.y, 1.7, 0.9)
	_junk(at, way + Vector3(0, 0.3, 0), 7, 8.0, 0.24 * k, feet.y, 1.5, 0.7)
	_jumps(at, Vector3.ZERO, 7, 1.5 * k, 0.04 * sqrt(far), 0.18)
	on.puffs(feet, 9, 0.7, 1.0, 0.7, Ink.DUST, 3.0, 0.7)
	_cracks(feet, 1.2 if own else 1.9, 1.7 if own else 2.8)
	on.jolt(at, 0.6 if own else 0.35, 9.0)


# ---- the magnet

## The arcs wake between the two faces. at: the head
func anka_lift(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	_jumps(at, Vector3.ZERO, 4 if own else 7, 0.30 if own else 0.75, 0.007 if own else 0.030, 0.16, 1.0, own)
	if not own:
		var feet: Vector3 = on.floor_at(at)
		on.puffs(feet, 5, 0.5, 0.4, 0.4, Ink.DUST, 0.8, 0.8)


## A shot bends in. from: where it still flew straight, aside: how it swings out
func anka_hook(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var from: Vector3 = m.from
	var aside: Vector3 = m.get("aside", Vector3.UP * 0.4)
	var far := 1.0 if own else sqrt(on.far_big(at))
	var last := from
	const PIECES := 7
	for i in PIECES: # the way it was dragged
		var f := (i + 1.0) / PIECES
		var to := from.lerp(at, f * f * 0.5 + f * 0.5) + aside * sin(PI * f)
		on.strip(last, to, Vector2(0.020, 0.024) * (0.5 if own else 1.0 + f) * far, 0.20, Ink.ANKA, 0.8, {"style": Kit.NEAR if own else Kit.SOLID, "late": f * 0.05})
		last = to
	_arc(at, from + aside * 0.3, (0.010 if own else 0.032) * far, 0.12, 0.13, 6, 0.0, own)
	_jumps(at, Vector3.ZERO, 2 if own else 4, 0.22 if own else 0.5, (0.007 if own else 0.028) * far, 0.12, 1.0, own)
	if not own:
		on.pop(at, 0.55, Ink.BONE, 0.08)


## It holds all it can: nothing more is caught, and everyone sees it.
func anka_full(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	if own:
		_jumps(at, Vector3.ZERO, 7, 0.42, 0.010, 0.22, 1.0, true)
		return
	on.pop(at, 1.7, Ink.ANKA, 0.12)
	_jumps(at, Vector3.ZERO, 11, 1.7, 0.055 * sqrt(on.far_big(at)), 0.24)
	on.puffs(on.floor_at(at), 7, 0.7, 0.55, 0.5, Ink.DUST, 2.2, 0.3)


## All of it goes out again, as wide and as far as it hits. at: the head, way: where she looks, force: 0..1
func anka_blast(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var force: float = m.get("force", 1.0)
	var eye: Vector3 = m.get("eye", at)
	var axes: Basis = on.facing(way)
	var floor_: float = on.floor_at(at, 6.0).y
	var ray := func(off: float, round_: float) -> Vector3: return (axes * Vector3(sin(off) * cos(round_), cos(off), sin(off) * sin(round_))).normalized()
	const DRAG := 3.2
	var n := Vfx.some(roundi(lerpf(12.0, 44.0, force)))
	for i in n:
		var off := deg_to_rad(CONE) * sqrt(lerpf(0.10 if own else 0.01, 1.0, (i + randf()) / n))
		var v: Vector3 = ray.call(off, i * 2.399 + randf() * 0.4)
		var goes := FAR * randf_range(0.45, 1.0) * DRAG / (1.0 - exp(-DRAG * 0.6))
		on.scrap(i % 4, at.lerp(eye, 0.3) + v * 0.4, v * goes, randf_range(0.10, 0.24) * lerpf(0.8, 1.3, force) * (0.8 if own else 1.0), randf_range(0.9, 1.7), Ink.ANKA_IRON, floor_,
				{"drag": DRAG, "pull": 5.0, "glow": 0.9 if i % 3 == 0 else 0.35, "late": randf() * 0.05, "spin": randf_range(12, 30)})
	for i in Vfx.some(roundi(lerpf(9.0, 22.0, force))): # what is too fast to be seen: strokes along the edge of the cone, fewer inside
		var edge := i % 3 != 2
		var v: Vector3 = ray.call(deg_to_rad(CONE) * (1.0 if edge else randf_range(0.35, 0.8)), i * TAU / 9.0 + randf() * 0.5)
		var a := eye + v * randf_range(0.5, 1.6)
		var b := eye + v * FAR * randf_range(0.7, 1.0)
		if own: # a line that runs out of her own eye is a point to her: these start outside and run in on where it goes
			v = ray.call(deg_to_rad(randf_range(24.0, 32.0)), i * TAU / 9.0 + randf() * 0.5)
			a = eye + v * randf_range(1.9, 2.8)
			b = eye + v.slerp(way, 0.62) * FAR * randf_range(0.6, 0.9)
		on.strip(a, b, (Vector2(0.022, 0.045) if own else Vector2(0.05, 0.07)) * lerpf(0.7, 1.2, force), randf_range(0.16, 0.30),
				m.side if i % 6 == 0 else Ink.ANKA if i % 3 == 0 else Ink.ANKA_IRON, 0.5 if i % 3 == 0 else 0.0, {"run": 0.07})
	var flat := (way * Vector3(1, 0, 1)).normalized()
	for i in Vfx.some(roundi(6.0 + 7.0 * force)): # the ground under it
		var d := lerpf(1.5, FAR * 0.9, i / 12.0)
		var place: Vector3 = at + flat * d + flat.cross(Vector3.UP) * randf_range(-1, 1) * d * 0.34
		on.bit(Kit.PUFF + i % 2, Vector3(place.x, floor_ + 0.15, place.z), flat * 3.5 + Vector3(0, 0.6, 0), Vector2(0.3, randf_range(0.7, 1.2)) * lerpf(0.7, 1.1, force), randf_range(0.5, 0.9), Ink.DUST, 0.0, {"drag": 2.8, "spin": 0.5, "late": d * 0.012})
	if own:
		_jumps(at, way, 5, 0.7, 0.010, 0.16, 0.5, true)
	else:
		on.pop(at + way * 0.4, 1.4 + 1.6 * force, Ink.BONE, 0.11)
		_jumps(at, way, 6 + roundi(6 * force), 1.4 + 1.6 * force, 0.045, 0.18, 0.5)
		var wide := 1.0 + 1.6 * force
		on.sheet("bowl", Transform3D(axes, at), 0.24, {"tint": Ink.ANKA_IRON, "full": 0.30, "tile": Vector2(5, 1), "heat": -2.0, "lip": Color(m.side, 0.04)}, func(p: Kit.Piece, f: float) -> void:
			var g := 1.0 - (1.0 - f) ** 2.6
			p.at(Transform3D(axes * Basis.from_scale(Vector3(0.3 + wide * g * 0.7, 0.4 + wide * 1.1 * g, 0.3 + wide * g * 0.7)), at + way * wide * 1.2 * g)))
	on.jolt(at, 0.25 + 0.55 * force, 11.0)


## An empty one: a cough of dust and a few shavings.
func anka_puff(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	for i in 3:
		on.bit(Kit.PUFF + i % 2, at + way * 0.3, on.around(way, 0.35) * randf_range(1.5, 3.0), Vector2(0.10, 0.28 if own else 0.5), 0.35, Ink.DUST, 0.0, {"drag": 4.0, "spin": 0.6})
	for i in 3:
		on.scrap(Kit.SHAVING, at, on.around(way, 0.4) * randf_range(1.5, 3.0), 0.07 if own else 0.14, 0.7, Ink.ANKA_IRON, on.floor_at(at).y, {"glow": 0.4})
	_jumps(at, way, 2, 0.25 if own else 0.5, 0.007 if own else 0.022, 0.10, 0.6, own)


## Broken off: the light goes out of it. The scrap itself is let go of in vfx/show_anka.gd.
func anka_drop(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	_jumps(at, Vector3.DOWN, 3 if own else 6, 0.4 if own else 1.0, 0.007 if own else 0.026, 0.22, 0.7, own)
	on.puffs(on.floor_at(at), 5, 0.4, 0.5, 0.5, Ink.DUST, 1.4, 0.3)


# ---- the charge

## Her stone shoulder goes down: a warning. at: her feet, way: where she will run
func anka_lower(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var right := way.cross(Vector3.UP)
	var far: float = 1.0 if own else on.far_big(at)
	for s: float in [-1.0, 1.0]: # the way she will come
		on.strip(at + right * s * 0.62 + way * (1.3 if own else 0.6) + Vector3(0, 0.05, 0), at + right * s * 0.62 + way * 4.2 + Vector3(0, 0.05, 0), Vector2(0.15, 0.05) * far, 0.42, m.side, 0.2, {"run": 0.24})
		on.bit(Kit.PUFF, at + right * s * 0.25 - way * 0.3 + Vector3(0, 0.1, 0), -way * 2.4 + Vector3(0, 0.5, 0), Vector2(0.15, 0.7) * far, 0.55, Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.5})
	if own:
		return
	var arm := at + Vector3(0, 1.25, 0) + way * 0.45 - right * 0.30 # the light in it wakes
	_jumps(arm, Vector3.ZERO, 6, 0.75 * sqrt(far), 0.036 * sqrt(far), 0.20)
	for i in Vfx.some(9): # grit runs off the arm
		on.chunk(at + Vector3(0, 1.35, 0) + way * 0.25 - right * 0.35, on.around(Vector3.DOWN * 0.2 - way * 0.4, 0.7) * randf_range(0.6, 1.8), randf_range(0.03, 0.09), 0.9, Ink.ANKA_STONE, at.y)
	_cracks(at, 0.9, 1.4)


## One of her heavy steps. at: the foot, way: where she runs
func anka_run(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var far: float = 1.0 if own else on.far_big(at)
	_cracks(at, 0.6 if own else 0.85, 0.9 if own else 1.6)
	for i in 3 if own else 5:
		on.bit(Kit.PUFF + i % 2, at - way * 0.3 + Vector3(randf_range(-0.3, 0.3), 0.12, randf_range(-0.3, 0.3)), -way * randf_range(0.8, 2.6) + Vector3(0, randf_range(0.5, 1.4), 0), Vector2(0.15, randf_range(0.3, 0.5)) if own else Vector2(0.25, randf_range(0.8, 1.25)) * far, randf_range(0.45, 0.75) * (1.0 if own else 1.3), Ink.DUST, 0.0, {"drag": 2.6, "spin": 0.5})
	for i in Vfx.some(6):
		on.chunk(at + Vector3(0, 0.08, 0), on.around(Vector3.UP - way * 0.7, 0.6) * randf_range(1.8, 4.2), randf_range(0.03, 0.08) if own else randf_range(0.06, 0.17) * far, randf_range(0.6, 1.0), Ink.STONE, at.y)
	on.jolt(at, 0.30 if own else 0.22, 9.0)


## She takes somebody along. at: on them
func anka_grab(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var k := 0.6 if m.get("own", false) else 1.0
	on.pop(at, 1.9 * k, Ink.BONE, 0.12)
	_jumps(at, Vector3.ZERO, 5, 0.9 * k, 0.034)
	for i in Vfx.some(9): # stone against them
		on.chunk(at, on.around(way * 0.4 + Vector3(0, 0.5, 0), 0.9) * randf_range(2.5, 6.0), randf_range(0.04, 0.13) * k, randf_range(0.7, 1.2), Ink.ANKA_STONE, on.floor_at(at).y)
	for i in Vfx.some(5):
		on.bit(Kit.SMEAR, at, on.around(way, 0.4) * randf_range(7.0, 12.0), Vector2(0.22, 0.07) * k * on.far_big(at), randf_range(0.18, 0.3), m.side, 0.3, {"lie": Kit.ALONG, "long": 3.4, "drag": 6.0})
	on.jolt(at, 0.5, 8.0)


## Their heels tear along the ground. at: their feet
func anka_drag(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var right := way.cross(Vector3.UP)
	for s: float in [-0.18, 0.18]:
		on.strip(at + right * s - way * 1.1 + Vector3(0, 0.03, 0), at + right * s + Vector3(0, 0.03, 0), Vector2(0.10, 0.08), 0.9, Color("1b1e20"), 0.0, {"style": Kit.SOLID})
		on.bit(Kit.PUFF, at + right * s * 2.0 + Vector3(0, 0.1, 0), right * signf(s) * 1.4 - way * 0.5 + Vector3(0, 0.5, 0), Vector2(0.14, 0.55), 0.45, Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.6})


## Into a wall with somebody between, or alone, or into something built. at: where, out: off the wall, wall: there is
## one to crack, with: somebody was between
func anka_slam(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.out
	var own: bool = m.get("own", false)
	var hard: bool = m.get("with", false)
	var k := (1.0 if hard else 0.75)
	var near := 0.6 if own else 1.0
	var far: float = sqrt(on.far_big(at))
	var feet: Vector3 = on.floor_at(at + out * 0.4)
	var side_: Vector3 = on.facing(out).x
	if m.get("wall", false):
		_cracks(at + out * 0.02, 2.7 * k, 5.0, out)
		for i in 3: # the blow runs out over the wall in broken strokes, never a whole hoop
			var from := i * 0.33 + randf() * 0.08
			var size_ := randf_range(0.8, 1.1)
			on.sheet("ring", Transform3D(on.facing(out), at + out * 0.12), 0.24, {"tint": Ink.DUST, "full": 0.6, "tile": Vector2(7, 1), "heat": 0.4, "span": Vector2(from, from + randf_range(0.14, 0.24))}, func(p: Kit.Piece, f: float) -> void:
				p.at(Transform3D(on.facing(out) * Basis.from_scale(Vector3.ONE * size_ * (0.5 + 2.3 * k * (1.0 - (1.0 - f) ** 3))), at + out * 0.12)))
		for i in Vfx.some(roundi(16 * k)): # dust shot out of the joints
			var a := i * TAU / 16.0 + randf() * 0.3
			var way := side_ * cos(a) + side_.cross(out) * sin(a)
			on.strip(at + way * randf_range(0.7, 1.2) * k + out * 0.10, at + way * randf_range(1.9, 3.4) * k + out * randf_range(0.10, 0.5), Vector2(0.03, 0.20) * near * far, randf_range(0.22, 0.40), m.side if i % 5 == 0 else Ink.DUST, 0.3, {"run": 0.20})
	_cracks(feet, 2.4 * k, 4.0)
	on.pop(at + out * 0.2, 3.4 * k * near, Ink.BONE, 0.14)
	on.bit(Kit.STAR, at + out * 0.25, Vector3.ZERO, Vector2(1.6, 3.4) * k * near * far, 0.13, Ink.BONE, 1.0, {"seed": 0.0})
	for i in Vfx.some(roundi(8 * k)): # light breaks out along the cracks, close to the wall
		var a := i * TAU / 8.0 + randf() * 0.5
		var way := (side_ * cos(a) + side_.cross(out) * sin(a)).normalized()
		_arc(at + way * 0.3 + out * 0.08, at + way * randf_range(1.4, 2.4) * k + out * 0.10, 0.075 * near * far, 0.24, 0.13, 5)
	for i in Vfx.some(roundi(20 * k)): # the wall comes down in pieces
		var from := at + side_ * randf_range(-1.1, 1.1) * k + Vector3(0, randf_range(-0.5, 1.2), 0) + out * 0.15
		on.chunk(from, on.around(out + Vector3(0, 0.45, 0), 0.75) * randf_range(2.0, 7.5) * (0.7 if own else 1.0), randf_range(0.10, 0.36) * k * near * (1.0 if own else far), randf_range(1.2, 2.2), Ink.STONE if i % 3 else Ink.ANKA_STONE, feet.y)
	for i in Vfx.some(roundi(12 * k)):
		var a := i * TAU / 12.0
		var way := (side_ * cos(a) + side_.cross(out) * sin(a)).normalized()
		on.bit(Kit.PUFF + i % 2, at + way * 0.5 + out * 0.3, way * randf_range(2.0, 4.5) + out * randf_range(0.6, 2.4), Vector2(0.4, randf_range(1.0, 1.7) * (0.7 if own else 1.0)) * k, randf_range(0.7, 1.3), Ink.DUST, 0.0, {"drag": 2.8, "spin": 0.4})
	on.puffs(feet, 9, 0.8, 1.2, 0.9, Ink.DUST, 3.4, 0.5)
	on.jolt(at, 1.0 if hard else 0.7, 16.0)


## She stops: her heels dig in. at: her feet
func anka_stop(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var right := way.cross(Vector3.UP)
	for s: float in [-0.28, 0.28]:
		on.strip(at + right * s - way * 1.5 + Vector3(0, 0.03, 0), at + right * s + way * 0.15 + Vector3(0, 0.03, 0), Vector2(0.06, 0.20), 1.4, Color("1b1e20"), 0.0, {"style": Kit.SOLID})
	for i in 7: # the dust she brought overtakes her
		on.bit(Kit.PUFF + i % 2, at + way * 0.3 + right * randf_range(-0.6, 0.6) + Vector3(0, 0.15, 0), way * randf_range(1.5, 4.0) + right * randf_range(-1.2, 1.2) + Vector3(0, 0.5, 0), Vector2(0.25, randf_range(0.6, 1.1) * (0.7 if m.get("own", false) else 1.0)), randf_range(0.5, 0.9), Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.5})
	on.rubble(at + way * 0.4, 7, 0.09, 4.0, Ink.STONE, at.y, 0.7, {"way": way + Vector3(0, 0.8, 0)})


## Somebody she only brushes. at: on them, way: where they are pushed
func anka_aside(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var k := 0.6 if m.get("own", false) else 1.0
	var far: float = sqrt(on.far_big(at))
	var hit := at - way * 0.25
	var floor_: Vector3 = on.floor_at(at)
	on.pop(hit, 1.7 * k * far, Ink.BONE, 0.12)
	_jumps(hit, Vector3.ZERO, 4, 0.8 * k * far, 0.034 * far)
	for i in Vfx.some(7): # thrown off sideways: strokes, not splashes, they would pass for blood
		var to: Vector3 = on.around(way + Vector3(0, 0.1, 0), 0.3)
		var from := hit + Vector3(0, randf_range(-0.6, 0.4), 0)
		on.strip(from + to * 0.2, from + to * randf_range(1.2, 2.2), Vector2(0.02, 0.09) * k * far, randf_range(0.18, 0.30), m.side if i % 3 == 0 else Ink.DUST, 0.3, {"run": 0.16})
	for i in Vfx.some(10): # stone off her arm
		on.chunk(hit, on.around(way + Vector3(0, 0.6, 0), 0.7) * randf_range(2.5, 5.5), randf_range(0.05, 0.13) * k * far, randf_range(0.7, 1.2), Ink.ANKA_STONE, floor_.y)
	for s: float in [-0.16, 0.16]: # their heels, sideways
		on.strip(floor_ + way.cross(Vector3.UP) * s + Vector3(0, 0.03, 0), floor_ + way.cross(Vector3.UP) * s + way * 1.3 + Vector3(0, 0.03, 0), Vector2(0.05, 0.11), 1.0, Color("1b1e20"), 0.0, {"style": Kit.SOLID})
	for i in Vfx.some(6):
		on.bit(Kit.PUFF + i % 2, floor_ + way * i * 0.22 + Vector3(0, 0.15, 0), way * randf_range(1.5, 3.5) + Vector3(0, randf_range(0.4, 1.2), 0), Vector2(0.2, randf_range(0.6, 0.95)) * k, randf_range(0.45, 0.8), Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.5})
	on.jolt(at, 0.3, 7.0)


# ---- down, and up again

## So much steel comes down. at: the ground under what hits it, size: 0..1
func anka_falls(at: Vector3, m: Dictionary) -> void:
	var size: float = m.get("size", 1.0)
	on.puffs(at, 5 + roundi(6 * size), 0.4 + 0.4 * size, 0.5 + 0.5 * size, 0.5 + 0.35 * size, Ink.DUST, 1.8 + 1.8 * size, 0.3)
	on.rubble(at, 3 + roundi(5 * size), 0.05 + 0.05 * size, 2.6, Ink.STONE, at.y, 0.9)
	_cracks(at, 0.7 + 0.8 * size, 2.4)
	on.jolt(at, 0.3 * size, 9.0)


## Her heart tries. at: the light in her chest
func anka_beat(at: Vector3, m: Dictionary) -> void:
	var soft: float = m.get("size", 1.0)
	if m.get("own", false): # low in her own view, out to the sides
		for s: float in [-1.0, 1.0]:
			_arc(at + m.right * s * 0.05, at + m.right * s * 0.75 * soft + Vector3(0, 0.05, 0), 0.012 * soft, 0.18, 0.10, 6, 0.0, true)
		return
	var far: float = sqrt(on.far_big(at))
	_jumps(at, Vector3.UP, 5, 0.65 * soft * far, 0.034 * soft * far, 0.18, 1.1)


## She pressed it: the whole ring shows how far to go. at: where she lies
func anka_restart(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 6.0, 0.55, Ink.DUST, m.side)
	_jumps(at + Vector3(0, 0.4, 0), Vector3.UP, 8, 1.4, 0.045 * sqrt(on.far_big(at)), 0.22, 1.0)
	on.puffs(at, 8, 0.9, 0.7, 0.6, Ink.DUST, 2.2, 0.5)
	on.jolt(at, 0.3, 10.0)


## It turns over once: the ground jumps under her. size: 0..1, harder each time
func anka_turns(at: Vector3, m: Dictionary) -> void:
	var size: float = m.get("size", 0.5)
	var far: float = sqrt(on.far_big(at))
	for i in Vfx.some(5 + roundi(5 * size)):
		var a := i * 2.4 + randf()
		var out := Vector3(cos(a), 0, sin(a))
		_arc(at + Vector3(0, 0.35, 0) + out * 0.2, at + out * (0.9 + 1.5 * size) * randf_range(0.7, 1.0) + Vector3(0, 0.05, 0), 0.036 * far, 0.17, 0.14, 5)
	for i in Vfx.some(6 + roundi(6 * size)):
		var a := randf() * TAU
		on.chunk(at + Vector3(cos(a), 0.03, sin(a)) * randf_range(0.7, 2.4), Vector3(0, randf_range(1.2, 2.6) * (0.6 + size), 0), randf_range(0.03, 0.09), 0.7, Ink.STONE, at.y)
	on.puffs(at, 6, 0.8, 0.45 + 0.35 * size, 0.45, Ink.DUST, 1.6 + 1.4 * size, 0.3)
	_cracks(at, 1.0 + 0.9 * size, 1.3)
	on.jolt(at, 0.15 + 0.25 * size, 10.0)


## She stands, and it all goes off round her. at: her feet, size: how far
func anka_rise(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var size: float = m.get("size", 6.0)
	var far: float = sqrt(on.far_big(at))
	on.hoop(at, size, 0.34, Ink.BONE, m.side)
	_cracks(at, size * (0.55 if own else 0.72), 2.2 if own else 4.0)
	for i in Vfx.some(14): # lightning along the ground, out to where it stops
		var a := i * TAU / 14.0 + randf() * 0.25
		var out := Vector3(cos(a), 0, sin(a))
		_arc(at + out * (1.6 if own else 0.6) + Vector3(0, 0.12, 0), at + out * size * randf_range(0.82, 1.0) + Vector3(0, 0.10, 0), 0.085 * far * (0.6 if own else 1.0), randf_range(0.20, 0.32), 0.07, 7, 0.0)
	const DRAG := 3.4
	for i in Vfx.some(30):
		var a := i * TAU / 30.0 + randf() * 0.2
		var goes := size * randf_range(0.5, 1.0) * DRAG / (1.0 - exp(-DRAG * 0.6))
		on.scrap(i % 4, at + Vector3(cos(a) * 0.6, randf_range(0.3, 1.2), sin(a) * 0.6), Vector3(cos(a) * goes, randf_range(0.5, 3.5), sin(a) * goes), randf_range(0.14, 0.32), randf_range(1.2, 2.0), Ink.ANKA_IRON, at.y,
				{"drag": DRAG, "pull": 9.0, "glow": 0.9 if i % 3 == 0 else 0.3})
	for i in Vfx.some(16):
		var a := i * TAU / 16.0 + randf() * 0.3
		var out := Vector3(cos(a), 0, sin(a))
		on.bit(Kit.PUFF + i % 2, at + out * 1.5 + Vector3(0, 0.25, 0), out * randf_range(7.0, 11.0) + Vector3(0, 0.7, 0), Vector2(0.4, randf_range(1.0, 1.6) * (0.7 if own else 1.0)), randf_range(0.7, 1.2), Ink.DUST, 0.0, {"drag": 2.4, "spin": 0.4})
	if not own:
		on.blast("bowl", at, Vector2(0.7, 1.7), Vector2(size * 0.62, 0.35), 0.30, {"tint": Ink.ANKA_IRON, "full": 0.7, "tile": Vector2(4, 1), "heat": -2.0, "lip": Color(m.side, 0.04)})
		on.pop(at + Vector3(0, 1.1, 0), 3.4, Ink.BONE, 0.13)
		_jumps(at + Vector3(0, 1.2, 0), Vector3.UP, 7, 2.4, 0.06 * far, 0.26, 0.8)
	on.jolt(at, 0.9, 14.0)
