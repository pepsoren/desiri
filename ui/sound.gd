extends Node
## Plays the recorded sounds in res://sounds (built by audio2/*.py). Quiet until it matters: whoever is a
## danger to you comes forward (ui/threat.gd), your own crew stays back, what you did yourself is always
## heard, and everything out in the world has a place (ui/spatial.gd).

const List := preload("res://ui/sound_list.gd")
const Spatial := preload("res://ui/spatial.gd")
const Buses := preload("res://ui/buses.gd")
const Threat := preload("res://ui/threat.gd")
const Nav := preload("res://bots/nav.gd")

const SOUNDS := List.SHARED
const HEADROOM := -3.0 # on everything, so a ten-player fight seldom leans on the limiter
const WORLD_VOICES := 24
const PER_PERSON := 2 # more of one sound from one person only turns to mush
const MORE := {"sella_pod_pop": 4, "sella_pod_pop_big": 4, "sella_pod_pop_run": 4} # but these are told apart, see abilities/things_view.gd
const FADE := 450.0 # dB a second, for what is cut short
## Seconds in which the same sound from the same person is the same sound: guessed here, then confirmed.
const TWICE := 0.3
const TWICE_FOR := {"hit": 0.05, "hit_big": 0.05, "hurt": 0.12, "near_miss": 0.15, "ring_hit": 0.07, "bell_hit": 0.07, "ripple": 0.1, "reva_blade_hit": 0.12, "moda_wall_hit": 0.12, "moda_fire_end": 0.1,
		"ines_miss": 0.1, "sella_pod_ripe": 1.0, "sella_pod_swell": 0.0, "sella_pod_pop": 0.0, "sella_pod_pop_big": 0.0, "sella_pod_pop_run": 0.0, "sella_rain_pop": 0.05, "sella_rain_pod": 0.05, "sella_seed_hit": 0.1, "sella_sling_burst": 0.0, "korda_needle": 0.0, "korda_needle_hit": 0.05, "korda_needle_wall": 0.05, "korda_needle_by": 0.1, "korda_loop_hit": 0.1, "korda_echo_hit": 0.08, "korda_echo_sent": 0.15, "korda_guard_hit": 0.1, "anka_caught": 0.12, "anka_grab": 0.6, "anka_aside": 0.12, "mender_spit_hit": 0.05, "mender_spit_wall": 0.05, "mender_quill_in": 0.1, "mender_pierced": 0.05, "lejen_shot": 0.0, "lejen_burst": 0.0, "lejen_all": 0.0, "lejen_round": 0.05, "bali_fist": 0.2, "bali_kick": 0.2, "bali_fist_hit": 0.2, "bali_fist_wall": 0.2, "claim": 6.0, "beam_on": 1.4, "beam_off": 1.4, "shot": 0.0, "ines_shot": 0.0, "bolt_fire": 0.0}
