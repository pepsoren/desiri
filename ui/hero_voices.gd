extends Node
## What the heroes say. Nothing is sent for it: every machine makes it out of what it sees, like ears.gd.
## You hear your own crew, and of the enemy only the warning before an ultimate. An ultimate is always said,
## at once and to the end, even if whoever says it falls. All else is small talk: one at a time, never over
## the announcer, not every time, and dropped when its moment has passed.

const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Sound := preload("res://ui/sound.gd")
const Announcer := preload("res://ui/announcer.gd")
const Countdown := preload("res://ui/countdown.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Korda := preload("res://abilities/korda_state.gd")
const Words := preload("res://ui/hero_words.gd")

const FOLDER := "res://sounds/heroes/%s_%s.ogg"
## A sound that means an ability of theirs has begun, or stands: name -> which line.
const SKILLS := {
	"ring_windup": "skill2", "ines_recall": "skill1", "ines_reel": "skill2", "stake_in": "skill1", "ride_windup": "skill2",
	"listen_plant": "skill1", "hole_open": "skill2", "lamp_on": "skill1", "overload_start": "skill2", "moda_wall_up": "skill1", "moda_overheat": "skill2",
	"reva_dash": "skill1", "reva_rush": "skill2", "azza_frost_windup": "skill1", "azza_drain_windup": "skill2",
	"sella_harvest": "skill1", "sella_sling": "skill2", "korda_flip_far": "skill1", "korda_flip_first": "skill2",
	"anka_magnet_up": "skill1", "anka_charge_wind": "skill2", "mender_quill_in": "skill1", "mender_leap": "skill2",
	"bali_sink": "skill1", "bali_throw_wind": "skill2",
}
const DROP := "bell_land" # Sunday's, said only when it stands over a friend
const DROP_OVER := 3.0 # metres
## kind -> [weight, seconds it may wait, chance when it is you, chance when it is another of your crew, seconds before the same one says that kind again]
const KINDS := {
	"kill": [1, 1.2, 0.6, 0.35, 11.0], "skill": [1, 0.5, 0.45, 0.3, 24.0], "low": [2, 0.8, 1.0, 0.8, 35.0], "healed": [1, 1.5, 0.8, 0.5, 60.0],
	"back": [1, 2.0, 0.7, 0.2, 45.0], "pick": [2, 2.5, 1.0, 0.6, 3.0],
	"start": [2, 1.5, 1.0, 1.0, 1.0], "talk": [2, 1.5, 1.0, 1.0, 1.0], # one of the crew for all of it, see _spokesman()
	"answer": [3, 4.0, 1.0, 1.0, 1.0], # what follows a "talk": it waits for no pause, and goes on if the doors open meanwhile
	"cart": [2, 5.0, 1.0, 1.0, 1.0], "steal": [2, 5.0, 1.0, 1.0, 1.0], "won": [2, 5.0, 1.0, 1.0, 1.0], "lost": [2, 5.0, 1.0, 1.0, 1.0], "match": [2, 8.0, 1.0, 1.0, 1.0],
}
const NEAR := 32.0 # metres: small talk of others carries this far
const FULL := 8.0 # and is as loud as it gets up to here
const PAUSE := 4.0 # seconds of nothing after small talk, unless what comes weighs more
const MINE := -1.0 # dB: your own voice, and what is said to the whole crew
const THEIRS := -2.0
const ULTIMATE := 1.0
const BEHIND := -8.0 # your crew's ultimate while an enemy's is being called: that one you have to hear
const UNDER := -9.0 # small talk that the announcer or an ultimate comes in on
const TAIL := 1.1 # seconds at the end of an ultimate that are only echo
const LOW := 0.3 # share of health, as ears.gd
const HEALERS := ["morra", "merjensy", "sunday", "mender"] # a mate one of these mends says thanks; what you do for yourself is not worth a word
const MENDED := 0.35 # share of health, given back within a few seconds
const STARTS := [16.0, 9.3] # seconds before the doors
const LAST_WORD := 7.0 # and none begins after this
const BREATH := 0.35 # seconds between what one says to another and the answer

signal said(p: Player, line: String, text: String)

var game: Node
var sound: Sound
var announcer: Announcer

var _now := 0.0
var _streams := {} # "hero_slot" -> stream
var _waiting: Array[Dictionary] = [] # {who, slot, line, kind, near, from, until}
var _small: Array[Node] = [] # one flat, one in the world
var _big: Array[AudioStreamPlayer] = []
var _speaking: Node # the small one that is on
var _weight := 0
var _quiet_from := -100.0
var _loud_until := 0.0 # an ultimate is being said
var _duck := 0.0 # dB
var _db := 0.0
var _when := {} # [slot, kind] -> when last
var _last := {} # [hero, kind] -> line said last
var _seen := {} # slot -> {act, health, alive, hurt, gained, since}
var _locked := {}
var _phase := [] # [round, phase]
var _before := 99.0 # seconds before the doors, a moment ago
var _told := [] # which of Words.CHATS this crew has had, so the others come first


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
	sound.called.connect(_on_called)
	game.happened.connect(_on_event)
	game.picks.changed.connect(_on_picks)
	Session.player_died.connect(_on_died)
	Session.left.connect(func(_why: String) -> void: clear())


func clear() -> void:
	_waiting.clear()
	_seen.clear()
	_when.clear()
	_locked = {}
	_phase = []
	_before = 99.0
	_told = []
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


## `p` may say something of `kind`, in `delay` seconds. `line` if it is not one of several; `after`: what was said in this talk before it.
func small(p: Player, kind: String, line := "", delay := 0.0, after := []) -> void:
	var k: Array = KINDS[kind]
	var near: bool = kind in ["kill", "skill", "low", "healed", "back"]
	if not p or not Session.local or p.crew != Session.local.crew or _now - _when.get([p.slot, kind], -1000.0) < k[4]:
		return
	if near and not p.is_local and p.view.global_position.distance_to(Session.local.view.global_position) > NEAR:
		return
	if randf() > (k[2] if p.is_local else k[3]):
		return
	if not line:
		line = _one_of(p, kind)
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.who != p or w.kind != kind)
	_waiting.append({"who": p, "slot": p.slot, "hero": p.hero.key, "line": line, "kind": kind, "after": after, "near": near, "from": _now + delay, "until": _now + delay + k[1]})


