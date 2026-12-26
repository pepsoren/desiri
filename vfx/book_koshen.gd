extends RefCounted
## Koshen: heavy and low. Three claws at once, broken stone, dust, and violet from under the ground.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["claws", "rubble_lift", "rubble_throw", "rubble_hit", "dig_scrape", "dig_claw", "hole_open", "hole_in", "hole_out", "hole_knock",
		"listen", "listen_pulse", "ripple", "listen_ping", "cave_rumble", "cave_jump", "cave_drop", "caught"]

var on: Node3D


## Three cuts across. place: the eyes, hand: 1 from the right, -1 from the left
func claws(_at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var hand: float = m.get("hand", 1.0)
	var reach := 2.7 if own else 3.0
	for i in 3:
		var k := i - 1
		var lean := Basis(Vector3.BACK, hand * (-0.62 if own else -0.55)) * Basis(Vector3.RIGHT, k * 0.13 + (0.0 if own else 0.10))
		var place: Transform3D = m.place * Transform3D(lean * Basis.from_scale(Vector3(reach * hand, reach, reach)), Vector3(0, (-0.24 if own else -0.45) + k * 0.13, 0))
		on.sheet("claw", place, 0.22 + 0.02 * i, {"tint": Ink.BONE if k == 0 else Ink.KOSHEN, "lip": Color(m.side, 0.14) if k == 0 else Color(0, 0, 0, 0), "full": 0.85, "tile": Vector2(0.9, 0.5), "heat": 0.8 if k == 0 else 0.45, "thin": -1.0 if own else 0.0}, func(p: Kit.Piece, f: float) -> void:
			p.put("span", Vector2(clampf((f - 0.32) * 1.5, 0.0, 0.92), clampf(f / 0.30, 0.35, 1.0) + 0.02))
			p.put("age", clampf((f - 0.35) / 0.65, 0.0, 1.0)), i * 0.012)


func rubble_lift(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	on.rubble(on.floor_at(at), 5, 0.12, 3.0, Ink.STONE, on.floor_at(at).y, 0.5)
	on.puffs(on.floor_at(at), 4, 0.3, 0.6, 0.5, Ink.DUST, 1.0, 0.6)


func rubble_throw(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.get("way", Vector3.FORWARD)
	for i in Vfx.some(4):
		on.chunk(at + way * 0.5, way * randf_range(4.0, 9.0) + on.around(Vector3.UP, 1.0) * 1.2, randf_range(0.03, 0.07), 0.6, Ink.STONE, at.y - 1.5)
	if not m.get("own", false):
		on.bit(Kit.PUFF, at + way * 0.4, way * 2.0, Vector2(0.2, 0.7), 0.4, Ink.DUST, 0.0, {drag = 4.0})


## It bursts: a hard white knock, slabs flung back the way it came, a bloom of dust. way: it flew
func rubble_hit(at: Vector3, m: Dictionary) -> void:
	var back: Vector3 = -(m.get("way", Vector3.DOWN) as Vector3)
	var far: float = on.far_big(at)
	on.pop(at, 1.7, Ink.BONE, 0.12)
	on.bit(Kit.RING, at, Vector3.ZERO, Vector2(0.5, 2.2) * far, 0.2, m.get("side", Ink.KOSHEN), 0.3)
	var floor_: Vector3 = on.floor_at(at)
	on.rubble(at + back * 0.1, 13, 0.17, 6.0, Ink.STONE, floor_.y, 0.8, {way = (back + Vector3(0, 0.6, 0)).normalized()})
	for i in Vfx.some(8):
		on.bit(Kit.PUFF + i % 2, at + on.around(back, 0.9) * 0.2, on.around(back, 0.9) * randf_range(1.2, 3.6) + Vector3(0, 0.4, 0), Vector2(0.35, randf_range(0.8, 1.4)) * sqrt(far), randf_range(0.45, 0.8), Ink.DUST, 0.0, {drag = 4.0, spin = 0.5})
	on.slivers(at, back, 9, 9.0, 0.09 * far, 0.24, m.get("side", Ink.KOSHEN), 0.5, 0.9)
	on.jolt(at, 0.5, 7.0)


## The floor is being clawed open: cracks run out.
func dig_scrape(at: Vector3, m: Dictionary) -> void:
	var s: float = m.get("seconds", 0.9)
	on.mark(Kit.CRACKS, at, 1.5, s + 0.6, {tint = Ink.KOSHEN}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", minf(1.0, f * (s + 0.6) / s))
		p.put("age", clampf((f - 0.8) / 0.2, 0.0, 1.0)))


## Each stroke of the claws on it, until it gives.
func dig_claw(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	on.rubble(at, 3, 0.10 + 0.06 * f, 3.2, Ink.STONE, at.y, 0.7)
	on.puffs(at, 3, 0.3, 0.5 + 0.3 * f, 0.45, Ink.DUST, 1.2, 0.8)
	on.slivers(at, Vector3.UP, 2, 3.0, 0.07, 0.25, Ink.KOSHEN, 0.6)


func hole_open(at: Vector3, m: Dictionary) -> void:
	on.rubble(at, 13, 0.20, 5.6, Ink.STONE, at.y, 0.7)
	on.puffs(at, 9, 0.6, 1.2, 0.8, Ink.DUST, 2.8, 0.7)
	on.blast("bowl", at, Vector2(0.5, 0.6), Vector2(1.1, 1.3), 0.3, {tint = Ink.KOSHEN, full = 0.62, tile = Vector2(3, 1), heat = 0.7})
	on.hoop(at, 2.2, 0.35, Ink.KOSHEN, m.side)
	on.jolt(at, 0.4, 8.0)


func hole_in(at: Vector3, m: Dictionary) -> void:
	on.puffs(at, 8, 0.7, 0.9, 0.55, Ink.DUST, -1.6, 0.4)
	on.rubble(at, 6, 0.13, 3.6, Ink.STONE, at.y, 0.6)
	on.mark(Kit.SOUND, at, 1.8, 0.3, {tint = Ink.KOSHEN, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", 1.0 - f))


## Out he comes, and half the floor with him.
func hole_out(at: Vector3, m: Dictionary) -> void:
	on.rubble(at, 14, 0.20, 7.0, Ink.STONE, at.y, 0.55)
	on.puffs(at, 11, 0.6, 1.5, 0.8, Ink.DUST, 3.6, 0.8)
	on.blast("bowl", at, Vector2(0.45, 0.8), Vector2(1.3, 2.0), 0.32, {tint = Ink.KOSHEN, lip = Color(m.side, 0.06), full = 0.68, tile = Vector2(3, 1), heat = 0.8})
	if not m.get("own", false):
		on.bit(Kit.BURST, at + Vector3(0, 0.7, 0), Vector3.ZERO, Vector2(1.0, 2.4), 0.12, Ink.KOSHEN, 1.0)
	on.hoop(at, 2.8, 0.35, Ink.KOSHEN, m.side)
	on.jolt(at, 0.6, 8.0)


## Somebody is about to come out at the other end: the lid jumps.
func hole_knock(at: Vector3, m: Dictionary) -> void:
	for i in 2:
		on.hoop(at, 2.0 + i * 0.6, 0.35, Ink.KOSHEN, m.get("side", Ink.KOSHEN), i * 0.12)
	on.puffs(at, 7, 0.5, 0.9, 0.6, Ink.DUST, 1.8, 0.9)
	on.rubble(at, 8, 0.15, 4.6, Ink.STONE, at.y, 0.4)


## The sign goes in the ground.
func listen(at: Vector3, m: Dictionary) -> void:
	on.puffs(at, 5, 0.2, 0.5, 0.5, Ink.DUST, 1.6, 0.3)
	on.rubble(at, 5, 0.09, 3.0, Ink.STONE, at.y, 0.6)
	on.mark(Kit.CRACKS, at, 0.7, 2.5, {tint = Ink.KOSHEN, fill = 1.0})
	on.hoop(at, 1.4, 0.3, Ink.KOSHEN, m.side)


## Rings run out from the sign as he listens. far: metres he hears
func listen_pulse(at: Vector3, m: Dictionary) -> void:
	var far: float = m.get("far", 6.0)
	on.mark(Kit.SOUND, at, far, 0.85, {tint = Color(Ink.KOSHEN, 0.75), crew = Color(1, 1, 1, 0)}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", f)
		p.put("age", f * 0.9))


## A footstep he heard (his crew alone sees it; it lasts, see abilities/koshen_view.gd).
func ripple(at: Vector3, _m: Dictionary) -> void:
	on.hoop(at, 1.6, 0.4, Ink.KOSHEN)


func listen_ping(_at: Vector3, _m: Dictionary) -> void:
	pass # the hud shows the ear; the name is there for a sound


func cave_rumble(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, m.get("size", 6.0), 0.5, Ink.KOSHEN, m.side)
	on.puffs(at, 10, 1.5, 1.0, 0.7, Ink.DUST, 3.0, 0.4)
	on.jolt(at, 0.5)


## Grit thrown up here and there inside the circle while it cracks. share: of the wait
func cave_jump(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	on.rubble(at, 2 + int(3 * f), 0.10 + 0.12 * f, 2.2 + 2.6 * f, Ink.STONE, at.y, 0.35)
	on.bit(Kit.PUFF, at + Vector3(0, 0.1, 0), Vector3(0, 1.2 + f, 0), Vector2(0.2, 0.6 + 0.6 * f), 0.5, Ink.DUST, 0.0, {drag = 2.0})
	if f > 0.4:
		on.strip(at, at + Vector3(randf_range(-0.2, 0.2), 0.8 + 1.4 * f, randf_range(-0.2, 0.2)), Vector2(0.12, 0.02), 0.28, Ink.KOSHEN, 0.6, {run = 0.1})


## The floor goes.
func cave_drop(at: Vector3, m: Dictionary) -> void:
	var r: float = m.get("size", 6.0)
	on.blast("bowl", at, Vector2(r * 0.55, 1.2), Vector2(r * 0.80, 2.6), 0.42, {tint = Ink.KOSHEN, lip = Color(m.side, 0.07), full = 0.62, tile = Vector2(8, 1), heat = 0.7, thin = 1.0})
	on.hoop(at, r * 1.25, 0.4, Ink.KOSHEN, m.side)
	for i in Vfx.some(30):
		var a := i * TAU / 30.0
		var d := sqrt(randf()) * r * 0.95
		var spot := at + Vector3(cos(a) * d, 0.1, sin(a) * d)
		on.chunk(spot, Vector3(cos(a) * 1.6, randf_range(3.0, 7.5), sin(a) * 1.6), randf_range(0.14, 0.42), randf_range(0.9, 1.5), Ink.STONE, at.y - 0.2, {late = randf() * 0.08})
	on.puffs(at, 14, r * 0.8, 2.2, 1.2, Ink.DUST, 3.0, 1.2)
	on.puffs(at, 7, r * 0.35, 2.0, 1.0, Color("55506a"), 1.2, 1.8)
	on.flash(at + Vector3(0, 0.8, 0), Ink.KOSHEN, 5.0, r * 1.8, 0.35)
	on.jolt(at, 1.4, r * 2.5)


## The stones close round someone's feet.
func caught(at: Vector3, m: Dictionary) -> void:
	on.rubble(at, 7, 0.14, 3.0, Ink.STONE, at.y, 0.5)
	on.puffs(at, 6, 0.6, 0.7, 0.5, Ink.DUST, -1.0, 0.5)
	on.mark(Kit.SOUND, at, 2.2, 0.3, {tint = Ink.KOSHEN, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", 1.0 - f * 0.7))
