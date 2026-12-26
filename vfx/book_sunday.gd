extends RefCounted
## Sunday: broad, slow, round. Bands of sound and heavy stone; warm white with navy edges.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["swing", "ring_rise", "ring_up", "ring_hit", "ring_down", "bell_throw", "bell_fall", "bell_land", "bell_hit", "bell_break",
		"bell_gone", "toll_beat", "toll", "toll_reach"]

var on: Node3D


## The clapper goes round, down from the right shoulder. place: the eyes, own: seen from them
func swing(_at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var lean := Basis(Vector3.BACK, -0.30 if own else -0.42) * Basis(Vector3.RIGHT, -0.10 if own else 0.16)
	var set_ := {"tint": Ink.SUNDAY, "lip": Color(m.side, 0.09), "full": 0.66 if own else 0.86, "tile": Vector2(1.1, 0.8), "heat": 0.7 if own else 0.95, "thin": -1.0 if own else 0.0}
	for i in 2: # the stroke, and a thinner one just behind it
		var reach := (2.9 if own else 4.3) - i * 0.6
		var place: Transform3D = m.place * Transform3D(lean * Basis.from_scale(Vector3(reach, reach, reach)), Vector3(0, (-0.42 if own else -0.45) - i * 0.16, 0))
		on.sheet("sweep", place, 0.30 - i * 0.05, set_, func(p: Kit.Piece, f: float) -> void:
			var lead := clampf(f / 0.30, 0.3, 1.0) # it runs across, then the tail lets go
			p.put("span", Vector2(clampf((f - 0.30) * 1.3, 0.0, 0.9), lead + 0.02))
			p.put("age", clampf((f - 0.28) / 0.72, 0.0, 1.0)), i * 0.02)
		set_ = {"tint": Ink.SUNDAY, "full": 0.5, "tile": Vector2(1.6, 1.4), "heat": 0.3, "thin": -1.0 if own else 0.0}
	if not own:
		var feet: Vector3 = on.floor_at(m.place.origin)
		on.puffs(feet + m.place.basis.z * -1.6, 5, 0.8, 0.7, 0.45, Ink.DUST, 1.6, 0.4)


func ring_rise(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 2.4, 0.4, Ink.SUNDAY, m.side)


func ring_up(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 5.4, 0.35, Ink.SUNDAY, m.side)
	if not m.get("own", false):
		on.bit(Kit.STAR, at + Vector3(0, 1.4, 0), Vector3.ZERO, Vector2(1.0, 2.6), 0.16, Ink.SUNDAY, 1.0, {seed = 0.0})
	for i in Vfx.some(14):
		var a := i * TAU / 14.0 + randf() * 0.2
		var way := Vector3(cos(a), 0, sin(a))
		on.bit(Kit.PUFF, at + way * 4.7 + Vector3(0, 0.1, 0), way * 1.2 + Vector3(0, 0.4, 0), Vector2(0.15, 0.5), 0.45, Ink.DUST, 0.0, {drag = 3.0})


## A shot rings on it. way: out from its middle
func ring_hit(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 0.6, Ink.SUNDAY, 0.10)
	on.slivers(at, m.get("way", Vector3.UP), 4, 5.0, 0.06, 0.2, m.get("side", Ink.SUNDAY), 0.6)


## It breaks up into pieces of band that fall.
func ring_down(at: Vector3, m: Dictionary) -> void:
	for i in Vfx.some(16):
		var way: Vector3 = on.around(Vector3.UP, 1.4)
		way.y = absf(way.y) * 0.8 - 0.1
		on.bit(Kit.CRESCENT, at + Vector3(0, 1, 0) + way.normalized() * 4.9, way * 0.5, Vector2(0.55, 0.2), randf_range(0.3, 0.55), Ink.SUNDAY if i % 3 else m.side, 0.3, {pull = 3.5, spin = 2.0})


## Off their back and up over the head.
func bell_throw(at: Vector3, m: Dictionary) -> void:
	for i in 0 if m.get("own", false) else 5:
		var off := Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.3, 0.3))
		on.strip(at + off, at + off + Vector3(0, 6.0 + randf() * 3.0, 0) + m.get("way", Vector3.ZERO) * 2.0, Vector2(0.16, 0.03), 0.4, Ink.SUNDAY, 0.4, {run = 0.16, late = i * 0.02})
	on.puffs(on.floor_at(at), 6, 0.5, 0.6, 0.5, Ink.DUST, 2.0, 0.2)


