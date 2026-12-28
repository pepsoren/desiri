extends RefCounted
## The new healer and the creature on his shoulder: what flies is spit, quills, dust and wet things. Bruised teal for
## what is wet, dirty white for quills, dusty coral where flesh is open, slate for dust. Nothing glows and nothing
## runs out in a neat ring. What hangs in the air or in somebody is drawn in abilities/mender_view.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["mender_spit", "mender_splat", "mender_spit_hit", "mender_quill", "mender_quill_wall", "mender_quill_in", "mender_quill_out",
		"mender_pulse", "mender_leap", "mender_trail", "mender_bound", "mender_down", "mender_off", "mender_ground", "mender_paw", "mender_pounce", "mender_burst",
		"mender_pierced", "mender_drip", "mender_shed"]

const GRIT := Color("5d6068") # dust with his slate in it

var on: Node3D


## Thick drops that fall in a string, each longer than wide.
func _drops(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float, color: Color, wide := 0.7, pull := 11.0) -> void:
	for i in Vfx.some(n):
		var v: Vector3 = on.around(way, wide) * speed * randf_range(0.35, 1.1)
		on.bit(Kit.NEEDLE if i % 3 == 0 else Kit.SPLAT + i % 2, at + v * 0.015, v, Vector2(size, size * 0.6) * randf_range(0.6, 1.3), life * randf_range(0.7, 1.15), color, 0.28,
				{"lie": Kit.ALONG, "long": 2.2 if i % 3 == 0 else 1.2, "pull": pull, "drag": 1.2})


## Low rolling dust, dark: thrown out along the ground, more of it towards `way`.
func _dust(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float, color: Color, up := 0.5) -> void:
	for i in Vfx.some(n):
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a)) * 0.75 + way
		var s := size * randf_range(0.55, 1.25)
		on.bit(Kit.PUFF + i % 2, at + out * 0.15 + Vector3(0, s * 0.25, 0), out * speed * randf_range(0.3, 1.1) + Vector3(0, up * randf_range(0.3, 1.3), 0), Vector2(s * 0.4, s), life * randf_range(0.65, 1.15),
				color, 0.0, {"drag": 3.4, "spin": 0.7})


