extends "res://tests/main/bots_test.gd"
## Whole matches, ten bots, one Reva on each crew, ticked by hand. Counts what they did with her, and that no
## bot of the other crew keeps after one it may not see.
##   tests/abilities/reva.sh bots <seed> <city|hill> [seconds]

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const GRACE := 2 # ticks: a bot that has just thought may not yet have thought again

var uses := {}
var reva := {kills = 0, deaths = 0, seconds = 0.0, unseen_seconds = 0.0, hidden_ticks = 0, chased_hidden = 0,
		longest_chase = 0, out_of_bounds = 0, no_floor = 0}
var _chasing := {} # "bot:reva" -> ticks running


func _ready() -> void:
	args.merge({seed = "1", matches = "1", budget = "60"}, true) # the command line has the last word
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		if _is_her(killer):
			reva.kills += 1
		if _is_her(victim):
			reva.deaths += 1)


func _is_her(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "reva"


func _on_acted(i: Dictionary) -> void:
	if i.ability == "blade_at": # every tick it is out
		if i.caught:
			uses.catches = uses.get("catches", 0) + 1
		return
	if not _is_her(i.get("player", 0)):
		return
	uses[i.ability] = uses.get(i.ability, 0) + 1
	if i.ability == "blade":
		if i.back:
			uses.hits_back = uses.get("hits_back", 0) + 1
		if i.damage > Session.players[i.player].hero.abilities[Kit.WEAPON].damage:
			uses.first_strikes = uses.get("first_strikes", 0) + 1


func _watch() -> void:
	super._watch()
	if game.rules.phase != RoundRules.Phase.PLAY:
		_chasing.clear()
		return
	var server: RefCounted = Session.server
	for p: Player in Session.players.values():
		if p.hero.key != "reva" or not p.alive:
			continue
		reva.seconds += 1.0 / 60.0
		if p.kit.unseen():
			reva.unseen_seconds += 1.0 / 60.0
		for q: Player in Session.players.values():
			if q.crew == p.crew:
				continue
			var key := "%d:%d" % [q.id, p.id]
			var hidden: bool = q.alive and server.hidden(q, p, game.bots.brains[q.id].SHIMMER_SEEN)
			reva.hidden_ticks += int(hidden)
			if hidden and game.bots.brains[q.id]._target == p:
				_chasing[key] = _chasing.get(key, 0) + 1
				reva.longest_chase = maxi(reva.longest_chase, _chasing[key])
				reva.chased_hidden += int(_chasing[key] > GRACE)
			else:
				_chasing.erase(key)
	stats.reva = reva
	stats.uses = uses
	stats.revas = [0, 0]
	for p: Player in Session.players.values():
		if p.hero.key == "reva":
			stats.revas[p.crew] += 1
