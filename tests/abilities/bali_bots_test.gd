extends "res://tests/main/bots_test.gd"
## Bot matches that watch Bali: what his bot does and what it comes to. He plays on the first crew, and --foe=koshen|reva
## (Koshen, if nothing is said) on the other, to compare the two; --foe=bali has one on each. --swap=1: the other way round.
## Started by bali.sh bots <seed> <city|hill> [seconds].

const HeroesLink := preload("res://main/heroes_link.gd")

var m := {uses = {}, hits = {}, tries = {}, dives = 0, dived_on = 0, beside = 0, meant = 0, seconds = 0.0, outside = 0, crews = [0, 0]}
var all := {} # hero -> [seconds alive, damage, damage taken, kills, deaths]
var met := {} # victim id -> the tick he first hurt them, for the time it takes him
var times := []
var by_what := {} # slot of the ability he last used -> damage
var _said := false


func _ready() -> void:
	args.merge({rounds = "2", foe = "koshen"}) # stop after so many full rounds, or at the budget
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if by != victim:
			_add(by, 1, taken)
			_add(victim, 2, taken)
			if _is_bali(by) and tick - met.get(victim, -9999) > 480:
				met[victim] = tick)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		_add(victim, 4, 1)
		if killer != victim:
			_add(killer, 3, 1)
			if _is_bali(killer) and met.has(victim):
				times.append((tick - met[victim]) / 60.0)
		met.erase(victim))


func _is_bali(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "bali"


func _add(id: int, what: int, n: float) -> void:
	if not Session.players.has(id):
		return
	var key: String = Session.players[id].hero.key
	if not all.has(key):
		all[key] = [0.0, 0.0, 0.0, 0.0, 0.0]
	all[key][what] += n


func _on_acted(i: Dictionary) -> void:
	if not _is_bali(i.get("player", 0)):
		return
	var what: String = i.ability
	m.uses[what] = m.uses.get(what, 0) + 1
	if i.get("hit", []):
		m.hits[what] = m.hits.get(what, 0) + 1
	if what == "leap": # which of them were meant for somebody
		var hero: RefCounted = game.bots.brains[i.player]._hero
		m.meant += int(hero._flee == Vector3.ZERO)
		if args.verbose and hero._flee == Vector3.ZERO and hero._at:
			print("   leap at %s, %.1f m, going %.1f" % [hero._at.hero.key, hero._at.global_position.distance_to(Session.players[i.player].global_position), hero._at.velocity.length()])
	if what == "leap_hit" and args.verbose:
		print("   hit ", i.hit)
	if what == "land":
		m.dived_on += int(i.met != 0)
		m.beside += i.hit.size() - int(i.met != 0)


## One on each crew takes the hero wanted there, whatever the others want.
func _take() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var wanted := ["bali", args.foe]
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
		if p.hero.key != "bali":
			continue
		here[p.crew] += 1
		if not p.alive:
			continue
		m.seconds += 0.1
		if p.grounded and MapData.terrain == null and p.global_position.y > MapData.ROOFTOP_H + MapData.COVER_H + 0.2 or p.global_position.length() > 200.0 or p.global_position.y < -20.0:
			m.outside += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]


func _say() -> void:
	var u: Dictionary = m.uses
	var h: Dictionary = m.hits
	print("== seed %s on %s against %s%s: %d rounds, %.0f minutes, wins %s, stood still %.1f s (%s)" % [args.seed, args.map, args.foe, " (swapped)" if args.has("swap") else "", stats.rounds, tick / 3600.0, stats.wins, stats.still, stats.still_where])
	print("   Bali: %.1f minutes alive; thrust %d (%d on somebody), leap %d (%d at somebody, %d hit), vault %d (%d dives, %d on somebody, %d more beside), throw %d (%d stuck in them), blows %d (%d hit), taken back by hand %d, on the cord %d" % [m.seconds / 60.0,
			u.get("thrust", 0), h.get("thrust", 0), u.get("leap", 0), m.meant, h.get("leap_hit", 0), u.get("plant", 0), u.get("dive", 0), m.dived_on, m.beside,
			u.get("throw", 0), h.get("stick", 0), u.get("right", 0) + u.get("left", 0) + u.get("kick", 0), h.get("right", 0) + h.get("left", 0) + h.get("kick", 0), u.get("grip", 0), u.get("cord", 0)])
	times.sort()
	print("   from his first blow to their end: middle %.1f s of %d" % [times[times.size() / 2] if times else 0.0, times.size()])
	for key: String in all:
		var a: Array = all[key]
		if a[0] > 20.0:
			print("   %-9s %5.1f min  %4.0f damage  %4.0f taken a minute  %4.2f kills  %4.2f deaths a minute" % [key, a[0] / 60.0, a[1] / a[0] * 60.0, a[2] / a[0] * 60.0, a[3] / a[0] * 60.0, a[4] / a[0] * 60.0])
	print("ROW ", JSON.stringify({seed = args.seed, map = args.map, foe = args.foe, wins = stats.wins, all = all, uses = u, hits = h, times = times, met = m.dived_on}))
	var ok: bool = (stats.rounds >= 1 or tick > 10000) and m.crews[1 if args.has("swap") else 0] == 1 and stats.errors == 0 and m.outside == 0
	for what: String in ["thrust", "leap", "plant", "throw"]:
		ok = ok and u.get(what, 0) > 0
	ok = ok and (u.get("dive", 0) > 0 or u.get("plant", 0) < 3) # once or twice in a short run he may be stopped on the way up
	ok = ok and h.get("thrust", 0) > 0 and h.get("leap_hit", 0) > 0
	print("  %s  a round or three minutes, a Bali where he should be, never where nobody can stand (%d), everything of his used" % ["ok  " if ok else "FAIL", m.outside])
	print("%d passed, %d failed" % [int(ok), int(not ok)])
