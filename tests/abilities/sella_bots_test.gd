extends "res://tests/main/bots_test.gd"
## Bot matches that watch Sella: what her bot does and what it comes to. One plays her on each crew.
## Started by sella_bots.py.

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const HeroesLink := preload("res://main/heroes_link.gd")
const Pod := preload("res://abilities/sella_pod.gd")

var m := {uses = {}, seconds = 0.0, kills = 0, deaths = 0, damage = 0.0, direct = 0, popped = 0, standing = 0.0, triggered = 0,
	harvest_hit = 0, bounced_friend = 0, bounced_foe = 0, torn = 0, rain_hit = 0, crews = [0, 0], still_hero = ""}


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
	return Session.players.has(id) and Session.players[id].hero.key == "sella"


func _on_acted(i: Dictionary) -> void:
	if i.ability == "bounce":
		# whose mushroom threw whom
		for t: RefCounted in Session.things.all:
			if t.id == i.thing and Session.players.has(i.player):
				if Session.players[i.player].crew == t.crew:
					m.bounced_friend += 1
				else:
					m.bounced_foe += 1
		return
	if not _is_her(i.get("player", 0)):
		return
	m.uses[i.ability] = m.uses.get(i.ability, 0) + 1
	match i.ability:
		"sella_hit":
			m.direct += int(i.direct != 0)
		"sella_popped":
			m.popped += i.hit.size()
		"sella_trigger":
			m.triggered += 1
		"seed_torn":
			m.torn += 1
		"sella_rain_pop":
			m.rain_hit += i.hit.size()


## One on each crew takes her, whatever the others want.
func _take_her() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	var her := HeroesLink.find("sella")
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
		if p.hero.key != "sella":
			continue
		here[p.crew] += 1
		if p.alive:
			m.seconds += 0.1
			if p.global_position.length() > 200.0 or p.global_position.y < -20.0:
				stats.errors += 1
	m.crews = [maxi(m.crews[0], here[0]), maxi(m.crews[1], here[1])]
	for t: RefCounted in Session.things.all:
		if t.ability is Pod and t.health > 0 and t.stands(tick):
			m.standing += 0.1
	for key: String in stats.heroes:
		if key == "sella" and stats.heroes[key][3] >= stats.still:
			m.still_hero = "Sella"
	stats.sella = m