func _one_of(p: Player, kind: String) -> String:
	var lines: Array = {"kill": ["kill1", "kill2", "kill3"], "start": ["start1", "start2"], "pick": ["pick1", "pick2"],
		"back": ["back", "back2"], "won": ["won", "won2"], "lost": ["lost", "lost2"]}.get(kind, [kind])
	lines = lines.filter(func(l: String) -> bool: return _streams.has(p.hero.key + "_" + l))
	if lines.is_empty():
		return kind
	if kind == "kill" and p.hero.key == "korda": # two of them are the far side's
		lines = ["kill2", "kill3"] if (Korda.far(p.kit) if p.is_local else p.track.shown & Korda.SHOWN_FAR != 0) else ["kill1"]
	var last: String = _last.get([p.hero.key, kind], "")
	var fresh := lines.filter(func(l: String) -> bool: return l != last)
	return (fresh if fresh else lines).pick_random()


func _speak(dt: float) -> void:
	if _speaking and not _speaking.playing:
		_speaking = null
		_quiet_from = _now
	var over: bool = _now < _loud_until or announcer.busy()
	_duck = move_toward(_duck, UNDER if over and _speaking else 0.0, dt * 60.0)
	if _speaking:
		_place(_speaking)
	_waiting = _waiting.filter(func(w: Dictionary) -> bool:
		return w.until >= _now and is_instance_valid(w.who) and w.who.hero.key == w.hero and (w.who.alive or not w.near))
	if _speaking or over:
		return
	var best := {}
	for w in _waiting:
		if w.from <= _now and (not best or KINDS[w.kind][0] > KINDS[best.kind][0] or KINDS[w.kind][0] == KINDS[best.kind][0] and w.who.is_local and not best.who.is_local):
			best = w
	if not best or _now < _quiet_from + PAUSE and KINDS[best.kind][0] <= _weight and best.kind != "answer":
		return
	_waiting.erase(best)
	var p: Player = best.who
	var stream: AudioStream = _streams.get(best.hero + "_" + best.line)
	if not stream:
		return
	_when[[p.slot, best.kind]] = _now
	_last[[best.hero, best.kind]] = best.line
	_weight = KINDS[best.kind][0]
	_speaking = _small[1] if best.near and not p.is_local else _small[0]
	_speaking.stream = stream
	_speaking.set_meta("who", p)
	_place(_speaking)
	_speaking.play()
	sound.make_room_for(stream.get_length() - 0.2, Sound.CHAT)
	said.emit(p, best.line, Words.WORDS[best.hero][best.line])
	if best.kind == "talk" or best.kind == "answer":
		var so_far: Array = best.after + [best.hero, best.line]
		var n := so_far.size()
		for c: Array in Words.CHATS:
			if c.size() > n and c.slice(0, n) == so_far:
				small(_wearing(c[n]), "answer", c[n + 1], stream.get_length() + BREATH, so_far)


