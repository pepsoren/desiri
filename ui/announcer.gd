extends Node
## The voice of the match (sounds/voice): the state of the game and nothing else, one line at a time,
## what matters most first, and nothing that is no longer true by the time there is room for it.

const Player := preload("res://player/player.gd")
const Sound := preload("res://ui/sound.gd")
const Countdown := preload("res://ui/countdown.gd")

const FOLDER := "res://sounds/voice/%s.ogg"
const GAP := 0.35 # seconds of quiet between two lines
const UNDER := -9.0 # dB: a line that an ultimate comes in on
const STALE := 4 ## Lines that may wait at once.
## name -> [weight, seconds it may wait for its turn, seconds before it is said again]. Two heavier cuts the other off, and 3 all below it.
const LINES := {
	"doors_open": [3, 1.0, 5.0], "ours": [2, 2.0, 5.0], "theirs": [2, 2.0, 5.0], "we_stole": [2, 2.0, 5.0], "they_stole": [2, 2.0, 5.0],
	"our_tunnels": [1, 3.0, 25.0], "their_tunnels": [1, 3.0, 25.0], "near_us": [1, 3.0, 40.0], "near_them": [2, 3.0, 30.0],
	"minute": [1, 3.0, 5.0], "ten": [2, 1.2, 5.0],
	"round_us": [3, 3.0, 5.0], "round_them": [3, 3.0, 5.0], "nobody": [3, 3.0, 5.0], "won": [3, 3.0, 5.0], "lost": [3, 3.0, 5.0],
}
const NEAR_HOME := 0.8 # share of the way

signal said(line: String)

var game: Node
var sound: Sound

var _waiting: Array[Dictionary] = [] # {line, from, until} in seconds
var _said := {} # line -> when
var _now := 0.0
var _speaking := "" # the line being said
var _quiet_at := 0.0 # when the last one was over
var _voice := AudioStreamPlayer.new()
var _streams := {}
var _was := {} # the state before this one
var _held := 0.0 # seconds in which a hero is heard first


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(sound.enabled)
	if not sound.enabled:
		return
	_voice.bus = "Announcer"
	add_child(_voice)
	for line: String in LINES:
		if ResourceLoader.exists(FOLDER % line):
			_streams[line] = load(FOLDER % line)
	game.happened.connect(_on_event)
	Session.left.connect(func(_why: String) -> void: clear())


func listen_to(countdown: Countdown) -> void:
	countdown.ticked.connect(func(kind: String, n: int) -> void:
		if n == 10 and kind == "round":
			say("ten", 0.15))
	countdown.released.connect(func(kind: String) -> void:
		if kind == "doors":
			say("doors_open", 0.7))


func clear() -> void:
	_waiting.clear()
	_was = {}
	_said.clear()
	_speaking = ""
	_held = 0.0
	_voice.stop()


## Has `line` said in `delay` seconds, if there is room for it then.
func say(line: String, delay := 0.0) -> void:
	if _now - _said.get(line, -1000.0) < LINES[line][2] or _waiting.any(func(w: Dictionary) -> bool: return w.line == line):
		return
	_waiting.append({"line": line, "from": _now + delay, "until": _now + delay + LINES[line][1]})
	if _waiting.size() > STALE:
		_waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return LINES[a.line][0] > LINES[b.line][0])
		_waiting.pop_back()


## A hero shouts for that long: what can wait does, and is still said after it.
func wait(seconds: float) -> void:
	_held = maxf(_held, seconds)


## Whether it speaks, or is about to.
func busy() -> bool:
	return _speaking != "" or _waiting.any(func(w: Dictionary) -> bool: return w.from <= _now + 1.0)


## No longer true, so not to be said any more.
func unsay(lines: Array) -> void:
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return not w.line in lines)


func _process(dt: float) -> void:
	_now += dt
	if _held > 0.0:
		_held -= dt
		for w in _waiting:
			w.until += dt
	_voice.volume_db = move_toward(_voice.volume_db, UNDER if _held > 0.0 and _speaking and LINES[_speaking][0] < 3 else 0.0, dt * 80.0)
	var me: Player = Session.local
	if me and not game.state.is_empty() and not game.practice:
		_watch(me, game.state)
	_speak()


func _speak() -> void:
	if _speaking and not _voice.playing:
		_speaking = ""
		_quiet_at = _now
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.until >= _now)
	var best := {}
	for w in _waiting:
		if w.from <= _now and (_held <= 0.0 or LINES[w.line][0] == 3) and (not best or LINES[w.line][0] > LINES[best.line][0]):
			best = w
	if not best:
		return
	var heavy: bool = LINES[best.line][0] == 3
	if _speaking and LINES[best.line][0] < LINES[_speaking][0] + (1 if heavy else 2) or not _speaking and _now < _quiet_at + GAP and not heavy:
		return
	_waiting.erase(best)
	_said[best.line] = _now
	said.emit(best.line)
	if _streams.has(best.line):
		_voice.stream = _streams[best.line]
		_voice.play()
		_speaking = best.line
		sound.make_room_for(_voice.stream.get_length() - 0.9) # not for the echo in the streets


# ---- what there is to say

func _on_event(e: Dictionary) -> void:
	var me: Player = Session.local
	if not me:
		return
	var ours: bool = e.get("crew", e.get("winner", -1)) == me.crew
	match e.type:
		"captured", "stolen":
			unsay(["ours", "theirs", "we_stole", "they_stole", "near_us", "near_them", "our_tunnels", "their_tunnels"])
			if e.type == "captured":
				say("ours" if ours else "theirs", 0.8)
			else:
				say("we_stole" if ours else "they_stole", 0.8)
		"tunnels":
			say("our_tunnels" if ours else "their_tunnels", 1.0)
		"round_end":
			_waiting.clear()
			if e.reason == "captured": # the match is over: that is what is said next
				return
			say("nobody" if e.winner < 0 else "round_us" if ours else "round_them", 0.9)
		"match_end":
			_waiting.clear()
			say("won" if ours else "lost", 1.2)


## What nobody announces but can be seen to have changed.
func _watch(me: Player, now: Dictionary) -> void:
	var was := _was
	_was = now
	if not was or was.phase != now.phase or now.phase != RoundRules.Phase.PLAY:
		return
	if was.time_left > 60.0 and now.time_left <= 60.0:
		say("minute")
	if now.holder >= 0 and now.holder == now.path_crew and was.holder == now.holder and was.progress < NEAR_HOME and now.progress >= NEAR_HOME:
		say("near_us" if now.holder == me.crew else "near_them")
