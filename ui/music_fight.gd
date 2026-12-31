extends RefCounted
## Whether you are in a fight, for the music. Everything here is something you have noticed yourself: you hit somebody or
## were hit, an enemy is on your screen near by, or guns were heard close to you. Never how near an enemy is: the music
## must not tell what your eyes and ears do not.

const Player := preload("res://player/player.gd")
const List := preload("res://ui/sound_list.gd")

const HOLDS := 8.0 # seconds after the last sign of it
const LOOKS := 0.12 # seconds between looks
const NEAR := 32.0 # metres an enemy on your screen counts within
const SEEN_FOR := 0.3 # seconds, not for a glimpse
const GUNS_NEAR := 24.0 # metres
const GUNS := 5 # so many shots
const GUNS_IN := 2.5 # in so many seconds
const AUDIBLE := -30.0 # dB, as they are played

var signs := 0 ## How many there have been of it: ui/music.gd tells of each.
var why := "" ## The last one: tests.
var _left := 0.0
var _seen := 0.0
var _clock := 0.0
var _now := 0.0
var _shots: Array[float] = []


func forget() -> void:
	_left = 0.0
	_seen = 0.0
	_shots.clear()
	why = ""


## You have hit somebody, or somebody has hit you.
func blow(which: String) -> void:
	_left = HOLDS
	signs += 1
	why = which


## Something has been played (ui/sound.gd: played), so it was heard.
func heard(sound: String, who: int, db: float, metres: float) -> void:
	if who < 0 or Session.local and who == Session.local.slot or metres > GUNS_NEAR or db < AUDIBLE:
		return
	if not (List.GUNS.has(sound) or List.ALL.has(sound) and List.ALL[sound][1] in ["gun", "act", "big"]):
		return
	if _shots and _now - _shots[-1] < 0.05: # near and far are one shot
		return
	_shots.append(_now)
	while _shots and _now - _shots[0] > GUNS_IN:
		_shots.pop_front()
	if _shots.size() >= GUNS:
		blow("guns near by")


func step(dt: float, heads: Control) -> void:
	_now += dt
	_left = maxf(0.0, _left - dt)
	_clock += dt
	if _clock < LOOKS:
		return
	_seen = _seen + _clock if _sees_one(heads) else 0.0
	_clock = 0.0
	if _seen >= SEEN_FOR:
		blow("in sight")


func on() -> bool:
	return _left > 0.0


static func _sees_one(heads: Control) -> bool:
	var me: Player = Session.local
	if not me or not is_instance_valid(heads.camera):
		return false
	for p: Player in Session.players.values():
		if p.crew != me.crew and p.alive and p.view.global_position.distance_to(heads.camera.global_position) < NEAR and heads.sees(p):
			return true
	return false
