extends "res://tests/main/bots_test.gd"
## Bot matches that watch Jubal: what his bot does and what it comes to. One plays him on each crew.
## Started by mender.sh bots <seed> <city|hill> [seconds]. After them: --one=1 has him on the first crew only, and
## --against=merjensy|morra puts that healer on the other, to compare the two.

const HeroesLink := preload("res://main/heroes_link.gd")

var m := {uses = {}, seconds = 0.0, spit_hits = 0, quill_hits = 0, fetched = 0, crews = [0, 0]}
var all := {} # hero -> [seconds alive, damage, healing of others, kills, deaths]
var _said := false


func _ready() -> void:
	args.merge({rounds = "2"}) # stop after so many full rounds, or at the budget: one round is one to three minutes
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if by != victim:
			_add(by, 1, taken))
	Session.server.healed.connect(func(i: Dictionary) -> void:
		if i.healer != i.target:
			_add(i.healer, 2, i.amount))
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		_add(victim, 4, 1)
		if killer != victim:
			_add(killer, 3, 1))


func _add(id: int, what: int, n: float) -> void:
	if not Session.players.has(id):
		return
	var key: String = Session.players[id].hero.key
	if not all.has(key):
		all[key] = [0.0, 0.0, 0.0, 0.0, 0.0]
	all[key][what] += n


func _on_acted(i: Dictionary) -> void:
	var id: int = i.get("player", 0)
	if not Session.players.has(id) or Session.players[id].hero.key != "mender":
		return
	var what: String = i.ability
	m.uses[what] = m.uses.get(what, 0) + 1
	if what == "mender_spit":
		m.spit_hits += int(i.met == "player")
	elif what == "mender_quill":
		m.quill_hits += i.hit.size()
	elif what == "burst":
		m.fetched += i.hit.size()


## One on each crew takes him, whatever the others want; or he and the one he is compared with.
func _take() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var wanted := ["mender", args.get("against", "") if args.has("one") else "mender"]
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
		if p.hero.key != "mender":
			continue
		here[p.crew] += 1
		if p.alive:
			m.seconds += 0.1
			if p.global_position.length() > 200.0 or p.global_position.y < -20.0:
				stats.errors += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]


func _say() -> void:
	var u: Dictionary = m.uses
	print("== seed %s on %s: %d rounds, %.0f minutes, wins %s, stood still %.1f s (%s)" % [args.seed, args.map, stats.rounds, tick / 3600.0, stats.wins, stats.still, stats.still_where])
	print("   Jubal: %.1f minutes alive; spit %d (%d on somebody), quill %d (%d stuck), leap %d (%d thrown on), fetch %d (burst on %d)" % [m.seconds / 60.0,
			u.get("mender_spit_out", 0), m.spit_hits, u.get("mender_quill_out", 0), m.quill_hits, u.get("leap", 0), u.get("bound", 0), u.get("fetch", 0), m.fetched])
	for key: String in all:
		var a: Array = all[key]
		if a[0] > 20.0:
			print("   %-9s %5.1f min  %4.0f damage  %4.0f healing a minute  %4.2f kills  %4.2f deaths a minute" % [key, a[0] / 60.0, a[1] / a[0] * 60.0, a[2] / a[0] * 60.0, a[3] / a[0] * 60.0, a[4] / a[0] * 60.0])
	print("ROW ", JSON.stringify({seed = args.seed, map = args.map, wins = stats.wins, all = all}))
	var ok: bool = (stats.rounds >= 1 or tick > 10000) and m.crews == ([1, 0] if args.has("one") else [1, 1]) and stats.errors == 0
	for what: String in ["mender_spit_out", "mender_quill_out", "leap", "bound", "fetch", "burst"]:
		ok = ok and u.get(what, 0) > 0
	ok = ok and m.spit_hits > 0 and m.quill_hits > 0
	print("  %s  a round or three minutes, a Jubal where one should be, everything of his used" % ("ok  " if ok else "FAIL"))
	print("%d passed, %d failed" % [int(ok), int(not ok)])
