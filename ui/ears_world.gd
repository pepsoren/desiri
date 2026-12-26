extends Node
## What stands or flies in the world, made audible: bells, lamps, holes, the cave-in, kites, pegs and
## Morra's charges. Heard from what everybody is told anyway; the drawing in abilities/ and heroes/ needs
## no sounds of its own. ui/ears.gd does people.
## Asked for where they are drawn, by name, because only the drawing knows when: List.DRAWN.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Drop := preload("res://abilities/drop.gd")
const Toll := preload("res://abilities/toll.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const CaveIn := preload("res://abilities/koshen_cavein.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")

const FALL := 24.0 # ticks the bell is heard coming: the length of bell_fall
const LATE := 30.0 # ticks after which a thing that landed is old news: someone who joins hears none of it

var sound: Sound

var _done := {} # Thing -> {name: true} already heard
var _flying := {} # Shot -> whether it was heard to stop


func _ready() -> void:
	set_process(sound.enabled)
	Session.told.connect(_on_told)


## The time the world is shown at, as in abilities/things_view.gd.
static func now() -> float:
	return Session.local._tick - 1.0 + Engine.get_physics_interpolation_fraction()


func _process(_dt: float) -> void:
	if not Session.local:
		_done.clear()
		_flying.clear()
		return
	var at := now()
	for t: Things.Thing in Session.things.all:
		if at < t.born or not t.ability:
			continue
		if not _done.has(t):
			_done[t] = {}
		_hear(t, at)
	for t: Things.Thing in _done.keys():
		if not Session.things.all.has(t):
			_done.erase(t)
	_hear_shots()


func _once(t: Things.Thing, name: String, when: bool, key := "", everywhere := false) -> void:
	var said: Dictionary = _done[t]
	if not key:
		key = name
	if when and not said.has(key):
		said[key] = true
		sound.heard(name, t.pos + Vector3(0, 0.6, 0), 0.0, everywhere, t.owner)


func _hear(t: Things.Thing, at: float) -> void:
	var left := t.lands - at
	var called_off := t.gone < t.lands
	var fresh := left <= 0.0 and left > -LATE and at < t.gone
	if t.ability is Drop:
		_once(t, "bell_fall", left > 4.0 and left <= FALL and not called_off)
		_once(t, "bell_land", fresh)
		_once(t, "bell_break", t.health == 0 and left <= 0.0 and at < t.gone)
	elif t.ability is Toll:
		_once(t, "toll", at < t.gone)
	elif t.ability is Dig:
		_once(t, "dig_under", left > 12.0 and not called_off and t.extra == Dig.EXIT)
		_once(t, "hole_open", fresh)
		if called_off and at >= t.gone:
			sound.cut("dig_under", t.owner)
	elif t.ability is CaveIn:
		_once(t, "cave_rumble", left > 12.0 and not called_off)
		_once(t, "cave_drop", fresh)
		if called_off and at >= t.gone:
			sound.cut("cave_rumble", t.owner)
	elif t.ability is Lamp:
		_hear_lamp(t, at)
	else:
		for s: Array in t.ability.thing_sounds(t, at):
			_once(t, s[0], true, s[1], s[2])


func _hear_lamp(t: Things.Thing, at: float) -> void:
	var there := at < t.gone and t.health > 0
	var burst: bool = t.extra & Lamp.BURST != 0
	_once(t, "lamp_throw", there and at < t.lands)
	_once(t, "lamp_on", there and at >= t.lands and at - t.lands < LATE)
	_once(t, "overload_burst", burst)
	_once(t, "lamp_break", t.health <= 0 and not burst and at < t.gone)
	var said: Dictionary = _done[t]
	if there and t.extra & Lamp.FLICKER and not burst:
		_once(t, "overload_whine", true)
	elif said.has("overload_whine"): # over: it burst, or she was stopped and may do it again
		said.erase("overload_whine")
		if not burst:
			sound.cut("overload_whine", t.owner)


## Morra's charges: as they leave her hands and where the screen shows them stop.
func _hear_shots() -> void:
	for s: RefCounted in Session.drawn_flights.all:
		if not is_instance_valid(s.node):
			continue
		if not _flying.has(s):
			_flying[s] = false
			sound.heard("bolt_fire", s.from, 0.0, false, s.owner)
		if s.done >= 0.0 and not _flying[s]:
			_flying[s] = true
			sound.heard("bolt_hit", s.node.global_position, 0.0, false, s.owner)
	for s: RefCounted in _flying.keys():
		if not Session.drawn_flights.all.has(s):
			_flying.erase(s)


func _on_told(kind: String, data: Array) -> void:
	if kind == "rubble" and sound.enabled:
		sound.heard("rubble_throw", data[2], 0.0, false, data[0])
