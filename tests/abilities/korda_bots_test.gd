extends "res://tests/main/bots_test.gd"
## Bot matches that watch Korda: what their bot does and what it comes to. One plays them on each crew.
## Started by korda.sh bots <seed> <city|hill>.

const HeroesLink := preload("res://main/heroes_link.gd")
const State := preload("res://abilities/korda_state.gd")

var m := {uses = {}, seconds = 0.0, far = 0.0, kills = 0, deaths = 0, damage = 0.0, crews = [0, 0]}
var _said := false


func _ready() -> void:
	args.merge({rounds = "2"}) # stop after so many full rounds, or at the budget: one round is one to three minutes
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if _is_them(by) and by != victim:
			m.damage += taken)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		m.deaths += int(_is_them(victim))
		m.kills += int(_is_them(killer) and killer != victim))


func _is_them(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "korda"


func _on_acted(i: Dictionary) -> void:
	# a tie, a grey and a catch name who they happened to
	var what: String = i.ability
	if what in ["tie", "grey", "catch", "echo"] or _is_them(i.get("player", 0)):
		m.uses[what] = m.uses.get(what, 0) + 1


## One on each crew takes them, whatever the others want.
func _take_them() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var them := HeroesLink.find("korda")
	for crew in 2:
		if rules.holder(crew, them) != 0:
			continue
		for id: int in rules.picks:
			if rules.picks[id].crew == crew:
				rules.picks[id].hero = them
				rules._lock(id)
				break


func _watch() -> void:
	_take_them()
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
		if p.hero.key != "korda":
			continue
		here[p.crew] += 1
		if p.alive:
			m.seconds += 0.1
			m.far += 0.1 if State.far(p.kit) else 0.0
			if p.global_position.length() > 200.0 or p.global_position.y < -20.0:
				stats.errors += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]


func _say() -> void:
	var minutes := maxf(1e-9, m.seconds / 60.0)
	var u: Dictionary = m.uses
	print("== seed %s on %s: %d rounds, %.0f minutes, wins %s, stood still %.1f s (%s)" % [args.seed, args.map, stats.rounds, tick / 3600.0, stats.wins, stats.still, stats.still_where])
	print("   the two Kordas: %.1f minutes alive, %.0f%% of it on the far side, %d kills, %d deaths, %.0f damage a minute" % [minutes, 100.0 * m.far / maxf(1e-9, m.seconds), m.kills, m.deaths, m.damage / minutes])
	print("   needles %d (ties %d), Lash %d, Flip %d, Loop %d (caught %d), Playback %d (marked %d, missed %d, echo hurt sent %d), Last reel %d (grey %d)" % [u.get("needle", 0), u.get("tie", 0), u.get("lash", 0), u.get("flip", 0),
			u.get("loop", 0), u.get("catch", 0), u.get("playback", 0), u.get("mark", 0), u.get("miss", 0), u.get("echo", 0), u.get("reel", 0), u.get("grey", 0)])
	var ok: bool = stats.rounds >= 1 and m.crews == [1, 1] and stats.errors == 0
	for what: String in ["needle", "tie", "lash", "flip", "loop", "catch", "playback", "mark", "echo"]:
		ok = ok and u.get(what, 0) > 0
	print("  %s  full rounds, a Korda on each crew, both sides and everything on them used" % ("ok  " if ok else "FAIL"))
	print("%d passed, %d failed" % [int(ok), int(not ok)])