## What a sound out there gains or loses by whose it is: [first in line, next two, the rest, your crew], dB.
const RANKS := {
	"hush": [-2.0, -4.0, -9.0, -9.0], "step": [-5.0, -8.0, -14.0, -22.0], "hit": [0.0, -2.0, -9.0, -15.0],
	"act": [1.0, -2.0, -7.0, -13.0], "gun": [0.0, -4.0, -11.0, -14.0], "warn": [3.0, 0.0, -5.0, -11.0],
	"big": [2.0, 0.0, -4.0, -8.0], "fall": [3.0, 2.0, 0.0, -4.0], "ult": [3.0, 2.0, 0.0, -7.0],
}
## What wears on you from close by, or is not your business from far: name -> [metres, dB, metres, dB], even in between.
const BY_METRES := {"anka_hit": [3.5, 4.0, 8.0, 0.0], "rubble_lift": [5.0, -7.0, 13.0, 0.0], "rubble_throw": [5.0, -5.0, 13.0, 0.0], "ines_recall": [10.0, 0.0, 20.0, -7.0], "bolt_fire": [12.0, 2.5, 22.0, 0.0], "mender_spit": [10.0, 10.0, 26.0, 4.0], "bali_thrust": [9.0, 6.0, 45.0, -6.0]}
const GUN_FAR := [12.0, 38.0] # metres: up to the first a gun is all near, from the second on all far, both in between
## The world steps back a moment, so that this is heard as it starts: [crowd dB, heavy dB, your own dB, seconds].
const ROOM := {
	"call": [-8.0, -5.0, -5.0, 1.3], "told": [-9.0, -4.0, -5.0, 0.4], "hit": [-5.0, -2.0, -6.0, 0.07],
	"own": [-5.0, -1.5, 0.0, 0.25], "big": [-6.0, 0.0, -3.0, 0.4], "ult": [-12.0, 0.0, -6.0, 1.2],
	"own_ult": [-12.0, -6.0, 0.0, 1.2], "hurt": [-6.0, -2.0, -8.0, 0.14], "down": [-14.0, -10.0, 0.0, 0.8],
	"broken": [-12.0, -12.0, -12.0, 0.45],
}
const TALK := [-5.0, -2.0, -2.0] # the same while the announcer speaks
const CHAT := [-3.0, -1.0, -3.0] # and while one of your crew says something
const SHOUT := [-10.0, -3.0, -4.0] # and while somebody says their ultimate is coming
const LET_GO := 45.0 # dB a second back up
const TOLD := ["azza_frost_step", "korda_tied", "korda_caught", "korda_marked", "korda_grey", "mender_opened", "claim", "seen_through", "staggered", "kill", "ult_ready", "held"] # what you must know about yourself
const FEEDBACK := ["hit", "hit_big", "kill", "ult_ready", "staggered", "ping", "ping_enemy"] # never pushed back by anything, no room on it
const OWN := ["swing_hit", "claw_hit", "bell_throw", "bell_land", "ring_windup", "ring_up", "ring_down", "ines_volley", "rubble_throw", "moda_shotgun", "moda_wall_up", "overload_start", "reva_dash", "reva_bump", "reva_rush", "reva_unseen_windup", "azza_fire_hit", "azza_frost_creep", "azza_drain_hit", "sella_harvest", "sella_sling_throw", "korda_lash_hit", "korda_flip_far", "korda_flip_first", "anka_hit", "anka_hit_built", "anka_magnet_full", "anka_blast", "anka_blast_full", "anka_grab", "anka_slam", "anka_slam_bare", "mender_bound", "bali_leap_hit", "bali_throw", "bali_spear_in", "bali_kick_hit", "bali_flying_kick_hit", "bali_home", "lejen_walk"]
const OWN_ULT := ["toll_windup", "toll", "ines_bore_charge", "ines_bore", "cave_start", "cave_drop", "every_light_buzz", "every_light_on", "sail_crack", "sail_open", "moda_rally_roar", "moda_rally_on", "azza_black_windup", "azza_black", "sella_seed_windup", "sella_seed_open", "korda_reel_wind", "korda_reel_open", "anka_restart", "anka_rise", "mender_send", "mender_off", "mender_pounce", "mender_burst", "bali_plant", "bali_rise", "bali_dive", "bali_dive_short", "bali_dive_hit", "bali_dive_ground", "lejen_hands"]
## What you do and what is done to you, on top of the same sound from somebody else, dB.
const YOURS := {"moda_spin_up": -3.0, "moda_spin_down": -3.0, "moda_shotgun": 2.0, "moda_wall_up": 3.0, "moda_rally_roar": 3.0, "moda_rally_on": 3.0, "shot": 1.5, "ines_shot": 2.5, "bolt_fire": 1.5, "ines_reload": -5.0, "reload": -4.0, "empty": -5.0, "hurt": -2.0, "down": 5.0, "ult_ready": 4.0, "staggered": 4.0, "seen_through": 6.5, "hit": 3.0,
		"swing": 6.0, "swing_hit": 6.0, "claw_swing": 5.0, "claw_hit": 5.0, "bell_throw": 3.0, "bell_land": 4.0, "ring_windup": 1.0, "ring_up": 4.0, "rubble_throw": 3.0, "toll_windup": 3.0, "toll": 3.0, "ines_bore_charge": 3.0, "ines_bore": 4.0,
		"cave_start": 3.0, "cave_drop": 3.0, "every_light_buzz": 3.0, "every_light_on": 3.0, "sail_crack": 3.0, "sail_open": 3.0,
		"reva_blade_throw": 6.5, "reva_blade_catch": 2.0, "reva_dash": 3.0, "reva_bump": 4.0, "reva_rush": 2.0, "reva_unseen_windup": 1.0, "reva_unseen_end": 2.0,
		"azza_fire_draw": 0.0, "azza_fire": 2.5, "azza_drain_windup": 3.0, "azza_drain": 3.0, "azza_drain_back": 3.0, "azza_black_windup": 3.0, "azza_black": 3.0,
		"sella_toss": 2.0, "sella_harvest": 3.0, "sella_sling": 1.0, "sella_sling_throw": 3.0, "sella_seed_windup": 3.0, "sella_seed_open": 3.0, "sella_seed_down": 2.0, "sella_seed_tear": 3.0, "sella_seed_land": 2.0,
		"korda_needle": 1.5, "korda_lash": 4.0, "korda_flip_wind": 2.0, "korda_flip_far": 4.0, "korda_flip_first": 4.0, "korda_loop_throw": 1.0, "korda_playback": 3.0, "korda_caught": 3.0, "korda_tied": 3.0, "korda_marked": 4.0, "korda_echo_sent": 3.0, "korda_guard": 2.0,
		"korda_reel_wind": 3.0, "korda_reel_open": 3.0, "korda_grey": 3.0,
		"anka_swing": -2.0, "anka_sweep": 1.0, "anka_hit": 5.0, "anka_hit_built": 4.0, "anka_wall": 3.0, "anka_magnet_full": 1.0, "anka_blast_full": 3.0, "anka_blast": 3.0, "anka_grab": 4.0, "anka_slam": 3.0, "anka_slam_bare": 3.0, "anka_restart": 3.0, "anka_rise": 3.0,
		"mender_spit": 0.0, "mender_quill": 0.0, "mender_quill_in": 0.0, "mender_leap": 0.0, "mender_bound": 0.0, "mender_down": 0.0, "mender_send": 3.0, "mender_off": 3.0, "mender_opened": 4.0,
		"bali_thrust": 0.0, "bali_thrust_hit": 2.0, "bali_thrust_wall": 1.0, "bali_leap_hit": 3.0, "bali_plant": 3.0, "bali_rise": 3.0, "bali_dive": 3.0, "bali_dive_short": 3.0, "bali_dive_hit": 4.0, "bali_dive_ground": 3.0, "bali_fist_hit": 4.0, "bali_kick_hit": 3.0, "bali_flying_kick_hit": 3.0, "bali_throw_wind": 1.0, "bali_throw": 2.0, "bali_home": 2.0, "bali_spear_out": 2.0,
		"lejen_shot": 2.0, "lejen_burst": 1.5, "lejen_all": 3.0, "lejen_cock": 1.0, "lejen_open": -1.0, "lejen_round": 0.0, "lejen_shut": 0.0, "lejen_filled": 1.0, "lejen_walk": 1.0, "lejen_hands": 3.0}
