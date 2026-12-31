extends "res://tests/main/bots_test.gd"
## Bot matches that watch Lejen: what his bot does and what it comes to. He plays on the first crew, --foe=ines|korda|azza
## (Ines, if nothing is said) on the other, to compare the two. --swap=1: the other way round.
## Started by lejen.sh bots <seed> <city|hill|ring|valla> [seconds].

const HeroesLink := preload("res://main/heroes_link.gd")

var all := {} # hero -> [seconds alive, damage, damage taken, kills, deaths]
var uses := {}
var hits := {}
var seconds := 0.0
var had := [0, 0] # of him, in each crew
var _said := false


func _ready() -> void:
	args.merge({rounds = "3", foe = "ines"})
	await super._ready()
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if _is_him(i.get("player", 0)):
			uses[i.ability] = uses.get(i.ability, 0) + 1
			if i.get("hit", []):
				hits[i.ability] = hits.get(i.ability, 0) + 1)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if by != victim:
			_add(by, 1, taken)
			_add(victim, 2, taken))
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		_add(victim, 4, 1)
		if killer != victim:
			_add(killer, 3, 1))


func _is_him(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "lejen"


func _add(id: int, what: int, n: float) -> void:
	if not Session.players.has(id):
		return
	var key: String = Session.players[id].hero.key
	if not all.has(key):
		all[key] = [0.0, 0.0, 0.0, 0.0, 0.0]
	all[key][what] += n


## One on each crew takes the hero wanted there, whatever the others want.
func _take() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var wanted := ["lejen", args.foe]
	if args.has("swap"):
		wanted.reverse()
	for crew in 2:
		var hero := HeroesLink.find(wanted[crew])
		if hero < 0 or rules.holder(crew, hero) != 0:
			continue
		for id: int in rules.picks:
			if rules.picks[id].crew == crew:
				rules.picks[id].hero = hero
				rules._lock(id)
				break


func _watch() -> void:
	_take()
	super._watch()
	var over: bool = stats.rounds >= int(args.rounds) or Time.get_ticks_msec() - started > (int(args.budget) - 2) * 1000
	if over and not _said:
		_said = true
		matches = int(args.matches)
		_say()
	if game.rules.phase != RoundRules.Phase.PLAY or tick % 6:
		return
	var here := [0, 0]
	for p: Player in Session.players.values():
		if p.alive:
			_add(p.id, 0, 0.1)
		if p.hero.key == "lejen":
			here[p.crew] += 1
			seconds += 0.1 * float(p.alive)
	had = [maxi(had[0], here[0]), maxi(had[1], here[1])]


func _say() -> void:
	print("== seed %s on %s against %s%s: %d rounds, %.0f minutes, wins %s, stood still %.1f s" % [args.seed, args.map, args.foe, " (swapped)" if args.has("swap") else "", stats.rounds, tick / 3600.0, stats.wins, stats.still])
	print("   Lejen: %.1f minutes alive, used %s, on somebody %s" % [seconds / 60.0, uses, hits])
	for key: String in all:
		var a: Array = all[key]
		if a[0] > 20.0:
			print("   %-9s %5.1f min  %4.0f damage  %4.0f taken a minute  %4.2f kills  %4.2f deaths a minute" % [key, a[0] / 60.0, a[1] / a[0] * 60.0, a[2] / a[0] * 60.0, a[3] / a[0] * 60.0, a[4] / a[0] * 60.0])
	print("ROW ", JSON.stringify({seed = args.seed, map = args.map, foe = args.foe, wins = stats.wins, all = all, uses = uses, hits = hits}))
	var ok: bool = (stats.rounds >= 1 or tick > 10000) and had[1 if args.has("swap") else 0] == 1 and stats.errors == 0 and uses.size() >= 3
	print("  %s  a round or three minutes, a Lejen where he should be, everything of his used" % ("ok  " if ok else "FAIL"))
	print("%d passed, %d failed" % [int(ok), int(not ok)])
