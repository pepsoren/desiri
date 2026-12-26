extends Node3D
## What lasts round Merjensy: her beam, and the light in her while Every light comes and lasts.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Kit := preload("res://vfx/kit.gd")

var player: Node
var side := Color.WHITE
var _touch := 0.0
var _beats := 0
var _rose := false
var _big := false
var _winds := false


## She begins something: her lamps are told to burst.
func starts(slot: int, phase: int) -> void:
	var winding: bool = phase == 1 and slot >= 0 and slot < player.hero.abilities.size() and player.hero.abilities[slot].sound == "overload_start"
	if winding and not _winds:
		Vfx.play("overload_start", player.view.global_position, {"side": side, "own": player.is_local})
	_winds = winding


func beam(from: Vector3, to: Vector3, feeding: bool, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage or from.distance_to(to) < 0.3:
		return
	var own: bool = player.is_local
	var way := (to - from).normalized()
	var far := from.distance_to(to)
	var beat := 1.0 + 0.16 * sin(floorf(stage.clock * 24.0) * 1.9)
	var wide := (0.30 if feeding else 0.17) * beat
	# in his own eyes it is thin at the hand, or it would hide what it burns
	stage.cord(from, to, Vector2(wide * 0.22 if own else wide * 0.6, wide * (1.5 if own else 1.25)), Ink.MERJENSY, 0.95 if feeding else 0.8, Kit.OWN_FLAME if own else Kit.FLAME, 5.0 if own else 11.0, 0.0 if own else 0.035)
	if not own: # whose it is: a thread of the crew's colour winding along it
		stage.cord(from, to, Vector2(0.03, 0.03), side, 0.0, Kit.SOLID, 0.0, 0.13, 0.4)
	# drops of flame run along it, thick and close together when it feeds
	var gap := 1.5 if feeding else 3.6
	var i := 0
	while i * gap < far and i < 14:
		var d := fmod(stage.clock * 15.0 + i * gap, far)
		if not own or d > 1.8:
			var p := (from + way * d).move_toward(Vfx.stage.eye(), 0.05)
			stage.still(Kit.DROP, p, (0.26 if feeding else 0.15) * minf(1.0, d * 0.5 + 0.3), Ink.MERJENSY, 1.0, 0.0, 0.0, false, way, 1.8)
		i += 1
	stage.still(Kit.SPLAT, from.move_toward(Vfx.stage.eye(), 0.03), (0.13 if own else 0.34) * beat, Ink.MERJENSY, 0.95, fmod(floorf(stage.clock * 14.0) * 0.61, 1.0)) # it wells up in his palm
	var end := to.move_toward(Vfx.stage.eye(), 0.06)
	stage.still(Kit.SPLAT, end, (0.62 if feeding else 0.34) * beat * (0.8 if own else 1.0), Ink.MERJENSY, 0.95, fmod(floorf(stage.clock * 14.0) * 0.37, 1.0))
	_touch -= dt
	if _touch <= 0.0:
		_touch = 0.06
		Vfx.play("beam_touch", to, {"way": -way, "feeding": feeding})


## Every light comes (t: seconds of its 1.5 gone) or lasts.
func shine(rising: bool, t: float, big: bool, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage:
		return
	var feet: Vector3 = player.view.global_position
	var own: bool = player.is_local
	var more := {"side": side, "own": own}
	if rising and int(t * 4.0) >= _beats:
		_beats += 1
		more.share = clampf(t / 1.5, 0.0, 1.0)
		Vfx.play("every_light_rise", feet, more)
	if not rising:
		if _rose and big:
			Vfx.play("every_light", feet, more)
		_beats = 0
	_rose = rising or _rose and not big and not _big and t < 0.2
	_big = big
	if own or not (rising or big):
		return
	# seen on her by both crews: rings turning round her and a flame over her head
	var head := feet + Vector3(0, player.hero.body_height + 0.35, 0)
	var f := clampf(t / 1.5, 0.0, 1.0) if rising else 1.0
	stage.still(Kit.DROP, head + Vector3(0, 0.25 * f, 0), 0.4 + 0.45 * f + 0.08 * sin(stage.clock * 23.0), Ink.MERJENSY, 1.0, 0.0, 0.0, false, Vector3.UP, 1.6)
	for i in 2:
		var up := fmod(stage.clock * (0.8 if big else 1.6) + i * 0.5, 1.0)
		stage.still(Kit.RING, feet + Vector3(0, 0.1 + 2.2 * up, 0), 1.9 - 0.7 * up, Ink.MERJENSY if i else side, 0.5, fmod(stage.clock * 0.5 + i * 0.5, 1.0), 0.15 + 0.6 * up, false, Vector3.ZERO, 1.0, Kit.FLAT)
	if randf() < dt * 14.0:
		var a := randf() * TAU
		stage.bit(Kit.DROP, feet + Vector3(cos(a) * 0.8, 0.1, sin(a) * 0.8), Vector3(0, randf_range(1.5, 3.0), 0), Vector2(0.14, 0.03), 0.8, Ink.MERJENSY, 0.9, {"lie": Kit.ALONG, "long": 1.7})