const HIT_AFTER := 0.035 # seconds behind your shot, or its crack would hide it
const KILL_AFTER := 0.1 # and behind the hit
const READY_AFTER := 0.55 # your ultimate does not speak over a kill
const LEAD := 0.06 # seconds the world steps back before a call speaks
const DEAD_DB := -15.0 # the fight goes on over your body, further away
const DEAD_HZ := 650.0 # and as if from under water
const WORLD_LAYER := 1
const LOOKS := 0.14 # seconds between looks at the walls round what is sounding

## Whatever starts: name, the player's slot it came from or -1, where (INF for what only you hear), dB, metres.
signal played(sound: String, who: int, at: Vector3, db: float, metres: float)

## Tests only: play even without a screen.
static var forced := false

var enabled := false ## False on a headless run: nothing is loaded or played.
var hush := false ## A crate is being opened: the music steps back.
var unknown := {} ## Every name that was asked for and that nobody has made: tests look here.
var threat := Threat.new()
var spatial := Spatial.new()
var _streams := {} # name -> Array[AudioStream]
var _last := {} # name -> index played last
var _pools := {} # kind -> Array of players
var _loops: Array[AudioStreamPlayer3D] = []
var _heard := {} # [name, who or place] -> when, in microseconds
var _room := [0.0, 0.0, 0.0] # dB the world is held back by, see ROOM
var _room_until := 0
var _talk_until := 0
var _talk := TALK
var _killed := -10000 # when you last killed somebody
var _under := 0.0
var _fading := {} # voice -> its `at` when it was told to fade
var _rng := RandomNumberGenerator.new()
var _nav: RefCounted
var _nav_of := -1 # MapData.edition
var _nav_frame := -1 # one way round a corner a frame: it costs rays
var _look := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = forced or DisplayServer.get_name() != "headless"
	set_process(enabled)
	if not enabled:
		return
	_rng.randomize()
	_buses()
	for sound: String in SOUNDS:
		_load(sound, SOUNDS[sound][0])
	for sound: String in List.ALL:
		_load(sound, List.ALL[sound][0])
		for more: String in List.VERSIONS.get(sound, {}):
			_load(sound + more, List.VERSIONS[sound][more])
	for sound: String in List.LOOPS:
		_load(sound, 1)
	for pool: Array in [["gun", 4], ["self", 12], ["feedback", 6], ["reload", 1], ["call", 2], ["ui", 2], ["count", 4], ["crate", 5]]:
		_pools[pool[0]] = []
		for i: int in pool[1]:
			var v := AudioStreamPlayer.new()
			v.bus = {"call": "Calls", "count": "Count", "ui": "Interface", "crate": "Interface", "feedback": "Feedback"}.get(pool[0], "AirOwn")
			add_child(v)
			_pools[pool[0]].append(v)
	_pools.world = []
	for i in WORLD_VOICES:
		var v := AudioStreamPlayer3D.new()
		add_child(v)
		spatial.setup_voice(v, i)
		_pools.world.append(v)


