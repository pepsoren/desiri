extends RefCounted
## Korda: thin magenta lines and flat strips of glossy brown-black tape. Lines run, whip and tear away;
## scraps of tape tumble. Never anything round and soft, never a star. What hangs about the things they leave
## is drawn in abilities/korda_view.gd.

const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MOMENTS := ["korda_needle", "korda_needle_end", "korda_lash_wind", "korda_lash", "korda_lash_end", "korda_rewind", "korda_rewound",
		"korda_tie", "korda_untie", "korda_torn", "korda_guard", "korda_guard_hit", "korda_catch",
		"korda_flip_wind", "korda_flip_far", "korda_flip_first",
		"korda_loop_throw", "korda_loop_land", "korda_loop_start", "korda_loop_hit", "korda_loop_break", "korda_loop_end",
		"korda_playback_wind", "korda_playback", "korda_playback_end",
		"korda_echo_on", "korda_echo_hit", "korda_echo_sent", "korda_echo_off", "korda_marked",
		"korda_reel_wind", "korda_reel_open", "korda_reel_end"]

var on: Node3D


## Thin lines thrown out from a point, along `way` or all round when it is zero.
func _threads(at: Vector3, way: Vector3, n: int, long: float, life: float, color: Color, wide := 0.9, run := 0.06) -> void:
	for i in Vfx.some(n):
		var out: Vector3 = on.around(way, wide if way != Vector3.ZERO else 1.0)
		var far := long * randf_range(0.5, 1.0)
		on.strip(at + out * far * 0.12, at + out * far, Vector2(0.022, 0.004), life * randf_range(0.7, 1.1), color, 0.5, {"run": run, "wave": 0.03, "flow": 5.0})


## Scraps of tape, tumbling and falling.
func _scraps(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float) -> void:
	var eye := on.get_viewport().get_camera_3d()
	if eye: # small before the eyes of who is hit
		size *= clampf(eye.global_position.distance_to(at) / 3.0, 0.3, 1.0)
	for i in Vfx.some(n):
		var v: Vector3 = on.around(way, 0.8 if way != Vector3.ZERO else 1.0) * speed * randf_range(0.4, 1.0)
		on.bit(Kit.SCRAP, at + v * 0.02, v, Vector2(size, size * 0.6) * randf_range(0.7, 1.3), life * randf_range(0.7, 1.2),
				Ink.KORDA_TAPE if i % 3 else Ink.KORDA, 0.0 if i % 3 else 0.4, {"drag": 3.0, "pull": 5.0, "spin": randf_range(4.0, 9.0)})


## A loop of tape round `middle`: short runs of line that come one after the other, then tear away.
func _loop(middle: Vector3, radius: float, pieces: int, wide: float, life: float, color: Color, up := 0.0, turn := 0.0, late := 0.0, rise := 0.0) -> void:
	for i in pieces:
		var a := turn + i * TAU / pieces
		var b := turn + (i + 1) * TAU / pieces
		var from := middle + Vector3(cos(a) * radius, up * sin(a * 2.0) + rise * i / pieces, sin(a) * radius)
		var to := middle + Vector3(cos(b) * radius, up * sin(b * 2.0) + rise * (i + 1) / pieces, sin(b) * radius)
		on.strip(from, to, Vector2(wide, wide * 0.6), life, color, 0.3 if color == Ink.KORDA else 0.0, {"run": 0.05, "style": Kit.bent(Kit.SOLID, TAU / pieces), "late": late + i * 0.012})


# ---- the needles and the Lash

