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
const Flight := preload("res://abilities/flight.gd")
const Frost := preload("res://abilities/azza_frost.gd")

const FALL := 24.0 # ticks the bell is heard coming: the length of bell_fall
const LATE := 30.0 # ticks after which a thing that landed is old news: someone who joins hears none of it
const PASSES := 2.2 # metres from your head at which a shot still tears past it
const PASS_LEAD := 0.16 # seconds from the start of that sound to its loudest
const TOUCH := 0.35 # metres round a body that a shot stops at it
const SOUND_SPEED := 90.0 # metres a second: a good deal more doppler than there is
const LOOPS := {"azza_black_hum": "orb", "azza_drain_hum": "blade", "azza_drain_light": "blade", "azza_frost_loop": "hum", "azza_flames": "sail",
		"korda_loop_play": "hum", "korda_echo_hum": "hum", "korda_reel_play": "orb"} # Spatial.CURVES

var sound: Sound

var _done := {} # Thing -> {name: true} already heard
var _flying := {} # Shot -> {met: whether it was heard to stop, passed: whether it was heard to go by}
var _going := {} # Thing or Shot, or [Thing] for what is heard only within it -> its loop: {voice, on, db, pitch, from, wanted}
var _in_frost := {} # frost -> {player id: true}


func _ready() -> void:
	set_process(sound.enabled)
	Session.told.connect(_on_told)


## The time the world is shown at, as in abilities/things_view.gd.
static func now() -> float:
	return Session.local._tick - 1.0 + Engine.get_physics_interpolation_fraction()


func _process(dt: float) -> void:
	if not Session.local:
		_done.clear()
		_flying.clear()
		_in_frost.clear()
		for l: Dictionary in _going.values():
			l.voice.queue_free()
		_going.clear()
		return
	var at := now()
	for t: Things.Thing in Session.things.all:
		if at < t.born or not t.ability:
			continue
		if not _done.has(t):
			_done[t] = {}
		_hear(t, at)
		_hear_field(t, at)
		if t.ability is Frost:
			_hear_frozen(t, at)
	for t: Things.Thing in _done.keys():
		if not Session.things.all.has(t):
			_done.erase(t)
			_in_frost.erase(t)
	_hear_shots(dt)
	_hear_going(dt)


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


## Shots that take time to arrive: as they leave a hand and where the screen shows them stop.
func _hear_shots(dt: float) -> void:
	for s: RefCounted in Session.drawn_flights.all:
		if not is_instance_valid(s.node):
			continue
		var ability := Flight.ability_of(s)
		if not _flying.has(s):
			_flying[s] = {met = false, passed = false, at = s.node.global_position, pitch = 1.0}
			sound.heard(ability.shot_left, s.from, 0.0, false, s.owner)
		if s.done >= 0.0 and not _flying[s].met:
			_flying[s].met = true
			var what: String = ability.shot_met_body if ability.shot_met_body and _at_body(s) else ability.shot_met_sound
			if what:
				sound.heard(what, s.node.global_position, 0.0, false, s.owner)
		elif s.done < 0.0:
			if ability.shot_passes:
				_hear_pass(s, ability)
			if ability.shot_hum:
				var f: Dictionary = _flying[s]
				var ear := get_viewport().get_camera_3d()
				if ear and dt > 0.0:
					var closing: float = (f.at.distance_to(ear.global_position) - s.node.global_position.distance_to(ear.global_position)) / dt
					f.pitch = lerpf(f.pitch, clampf(1.0 + closing / SOUND_SPEED, 0.8, 1.25), minf(1.0, dt * 12.0))
				f.at = s.node.global_position
				_keep(s, ability.shot_hum, f.at, s.owner, f.pitch)
	for s: RefCounted in _flying.keys():
		if not Session.drawn_flights.all.has(s):
			var ability := Flight.ability_of(s)
			# one that went its whole way and bursts in the air, like Azza's ball
			if not _flying[s].met and s.drawn >= s.reach and ability.shot_bursts:
				sound.heard(ability.shot_met_sound, s.at(1e9), 0.0, false, s.owner)
			_flying.erase(s)


## Whether it was somebody it stopped at.
static func _at_body(s: RefCounted) -> bool:
	var at: Vector3 = s.node.global_position
	for q: Player in Session.players.values():
		if q.crew == s.crew or not q.is_local and not q.view.visible:
			continue
		var feet: Vector3 = q.view.global_position
		var near := Geometry3D.get_closest_point_to_segment(at, feet, feet + Vector3(0, q.hero.body_height, 0))
		if near.distance_to(at) < q.hero.body_radius + TOUCH + Flight.ability_of(s).shot_radius:
			return true
	return false