func _load(sound: String, variants: int) -> void:
	var list: Array[AudioStream] = []
	for i in variants:
		var path := "res://sounds/%s.ogg" % (sound + ("_%d" % (i + 1) if variants > 1 else ""))
		var stream: AudioStreamOggVorbis
		if ResourceLoader.exists(path):
			stream = load(path)
		elif FileAccess.file_exists(path):
			stream = AudioStreamOggVorbis.load_from_file(path) # not imported yet
		if stream:
			stream.loop = List.LOOPS.has(sound)
			list.append(stream)
	_streams[sound] = list


## Effects for the world and Interface are the settings page's; the rest hangs under them, each after the one
## it sends to. Crowd is what others do all the time, Heavy the warnings and the big things, Mine what you do.
## Who makes room for whom is _make_room(): a compressor here would pump with every step.
func _buses() -> void:
	for bus: Array in [["Effects", "Master"], ["Interface", "Master"], ["Calls", "Interface"], ["Count", "Interface"], ["Announcer", "Interface"], ["Voices", "Master"], ["Feedback", "Effects"],
			["Crowd", "Effects"], ["Heavy", "Effects"], ["Mine", "Effects"], ["Around", "Effects"]]:
		if AudioServer.get_bus_index(bus[0]) < 0:
			Buses.add(bus[0], bus[1])
	for bus: String in ["Crowd", "Heavy", "Around"]:
		if not AudioServer.get_bus_effect_count(AudioServer.get_bus_index(bus)):
			var water := AudioEffectLowPassFilter.new()
			water.resonance = 0.4
			AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), water)
			AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus), 0, false)
	spatial.setup()
	if not AudioServer.get_bus_effect_count(0): # a full fight must not clip
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)


func has(sound: String) -> bool:
	return SOUNDS.has(sound) or List.ALL.has(sound)


func _level(sound: String) -> float:
	return SOUNDS[sound][1] if SOUNDS.has(sound) else List.ALL[sound][2] if List.ALL.has(sound) else List.LOOPS.get(sound, 0.0)


func _kind(sound: String) -> String:
	return List.ALL[sound][1] if List.ALL.has(sound) else List.DRAWN.get(sound, "act")


func _again(sound: String, whose: Variant) -> bool:
	var now := Time.get_ticks_usec()
	var key := [sound, whose]
	var twice: float = 0.15 if sound.begins_with("step_") else TWICE_FOR.get(sound, TWICE)
	if now - _heard.get(key, -10000000) < twice * 1000000.0:
		return true
	_heard[key] = now
	if _heard.size() > 300:
		for old: Array in _heard.keys():
			if now - _heard[old] > 2000000:
				_heard.erase(old)
	return false


# ---- what only you hear

