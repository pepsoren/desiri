extends "res://tests/main/bots_test.gd"
## Bot matches that watch Sunday: who wins, how long a life lasts, what is used and what it does.
## --sundays=2 one per crew, 1 only one crew (they change over every round), 0 nobody.
## Started by bots.py in this folder.

const Kit := preload("res://abilities/kit.gd")

var s := {lives = [], other_lives = [], kills = 0, other_kills = 0, deaths = 0, other_deaths = 0, uses = {}, catches = 0, bells = 0,
	broken = 0, tolled = 0, tolls = 0, blows = 0, hits = 0, seconds = 0.0, other_seconds = 0.0, with = 0, without = 0, undecided = 0,
	ready = [], ready_rounds = 0, under_seconds = 0.0, own_under_seconds = 0.0}
var _born := {} # id -> tick
var _bells := {} # id of thing -> true once somebody was caught
var _with := 0 # the crew with the only Sunday
var _was_vote := false
var _slow := {}
var _full := {} # Sundays whose ultimate was full this round


func _ready() -> void:
	await super._ready()
	game.bot_heroes = args.get("sundays", "2") == "2"
	Session.player_died.connect(_on_died)
	Session.server.acted.connect(_on_acted)


func _on_acted(i: Dictionary) -> void:
	s.uses[i.ability] = s.uses.get(i.ability, 0) + 1
	if i.ability == "swing":
		s.blows += 1
		s.hits += int(not i.hit.is_empty())


func _on_died(victim: int, killer: int) -> void:
	var v: Player = Session.players[victim]
	var k: Player = Session.players.get(killer)
	var life: float = (tick - _born.get(victim, tick)) / 60.0
	_born.erase(victim)
	if v.hero.index == 1:
		s.lives.append(snappedf(life, 0.1))
		s.deaths += 1
	else:
		s.other_lives.append(snappedf(life, 0.1))
		s.other_deaths += 1
	if k:
		s["kills" if k.hero.index == 1 else "other_kills"] += 1


func _watch() -> void:
	super._watch()
	var vote: bool = game.rules.phase == RoundRules.Phase.VOTE
	if vote and not _was_vote and args.get("sundays", "2") == "1":
		_with = 1 - _with
		var done := false
		for p: Player in Session.players.values():
			var it := p.crew == _with and not done
			done = done or it
			Session.set_hero(p, 1 if it else 0)
	_was_vote = vote
	if game.rules.phase != RoundRules.Phase.PLAY:
		_born.clear()
		_full.clear()
		return
	for p: Player in Session.players.values():
		if p.hero.charge > 0 and p.kit.charge >= p.hero.charge and not _full.has(p.id):
			_full[p.id] = true
			s.ready.append(snappedf((tick - _play_from) / 60.0, 0.1))
		if not p.alive:
			continue
		if not _born.has(p.id):
			_born[p.id] = tick
		s["seconds" if p.hero.index == 1 else "other_seconds"] += 1.0 / 60.0
		var over = Session.things.over(p.global_position, tick)
		if over:
			if p.crew == over.crew:
				s.own_under_seconds += 1.0 / 60.0
			else:
				s.under_seconds += 1.0 / 60.0
				if _bells.has(over.id) and not _bells[over.id]:
					_bells[over.id] = true
					s.catches += 1
		var slow: bool = p.kit.status[Kit.SLOW] > 0
		s.tolled += int(slow and not _slow.get(p.id, false))
		_slow[p.id] = slow
	for t in Session.things.walls(tick):
		if t.lands == tick:
			_bells[t.id] = false
			s.bells += 1
		s.broken += int(t.gone == tick + 1 and t.health <= 0)


func _on_event(e: Dictionary) -> void:
	super._on_event(e)
	if e.type == "round_end":
		var one: bool = args.get("sundays", "2") == "1"
		s.ready_rounds += int(not _full.is_empty())
		if e.winner < 0:
			s.undecided += 1
		elif one:
			s["with" if e.winner == _with else "without"] += 1
	if e.type == "match_end":
		stats.sunday = s
