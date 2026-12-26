extends "res://tests/main/bots_test.gd"
## Whole matches, ten bots, one Koshen on each crew, ticked by hand. Counts what they did with him.
##   tests/abilities/koshen.sh bots <seed> [matches]

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Dig := preload("res://abilities/koshen_dig.gd")

var uses := {}
var koshen := {kills = 0, deaths = 0, seconds = 0.0, lives = 0, under = 0, others_under = 0, heard = 0, caved = 0, waited = 0}
var _was_under := {}


func _ready() -> void:
	args.merge({seed = "1", matches = "1", budget = "85"}, true)
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		if _is_his(killer):
			koshen.kills += 1
		if _is_his(victim):
			koshen.deaths += 1)


func _is_his(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "koshen"


func _on_acted(i: Dictionary) -> void:
	if not _is_his(i.get("player", 0)) and i.ability not in ["travel", "caved"]:
		return
	uses[i.ability] = uses.get(i.ability, 0) + 1
	if i.ability == "rubble" and i.met == "player":
		uses.rubble_hits = uses.get("rubble_hits", 0) + 1
	if i.ability == "swing" and not i.hit.is_empty():
		uses.swing_hits = uses.get("swing_hits", 0) + 1
	if i.ability == "pulse":
		koshen.heard += i.heard.size()


func _watch() -> void:
	super._watch()
	for p: Player in Session.players.values():
		if p.hero.key == "koshen" and p.alive and game.rules.phase == RoundRules.Phase.PLAY:
			koshen.seconds += 1.0 / 60.0
		var under: bool = p.kit.under > 0
		if under and not _was_under.get(p.id, false):
			koshen["under" if p.hero.key == "koshen" else "others_under"] += 1
		_was_under[p.id] = under
	stats.koshen = koshen
	stats.uses = uses
	stats.koshens = [0, 0]
	for p: Player in Session.players.values():
		if p.hero.key == "koshen":
			stats.koshens[p.crew] += 1