## The pool follows from the name.
func play(sound: String, db := 0.0) -> void:
	if not enabled or not _streams.has(sound):
		return
	var kind := "self"
	if List.GUNS.has(sound):
		kind = "gun"
	elif sound in ["reload", "ines_reload"]:
		kind = "reload"
	elif sound in ["click", "vote"]:
		kind = "ui"
	elif sound in FEEDBACK:
		kind = "feedback"
	elif sound.begins_with("count"):
		kind = "count"
	elif sound.begins_with("crate_"):
		kind = "crate"
	elif sound in List.CALLS:
		kind = "call"
	if kind in ["self", "feedback"] and _again(sound, "me"):
		return
	var pool: Array = _pools[kind]
	var voice: AudioStreamPlayer = pool[0]
	for v: AudioStreamPlayer in pool:
		if not v.playing and Time.get_ticks_msec() > v.get_meta("waits", 0):
			voice = v
			break
		if v.get_meta("at", 0) < voice.get_meta("at", 0):
			voice = v # all busy: the oldest goes
	voice.set_meta("name", sound)
	voice.set_meta("who", -1)
	var inside: bool = _streams.get(sound + "_in", []) and _place_of(_ear().origin) == "tunnel"
	_start(voice, sound, sound + ("_in" if inside else ""), db + YOURS.get(sound, 0.0))
	if sound == "kill":
		_killed = Time.get_ticks_msec()
	var after: float = {"hit": HIT_AFTER, "hit_big": HIT_AFTER, "kill": KILL_AFTER, "ult_ready": READY_AFTER if Time.get_ticks_msec() - _killed < 500 else 0.0}.get(sound, 0.0)
	if after > 0.0:
		voice.stop()
		voice.set_meta("waits", Time.get_ticks_msec() + int(after * 1000.0) + 20)
		get_tree().create_timer(after).timeout.connect(voice.play)
	if kind == "call": # nothing that is still ringing covers its first note
		voice.stop()
		voice.set_meta("waits", Time.get_ticks_msec() + int(LEAD * 1000.0) + 20)
		get_tree().create_timer(LEAD).timeout.connect(voice.play)
	_make_room("call" if kind == "call" else "broken" if sound == "staggered" else "told" if sound in TOLD else "hit" if kind == "feedback" else "own_ult" if sound in OWN_ULT else "hurt" if sound == "hurt" else "down" if sound == "down" else "own" if sound in OWN else "")
	played.emit(sound, Session.local.slot if Session.local else -1, Vector3.INF, voice.volume_db, 0.0)


# ---- what is out in the world

## A sound in the world, or your own if it is yours. `who` is the slot of the player it comes from,
## -1 if nobody in particular; `everywhere` lets the whole map hear it.
func heard(sound: String, at: Vector3, db := 0.0, everywhere := false, who := -1) -> void:
	if not enabled:
		return
	if not List.ALL.has(sound):
		unknown[sound] = true
		return
	var me: Node = Session.local
	if List.ENDS.has(sound):
		cut(List.ENDS[sound], who)
	# what you do yourself is at your ear; what you put somewhere is where you put it
	if me and (_ear().origin.distance_to(at) < 0.7 or who == me.slot and at.distance_to(me.global_position) < 2.5):
		play(sound, db)
		return
	if List.GUNS.has(sound):
		_far_and_near(sound, at, db, who)
	else:
		play_at(sound, at, db, who, "ult" if everywhere else _kind(sound))


## Somebody's gun goes off.
func gun(p: Node, from: Vector3) -> void:
	if p.hero.key == "moda": # ui/ears.gd: one sound that goes on, and pellets that are one blast
		return
	var form: String = p.shoots() # as a rule the name of its sound
	var sound: String = form if has(form) else "ines_bore" if form == "bore" else "ines_shot" if p.hero.key == "ines" else "shot"
	if p == Session.local:
		play(sound)
	else:
		_far_and_near(sound, from, 0.0, p.slot)


## From close by you hear the thing itself, from far off what the streets make of it, in between both.
func _far_and_near(sound: String, at: Vector3, db: float, who: int) -> void:
	if _again(sound, who):
		return
	var metres := _ear().origin.distance_to(at)
	var far := clampf((metres - GUN_FAR[0]) / (GUN_FAR[1] - GUN_FAR[0]), 0.0, 1.0)
	if far < 0.95:
		play_at(sound, at, db + linear_to_db(cos(far * PI / 2)), who, "gun", "_near")
	if far > 0.05:
		play_at(sound, at, db + linear_to_db(sin(far * PI / 2)), who, "gun", "_far")


func _ear() -> Transform3D:
	var camera := get_viewport().get_camera_3d()
	return camera.global_transform if camera else Transform3D()


