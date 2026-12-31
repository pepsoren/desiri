extends Node
## Which hero says what, and when. The server decides it for each crew and tells everybody in it, so that friends hear the
## same words at the same moment; ui/hero_voices.gd says them. Only the call before an ultimate is not from here: every
## machine makes that one itself, at once, and it is the same everywhere.
## One at a time, not every time, and dropped when its moment has passed. A crew only ever hears its own, and nothing here
## looks at where enemies are that the crew has not met: a talk that starts or stops must not give anybody away.
## This node sits at the same path on every machine so the messages find it.

const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Korda := preload("res://abilities/korda_state.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Words := preload("res://ui/hero_words.gd")

const TICKS := 60
## What an ability of theirs sounds like when it begins, or stands -> which line.
const SKILLS := {
	"ring_windup": "skill2", "ines_recall": "skill1", "ines_reel": "skill2", "stake_in": "skill1", "ride_windup": "skill2",
	"listen_plant": "skill1", "hole_open": "skill2", "lamp_on": "skill1", "overload_start": "skill2", "moda_wall_up": "skill1", "moda_overheat": "skill2",
	"reva_dash": "skill1", "reva_rush": "skill2", "azza_frost_windup": "skill1", "azza_drain_windup": "skill2",
	"sella_harvest": "skill1", "sella_sling": "skill2", "korda_flip_far": "skill1", "korda_flip_first": "skill2",
	"anka_magnet_up": "skill1", "anka_charge_wind": "skill2", "mender_quill_in": "skill1", "mender_leap": "skill2",
	"bali_sink": "skill1", "bali_throw_wind": "skill2",
	"lejen_cock": "skill1", "lejen_walk": "skill2", "lejen_walk_end": "skill3", "bell_land": "skill1",
}
const UNNAMED := {"sunday": "ring_windup", "ines": "ines_recall"} # their Kit.ONE names no sound of its own
const STANDS := {"stake": "stake_in", "dig": "hole_open", "lamp": "lamp_on", "shield": "moda_wall_up", "drop": "bell_land"} # said when it has landed: what the server calls it -> its sound
const BELL_OVER := 3.0 # metres: Sunday's bell is worth a word only over a friend
## kind -> [weight, seconds it may wait, chance if it is a person, chance if it is a bot, seconds before the same one says that kind again]
const KINDS := {
	"kill": [1, 1.2, 0.6, 0.35, 11.0], "skill": [1, 0.5, 0.45, 0.3, 24.0], "calm": [1, 0.8, 0.4, 0.25, 50.0], "low": [2, 0.8, 1.0, 0.5, 60.0], "healed": [1, 1.5, 0.8, 0.5, 60.0],
	"back": [1, 2.0, 0.7, 0.2, 45.0], "pick": [2, 2.5, 1.0, 0.6, 3.0],
	"start": [2, 1.5, 1.0, 1.0, 1.0], "talk": [2, 1.5, 1.0, 1.0, 1.0], # one of the crew for all of it
	"answer": [3, 4.0, 1.0, 1.0, 0.0], # what follows a "talk": it waits for no pause, and goes on if the doors open meanwhile
	"cart": [2, 5.0, 1.0, 1.0, 1.0], "steal": [2, 5.0, 1.0, 1.0, 1.0], "won": [2, 5.0, 1.0, 1.0, 1.0], "lost": [2, 5.0, 1.0, 1.0, 1.0], "match": [2, 8.0, 1.0, 1.0, 1.0],
}
const NEAR := ["kill", "skill", "calm", "low", "healed", "back"] ## Said to whoever stands there, and only by the living.
const PAUSE := 4.0 # seconds of nothing after it, unless what comes weighs more
const BREATH := 0.28 # seconds between what one says to another and the answer
const LOW := 0.3 # share of health, as ui/ears.gd
const HEALERS := ["morra", "merjensy", "sunday", "mender"] # a mate one of these mends says thanks; what you do for yourself is not worth a word
const MENDED := 0.35 # share of health, given back with no longer gap than
const MENDING := 4.0 # seconds
const STARTS := [16.0, 9.3] # seconds before the doors: one of them says something, unless two are talking
const LAST_WORD := 7.0 # and nothing begins after this
const CHAT_FROM := [32.0, 17.5] # seconds before the doors that two may begin to talk: in a match's first round, in later ones
const CHOSEN_BY := 18.0 # the first round's talk waits for people who still choose, until then
const PLENTY := 4 # talks left in this crew's match, more than which two are had where there would be one
# and while they play, if the two are by themselves for a moment
const CLOSE := 18.0 # metres between them
const PEACE := 6.5 # seconds since either was hurt, or hurt somebody
const STILL := 4.0 # since anybody of the crew said anything
const APART := 25.0 # between two talks
const FIRST_STEPS := 5.0 # after the doors

signal line(id: int, hero: String, slot: String, kind: String) ## This machine's crew hears it now: ui/hero_voices.gd.
signal told(crew: int, id: int, hero: String, slot: String, kind: String) ## Server: what any crew hears, for tests.

var game: Node

# server
class Crew:
	var waiting: Array[Dictionary] = [] # {who, hero, line, kind, weight, chat, from, until}
	var until := 0 # tick: somebody speaks
	var kind := "" # what
	var bot := false # and who
	var weight := 0
	var loud := 0 # tick: an ultimate is being called
	var told: Array = [] # talks this match has had
	var talked := -100000 # tick the last one was over
	var had := 0 # talks in this phase
	var starts := 0 # of STARTS


var _server: RefCounted
var _crews: Array[Crew] = [Crew.new(), Crew.new()]
var _when := {} # [id, kind] -> tick
var _last := {} # [hero, kind] -> the line said last
var _seen := {} # id -> {hero, act, shown, low, alive, rises}
var _gains := {} # id -> [share given back, tick]
var _fought := {} # id -> tick they last hurt somebody or were hurt
var _landing: Array = [] # [thing, player, sound]
var _locked := {} # id -> hero
var _picks := -1 # the picks' revision that was made from
var _phase := []
var _opened := 0 # tick the phase began
var _heard := {} # [crew, talk] -> how often, over all matches: the least heard comes first
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	game.happened.connect(_on_event)
	Session.player_died.connect(_on_died)
	Session.player_removed.connect(_on_removed)


func reset() -> void:
	_server = null
	_crews = [Crew.new(), Crew.new()]
	for d: Dictionary in [_when, _last, _seen, _gains, _fought, _locked, _heard]:
		d.clear()
	_landing.clear()
	_picks = -1
	_phase = []


# ---- the server, every tick

func step() -> void:
	if Session.server != _server:
		_server = Session.server
		_server.acted.connect(_on_acted)
		_server.healed.connect(_on_healed)
		_server.harmed.connect(_on_harmed)
	for p: Player in Session.players.values():
		_watch(p)
	_land()
	if game.rules and not game.practice:
		_choose()
		_before_and_during()
	for c in 2:
		_speak(c)


func _speak(crew: int) -> void:
	var c := _crews[crew]
	var now: int = game.now
	if c.waiting.is_empty():
		return
	c.waiting = c.waiting.filter(func(w: Dictionary) -> bool:
		return w.until >= now and is_instance_valid(w.who) and (w.kind == "pick" or w.who.hero.key == w.hero) and (w.who.alive or not w.kind in NEAR))
	if now < c.loud:
		return
	var best := {}
	for w in c.waiting:
		if w.from <= now and (not best or w.weight > best.weight or w.weight == best.weight and w.who.id > 0 and best.who.id < 0):
			best = w
	if not best:
		return
	var mine: bool = best.kind == "pick" and best.who.id > 0 # what a person just chose is heard at once
	if now < c.until and not (mine and c.bot and c.kind in ["pick", "start"]):
		return
	if now < c.until + PAUSE * TICKS and best.weight <= c.weight and best.kind != "answer" and not mine:
		return
	c.waiting.erase(best)
	_tell(crew, best)


func _tell(crew: int, w: Dictionary) -> void:
	var c := _crews[crew]
	var now: int = game.now
	var secs: float = Words.SECS[w.hero][w.line]
	c.until = now + int(secs * TICKS)
	c.kind = w.kind
	c.bot = w.who.id < 0
	c.weight = KINDS[w.kind][0]
	_when[[w.who.id, w.kind]] = now
	_last[[w.hero, w.kind]] = w.line
	if w.kind == "talk":
		c.told.append(w.chat)
		_heard[[crew, w.chat]] = _heard.get([crew, w.chat], 0) + 1
	if w.kind in ["talk", "answer"]:
		c.talked = c.until
		var next: int = w.at + 2
		if next < w.chat.size():
			_say_next(crew, w.chat, next, secs + BREATH)
	told.emit(crew, w.who.id, w.hero, w.line, w.kind)
	if Session.local and Session.local.crew == crew:
		line.emit(w.who.id, w.hero, w.line, w.kind)
	for id: int in game._people():
		if Session.players[id].crew == crew:
			_line.rpc_id(id, w.who.id, w.hero, w.line, w.kind)


@rpc("authority", "call_remote", "reliable")
func _line(id: int, hero: String, slot: String, kind: String) -> void:
	if KINDS.has(kind): # the server may be a stranger's computer
		line.emit(id, hero, slot, kind)


## `p` may say something of `kind`, in `delay` seconds. `what` if it is not one of several.
func want(p: Player, kind: String, what := "", delay := 0.0, hero := "") -> void:
	if not p:
		return
	hero = hero if hero else p.hero.key
	var k: Array = KINDS[kind]
	if not Words.WORDS.has(hero) or game.now - _when.get([p.id, kind], -1000000) < k[4] * TICKS or _rng.randf() > (k[2] if p.id > 0 else k[3]):
		return
	if not what:
		what = _one_of(p, hero, kind)
	if not Words.WORDS[hero].has(what):
		return
	var c := _crews[p.crew]
	c.waiting = c.waiting.filter(func(w: Dictionary) -> bool: return w.who != p or w.kind != kind)
	var mine: bool = kind == "pick" and p.id > 0
	_wait(c, {"who": p, "hero": hero, "line": what, "kind": kind, "weight": 4 if mine else k[0]}, delay, 6.0 if mine else k[1])


func _wait(c: Crew, w: Dictionary, delay: float, wait: float) -> void:
	w.from = game.now + int(delay * TICKS)
	w.until = w.from + int(wait * TICKS)
	c.waiting.append(w)


func _one_of(p: Player, hero: String, kind: String) -> String:
	var lines: Array = {"kill": ["kill1", "kill2", "kill3"], "start": ["start1", "start2"], "pick": ["pick1", "pick2"],
		"back": ["back", "back2"], "won": ["won", "won2"], "lost": ["lost", "lost2"]}.get(kind, [kind])
	if kind == "kill" and hero == "korda": # two of them are the far side's
		lines = ["kill2", "kill3"] if Korda.far(p.kit) else ["kill1"]
	return _another(hero, kind, lines)


## One of `lines` that they have, and not the one said last.
func _another(hero: String, kind: String, lines: Array) -> String:
	lines = lines.filter(func(l: String) -> bool: return Words.WORDS[hero].has(l))
	var last: String = _last.get([hero, kind], "")
	var fresh := lines.filter(func(l: String) -> bool: return l != last)
	if fresh:
		lines = fresh
	return lines[_rng.randi() % lines.size()] if lines else kind


# ---- two of them talk

func _wearing(crew: int, hero: String) -> Player:
	for p: Player in Session.players.values():
		if p.crew == crew and p.hero.key == hero:
			return p
	return null


## The talks this crew could have now and has not had in this match. `fits`: whether its two people may, now.
func _able(crew: int, fits: Callable) -> Array:
	return Words.CHATS.filter(func(chat: Array) -> bool:
		if chat in _crews[crew].told or chat.slice(0, 2) in Words.FIRST and (game.rules.round_number > 1 or game.rules.phase != RoundRules.Phase.VOTE):
			return false # to meet somebody happens once, before anything else
		if chat.slice(0, 2) in Words.DOORS and game.rules.phase != RoundRules.Phase.VOTE:
			return false
		var a := _wearing(crew, chat[0])
		var b := _wearing(crew, chat[2])
		return a and b and fits.call(a, b))


## Which of them: whoever meets for the first time, then what this crew has heard least.
func _choose_chat(crew: int, able: Array) -> Array:
	var first := able.filter(func(chat: Array) -> bool: return chat.slice(0, 2) in Words.FIRST)
	if first:
		return first[0]
	var least: int = able.map(func(chat: Array) -> int: return _heard.get([crew, chat], 0)).min()
	able = able.filter(func(chat: Array) -> bool: return _heard.get([crew, chat], 0) == least)
	return able[_rng.randi() % able.size()]


func _say_next(crew: int, chat: Array, at: int, delay: float) -> void:
	var p := _wearing(crew, chat[at])
	if p and Words.WORDS[chat[at]].has(chat[at + 1]):
		var kind := "answer" if at else "talk"
		_wait(_crews[crew], {"who": p, "hero": chat[at], "line": chat[at + 1], "kind": kind, "weight": KINDS[kind][0], "chat": chat, "at": at}, delay, KINDS[kind][1])


static func _length(chat: Array) -> float:
	var out := 0.0
	for i in range(0, chat.size(), 2):
		out += Words.SECS[chat[i]][chat[i + 1]] + BREATH
	return out


## They stop: something has happened that matters more.
func _hush(crew: int) -> void:
	_crews[crew].waiting = _crews[crew].waiting.filter(func(w: Dictionary) -> bool: return not w.kind in ["talk", "answer"])


func _before_and_during() -> void:
	var rules: RoundRules = game.rules
	var now := [rules.round_number, rules.phase]
	if now != _phase:
		_phase = now
		_opened = game.now
		for c in _crews:
			c.had = 0
			c.starts = 0
			if rules.phase == RoundRules.Phase.VOTE or rules.phase == RoundRules.Phase.PLAY:
				c.waiting = c.waiting.filter(func(w: Dictionary) -> bool: return w.kind == "answer")
	for crew in 2:
		if rules.phase == RoundRules.Phase.VOTE:
			_before(crew, rules.time_left, rules.round_number == 1)
		elif rules.phase == RoundRules.Phase.PLAY and (game.now + crew * 15) % 30 == 0:
			_during(crew)


## Before the doors open: two who know each other talk if both are here, or one of them says something to all.
func _before(crew: int, left: float, first: bool) -> void:
	var c := _crews[crew]
	if left <= LAST_WORD or game.now < c.until + 90 or not c.waiting.is_empty(): # a second and a half
		return
	if left <= CHAT_FROM[0 if first else 1] and c.had < 2 and (left <= CHOSEN_BY or not first or _all_chose(crew)):
		var able := _able(crew, func(a: Player, b: Player) -> bool: return not first or _locked.has(a.id) and _locked.has(b.id))
		if able and (c.had == 0 or able.size() >= PLENTY):
			var chat := _choose_chat(crew, able)
			if left - 3.0 > _length(chat) * 0.5: # the end of it may be said on the way out
				c.had += 1
				c.starts = maxi(c.starts, 1)
				_say_next(crew, chat, 0, 0.0)
				return
	while c.starts < STARTS.size() and left <= STARTS[c.starts]:
		c.starts += 1
		if c.starts == STARTS.size() or left > STARTS[c.starts]:
			want(_spokesman(crew), "start")


func _all_chose(crew: int) -> bool:
	return Session.players.values().all(func(p: Player) -> bool: return p.crew != crew or p.id < 0 or _locked.has(p.id))


## While they walk or push and nobody shoots at them. It goes by what the two of them went through and never by who is near.
func _during(crew: int) -> void:
	var c := _crews[crew]
	var now: int = game.now
	if c.had >= 3 or now - _opened < FIRST_STEPS * TICKS or now - maxi(c.until, c.loud) < STILL * TICKS or now - c.talked < APART * TICKS or not c.waiting.is_empty():
		return
	var able := _able(crew, func(a: Player, b: Player) -> bool: return _at_peace(a) and _at_peace(b) and a.global_position.distance_to(b.global_position) < CLOSE)
	if able and (c.had == 0 or able.size() >= PLENTY) and _rng.randf() < 0.3: # not to the second when they may
		c.had += 1
		_say_next(crew, _choose_chat(crew, able), 0, 0.0)


func _at_peace(p: Player) -> bool:
	return p.alive and p.kit.under == 0 and not p.kit.unseen() and game.now - _fought.get(p.id, -1000000) > PEACE * TICKS


## One of the crew who speaks for all of it, or whoever is nearest to `at`.
func _spokesman(crew: int, at := Vector3.INF) -> Player:
	var all: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == crew and (p.alive or at == Vector3.INF) and Words.WORDS.has(p.hero.key))
	if all.is_empty():
		return null
	if at == Vector3.INF:
		return all[_rng.randi() % all.size()]
	all.sort_custom(func(a: Player, b: Player) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return all[0]


# ---- what there is to say

func _watch(p: Player) -> void:
	var act: int = p.kit.act()
	var shown: int = p.kit.shown()
	if not _seen.has(p.id) or _seen[p.id].hero != p.hero.key:
		_seen[p.id] = {"hero": p.hero.key, "act": act, "shown": shown, "low": false, "alive": p.alive, "rises": false}
		return
	var s: Dictionary = _seen[p.id]
	if act != s.act:
		_began(p, act, s.act)
	if shown != s.shown and p.alive:
		for slot: int in p.hero.used:
			for what: String in p.hero.abilities[slot].sounds(s.shown, shown):
				_skill(p, what)
		if p.hero.key == "moda" and shown & Minigun.STEAMING and not s.shown & Minigun.STEAMING:
			_skill(p, "moda_overheat")
	s.act = act
	s.shown = shown
	if p.alive and not s.alive:
		s.low = false
		_gains.erase(p.id)
		if game.rules and game.rules.phase == RoundRules.Phase.PLAY and not s.rises: # Anka has just said so herself
			want(p, "back", "", 0.7)
	s.alive = p.alive
	s.rises = not p.alive and (s.rises or act & Kit.ACT_WHAT == (Kit.ULTIMATE + 1 | Ability.Phase.WINDUP << 3))
	if not p.alive:
		return
	var share := float(p.health) / p.max_health()
	if share < LOW and not s.low:
		s.low = true
		want(p, "low", "", 0.15)
	elif share > LOW + 0.25:
		s.low = false


func _began(p: Player, act: int, was: int) -> void:
	var slot := (act & Kit.ACT_SLOT) - 1
	if slot < 0 or slot >= Kit.SLOTS or act & Kit.ACT_WHAT == was & Kit.ACT_WHAT:
		return
	var a: Ability = p.hero.abilities[slot]
	var winds: bool = (act & Kit.ACT_PHASE) >> 3 == Ability.Phase.WINDUP
	if slot == Kit.ULTIMATE:
		if winds:
			_called(p)
	elif a and (winds or a.sound_at_once and act & Kit.ACT_SLOT != was & Kit.ACT_SLOT):
		_skill(p, a.sound if a.sound and a.sound != "none" else UNNAMED.get(p.hero.key, "") if slot == Kit.ONE else "")


## An ultimate is called, on every machine by itself: nothing small meanwhile, and nothing more from the same mouth.
func _called(p: Player) -> void:
	for crew in 2:
		var c := _crews[crew]
		var secs: float = Words.SECS.get(p.hero.key, {}).get("ult" if crew == p.crew else "ult_foe", 0.0)
		c.loud = maxi(c.loud, game.now + int(secs * TICKS))
		c.waiting = c.waiting.filter(func(w: Dictionary) -> bool: return w.who != p)
		if game.rules and game.rules.phase == RoundRules.Phase.PLAY:
			_hush(crew)


func _skill(p: Player, sound: String) -> void:
	if SKILLS.has(sound):
		var what: String = SKILLS[sound] # some have more than one line for it: skill2, skill2b, skill2c
		want(p, "calm" if what == "skill3" else "skill", _another(p.hero.key, "skill", [what, what + "b", what + "c"]), 0.15) # "calm": it is over


func _on_acted(e: Dictionary) -> void:
	var p: Player = Session.players.get(e.player)
	if not p:
		return
	if STANDS.has(e.ability):
		var its := Session.things.all.filter(func(t: RefCounted) -> bool: return t.owner == p.slot and t.lands >= game.now)
		if its:
			_landing.append([its[-1], p, STANDS[e.ability]])
	elif e.ability == "mender_quill" and e.hit:
		_skill(p, "mender_quill_in")
	elif e.ability == "walk":
		_skill(p, "lejen_walk")


func _land() -> void:
	for l: Array in _landing.duplicate():
		var t: RefCounted = l[0]
		var p: Variant = l[1]
		if t.lands > game.now and t.gone > game.now:
			continue
		_landing.erase(l)
		if t.gone <= game.now or not is_instance_valid(p):
			continue
		if l[2] != "bell_land" or Session.players.values().any(func(q: Player) -> bool: return q != p and q.crew == p.crew and q.alive and q.global_position.distance_to(t.pos) < BELL_OVER):
			_skill(p, l[2])


func _on_healed(e: Dictionary) -> void:
	var by: Player = Session.players.get(e.healer)
	var p: Player = Session.players.get(e.target)
	if not by or not p or by == p or not by.hero.key in HEALERS:
		return
	var g: Array = _gains.get(p.id, [0.0, 0])
	var given: float = e.amount / p.max_health() + (g[0] if game.now - g[1] < MENDING * TICKS else 0.0)
	if given >= MENDED and p.health > p.max_health() * 0.6:
		given = 0.0
		want(p, "healed")
	_gains[p.id] = [given, game.now]


func _on_harmed(by: int, victim: int, _amount: float) -> void:
	_fought[by] = game.now
	_fought[victim] = game.now
	for crew in 2:
		for w in _crews[crew].waiting:
			if w.kind in ["talk", "answer"] and w.chat.any(func(x: String) -> bool:
					var p := _wearing(crew, x)
					return p and (p.id == by or p.id == victim)):
				_hush(crew)
				break


## They may not wear it yet, so it goes by the hero and not by the player.
func _choose() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or rules.revision == _picks:
		return
	_picks = rules.revision
	var voting: bool = game.rules.phase == RoundRules.Phase.VOTE
	for id: int in _locked.keys():
		if not rules.picks.has(id) or not rules.picks[id].locked:
			_locked.erase(id)
	for id: int in rules.picks:
		var pick: Dictionary = rules.picks[id]
		if pick.locked and pick.hero >= 0 and _locked.get(id, -1) != pick.hero:
			_locked[id] = pick.hero
			if Session.players.has(id) and (voting or id > 0) and game.rules.time_left > 1.0:
				want(Session.players[id], "pick", "", 0.0, Heroes.list()[pick.hero].key)


func _on_event(e: Dictionary) -> void:
	if not Session.server or not game.rules:
		return
	match e.type:
		"match_start":
			for c in _crews:
				c.told = []
		"captured", "stolen":
			for crew in 2:
				_hush(crew)
				_crews[crew].waiting = _crews[crew].waiting.filter(func(w: Dictionary) -> bool: return not w.kind in ["cart", "steal"])
			want(_spokesman(e.crew, game.rules.cart_pos), "cart" if e.type == "captured" else "steal", "", 1.3)
		"round_end":
			for crew in 2:
				_crews[crew].waiting.clear()
				if e.reason != "captured" and e.winner >= 0:
					want(_spokesman(crew), "won" if e.winner == crew else "lost", "", 1.6)
		"match_end": # after a lost one nobody feels like talking
			for c in _crews:
				c.waiting.clear()
			if e.winner >= 0:
				want(_spokesman(e.winner), "match", "", 2.0)


func _on_died(victim: int, killer: int) -> void:
	if not Session.server:
		return
	var p: Player = Session.players.get(killer)
	var v: Player = Session.players.get(victim)
	if v:
		_fought[victim] = game.now
		if p and v.crew != p.crew:
			want(p, "kill", "", 0.45)


func _on_removed(p: Player) -> void:
	for c in _crews:
		c.waiting = c.waiting.filter(func(w: Dictionary) -> bool: return w.who != p)
	_landing = _landing.filter(func(l: Array) -> bool: return l[1] != p)
	for d: Dictionary in [_seen, _gains, _fought, _locked]:
		d.erase(p.id)