## Off a fingertip. way: where it goes
func korda_needle(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	on.strip(at, at + way * (0.35 if own else 0.7), Vector2(0.012 if own else 0.03, 0.002), 0.09, Ink.KORDA, 0.7, {"run": 0.03, "style": Kit.SOLID})
	if not own:
		_threads(at, way, 2, 0.3, 0.12, Ink.KORDA, 0.5)


## A needle stops on stone or a person. way: back off it
func korda_needle_end(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = -(m.get("way", Vector3.FORWARD) as Vector3)
	_threads(at, way, 4, 0.34 * on.far_big(at), 0.2, Ink.KORDA)
	_scraps(at, way, 2, 2.0, 0.045, 0.3)


## Drawing the blade out of the tape round their arm.
func korda_lash_wind(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var k := 0.6 if own else 1.0
	_loop(at, 0.34 * k, 7, 0.06 * k, 0.16, Ink.KORDA, 0.05 * k, randf() * TAU)
	_threads(at, Vector3.ZERO, 3, 0.4 * k, 0.12, Ink.KORDA_TAPE)


func korda_lash(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var k := 0.45 if own else 1.0
	var side := way.cross(Vector3.UP).normalized()
	on.strip(at - side * 0.45 * k - way * 0.2, at + way * 1.0 * k, Vector2(0.10 * k, 0.01), 0.18, Ink.KORDA_TAPE, 0.0, {"run": 0.05, "wave": 0.08, "flow": 8.0})
	on.strip(at - side * 0.40 * k - way * 0.1, at + way * 1.1 * k, Vector2(0.025 * k, 0.004), 0.16, Ink.KORDA, 0.6, {"run": 0.05, "wave": 0.08, "flow": 8.0})
	_scraps(at, way, 2, 3.0, 0.06 * k, 0.3)


func korda_lash_end(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = -(m.get("way", Vector3.FORWARD) as Vector3)
	var big: float = on.far_big(at)
	var side := way.cross(Vector3.UP).normalized()
	for s: float in [-1.0, 1.0]: # a cross cut, as a blade leaves
		var half := (side * s + Vector3.UP).normalized() * 0.34 * big
		on.strip(at - half + way * 0.05, at + half + way * 0.05, Vector2(0.05 * big, 0.006), 0.22, Ink.KORDA, 0.6, {"run": 0.04, "style": Kit.SOLID, "late": 0.02 if s > 0.0 else 0.0})
	_scraps(at, way, 7, 4.0, 0.09, 0.45)
	on.flash(at, Ink.KORDA, 0.8, 2.5, 0.1)


## The tape winds back: a turning line about their hand.
func korda_rewind(at: Vector3, m: Dictionary) -> void:
	var k := 0.35 if m.get("own", false) else 1.0
	_loop(at, 0.20 * k, 8, 0.02 * k, 0.3, Ink.KORDA, 0.0, randf() * TAU, 0.0, 0.14 * k)


func korda_rewound(at: Vector3, m: Dictionary) -> void:
	var k := 0.35 if m.get("own", false) else 1.0
	_threads(at, Vector3.UP, 4, 0.35 * k, 0.16, Ink.KORDA, 0.6)


# ---- what is left on people

## A thread is tied round them: it whips about twice and draws tight. own: seen by the tied one
func korda_tie(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		_threads(at + Vector3(0, 0.1, 0), Vector3.ZERO, 6, 0.6, 0.25, Ink.KORDA)
		return
	_loop(at, 0.75, 10, 0.05, 0.16, Ink.KORDA, 0.2, randf() * TAU)
	_loop(at + Vector3(0, -0.2, 0), 0.48, 10, 0.04, 0.3, Ink.KORDA_TAPE, 0.1, randf() * TAU, 0.08)
	_scraps(at, Vector3.ZERO, 4, 2.0, 0.07, 0.35)
	on.flash(at, Ink.KORDA, 0.8, 2.5, 0.12)


func korda_untie(at: Vector3, _m: Dictionary) -> void:
	_scraps(at, Vector3.DOWN, 6, 1.6, 0.07, 0.5)
	_threads(at, Vector3.DOWN, 3, 0.5, 0.25, Ink.KORDA)


## The tear goes on: a cut opens again.
func korda_torn(at: Vector3, m: Dictionary) -> void:
	var k := 0.4 if m.get("own", false) else 1.0
	var off := Vector3(randf_range(-0.2, 0.2), randf_range(-0.25, 0.3), randf_range(-0.2, 0.2)) * k
	var line := Vector3(randf_range(-1, 1), randf_range(0.3, 1), randf_range(-1, 1)).normalized() * 0.16 * k
	on.strip(at + off - line, at + off + line, Vector2(0.03 * k, 0.003), 0.2, Ink.KORDA, 0.6, {"run": 0.04, "style": Kit.SOLID})
	_scraps(at + off, Vector3.DOWN, 2, 1.2, 0.05 * k, 0.4)


## Extra health winds up round them. at: their feet
func korda_guard(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		return # the number by their health says it, and it would be in their eyes
	for i in 3:
		_loop(at + Vector3(0, 0.3 + i * 0.45, 0), 0.62, 9, 0.05, 0.35, Ink.KORDA_TAPE if i != 1 else Ink.KORDA, 0.04, i * 1.3, i * 0.07, 0.25)


func korda_guard_hit(at: Vector3, m: Dictionary) -> void:
	if not m.get("own", false):
		_scraps(at, Vector3.ZERO, 4, 2.5, 0.09, 0.35)
		_loop(at, 0.55, 8, 0.035, 0.14, Ink.KORDA, 0.05, randf() * TAU)


## The Loop has them: tape whips round their legs. at: by their knees
func korda_catch(at: Vector3, m: Dictionary) -> void:
	var k := 0.6 if m.get("own", false) else 1.0
	for i in 3:
		_loop(at + Vector3(0, -0.3 + i * 0.22, 0), 0.65 * k, 10, 0.06 * k, 0.28, Ink.KORDA_TAPE if i % 2 == 0 else Ink.KORDA, 0.08, i * 2.1, i * 0.05)
	_threads(at, Vector3.UP, 6, 0.8, 0.22, Ink.KORDA)
	on.flash(at, Ink.KORDA, 1.0, 3.0, 0.14)


# ---- Flip

## The reels stop dead. at: their back
func korda_flip_wind(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var k := 0.3 if own else 1.0
	_loop(at, 0.55 * k, 10, 0.04 * k, 0.2, Ink.KORDA_TAPE, 0.1 * k, randf() * TAU)
	_threads(at, Vector3.ZERO, 4, 0.55 * k, 0.14, Ink.KORDA)


## To the far side: the tape bursts loose. at: their feet; push: it shoves
func korda_flip_far(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var chest := at + Vector3(0, 1.1, 0)
	for i in 9: # the whirl that hides the change of body
		var from := chest + Vector3(0, -0.9 + i * 0.22, 0)
		if not own:
			_loop(from, 0.55 + 0.12 * sin(i * 1.7), 8, 0.07, 0.22, Ink.KORDA_TAPE if i % 3 else Ink.KORDA, 0.1, i * 0.9, i * 0.008)
	if not own:
		_scraps(chest, Vector3.ZERO, 14, 5.0, 0.11, 0.45)
		on.flash(chest, Ink.KORDA, 2.0, 5.0, 0.18)
	on.hoop(at, 4.0, 0.3, Ink.KORDA) # as far as it shoves
	_hands(m, 0.17, Ink.KORDA_TAPE, 14.0)
	_threads(chest if not own else at + Vector3(0, 0.2, 0), Vector3.ZERO, 12, 3.0, 0.22, Ink.KORDA)


## Back to the first: it winds itself in, from wide to close.
func korda_flip_first(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		_threads(at + Vector3(0, 0.2, 0), Vector3.UP, 6, 0.6, 0.2, Ink.KORDA, 1.0)
		_hands(m, 0.10, Ink.KORDA, -10.0)
		return
	var chest := at + Vector3(0, 1.1, 0)
	for i in 8:
		_loop(chest + Vector3(0, -0.8 + i * 0.24, 0), 1.0 - i * 0.07, 8, 0.05, 0.2, Ink.KORDA if i % 3 == 0 else Ink.KORDA_TAPE, 0.06, -i * 0.8, i * 0.015)
	_scraps(chest, Vector3.UP, 6, 2.0, 0.08, 0.4)


## Their own flip, in their own eyes: tape about each hand, out (spin up) or winding in.
func _hands(m: Dictionary, radius: float, color: Color, spin: float) -> void:
	for h: Vector3 in m.get("hands", []):
		for i in 3:
			_loop(h + Vector3(0, -0.04 * i, 0.03 * i), radius * (1.0 - i * 0.18), 8, 0.012, 0.3, Ink.KORDA if i == 1 else color, 0.02, spin * i * 0.1, i * 0.04, signf(spin) * 0.05)


# ---- the Loop

func korda_loop_throw(at: Vector3, m: Dictionary) -> void:
	var k := 0.35 if m.get("own", false) else 1.0
	_threads(at, Vector3.ZERO, 5, 0.5 * k, 0.16, Ink.KORDA)
	_scraps(at, Vector3.UP, 3, 2.0, 0.07 * k, 0.3)


## It clatters down.
func korda_loop_land(at: Vector3, _m: Dictionary) -> void:
	on.puffs(at + Vector3(0, 0.05, 0), 5, 0.3, 0.3, 0.3, Ink.DUST, 1.4, 0.2)
	_threads(at + Vector3(0, 0.15, 0), Vector3.UP, 5, 0.5, 0.2, Ink.KORDA)


## It plays: the circle runs out from it.
func korda_loop_start(at: Vector3, m: Dictionary) -> void:
	on.hoop(at, 5.0, 0.45, Ink.KORDA, m.get("side", Color(1, 1, 1, 0)))
	_loop(at + Vector3(0, 0.6, 0), 0.6, 12, 0.05, 0.4, Ink.KORDA, 0.1, 0.0, 0.0, 0.5)
	on.flash(at + Vector3(0, 0.7, 0), Ink.KORDA, 1.6, 6.0, 0.3)


func korda_loop_hit(at: Vector3, m: Dictionary) -> void:
	on.slivers(at, Vector3.ZERO, 4, 3.0, 0.07, 0.2, m.get("side", Ink.KORDA), 0.5)
	_scraps(at, Vector3.UP, 3, 2.0, 0.06, 0.3)


func korda_loop_break(at: Vector3, _m: Dictionary) -> void:
	_scraps(at + Vector3(0, 0.3, 0), Vector3.UP, 18, 4.5, 0.12, 0.8)
	_threads(at + Vector3(0, 0.3, 0), Vector3.UP, 10, 1.6, 0.35, Ink.KORDA)
	on.rubble(at + Vector3(0, 0.1, 0), 7, 0.08, 3.5, Color("6d665c"), at.y)
	on.hoop(at, 2.0, 0.3, Ink.KORDA)


## Run out: the tape goes slack and drops.
func korda_loop_end(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(10):
		var a := i * TAU / 10.0
		var out := Vector3(cos(a), 0, sin(a))
		on.strip(at + out * 0.4 + Vector3(0, 0.8, 0), at + out * 1.1 + Vector3(0, 0.05, 0), Vector2(0.05, 0.01), 0.5, Ink.KORDA_TAPE, 0.0, {"run": 0.2, "wave": 0.1, "flow": 2.0})
	_scraps(at + Vector3(0, 0.5, 0), Vector3.DOWN, 5, 1.0, 0.07, 0.5)


# ---- Playback and the echo

func korda_playback_wind(at: Vector3, m: Dictionary) -> void:
	var k := 0.65 if m.get("own", false) else 1.0
	_loop(at, 0.45 * k, 9, 0.07 * k, 0.3, Ink.KORDA_TAPE, 0.0, randf() * TAU, 0.0, 0.25 * k)
	_loop(at, 0.47 * k, 9, 0.035 * k, 0.3, Ink.KORDA, 0.0, randf() * TAU, 0.05, 0.25 * k)
	on.flash(at, Ink.KORDA, 0.5 * k, 2.5, 0.25)


func korda_playback(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	var way: Vector3 = m.way
	var k := 0.45 if own else 1.0
	on.strip(at, at + way * 1.6 * k, Vector2(0.09 * k, 0.02), 0.2, Ink.KORDA_TAPE, 0.0, {"run": 0.08, "wave": 0.12, "flow": 6.0})
	on.strip(at, at + way * 1.7 * k, Vector2(0.02 * k, 0.004), 0.2, Ink.KORDA, 0.7, {"run": 0.08, "wave": 0.12, "flow": 6.0})


func korda_playback_end(at: Vector3, m: Dictionary) -> void:
	var way: Vector3 = -(m.get("way", Vector3.FORWARD) as Vector3)
	_scraps(at, way, 6, 2.0, 0.08, 0.5)
	_threads(at, way, 3, 0.5 * on.far_big(at), 0.25, Ink.KORDA)


## An echo comes: tape runs up from the floor where they stood. at: its feet
func korda_echo_on(at: Vector3, m: Dictionary) -> void:
	for i in Vfx.some(12):
		var a := i * TAU / 12.0
		var out := Vector3(cos(a), 0, sin(a)) * 0.55
		on.strip(at + out, at + out * 0.6 + Vector3(0, randf_range(1.4, 2.1), 0), Vector2(0.035, 0.005), 0.35, Ink.KORDA if i % 3 else Ink.KORDA_TAPE, 0.4, {"run": 0.18, "wave": 0.06, "flow": 4.0, "late": i * 0.008})
	on.hoop(at, 1.4, 0.35, Ink.KORDA, m.get("side", Color(1, 1, 1, 0)))
	on.flash(at + Vector3(0, 1.2, 0), Ink.KORDA, 1.4, 5.0, 0.25)


func korda_echo_hit(at: Vector3, _m: Dictionary) -> void:
	_threads(at, Vector3.ZERO, 6, 0.55 * on.far_big(at), 0.16, Ink.KORDA)
	_scraps(at, Vector3.ZERO, 4, 3.0, 0.07, 0.3)


## The hurt arrives at the one it echoes. own: on their own screen
func korda_echo_sent(at: Vector3, m: Dictionary) -> void:
	if m.get("own", false):
		_threads(at, Vector3.ZERO, 5, 0.5, 0.2, Ink.KORDA)
		return
	for i in 2:
		_loop(at + Vector3(0, -0.3 + i * 0.5, 0), 0.6, 8, 0.045, 0.14, Ink.KORDA, 0.1, randf() * TAU, i * 0.04)
	_threads(at, Vector3.ZERO, 6, 0.8, 0.18, Ink.KORDA)


## It goes: its lines fall apart from the top down. spent: it was shot empty
func korda_echo_off(at: Vector3, m: Dictionary) -> void:
	var spent: bool = m.get("spent", false)
	for i in Vfx.some(10):
		var off := Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
		var high := randf_range(0.9, 1.9)
		on.strip(at + off + Vector3(0, high, 0), at + off * 1.6 + Vector3(0, maxf(0.05, high - 1.1), 0), Vector2(0.03, 0.004), 0.35, Ink.KORDA, 0.3, {"run": 0.16, "wave": 0.05, "flow": 3.0})
	_scraps(at + Vector3(0, 1.2, 0), Vector3.ZERO, 14 if spent else 7, 4.0 if spent else 1.5, 0.09, 0.6)


## On the marked one's own screen.
func korda_marked(at: Vector3, _m: Dictionary) -> void:
	_loop(at + Vector3(0, -0.5, 0), 0.9, 12, 0.03, 0.5, Ink.KORDA, 0.1)


# ---- Last reel

## Reels backwards, and up on their toes. at: their feet
func korda_reel_wind(at: Vector3, m: Dictionary) -> void:
	var own: bool = m.get("own", false)
	for i in 7:
		if own and i > 2:
			break
		_loop(at + Vector3(0, 0.1 + i * 0.32, 0), 1.5 - i * 0.13, 9, 0.04, 0.3, Ink.KORDA_TAPE if i % 2 else Ink.KORDA, 0.08, -i * 1.1, i * 0.18, 0.2)


## The dome opens. size: how far it reaches
func korda_reel_open(at: Vector3, m: Dictionary) -> void:
	var size: float = m.get("size", 12.0)
	on.hoop(at, size, 0.55, Ink.KORDA, m.get("side", Color(1, 1, 1, 0)))
	for i in Vfx.some(24):
		var a := i * TAU / 24.0
		var out := Vector3(cos(a), 0, sin(a))
		on.strip(at + out * 0.8 + Vector3(0, 0.3, 0), at + out * size * 0.95 + Vector3(0, randf_range(0.1, 0.5), 0), Vector2(0.06, 0.008), 0.4, Ink.KORDA if i % 3 else Ink.KORDA_TAPE, 0.3, {"run": 0.22, "wave": 0.12, "flow": 7.0})
	_scraps(at + Vector3(0, 1.5, 0), Vector3.UP, 20, 7.0, 0.13, 0.8)
	on.flash(at + Vector3(0, 2.0, 0), Ink.KORDA, 2.5, 14.0, 0.35)
	on.jolt(at, 0.4, 14.0)


## The tape runs out: it flaps down round the rim.
func korda_reel_end(at: Vector3, _m: Dictionary) -> void:
	for i in Vfx.some(20):
		var a := i * TAU / 20.0
		var out := Vector3(cos(a), 0, sin(a)) * 12.0
		var high := randf_range(1.0, 4.0)
		on.strip(at + out * 0.95 + Vector3(0, high, 0), at + out + Vector3(0, 0.05, 0), Vector2(0.07, 0.01), 0.6, Ink.KORDA_TAPE if i % 2 else Ink.KORDA, 0.1, {"run": 0.25, "wave": 0.25, "flow": 2.0})