## The loudest claim wins a voice: heavy before light, then who is a danger, then the nearer one.
func play_at(sound: String, at: Vector3, db := 0.0, who := -1, kind_name := "", version := "") -> void:
	if not enabled or not _streams.has(sound):
		return
	if not kind_name:
		kind_name = _kind(sound)
	if not version and List.VERSIONS.get(sound, {}).has("_near"):
		version = "_near"
	var kind: Dictionary = List.KINDS[kind_name]
	var ear := _ear()
	var metres := ear.origin.distance_to(at)
	if metres > Spatial.CURVES[kind_name][1]:
		return
	if not List.GUNS.has(sound) and _again(sound, [who, Vector3i(at / 1.5) if who < 0 or kind.weight == 2 or sound == "hole_open" else 0]):
		return
	var rank := threat.rank(who) if who >= 0 else Threat.NEXT
	if kind_name == "step" and rank == Threat.REST and metres > 9.0 or kind_name == "hush" and rank == Threat.MATE:
		return
	db += RANKS[kind_name][rank]
	if BY_METRES.has(sound):
		var by: Array = BY_METRES[sound]
		db += lerpf(by[1], by[3], clampf((metres - by[0]) / (by[2] - by[0]), 0.0, 1.0))
	var claim: float = kind.weight * 2.0 + [3.0, 1.0, 0.0, -1.5][rank] - metres / 30.0
	var voice: AudioStreamPlayer3D
	var theirs: Array = []
	var crowd: Array = []
	for v: AudioStreamPlayer3D in _pools.world:
		if not v.playing:
			voice = v
			continue
		if _fading.has(v):
			continue
		if v.get_meta("weight") == kind.weight:
			crowd.append(v)
		if who >= 0 and v.get_meta("name") == sound and v.get_meta("who") == who:
			theirs.append(v)
	var out: Node # who gives way
	if theirs.size() >= MORE.get(sound, PER_PERSON) + int(List.GUNS.has(sound)):
		theirs.sort_custom(func(a: Node, b: Node) -> bool: return a.get_meta("at") < b.get_meta("at"))
		out = theirs[0]
	else:
		var full: Array = crowd if crowd.size() >= kind.crowd else [] if voice else _pools.world.duplicate()
		if full:
			full.sort_custom(func(a: Node, b: Node) -> bool: return a.get_meta("claim") < b.get_meta("claim"))
			out = full[0]
			if out.get_meta("claim") > claim + (0.5 if voice else 0.0):
				return
	if out and voice:
		_fading[out] = out.get_meta("at") # softly, on its own voice: cut dead it would click
	elif out:
		voice = out
	voice.set_meta("name", sound)
	voice.set_meta("who", who)
	voice.set_meta("claim", claim)
	voice.set_meta("weight", kind.weight)
	voice.set_meta("mate", rank == Threat.MATE)
	var way := [at, 0.0, false, -1.0]
	if metres > 1.5 and kind.weight < 9:
		way = _way(ear.origin, at, metres < 45.0)
	voice.set_meta("follow", kind.weight >= 5 and who >= 0 and not way[2]) # a wind-up goes along with whoever winds up
	_start(voice, sound, sound + version, db)
	spatial.start(voice, ear, way[0], kind_name, way[1], way[2], way[3], kind.weight >= List.HEAVY)
	if rank != Threat.MATE:
		_make_room("ult" if kind_name == "ult" else "big" if kind.weight >= List.HEAVY and metres < 20.0 else "")
	played.emit(sound, who, at, voice.volume_db, metres)


## How it reaches you: [where it seems to be, how much is in between 0-1, whether it comes round a corner, metres of that way].
func _way(ear: Vector3, at: Vector3, round_too := true) -> Array:
	var space := _space()
	if not space:
		return [at, 0.0, false, -1.0]
	var between := Spatial.occlusion(space, ear, at, WORLD_LAYER)
	if between > 0.99 and round_too and _nav and _nav_frame != Engine.get_process_frames():
		_nav_frame = Engine.get_process_frames()
		var way := Spatial.round_corner(_nav, space, ear, ear - Vector3(0, 1.6, 0), at - Vector3(0, 0.9, 0), at, WORLD_LAYER)
		if way:
			return [way[0], 1.0, true, way[1]]
	return [at, between, false, -1.0]


## The ways round corners are worked out beforehand, while nobody is playing yet: that takes a moment.
func know_the_map(space: PhysicsDirectSpaceState3D) -> void:
	if enabled and _nav_of != MapData.edition:
		_nav_of = MapData.edition
		_nav = Nav.new(space)


func _space() -> PhysicsDirectSpaceState3D:
	var world := get_viewport().find_world_3d()
	return world.direct_space_state if world and world.space.is_valid() else null