## Whoever of my crew plays this hero, or null.
func _wearing(hero: String) -> Player:
	for p: Player in Session.players.values():
		if p.crew == Session.local.crew and p.hero.key == hero:
			return p
	return null


## What two of this crew have to say to each other: never the same again while there is another.
func _chat() -> Array:
	var able: Array = Words.CHATS.filter(func(c: Array) -> bool:
		return range(0, c.size(), 2).all(func(i: int) -> bool: return _wearing(c[i]) and _streams.has(c[i] + "_" + c[i + 1])))
	if able.is_empty():
		return []
	var fresh := able.filter(func(c: Array) -> bool: return not c in _told)
	if fresh.is_empty():
		_told = _told.filter(func(c: Array) -> bool: return not c in able)
		fresh = able
	return fresh[posmod(hash([game.state.round, game.state.scores, Session.players.keys().max()]), fresh.size())]


func _place(v: Node) -> void:
	_db = MINE
	if v == _small[1]:
		var p: Variant = v.get_meta("who")
		var ear := get_viewport().get_camera_3d()
		if is_instance_valid(p) and ear:
			v.global_position = p.view.global_position + Vector3(0, p.hero.eye, 0)
			_db = THEIRS - 12.0 * clampf((ear.global_position.distance_to(v.global_position) - FULL) / (NEAR - FULL), 0.0, 1.2)
	v.volume_db = _db + _duck


## One of the crew who speaks for all of it: the same one on every machine. `at`: whoever is nearest to that.
func _spokesman(why: Variant, at := Vector3.INF) -> Player:
	var crew: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == Session.local.crew and (p.alive or at == Vector3.INF))
	if crew.is_empty():
		return null
	if at != Vector3.INF:
		crew.sort_custom(func(a: Player, b: Player) -> bool: return a.view.global_position.distance_squared_to(at) < b.view.global_position.distance_squared_to(at))
		return crew[0]
	crew.sort_custom(func(a: Player, b: Player) -> bool: return a.slot < b.slot)
	return crew[posmod(hash([why, game.state.get("round", 0), game.state.get("scores", [])]), crew.size())]


# ---- what there is to say

func _process(dt: float) -> void:
	_now += dt
	if Session.local:
		for p: Player in Session.players.values():
			_watch(p)
		if game.state and not game.practice:
			_doors()
	_speak(dt)


func _watch(p: Player) -> void:
	var act: int = p.kit.act() if p.is_local else p.track.act
	var share := float(p.health) / p.max_health()
	if not _seen.has(p.slot) or _seen[p.slot].hero != p.hero.key:
		_seen[p.slot] = {"hero": p.hero.key, "act": act, "health": share, "alive": p.alive, "hurt": -100.0, "gained": 0.0, "low": false, "rises": false}
		return
	var s: Dictionary = _seen[p.slot]
	var was: int = s.act
	s.act = act
	if act & Kit.ACT_WHAT != was & Kit.ACT_WHAT and act & Kit.ACT_WHAT == (Kit.ULTIMATE + 1 | Ability.Phase.WINDUP << 3):
		shout(p)
	if p.crew != Session.local.crew:
		return
	if p.alive and not s.alive:
		s.health = share
		s.low = false
		s.gained = 0.0
		if game.state.get("phase", -1) == RoundRules.Phase.PLAY and not s.rises: # Anka has just said so herself
			small(p, "back", "", 0.7)
	s.alive = p.alive
	s.rises = not p.alive and act & Kit.ACT_WHAT == (Kit.ULTIMATE + 1 | Ability.Phase.WINDUP << 3) or s.rises and not p.alive
	var more: float = share - s.health
	s.health = share
	if not p.alive:
		return
	if more < 0.0:
		s.hurt = _now
		s.gained = maxf(0.0, s.gained + more)
	elif more > 0.0 and _now - s.hurt < Tuning.REGEN_DELAY - 0.2: # too soon to be their own
		s.gained += more
		if s.gained >= MENDED and share > 0.6:
			s.gained = 0.0
			if _healer_near(p):
				small(p, "healed")
	elif _now - s.hurt >= Tuning.REGEN_DELAY:
		s.gained = 0.0
	if share < LOW and not s.low:
		s.low = true
		small(p, "low", "", 0.15)
	elif share > LOW + 0.25:
		s.low = false


