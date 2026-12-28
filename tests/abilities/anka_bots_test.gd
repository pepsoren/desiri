extends "res://tests/main/bots_test.gd"
## Bot matches that watch Anka: what her bot does and what it comes to. One plays her on each crew.
## Started by anka.sh bots <seed> <city|hill>.

const HeroesLink := preload("res://main/heroes_link.gd")
const State := preload("res://abilities/anka_state.gd")

var m := {uses = {}, seconds = 0.0, kills = 0, deaths = 0, damage = 0.0, caught = 0, blasted = 0, load = 0, crews = [0, 0], cans = 0, slams = 0}
var all := {} # hero -> [seconds alive, damage, kills, deaths], to compare her with
var _said := false


func _ready() -> void:
	args.merge({rounds = "2"}) # stop after so many full rounds, or at the budget: one round is one to three minutes
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if by != victim:
			_add(by, 1, taken)
		if _is_her(by) and by != victim:
			m.damage += taken)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		_add(victim, 3, 1)
		if killer != victim:
			_add(killer, 2, 1)
		if _is_her(victim):
			m.deaths += 1
			m.cans += int(Session.players[victim].kit.memory[State.LEFT] > 0)
		m.kills += int(_is_her(killer) and killer != victim))


func _add(id: int, what: int, n: float) -> void:
	if not Session.players.has(id):
		return
	var key: String = Session.players[id].hero.key
	if not all.has(key):
		all[key] = [0.0, 0.0, 0.0, 0.0]
	all[key][what] += n


func _is_her(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "anka"


func _on_acted(i: Dictionary) -> void:
	var what: String = i.ability
	if not _is_her(i.get("player", 0)):
		return
	m.uses[what] = m.uses.get(what, 0) + 1
	if what == "caught":
		m.caught += i.amount
	elif what == "scrap":
		m.load += i.load
		m.blasted += i.hit.size()
	elif what == "slam":
		m.slams += int(i.victim != 0)


## One on each crew takes her, whatever the others want.
func _take_her() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var her := HeroesLink.find("anka")
	for crew in 2:
		if rules.holder(crew, her) != 0:
			continue
		for id: int in rules.picks:
			if rules.picks[id].crew == crew:
				rules.picks[id].hero = her
				rules._lock(id)
				break


func _watch() -> void:
	_take_her()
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
		if p.hero.key != "anka":
			continue
		here[p.crew] += 1
		if p.alive:
			m.seconds += 0.1
			if p.global_position.length() > 200.0 or p.global_position.y < -20.0:
				stats.errors += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]


func _say() -> void:
	var minutes := maxf(1e-9, m.seconds / 60.0)
	var u: Dictionary = m.uses
	print("== seed %s on %s: %d rounds, %.0f minutes, wins %s, stood still %.1f s (%s)" % [args.seed, args.map, stats.rounds, tick / 3600.0, stats.wins, stats.still, stats.still_where])
	print("   the two Ankas: %.1f minutes alive, %d kills, %d deaths, %.0f damage a minute" % [minutes, m.kills, m.deaths, m.damage / minutes])
	print("   swings %d, magnet %d times (caught %d shots, %d damage; scrap hit %d), charge %d (took %d, slams %d, aside %d), down with a full heart %d, restarts %d, stood up %d" % [u.get("swing", 0), u.get("magnet_off", 0),
			u.get("caught", 0), m.caught, m.blasted, u.get("charge", 0), u.get("grab", 0), m.slams, u.get("aside", 0), m.cans, u.get("restart", 0), u.get("rise", 0)])
	for key: String in all:
		var a: Array = all[key]
		if a[0] > 20.0:
			print("   %-9s %5.1f min  %4.0f damage a minute  %4.2f kills  %4.2f deaths a minute" % [key, a[0] / 60.0, a[1] / a[0] * 60.0, a[2] / a[0] * 60.0, a[3] / a[0] * 60.0])
	var ok: bool = (stats.rounds >= 1 or tick > 10000) and m.crews == [1, 1] and stats.errors == 0
	for what: String in ["swing", "magnet_off", "caught", "scrap", "charge", "grab"]:
		ok = ok and u.get(what, 0) > 0
	print("  %s  a round or three minutes, an Anka on each crew, everything of hers used" % ("ok  " if ok else "FAIL"))
	print("%d passed, %d failed" % [int(ok), int(not ok)])