## Which reverb: where the listener stands.
static func _place_of(p: Vector3) -> String:
	var feet := p - Vector3(0, 1.5, 0)
	if MapData.room_of(0, feet) >= 0 or MapData.room_of(1, feet) >= 0:
		return "tunnel"
	if MapData.terrain:
		return "hall" if MapData.terrain.roofed(p) else "street"
	return "hall" if absf(p.x) < 15.0 and absf(p.z) < 15.5 else "street"


func _start(voice: Node, sound: String, file: String, db: float) -> void:
	var list: Array = _streams.get(file, [])
	if list.is_empty():
		list = _streams[sound]
		if list.is_empty():
			return
	var i := 0
	if list.size() > 1: # never the same one twice running
		i = _rng.randi_range(0, list.size() - 2)
		if i >= _last.get(file, -1):
			i += 1
		i %= list.size()
	_last[file] = i
	# what lasts as long as something in the game keeps its length, and what must be known at once its pitch
	var steady: bool = voice in _pools.call or voice in _pools.reload or voice in _pools.count \
			or sound in FEEDBACK and sound != "hit" or List.ALL.has(sound) and List.ALL[sound][1] in ["warn", "ult"]
	var spread := 0.0 if steady else 0.05
	_fading.erase(voice)
	voice.stream = list[i]
	var like_me: bool = voice in _pools.world and not steady and not voice.get_meta("mate", false) and _same_hero(voice.get_meta("who"))
	voice.pitch_scale = (0.96 if voice.get_meta("mate", false) and not steady else 1.07 if like_me else 1.0) + _rng.randf_range(-spread, spread)
	voice.volume_db = _level(sound) + HEADROOM + db
	voice.set_meta("at", Time.get_ticks_usec())
	voice.play()


## An enemy who plays the same hero as you is pitched a little up, so that nobody takes their bell for their own.
func _same_hero(who: int) -> bool:
	var p: Node = Session.by_slot(who) if who >= 0 else null
	return p != null and Session.local != null and p != Session.local and p.hero.key == Session.local.hero.key


## Stops a sound of that player softly: what it announced will not come. -1: whoever's.
func cut(sound: String, who := -1) -> void:
	if not enabled:
		return
	var mine: bool = who < 0 or Session.local != null and Session.local.slot == who
	for kind: String in ["self", "gun", "world"]:
		for v: Node in _pools[kind]:
			if v.playing and v.get_meta("name", "") == sound and (mine if kind != "world" else who < 0 or v.get_meta("who") == who):
				_fading[v] = v.get_meta("at")


func stop_reload() -> void:
	if enabled:
		_fading[_pools.reload[0]] = 0


# ---- every frame

func _make_room(why: String) -> void:
	if not why:
		return
	var now := Time.get_ticks_msec()
	var r: Array = ROOM[why]
	if now >= _room_until or r[0] <= _room[0]:
		_room = [r[0], r[1], r[2]]
		_room_until = now + int(r[3] * 1000.0)


