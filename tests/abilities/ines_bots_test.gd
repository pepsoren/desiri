extends "res://tests/main/bots_test.gd"
## Bot matches with an Ines on each crew (and whoever else the bots pick): does she use everything, hit
## with it, and finish rounds without errors. Started by ines_bots.py in this folder.

const Heroes := preload("res://heroes/list.gd")

var s := {uses = {}, sent = 0, shots = 0, hits = 0, recall_hits = 0, final_hits = 0, kills = 0, deaths = 0, seconds = 0.0,
	most_hanging = 0, most_embers = 0, reel_near = 0}
var _ines := -1


func _ready() -> void:
	_ines = Heroes.find("ines")
	await super._ready()
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		if Session.players[victim].hero.index == _ines:
			s.deaths += 1
		if Session.players.has(killer) and Session.players[killer].hero.index == _ines:
			s.kills += 1)
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if i.ability in ["recall", "reel", "finale"]:
			s.uses[i.ability] = s.uses.get(i.ability, 0) + 1
			s.sent += i.get("shots", 0))
	Session.server.judged.connect(func(i: Dictionary) -> void:
		if Session.players[i.shooter].hero.index == _ines:
			s.shots += 1
			s.hits += int(i.victim != 0))
	Session.player_added.connect(_watch_hurt)
	for p: Player in Session.players.values():
		_watch_hurt(p)


## Recalled shots do 40 and called ones 30; nothing else does exactly that.
func _watch_hurt(p: Player) -> void:
	p.hurt.connect(func(amount: int) -> void:
		s.recall_hits += int(amount == 40)
		s.final_hits += int(amount == 30))


func _watch() -> void:
	super._watch()
	if game.rules.phase != RoundRules.Phase.PLAY:
		return
	for p: Player in Session.players.values():
		if p.hero.index == _ines and p.alive:
			s.seconds += 1.0 / 60.0
			if tick % 10 == 0:
				s.most_hanging = maxi(s.most_hanging, preload("res://abilities/ines_shots.gd").hanging(p, tick).size())
				s.most_embers = maxi(s.most_embers, preload("res://abilities/ines_shots.gd").marks(p, tick).size())


func _on_event(e: Dictionary) -> void:
	super._on_event(e)
	if e.type == "match_end":
		stats.ines = s