func _healer_near(p: Player) -> bool:
	return Session.players.values().any(func(q: Player) -> bool:
		return q != p and q.crew == p.crew and q.alive and q.hero.key in HEALERS and q.view.global_position.distance_to(p.view.global_position) < 30.0)


## Before the doors open: something from one of them, or two who know each other talk if both are here.
func _doors() -> void:
	var state: Dictionary = game.state
	var now := [state.round, state.phase]
	if now != _phase:
		if state.phase == RoundRules.Phase.VOTE or state.phase == RoundRules.Phase.PLAY:
			_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.kind == "answer")
		_phase = now
		_before = 99.0
	if state.phase != RoundRules.Phase.VOTE:
		return
	var left := Countdown.phase_left(state)
	for i in STARTS.size():
		if _before > STARTS[i] and left <= STARTS[i] and left > LAST_WORD and (_before < 90.0 or i == STARTS.size() - 1):
			var chat: Array = _chat() if i == 0 and hash([state.round, "talk"]) % 3 > 0 else [] # the first one only: two need the time
			if chat:
				_told.append(chat)
				small(_wearing(chat[0]), "talk", chat[1])
			else:
				small(_spokesman(i), "start")
	_before = left


func _on_picks() -> void:
	var now := {}
	for id: int in game.picks.view:
		if game.picks.locked(id):
			now[id] = game.picks.hero_of(id)
	var first := _locked.is_empty() and now.size() > 1 # joined late: that is no news
	for id: int in now:
		if not first and _locked.get(id, -1) != now[id] and Session.players.has(id):
			_pick(id, Heroes.list()[now[id]].key)
	_locked = now


## They may not wear it yet, so it goes by the hero and not by the player.
func _pick(id: int, hero: String) -> void:
	var p: Player = Session.players[id]
	if p.crew != Session.local.crew or not Words.WORDS.has(hero) or not p.is_local and (_speaking or randf() > KINDS.pick[3]):
		return
	var line: String = ["pick1", "pick2"].filter(func(l: String) -> bool: return l != _last.get([hero, "pick"], "")).pick_random()
	if p.is_local and _speaking:
		_speaking.stop()
		_speaking = null
	if _speaking or announcer.busy() or not _streams.has(hero + "_" + line):
		return
	_last[[hero, "pick"]] = line
	_weight = 2
	_speaking = _small[0]
	_speaking.stream = _streams[hero + "_" + line]
	_place(_speaking)
	_speaking.play()
	said.emit(p, line, Words.WORDS[hero][line])


func _on_event(e: Dictionary) -> void:
	var me: Player = Session.local
	if not me:
		return
	var ours: bool = e.get("crew", e.get("winner", -1)) == me.crew
	match e.type:
		"captured", "stolen":
			_waiting = _waiting.filter(func(w: Dictionary) -> bool: return not w.kind in ["cart", "steal"])
			if ours:
				var p := _spokesman("", game.state.get("cart_pos", Vector3.ZERO))
				small(p, "cart" if e.type == "captured" else "steal", "", 1.3)
		"round_end":
			_waiting.clear()
			if e.reason != "captured" and e.winner >= 0:
				small(_spokesman("end"), "won" if ours else "lost", "", 1.6)
		"match_end":
			_waiting.clear()
			if ours: # after a lost one nobody feels like talking
				small(_spokesman("match"), "match", "", 2.0)


func _on_died(victim: int, killer: int) -> void:
	var p: Player = Session.players.get(killer)
	var v: Player = Session.players.get(victim)
	if p and v and v.crew != p.crew:
		small(p, "kill", "", 0.45)


func _on_called(what: String, who: int, at: Vector3) -> void:
	if who < 0 or not (SKILLS.has(what) or what == DROP):
		return
	var p: Player = Session.by_slot(who)
	if not p or not Session.local or p.crew != Session.local.crew:
		return
	if what == DROP:
		if Session.players.values().any(func(q: Player) -> bool: return q != p and q.crew == p.crew and q.alive and q.view.global_position.distance_to(at) < DROP_OVER):
			small(p, "skill", "skill1", 0.2)
	else:
		small(p, "skill", SKILLS[what], 0.15)