## Coming down: straight strokes above it.
func bell_fall(at: Vector3, m: Dictionary) -> void:
	for i in Vfx.some(10):
		var a := i * TAU / 10.0
		var off := Vector3(cos(a), 0, sin(a)) * randf_range(0.6, 1.1)
		on.strip(at + off + Vector3(0, 9.5, 0), at + off + Vector3(0, 1.0, 0), Vector2(0.03, 0.15), 0.34, m.side if i % 3 == 0 else Ink.SUNDAY, 0.5, {run = 0.16, late = randf() * 0.05})


func bell_land(at: Vector3, m: Dictionary) -> void:
	on.mark(Kit.CRACKS, at, 2.7, 3.2, {tint = Ink.SUNDAY_DEEP}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", minf(1.0, 0.35 + f * 22.0))
		p.put("age", clampf((f - 0.7) / 0.3, 0.0, 1.0)))
	on.hoop(at, 4.2, 0.45, Ink.SUNDAY, m.side)
	on.blast("bowl", at, Vector2(1.1, 0.9), Vector2(2.7, 0.25), 0.28, {tint = Ink.SUNDAY, full = 0.66, tile = Vector2(3, 1), heat = 0.7})
	on.puffs(at, 12, 1.3, 1.7, 0.9, Ink.DUST, 4.2, 0.6)
	on.jolt(at, 1.0)
	on.rubble(at, 14, 0.24, 5.5, Ink.STONE, at.y, 0.9)
	on.flash(at + Vector3(0, 0.6, 0), Ink.SUNDAY, 3.5, 6.0, 0.22)


func bell_hit(at: Vector3, m: Dictionary) -> void:
	on.pop(at, 0.6, Ink.SUNDAY, 0.10)
	on.slivers(at, m.get("way", Vector3.UP), 5, 6.0, 0.06, 0.22, Ink.SUNDAY, 0.7)
	on.chunk(at, m.get("way", Vector3.UP) * 2.5 + Vector3(0, 1.5, 0), 0.08, 0.9, Ink.IRON, on.floor_at(at).y)


## Broken open by force.
func bell_break(at: Vector3, m: Dictionary) -> void:
	on.bit(Kit.BURST, at + Vector3(0, 1.3, 0), Vector3.ZERO, Vector2(2.0, 4.2), 0.16, Ink.SUNDAY, 1.0)
	for i in Vfx.some(22):
		var a := i * TAU / 22.0
		var h := randf_range(0.2, 2.4)
		var way := Vector3(cos(a), 0, sin(a))
		on.chunk(at + way * 0.9 + Vector3(0, h, 0), way * randf_range(2.5, 5.0) + Vector3(0, randf_range(1.0, 4.0), 0), randf_range(0.22, 0.5), randf_range(1.2, 1.9), Color("6b6256"), at.y, {thin = 0.3})
	on.puffs(at, 10, 0.8, 1.8, 1.0, Ink.DUST, 2.8, 1.1)
	on.jolt(at, 0.7)
	on.hoop(at, 3.6, 0.5, Ink.SUNDAY, m.side)
	on.flash(at + Vector3(0, 1.2, 0), Ink.SUNDAY, 4.0, 7.0, 0.2)


## Its time is up: it goes in a ring of strokes.
func bell_gone(at: Vector3, m: Dictionary) -> void:
	on.blast("wall", at, Vector2(1.2, 2.6), Vector2(1.5, 3.4), 0.35, {tint = Ink.SUNDAY, full = 0.5, tile = Vector2(3, 1), lip = Color(m.side, 0.05)})
	on.puffs(at, 7, 0.9, 0.8, 0.6, Ink.DUST, 1.6, 0.6)


