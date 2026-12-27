extends "res://tests/main/bots_test.gd"
## Bot matches that watch Azza: what her bot does and what it comes to. One plays her on each crew.
## Started by azza_bots.py.

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const HeroesLink := preload("res://main/heroes_link.gd")
const Frost := preload("res://abilities/azza_frost.gd")

var m := {uses = {}, seconds = 0.0, kills = 0, deaths = 0, damage = 0.0, healed = 0.0, balls = 0, direct = 0, splashed = 0,
	cut = 0, orb_hit = 0, frost_feet = 0.0, crews = [0, 0], farthest = [], still_hero = ""}


func _ready() -> void:
	args.merge({rounds = "1"}) # stop after so many full rounds: one is about a minute
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.harmed.connect(func(by: int, victim: int, taken: float) -> void:
		if _is_her(by) and by != victim:
			m.damage += taken)
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		m.deaths += int(_is_her(victim))
		m.kills += int(_is_her(killer) and killer != victim))


func _is_her(id: int) -> bool:
	return Session.players.has(id) and Session.players[id].hero.key == "azza"


func _on_acted(i: Dictionary) -> void:
	if not _is_her(i.get("player", 0)) or i.ability == "bolt_end":
		return
	m.uses[i.ability] = m.uses.get(i.ability, 0) + 1
	match i.ability:
		"fire_burst":
			m.balls += 1
			m.direct += int(i.direct != 0)
			m.splashed += int(i.direct == 0 and not i.hit.is_empty())
		"black_burst":
			m.cut += int(i.met == "cut")
			m.orb_hit += i.hit.size()
		"drain_back":
			m.healed += i.got


## One on each crew takes her, whatever the others want.
func _take_her() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var her := HeroesLink.find("azza")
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
	if stats.rounds >= int(args.rounds):
		matches = int(args.matches)
	if game.rules.phase != RoundRules.Phase.PLAY or tick % 6:
		return
	var here := [0, 0]
	for p: Player in Session.players.values():
		if p.hero.key != "azza":
			continue
		here[p.crew] += 1
		if p.alive:
			m.seconds += 0.1
			if p.global_position.length() > 200.0 or p.global_position.y < -20.0:
				stats.errors += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]
	for t: RefCounted in Session.things.all:
		if t.ability is Frost and t.stands(tick):
			for q: Player in Session.players.values():
				if q.crew != t.crew and q.alive and t.ability.covers(t, q, q.global_position, tick):
					m.frost_feet += 0.1
	for key: String in stats.heroes:
		if key == "azza" and stats.heroes[key][3] >= stats.still:
			m.still_hero = "Azza"
	stats.azza = m