## It leaves the mouth. way, own
func mender_spit(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		_drops(at, m.way, 3, 5.0, 0.028, 0.22, Ink.MENDER, 0.5)
		return
	on.bit(Kit.SPLAT, at, m.way * 2.0, Vector2(0.16, 0.42), 0.14, Ink.MENDER, 0.35, {"drag": 4.0})
	_drops(at, m.way, 6, 6.0, 0.08, 0.35, Ink.MENDER, 0.6)


## The gob bursts on something. way: out of the surface, side, came: which way it flew, solid: stone, so it leaves a stain
func mender_splat(at: Vector3, m: Dictionary) -> void:
	var out: Vector3 = m.way
	var far: float = sqrt(on.far_big(at))
	on.bit(Kit.SPLAT, at + out * 0.06, Vector3.ZERO, Vector2(0.55, 1.25) * far, 0.15, m.side, 0.0)
	on.bit(Kit.SPLAT2, at + out * 0.10, Vector3.ZERO, Vector2(0.5, 1.15) * far, 0.17, Ink.MENDER, 0.05)
	on.bit(Kit.SPLAT, at + out * 0.14, Vector3.ZERO, Vector2(0.3, 0.7) * far, 0.13, Ink.MENDER_CORAL, 0.35)
	var along: Vector3 = (m.came - out * out.dot(m.came)) * 0.9
	_drops(at + out * 0.10, out + along + Vector3(0, 0.25, 0), 13, 6.0, 0.20 * far, 0.55, Ink.MENDER, 0.8)
	_drops(at + out * 0.10, out + along + Vector3(0, 0.25, 0), 5, 4.5, 0.13 * far, 0.5, Ink.MENDER_CORAL, 0.8)
	if not m.solid:
		return
	on.mark_on(Kit.SPLASH, at, out, 0.62, 5.0, {"tint": Ink.MENDER})
	for i in 4: # uneven blots, most of them the way it flew
		on.mark_on(Kit.SPLASH, at + (along + out.cross(on.around(Vector3.ZERO, 1.0)) * 0.6).normalized() * randf_range(0.25, 0.8), out, randf_range(0.16, 0.42), randf_range(3.4, 4.6), {"tint": Ink.MENDER})
	if absf(out.y) < 0.6: # it runs down the wall
		var across := out.cross(Vector3.UP).normalized()
		for i in Vfx.some(4):
			var top := at + out * 0.03 + across * (i - 1.4) * 0.17 + Vector3(0, -0.10, 0)
			var long := randf_range(0.4, 1.1)
			on.strip(top, top - Vector3(0, long, 0), Vector2(0.09, 0.035), 3.2, Ink.MENDER_DEEP, 0.0, {"run": 1.1 + long, "style": Kit.SOLID, "late": 0.05 * i})
			on.bit(Kit.SPLAT, top, Vector3(0, -long * 0.75, 0), Vector2(0.12, 0.09), 1.3, Ink.MENDER, 0.2, {"spin": 0.0})


## On a person: it wraps round them and strings hang off. own: on oneself, so only a few drops from the side
func mender_spit_hit(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.came
	if m.get("own", false):
		return
	var far: float = on.far_big(at)
	at -= way * 0.3
	on.bit(Kit.SPLAT, at, Vector3.ZERO, Vector2(0.6, 1.35) * far, 0.18, Ink.MENDER, 0.08)
	on.bit(Kit.SPLAT2, at - way * 0.05, Vector3(0, -0.8, 0), Vector2(0.4, 0.62) * far, 0.55, Ink.MENDER_CORAL, 0.1, {"spin": 0.0})
	_drops(at, way + Vector3(0, 0.4, 0), 11, 7.0, 0.19 * far, 0.55, Ink.MENDER)
	for i in Vfx.some(4): # strings that sag
		var side: Vector3 = way.cross(Vector3.UP) * (i - 1.5) * 0.16
		on.strip(at + side + Vector3(0, 0.1, 0), at + side * 1.6 + Vector3(0, -randf_range(0.5, 0.9), 0), Vector2(0.07, 0.03) * far, 0.6, Ink.MENDER, 0.25, {"run": 0.3, "style": Kit.SOLID, "wave": 0.03})


## A quill leaves: a snap, two splinters and a bead of flesh. way, own
func mender_quill(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	if own:
		on.slivers(at + m.way * 0.3, m.way, 3, 7.0, 0.018, 0.14, Ink.QUILL, 0.7, 0.35)
		return
	on.slivers(at, m.way, 6, 9.0, 0.06, 0.2, Ink.QUILL, 0.8, 0.4)
	_drops(at, m.way, 3, 3.0, 0.06, 0.3, Ink.MENDER_CORAL)


## It stands in stone. way: out of the surface
func mender_quill_wall(at: Vector3, m: Dictionary) -> void:
	var far: float = sqrt(on.far_big(at))
	on.bit(Kit.BURST, at + m.way * 0.05, Vector3.ZERO, Vector2(0.12, 0.34) * far, 0.08, Ink.QUILL, 0.8)
	on.slivers(at, m.way, 4, 5.0, 0.05 * far, 0.22, Ink.QUILL, 0.5, 0.8)
	_dust(at, m.way * 0.6, 3, 1.4, 0.3, 0.4, Ink.DUST, 0.2)
	on.rubble(at + m.way * 0.05, 3, 0.03, 2.4, Ink.STONE, at.y - 1.5, 0.8, {"way": m.way})


## It goes into a friend and something passes from it into them. own: in oneself
func mender_quill_in(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	var far: float = on.far_big(at)
	on.bit(Kit.SPLAT2, at, Vector3.ZERO, Vector2(1.3, 0.35) * far, 0.22, Ink.MENDER, 0.3) # drawn in, not thrown out
	_drops(at, Vector3.UP, 7, 3.0, 0.09 * far, 0.5, Ink.MENDER, 0.9)
	on.slivers(at, Vector3.ZERO, 4, 4.0, 0.05 * far, 0.2, Ink.QUILL, 0.6)


## Run dry: it drops out of them. size
func mender_quill_out(at: Vector3, m: Dictionary) -> void:
	on.scrap(Kit.QUILL, at, Vector3(randf_range(-0.7, 0.7), 1.4, randf_range(-0.7, 0.7)), m.get("size", 0.5), 1.3, Ink.QUILL.darkened(0.25), m.get("floor", at.y - 1.3), {"spin": 7.0})


## One slow beat of a quill in a friend, like a throat swallowing. feet: where they stand, loud: 0..1
func mender_pulse(at: Vector3, m: Dictionary) -> void:
	var loud: float = m.loud
	var far := lerpf(1.0, on.far_big(at), loud)
	var behind: Vector3 = at + (at - on.eye()).normalized() * 0.4 # it swells out from behind them, so that they stay readable
	on.bit(Kit.SPLAT2, behind, Vector3.ZERO, Vector2(1.5, 2.45 if loud > 0.5 else 1.8) * far, 0.55, Ink.MENDER, 0.0, {"spin": 0.2})
	if loud < 0.5:
		return
	for i in Vfx.some(3): # it runs down them
		var a := randf() * TAU
		on.bit(Kit.SPLAT + i % 2, at + Vector3(cos(a) * 0.32, randf_range(-0.35, 0.1), sin(a) * 0.32), Vector3(0, -0.5, 0), Vector2(0.11, 0.05) * far, 0.75, Ink.MENDER, 0.4, {"pull": 1.5})
	on.mark(Kit.SPLASH, m.feet, 0.95, 0.95, {"tint": Ink.MENDER})
	on.bit(Kit.SPLAT, m.feet + Vector3(0, 0.12, 0), Vector3(0, 0.5, 0), Vector2(0.25, 0.75) * far, 0.45, Ink.MENDER, 0.1, {"spin": 0.0})


## He goes over, both hands up. way: where to
func mender_leap(at: Vector3, m: Dictionary) -> void:
	_dust(at, -m.way * 0.9, 7, 2.6, 0.6, 0.5, Ink.DUST)
	on.rubble(at + Vector3(0, 0.05, 0), 5, 0.04, 2.8, Ink.STONE, at.y, 0.7, {"way": (Vector3.UP - m.way).normalized()})
	for i in 2: # the scrape of a foot
		var side: Vector3 = m.way.cross(Vector3.UP) * (0.14 if i else -0.14)
		on.strip(at + side + Vector3(0, 0.03, 0), at + side - m.way * 0.55 + Vector3(0, 0.03, 0), Vector2(0.10, 0.02), 0.45, Ink.MENDER_SLATE, 0.0, {"run": 0.06})


## Torn air behind the two of them. from: where they were, side
func mender_trail(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = (at - m.from).normalized()
	var across := way.cross(Vector3.UP).normalized()
	for i in Vfx.some(3): # short strokes at no fixed height, never one line
		var off := across * randf_range(-0.45, 0.45) + Vector3(0, randf_range(0.1, 1.3), 0)
		var long: float = randf_range(0.35, 0.9)
		on.strip(at + off - way * long, at + off, Vector2(0.01, randf_range(0.05, 0.10)), 0.26, m.side if i == 0 else GRIT.lightened(0.25), 0.0)
	if randf() < 0.55:
		on.bit(Kit.SPLAT, at + on.around(Vector3.ZERO, 1.0) * 0.25, way * 2.0, Vector2(0.09, 0.05), 0.5, Ink.MENDER, 0.3, {"pull": 8.0, "drag": 1.0})
	if randf() < 0.5:
		on.bit(Kit.PUFF, at + Vector3(0, 0.1, 0), way, Vector2(0.12, 0.4), 0.45, Ink.DUST, 0.0, {"drag": 2.5, "spin": 0.5})


## The creature's two feet come down with both of them on top, and it kicks off: the heaviest thing he does.
## way: where it jumps to, side. The floor breaks under each foot and everything is kicked out behind.
func mender_bound(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var across := way.cross(Vector3.UP).normalized()
	var far: float = sqrt(on.far_big(at))
	on.mark(Kit.CRACKS, at, 1.7, 3.2, {"tint": Ink.MENDER_SLATE, "fill": 0.9, "crew": Color(0, 0, 0, 0)})
	on.mark(Kit.SPLASH, at, 1.0, 1.6, {"tint": GRIT.darkened(0.55)})
	for i in 2:
		var foot := at + across * (0.34 if i else -0.34)
		on.bit(Kit.BURST, foot + Vector3(0, 0.12, 0), Vector3.ZERO, Vector2(0.5, 1.15) * far, 0.10, Ink.BONE, 0.9)
		for k in 3: # three toes dig in and tear back
			var toe := (way + across * (k - 1) * 0.45).normalized()
			on.strip(foot + toe * 0.42 + Vector3(0, 0.05, 0), foot - way * randf_range(0.5, 0.9) + across * (k - 1) * 0.12 + Vector3(0, 0.04, 0), Vector2(0.05, 0.16), 0.7, Ink.MENDER_SLATE, 0.0, {"run": 0.07})
		on.rubble(foot + Vector3(0, 0.08, 0), 9, 0.10 * far, 6.2, Ink.STONE, at.y, 0.55, {"way": (Vector3.UP * 0.9 - way).normalized()})
		for k in Vfx.some(5): # sods of dust thrown back in two tongues
			on.bit(Kit.PUFF + k % 2, foot + Vector3(0, 0.15, 0), (-way + across * ((0.55 if i else -0.55) + randf_range(-0.2, 0.2))) * randf_range(3.0, 8.0) + Vector3(0, randf_range(0.6, 2.4), 0), Vector2(0.35, randf_range(0.7, 1.35)) * far,
					randf_range(0.45, 0.85), Ink.DUST if k % 2 else GRIT, 0.0, {"drag": 4.2, "spin": 0.7})
	_dust(at, -way * 0.4, 8, 3.6, 0.95 * far, 0.8, Ink.DUST, 0.7)
	_drops(at + Vector3(0, 0.25, 0), (Vector3.UP - way * 0.7).normalized(), 9, 6.0, 0.11 * far, 0.6, Ink.MENDER, 0.8, 13.0)
	on.jolt(at, 0.7, 11.0)


## On their feet again, sliding. way, side
func mender_down(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	_dust(at, way * 0.8, 8, 3.4, 0.7, 0.55, Ink.DUST)
	on.rubble(at + Vector3(0, 0.05, 0), 6, 0.05, 3.0, Ink.STONE, at.y, 0.7, {"way": (Vector3.UP + way).normalized()})
	for i in 2:
		var side: Vector3 = way.cross(Vector3.UP) * (0.17 if i else -0.17)
		on.strip(at + side - way * 0.35 + Vector3(0, 0.03, 0), at + side + way * 0.55 + Vector3(0, 0.03, 0), Vector2(0.04, 0.13), 0.6, Ink.MENDER_SLATE, 0.0, {"run": 0.12})


## The creature kicks off his arm: old dust jumps out of its coat, a few loose quills with it, and he is pushed back on
## his heels. way: where it goes, floor: the ground under him, own: right before one's own eyes, so to the sides and thin
func mender_off(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var across := way.cross(Vector3.UP).normalized()
	var own: bool = m.get("own", false)
	var far: float = 0.55 if own else sqrt(on.far_big(at))
	if not own:
		on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(0.30, 0.85) * far, 0.09, Ink.BONE, 0.8)
	for i in Vfx.some(12): # a ragged cloud that opens to both sides of it, and hangs
		var side := (1.0 if i % 2 else -1.0) * randf_range(0.35, 1.0)
		var v := across * side * randf_range(1.6, 3.6) * (0.55 if own else 1.0) + Vector3(0, randf_range(-1.1, 1.5), 0) + way * (randf_range(0.6, 2.4) if own else randf_range(-2.6, 0.8))
		on.bit(Kit.PUFF + i % 2, at + v * 0.05, v, Vector2(0.16, randf_range(0.45, 0.85)) * far, randf_range(0.4, 0.75), [Ink.DUST, GRIT, GRIT.lightened(0.18)][i % 3], 0.0, {"drag": 4.6, "spin": 0.8, "pull": 0.8})
	for i in Vfx.some(7): # the kick itself: torn strokes past its flanks
		var off := across * randf_range(-0.55, 0.55) + Vector3(0, randf_range(-0.30, 0.35), 0)
		on.strip(at + off, at + off * 1.5 + way * randf_range(0.8, 1.7), Vector2(0.07, 0.01) * far, 0.18, Ink.QUILL if i % 3 or own else m.side, 0.2, {"run": 0.06})
	for i in Vfx.some(5):
		var v := across * randf_range(-2.4, 2.4) + Vector3(0, randf_range(1.0, 2.6), 0) + way * randf_range(0.2, 1.6)
		on.scrap(Kit.QUILL, at + v * 0.04, v, randf_range(0.22, 0.38), randf_range(0.9, 1.4), Ink.QUILL.darkened(0.12), m.floor, {"spin": randf_range(5.0, 12.0)})
	_drops(at, (Vector3.UP * 0.5 + way).normalized(), 5, 4.0, 0.08 * far, 0.45, Ink.MENDER, 0.9)
	if own:
		return
	var feet := Vector3(at.x, m.floor, at.z) - way * 1.0
	_dust(feet, -way * 0.9, 7, 2.8, 0.6, 0.55, Ink.DUST)
	on.rubble(feet + Vector3(0, 0.05, 0), 4, 0.04, 2.4, Ink.STONE, m.floor, 0.7, {"way": (Vector3.UP - way).normalized()})


## Four claws take hold of the floor and tear: sods and dust fly up behind, two tongues of them.
func _claws(at: Vector3, way: Vector3, hard: float) -> void:
	var across := way.cross(Vector3.UP).normalized()
	var far: float = sqrt(on.far_big(at))
	for i in 2:
		var hand := 1.0 if i else -1.0
		var foot := at + across * hand * 0.24
		on.bit(Kit.BURST, foot + Vector3(0, 0.10, 0), Vector3.ZERO, Vector2(0.25, 0.75) * far * hard, 0.09, Ink.BONE, 0.7)
		for k in 3:
			var toe := (way + across * (k - 1) * 0.4).normalized()
			on.strip(foot + toe * 0.30 + Vector3(0, 0.05, 0), foot - way * randf_range(0.4, 0.8) * hard + across * (k - 1) * 0.10 + Vector3(0, 0.04, 0), Vector2(0.035, 0.12), 0.8, Ink.MENDER_SLATE, 0.0, {"run": 0.06})
		on.rubble(foot + Vector3(0, 0.08, 0), roundi(6 * hard), 0.075 * far, 5.0 * hard, Ink.STONE, at.y, 0.55, {"way": (Vector3.UP * 0.9 - way).normalized()})
		for k in Vfx.some(4):
			on.bit(Kit.PUFF + k % 2, foot + Vector3(0, 0.12, 0), (-way + across * (hand * 0.6 + randf_range(-0.2, 0.2))) * randf_range(2.2, 6.0) * hard + Vector3(0, randf_range(0.6, 2.2), 0), Vector2(0.28, randf_range(0.6, 1.1)) * far * hard,
					randf_range(0.45, 0.8), Ink.DUST if k % 2 else GRIT, 0.0, {"drag": 4.2, "spin": 0.7})
	on.mark(Kit.SPLASH, at, 0.7 * hard, 1.8, {"tint": GRIT.darkened(0.5)})


## Off the arm it comes down running. way
func mender_ground(at: Vector3, m: Dictionary) -> void:
	_claws(at, m.way, 0.85)
	_dust(at, m.way * 0.5, 7, 3.0, 0.65, 0.6, Ink.DUST)


## One foot of the running creature. way
func mender_paw(at: Vector3, m: Dictionary) -> void:
	for i in Vfx.some(2):
		on.bit(Kit.PUFF + i % 2, at + Vector3(0, 0.08, 0), -m.way * randf_range(0.8, 2.4) + Vector3(0, randf_range(0.5, 1.2), 0), Vector2(0.12, randf_range(0.36, 0.60)), randf_range(0.35, 0.6), Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.8})
	on.rubble(at + Vector3(0, 0.03, 0), 2, 0.035, 2.2, Ink.STONE, at.y, 0.7, {"way": (Vector3.UP - m.way).normalized()})


## It leaves the ground for the last bit, with all it has: the floor cracks, and a column of dust is pulled up after it. way
func mender_pounce(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = m.way
	var far: float = sqrt(on.far_big(at))
	on.mark(Kit.CRACKS, at, 1.15, 3.0, {"tint": Ink.MENDER_SLATE, "fill": 0.9, "crew": Color(0, 0, 0, 0)})
	_claws(at, way, 1.15)
	for i in Vfx.some(6):
		on.bit(Kit.PUFF + i % 2, at + Vector3(randf_range(-0.2, 0.2), 0.2, randf_range(-0.2, 0.2)), way * randf_range(0.6, 2.2) + Vector3(0, 1.4 + 0.95 * i, 0), Vector2(0.22, 0.85 - 0.08 * i) * far, randf_range(0.4, 0.65), Ink.DUST if i % 2 else GRIT, 0.0, {"drag": 3.0, "spin": 0.7, "late": 0.02 * i})
	_drops(at + Vector3(0, 0.3, 0), (Vector3.UP + way * 0.4).normalized(), 6, 5.0, 0.10 * far, 0.55, Ink.MENDER, 0.7, 13.0)


## All its quills go at once. rays: where each one that flies low ends, floor: the height under it, side.
## White strokes for an instant, a black heap of wet dust in the middle that coughs up and falls in on itself.
func mender_burst(at: Vector3, m: Dictionary) -> void:
	var floor_ := Vector3(at.x, m.floor, at.z)
	var far: float = sqrt(on.far_big(at))
	on.bit(Kit.BURST, at, Vector3.ZERO, Vector2(1.0, 2.6) * far, 0.10, Ink.QUILL, 1.0)
	var i := 0
	for end: Vector3 in m.rays: # no two alike, so that it is never a hoop
		var way := (end - at).normalized()
		on.strip(at + way * randf_range(0.3, 1.1), end, Vector2(0.02, 0.10) * far, randf_range(0.16, 0.26), Ink.QUILL if i % 4 else m.side, 0.75, {"run": randf_range(0.05, 0.10)})
		if i % 3 == 0:
			on.bit(Kit.PUFF + i % 2, end - way * 0.2, -way * 0.5 + Vector3(0, 0.6, 0), Vector2(0.12, 0.42), 0.45, Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.6})
		i += 1
	for k in Vfx.some(16): # the ones that go up: they come down again and lie there
		var v: Vector3 = on.around(Vector3.UP, 1.0)
		v = Vector3(v.x, absf(v.y) + 0.35, v.z).normalized() * randf_range(6.0, 11.5)
		on.scrap(Kit.QUILL, at + v * 0.03, v, randf_range(0.45, 0.8), randf_range(1.4, 2.4), Ink.QUILL, m.floor, {"spin": randf_range(4.0, 11.0), "pull": 17.0})
		if k % 2:
			on.strip(at + v * 0.03, at + v * randf_range(0.20, 0.34), Vector2(0.02, 0.09) * far, 0.18, Ink.QUILL, 0.7, {"run": 0.06})
	for k in Vfx.some(13): # the cough: thick, low, out of round
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var long := randf_range(0.6, 5.0)
		on.bit(Kit.PUFF + k % 2, floor_ + out * 0.3 + Vector3(0, 0.35, 0), out * long + Vector3(0, randf_range(0.4, 3.2), 0), Vector2(0.55, randf_range(0.9, 1.9)) * far, randf_range(0.55, 1.15),
				[GRIT, GRIT.lerp(Ink.MENDER_DEEP, 0.35), Ink.DUST][k % 3], 0.0, {"drag": 3.6, "spin": 0.6, "pull": 1.5})
	_drops(at, Vector3.UP, 16, 8.0, 0.16 * far, 0.75, Ink.MENDER, 1.1, 13.0)
	_drops(at, Vector3.UP, 9, 6.5, 0.13 * far, 0.7, Ink.MENDER_CORAL, 1.1, 13.0)
	on.mark(Kit.SPLASH, floor_, 2.3, 4.5, {"tint": Ink.MENDER_DEEP})
	on.jolt(at, 0.55, 14.0)


## Quills go into somebody. from: where they came from, own: into oneself
func mender_pierced(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return
	var far: float = on.far_big(at)
	var way: Vector3 = (at - m.from).normalized()
	for i in Vfx.some(4):
		on.strip(at - way * 1.6 + on.around(Vector3.ZERO, 1.0) * 0.4, at + on.around(Vector3.ZERO, 1.0) * 0.25, Vector2(0.03, 0.10) * far, 0.16, Ink.QUILL, 0.8, {"run": 0.05})
	on.bit(Kit.SPLAT, at, Vector3.ZERO, Vector2(0.5, 1.2) * far, 0.18, Ink.MENDER_CORAL, 0.45)
	_drops(at, way + Vector3(0, 0.4, 0), 9, 5.0, 0.11 * far, 0.55, Ink.MENDER_CORAL)


## One drop out of a wound.
func mender_drip(at: Vector3, _m: Dictionary) -> void:
	on.bit(Kit.SPLAT, at, Vector3(0, -0.2, 0), Vector2(0.10, 0.07) * sqrt(on.far_big(at)), 0.55, Ink.MENDER_CORAL, 0.35, {"pull": 7.0, "spin": 0.0})


## One of the quills in somebody, or of the mark over them, falls away as its second is up. size, floor
func mender_shed(at: Vector3, m: Dictionary) -> void:
	on.scrap(Kit.QUILL, at, Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)), m.size, 1.0, Ink.QUILL.darkened(0.2), m.floor, {"spin": 9.0})
