extends Node
## Says what the heroes say. What it is, the server decides for the whole crew (main/talk.gd), so that friends hear the same;
## here it waits for the announcer and is played from where they stand. The call before an ultimate every machine makes by
## itself from what it sees, like ears.gd: always, at once and to the end, even if whoever says it falls. Of the enemy
## you hear only that.

const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Sound := preload("res://ui/sound.gd")
const Announcer := preload("res://ui/announcer.gd")
const Talk := preload("res://main/talk.gd")
const Words := preload("res://ui/hero_words.gd")

const FOLDER := "res://sounds/heroes/%s_%s.ogg"
const FULL := 8.0 # metres: what others say to those around them is as loud as it gets up to here
const FAR := 32.0 # and no softer from here on: whoever you play with hears it too
const MINE := -1.0 # dB: your own voice, and what is said to the whole crew
const THEIRS := -2.0
const CHATTING := -3.0 # on top, for two who talk while the fight is on
const ULTIMATE := 1.0
const BEHIND := -8.0 # your crew's ultimate while an enemy's is being called: that one you have to hear
const UNDER := -9.0 # small talk that the announcer or an ultimate comes in on
const TAIL := 1.1 # seconds at the end of an ultimate that are only echo

signal said(p: Player, line: String, text: String)

var game: Node
var sound: Sound
var announcer: Announcer

var _now := 0.0
var _streams := {} # "hero_slot" -> stream
var _waiting: Array[Dictionary] = [] # {who, hero, line, kind, until}, in the order the server said it
var _small: Array[Node] = [] # one flat, one in the world
var _big: Array[AudioStreamPlayer] = []
var _speaking: Node # the small one that is on
var _kind := "" # and what it says
var _loud_until := 0.0 # an ultimate is being said
var _duck := 0.0 # dB
var _acts := {} # slot -> [hero, act]


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	set_process(sound.enabled)
	if not sound.enabled:
		return
	for hero: String in Words.WORDS:
		for line: String in Words.WORDS[hero]:
			var path := FOLDER % [hero, line]
			if ResourceLoader.exists(path):
				_streams[hero + "_" + line] = load(path)
	_small = [AudioStreamPlayer.new(), AudioStreamPlayer3D.new()]
	_small[1].attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_small[1].attenuation_filter_db = 0.0
	_small[1].panning_strength = 0.7
	for i in 4:
		_big.append(AudioStreamPlayer.new())
	for v: Node in _small + _big:
		v.bus = "Voices"
		add_child(v)
	game.talk.line.connect(_on_line)
	Session.cleared.connect(clear)


func clear() -> void:
	_waiting.clear()
	_acts.clear()
	_loud_until = 0.0
	_speaking = null
	for v: Node in _small + _big:
		v.stop()


# ---- saying it

## An ultimate begins: `p` says so, whoever is speaking. A mate to their crew, an enemy to those it is coming for.
func shout(p: Player) -> void:
	var line := "ult" if p.crew == Session.local.crew else "ult_foe"
	var stream: AudioStream = _streams.get(p.hero.key + "_" + line)
	if not stream:
		return
	var voice := _big[0]
	for v in _big:
		if not v.playing:
			voice = v
			break
		if v.get_playback_position() > voice.get_playback_position():
			voice = v # all busy: the one nearest its end
	voice.stream = stream
	voice.volume_db = ULTIMATE
	for v in _big:
		if v != voice and v.playing and v.get_meta("foe") != (line == "ult_foe"):
			(voice if v.get_meta("foe") else v).volume_db = ULTIMATE + BEHIND
	voice.set_meta("foe", line == "ult_foe")
	voice.play()
	var secs := stream.get_length() - TAIL
	_loud_until = maxf(_loud_until, _now + secs)
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.who != p) # nothing small from the same mouth after that
	announcer.wait(secs)
	sound.make_room_for(secs, Sound.SHOUT)
	said.emit(p, line, Words.WORDS[p.hero.key][line])


## The server: `id` says that, now.
func _on_line(id: int, hero: String, line: String, kind: String) -> void:
	var p: Player = Session.players.get(id)
	if not p or not Session.local or p.crew != Session.local.crew or not _streams.has(hero + "_" + line):
		return
	if kind == "pick" and id > 0 and _speaking and _kind in ["pick", "start"]: # what a person just chose is heard at once
		_speaking.stop()
		_speaking = null
	_waiting.append({"who": p, "hero": hero, "line": line, "kind": kind, "until": _now + Talk.KINDS[kind][1] + 0.5})


func _speak(dt: float) -> void:
	if _speaking and not _speaking.playing:
		_speaking = null
	var over: bool = _now < _loud_until or announcer.busy()
	_duck = move_toward(_duck, UNDER if over and _speaking else 0.0, dt * 60.0)
	if _speaking:
		_place(_speaking)
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.until >= _now and is_instance_valid(w.who) and (w.who.alive or not w.kind in Talk.NEAR))
	if _speaking or over or _waiting.is_empty():
		return
	var next: Dictionary = _waiting.pop_front()
	var p: Player = next.who
	var stream: AudioStream = _streams[next.hero + "_" + next.line]
	var chatting: bool = next.kind in ["talk", "answer"] and game.state.get("phase", -1) == RoundRules.Phase.PLAY
	_kind = next.kind
	_speaking = _small[1] if (chatting or next.kind in Talk.NEAR) and not p.is_local else _small[0]
	_speaking.stream = stream
	_speaking.set_meta("who", p)
	_speaking.set_meta("db", CHATTING if chatting else 0.0)
	_place(_speaking)
	_speaking.play()
	if not chatting: # steps have to stay as loud as they are
		sound.make_room_for(stream.get_length() - 0.2, Sound.CHAT)
	said.emit(p, next.line, Words.WORDS[next.hero][next.line])


func _place(v: Node) -> void:
	var db := MINE
	if v == _small[1]:
		var p: Variant = v.get_meta("who")
		var ear := get_viewport().get_camera_3d()
		if is_instance_valid(p) and ear:
			v.global_position = p.view.global_position + Vector3(0, p.hero.eye, 0)
			db = THEIRS - 12.0 * clampf((ear.global_position.distance_to(v.global_position) - FULL) / (FAR - FULL), 0.0, 1.0)
	v.volume_db = db + v.get_meta("db", 0.0) + _duck


func _process(dt: float) -> void:
	_now += dt
	if Session.local:
		for p: Player in Session.players.values():
			_watch(p)
	_speak(dt)


## Whether their ultimate begins.
func _watch(p: Player) -> void:
	var act: int = p.kit.act() if p.is_local else p.track.act
	var was: Array = _acts.get(p.slot, ["", 0])
	_acts[p.slot] = [p.hero.key, act]
	if was[0] == p.hero.key and act & Kit.ACT_WHAT != was[1] & Kit.ACT_WHAT and act & Kit.ACT_WHAT == (Kit.ULTIMATE + 1 | Ability.Phase.WINDUP << 3):
		shout(p)