## Each swing of the bell while it winds up; `share` of the wind-up done.
func toll_beat(at: Vector3, m: Dictionary) -> void:
	var f: float = m.get("share", 0.5)
	if m.get("own", false):
		return
	var s := 0.8 + 1.1 * f
	on.blast("wall", at + Vector3(0, 1.45, 0), Vector2(0.5, 0.35), Vector2(s, 0.10), 0.36, {tint = Ink.SUNDAY, full = 0.75, tile = Vector2(2, 1), heat = 0.6, lip = Color(m.side, 0.25)})
	on.slivers(at + Vector3(0, 1.6, 0), Vector3.UP, 3 + roundi(3 * f), 4.0, 0.06, 0.3, Ink.SUNDAY, 0.7, 1.0)


## The stroke itself. A standing wave runs out as far as it is heard. reach: metres, seconds: until it is there
func toll(at: Vector3, m: Dictionary) -> void:
	var reach: float = m.get("reach", 15.0)
	var s: float = m.get("seconds", 0.2)
	var own: bool = m.get("own", false)
	var set_ := {"tint": Ink.SUNDAY, "lip": Color(m.side, 0.07), "full": 0.54, "tile": Vector2(11, 1), "heat": 0.6, "thin": 1.0}
	for i in 3: # one hard front, two torn ones after it
		var high := 1.7 - i * 0.45
		var grow := func(p: Kit.Piece, f: float) -> void:
			var g := minf(1.0, f * (s + 0.5) / s)
			p.at(Transform3D(Basis.from_scale(Vector3(maxf(0.3, g * reach), high * (1.0 - 0.55 * f), maxf(0.3, g * reach))), at))
			p.put("age", clampf((f - 0.25) / 0.75, 0.0, 1.0))
		set_.full = 0.54 - i * 0.08
		if i > 0:
			set_.lip = Color(0, 0, 0, 0)
		on.sheet("wall", Transform3D(Basis.IDENTITY, at), s + 0.5, set_, grow, i * 0.09)
	on.mark(Kit.SOUND, at, reach, s + 0.55, {tint = Ink.SUNDAY, crew = m.side}, func(p: Kit.Piece, f: float) -> void:
		p.put("fill", minf(1.0, f * (s + 0.55) / s))
		p.put("age", clampf((f - 0.3) / 0.7, 0.0, 1.0)))
	if not own:
		on.bit(Kit.BURST, at + Vector3(0, 1.4, 0), Vector3.ZERO, Vector2(2.4, 5.2), 0.18, Ink.SUNDAY, 1.0)
		on.bit(Kit.STAR, at + Vector3(0, 1.4, 0), Vector3.ZERO, Vector2(3.5, 7.0), 0.26, Ink.SUNDAY, 1.0, {seed = 0.0})
	for i in Vfx.some(18): # dust shaken out of the floor behind the front
		var a := randf() * TAU
		var r := sqrt(randf()) * reach * 0.9
		on.bit(Kit.PUFF, at + Vector3(cos(a) * r, 0.15, sin(a) * r), Vector3(cos(a), 0.5, sin(a)), Vector2(0.2, randf_range(0.5, 0.9)), 0.7, Ink.DUST, 0.0, {drag = 2.0, late = s * r / reach})
	on.flash(at + Vector3(0, 1.5, 0), Ink.SUNDAY, 6.0, 14.0, 0.35)
	on.jolt(at, 1.2, reach)


## It reaches somebody.
func toll_reach(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.RING, at + Vector3(0, 0.6, 0), Vector3.ZERO, Vector2(1.6, 0.5), 0.25, Ink.DAZED, 0.6)
	on.pop(at + Vector3(0, 0.7, 0), 0.9, Ink.DAZED, 0.12)