## An enemy's shot on its way past your head: started early enough to be loudest as it goes by.
func _hear_pass(s: RefCounted, ability: RefCounted) -> void:
	var me: Player = Session.local
	if _flying[s].passed or s.crew == me.crew or not me.alive:
		return
	var head: Vector3 = me.view.global_position + Vector3(0, me.hero.eye, 0)
	var ahead: float = (head - s.node.global_position).dot(s.direction)
	if ahead > s.speed * PASS_LEAD:
		return
	_flying[s].passed = true
	var near: Vector3 = s.node.global_position + s.direction * ahead
	if ahead > 0.0 and near.distance_to(head) < PASSES and near.distance_to(head) > me.hero.body_radius:
		sound.play_at(ability.shot_passes, near, 0.0, s.owner)


## What lies on the ground or flies home and goes on sounding: heard from the part of it that is nearest to you.
func _hear_field(t: Things.Thing, at: float) -> void:
	var within: Array = t.ability.thing_within(t, at, Session.local.view.global_position)
	if within and Sound.List.LOOPS.has(within[0]):
		if not _going.has([t]):
			_going[[t]] = {voice = sound.looper(self, within[0]), on = 0.0, db = 0.0, pitch = 1.0}
		_going[[t]].from = maxf(0.0, within[1])
		_going[[t]].wanted = true
	var goes: Array = t.ability.thing_loop(t, at)
	if not goes:
		return
	var from: Vector3 = goes[2]
	if goes[1] > 0.0:
		var to: Vector3 = Session.local.view.global_position - from
		from += Vector3(to.x, 0, to.z).limit_length(goes[1]) + Vector3(0, 0.4, 0)
	_keep(t, goes[0], from, t.owner)
	if goes.size() > 3 and _going.has(t):
		_going[t].from = maxf(0.0, goes[3])


## Somebody of the other crew sets foot in the frost.
func _hear_frozen(t: Things.Thing, at: float) -> void:
	var was: Dictionary = _in_frost.get(t, {})
	var now := {}
	if at >= t.lands and at < t.gone:
		var wide := Frost.radius_of(t)
		for q: Player in Session.players.values():
			var feet: Vector3 = q.view.global_position
			if q.crew == t.crew or not q.alive or not q.is_local and (not q.view.visible or Kit.absent(q.track.act)) \
					or Vector2(feet.x - t.pos.x, feet.z - t.pos.z).length() > wide + (0.4 if was.has(q.id) else 0.0):
				continue
			if was.has(q.id) or t.ability.covers(t, q, feet, int(at)):
				now[q.id] = true
				if not was.has(q.id):
					sound.heard("azza_frost_step", feet + Vector3(0, 0.2, 0), 0.0, false, q.slot)
	_in_frost[t] = now


## This goes on for another frame, there.
func _keep(key: Object, name: String, at: Vector3, who: int, pitch := 1.0) -> void:
	if not Sound.List.LOOPS.has(name): # not recorded yet
		sound.unknown[name] = true
		return
	if not _going.has(key):
		_going[key] = {voice = sound.looper(self, name, LOOPS[name]), on = 0.0, from = -1.0}
	var l: Dictionary = _going[key]
	var p: Player = Session.by_slot(who)
	var mate: bool = p != null and p.crew == Session.local.crew
	l.voice.global_position = at
	l.voice.set_meta("mate", mate and not p.is_local)
	l.db = -3.0 if p and p.is_local else Sound.RANKS.warn[sound.threat.rank(who)] if LOOPS[name] == "orb" else -6.0 if mate else 0.0
	l.pitch = pitch
	l.wanted = true


func _hear_going(dt: float) -> void:
	for key: Variant in _going.keys():
		var l: Dictionary = _going[key]
		l.on = move_toward(l.on, 1.0 if l.wanted else 0.0, dt / (0.1 if l.wanted else 0.15))
		if not l.wanted and l.on <= 0.0:
			l.voice.queue_free()
			_going.erase(key)
			continue
		l.wanted = false
		sound.run(l.voice, l.on, l.db, l.pitch, l.from)


func _on_told(kind: String, data: Array) -> void:
	if kind == "rubble" and sound.enabled:
		sound.heard("rubble_throw", data[2], 0.0, false, data[0])