## Dead: everything but the calls sinks under water at once, and comes back up as you do.
func _drown(dead: bool, dt: float) -> void:
	_under = move_toward(_under, 1.0 if dead else 0.0, dt / (0.12 if dead else 0.5))
	for bus: String in ["Crowd", "Heavy", "Around"]:
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_effect_enabled(i, 0, _under > 0.0)
		(AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz = 18000.0 * pow(DEAD_HZ / 18000.0, _under)


## The voice of the match speaks: the fight goes on under it.
func make_room_for(seconds: float, how := TALK) -> void:
	var now := Time.get_ticks_msec()
	if now >= _talk_until or how[0] <= _talk[0]:
		_talk = how
	_talk_until = maxi(_talk_until, now + int(seconds * 1000.0))


## By how many dB the fight steps back for a voice just now. The music does the same (ui/music.gd).
func talk() -> float:
	return _talk[0] if Time.get_ticks_msec() < _talk_until else 0.0


func _process(dt: float) -> void:
	threat.step(dt)
	var dead: bool = Session.local != null and not Session.local.alive
	var room: Array = _room.duplicate() if Time.get_ticks_msec() < _room_until else [0.0, 0.0, 0.0]
	if Time.get_ticks_msec() < _talk_until:
		for i in 3:
			room[i] = minf(room[i], _talk[i])
	_drown(dead, dt)
	for bus: Array in [["Crowd", room[0] + (DEAD_DB if dead else 0.0)], ["Heavy", room[1]], ["Mine", room[2]], ["Around", room[0] * 0.5]]:
		var i := AudioServer.get_bus_index(bus[0])
		var was := AudioServer.get_bus_volume_db(i)
		AudioServer.set_bus_volume_db(i, move_toward(was, bus[1], (250.0 if bus[1] < was else LET_GO) * dt))
	for v: Node in _fading.keys():
		v.volume_db -= FADE * dt
		if v.volume_db < -60.0 or not v.playing:
			v.stop()
			_fading.erase(v)
	var ear := _ear()
	spatial.room(_place_of(ear.origin))
	_look += dt
	var look := _look >= LOOKS # a long sound walks behind walls, and you do
	if look:
		_look = 0.0
	for v: AudioStreamPlayer3D in _pools.world:
		if not v.playing:
			continue
		if v.get_meta("follow", false):
			var p: Node = Session.by_slot(v.get_meta("who"))
			if p and p.view.global_position.distance_to(v.global_position) < 2.5:
				v.global_position = p.view.global_position + Vector3(0, 1.0, 0)
		_hold(v, ear, look and v.get_meta("weight") < 9 and not v.get_meta("corner"))
	for i in _loops.size():
		if is_instance_valid(_loops[i]) and _loops[i].playing:
			_hold(_loops[i], ear, look)


func _hold(v: AudioStreamPlayer3D, ear: Transform3D, look: bool) -> void:
	if look:
		var space := _space()
		if space:
			v.set_meta("occ", move_toward(float(v.get_meta("occ", 0.0)), Spatial.occlusion(space, ear.origin, v.global_position, WORLD_LAYER), 0.34))
	spatial.update(v, ear)


# ---- loops

## A silent looping player for `owner_node` to move and to give a level with run(); with a `kind` (one of
## Spatial.CURVES), one out in the world.
func looper(owner_node: Node, sound: String, kind := "") -> Node:
	var v: Node = AudioStreamPlayer3D.new() if kind else AudioStreamPlayer.new()
	owner_node.add_child(v)
	v.set_meta("name", sound)
	if not enabled:
		return v
	if not _streams[sound].is_empty():
		v.stream = _streams[sound][0]
	if kind:
		var n := 0 # a bus of its own, taken over from a loop that is gone
		for i in range(_loops.size() - 1, -1, -1):
			if not is_instance_valid(_loops[i]) or _loops[i].is_queued_for_deletion():
				_loops.remove_at(i)
		var taken := _loops.map(func(l: Node) -> String: return l.get_meta("bus_name"))
		while "V%d" % (WORLD_VOICES + n) in taken:
			n += 1
		spatial.setup_voice(v, WORLD_VOICES + n)
		v.set_meta("kind", kind)
		_loops.append(v)
	else:
		v.bus = "Around" if sound == "ambient" else "Interface" if sound == "crate_bed" else "AirOwn"
	return v


## How loud a loop is now: `on` 0 to 1 and dB on top of its level. Starts it, and stops it at 0.
## `from`: seconds into it where it starts, for what tells something in order; else anywhere.
## A loop that goes on as another sound from its next start.
func reloop(v: Node, sound: String) -> void:
	v.stop()
	v.set_meta("name", sound)
	if enabled and not _streams[sound].is_empty():
		v.stream = _streams[sound][0]


func run(v: Node, on: float, db := 0.0, pitch := 1.0, from := -1.0) -> void:
	if not enabled:
		return
	if on <= 0.001:
		v.stop()
		return
	db += List.LOOPS[v.get_meta("name")] + HEADROOM + linear_to_db(on)
	v.pitch_scale = pitch
	if v is AudioStreamPlayer3D:
		if not v.playing:
			v.volume_db = db
			v.play(_into(v, from))
			var way := _way(_ear().origin, v.global_position, false)
			spatial.start(v, _ear(), v.global_position, v.get_meta("kind"), way[1], false, -1.0, v.get_meta("kind") in ["beam", "orb"]) # what burns you is not pushed back by your own blows
		else:
			Spatial.set_level(v, db)
	else:
		v.volume_db = db
		if not v.playing:
			v.play(_into(v, from))


static func _into(v: Node, from: float) -> float:
	if not v.stream or v.get_meta("name") == "low_health" or v.get_meta("name") in List.MODA_GUN:
		return 0.0
	return fmod(from, v.stream.get_length()) if from >= 0.0 else randf() * v.stream.get_length()


## What a foot of this hero sounds like: step("sunday", "stone"), or what = "land".
static func feet(hero: String, surface: String) -> String:
	var how: String = List.FEET.get(hero, "boots")
	return "land_" + how if surface == "land" else "step_%s_%s" % [how, surface]
