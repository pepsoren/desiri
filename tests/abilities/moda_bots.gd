extends "res://tests/main/bots_test.gd"
## Bot matches that watch Moda: what his bot does and what it comes to. One plays him on each crew.
## Started by moda_bots.py.

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")

var m := {uses = {}, seconds = 0.0, spinning = 0.0, shots = 0, hits = 0, overheats = 0, stopped = 0.0, rode = 0, walls = 0,
	pellets = 0, blasts = 0, reached = 0, kills = 0, deaths = 0, still_hero = ""}
var _moda := 0
var _hot := {} # id -> was steaming
var _walls := {} # key -> [health, rides]


func _ready() -> void:
	_moda = Heroes.find("moda")
	await super._ready()
	Session.server.acted.connect(_on_acted)
	Session.server.judged.connect(func(i: Dictionary) -> void:
		if Session.players[i.shooter].hero.index == _moda:
			m.shots += 1
			m.hits += int(i.victim != 0))
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		var v: Player = Session.players.get(victim)
		var k: Player = Session.players.get(killer)
		m.deaths += int(v != null and v.hero.index == _moda)
		m.kills += int(k != null and k.hero.index == _moda))


func _on_acted(i: Dictionary) -> void:
	var p: Player = Session.players[i.player]
	if p.hero.index != _moda:
		return
	m.uses[i.ability] = m.uses.get(i.ability, 0) + 1
	match i.ability:
		"shotgun":
			m.blasts += int(not i.hit.is_empty())
			for n: int in i.pellets:
				m.pellets += n
		"rally":
			m.reached += i.reached.size()


## One on each crew takes him, whatever the others want.
func _take_him() -> void:
	var rules: RefCounted = game.picks.rules
	if not rules or not rules.open:
		return
	for crew in 2:
		if rules.holder(crew, _moda) != 0:
			continue
		for id: int in rules.picks:
			if rules.picks[id].crew == crew:
				rules.picks[id].hero = _moda
				rules._lock(id)
				break


func _watch() -> void:
	_take_him()
	var still: float = stats.still
	super._watch()
	if stats.still > still:
		for p: Player in Session.players.values():
			if stats.still_where.contains("(%.1f, %.1f, %.1f) wanting" % [p.global_position.x, p.global_position.y, p.global_position.z]):
				m.still_hero = p.hero.key
	for t in Session.things.all:
		if t.ability is Wall and tick >= t.lands and t.gone > t.lands:
			var key := "%d:%d" % [t.id, t.lands]
			if not _walls.has(key):
				_walls[key] = [t.health, false]
				m.walls += 1
			m.stopped += maxi(0, _walls[key][0] - t.health)
			_walls[key][0] = t.health
			if t.extra & Wall.RIDES != 0 and not _walls[key][1]:
				_walls[key][1] = true
				m.rode += 1
	if game.rules.phase != RoundRules.Phase.PLAY:
		return
	for p: Player in Session.players.values():
		if p.hero.index != _moda or not p.alive:
			continue
		m.seconds += 1.0 / 60.0
		m.spinning += float(p.kit.memory[Minigun.SPIN] > 0) / 60.0
		var hot: bool = p.kit.memory[Minigun.STEAM] > 0
		m.overheats += int(hot and not _hot.get(p.id, false))
		_hot[p.id] = hot


func _on_event(e: Dictionary) -> void:
	super._on_event(e)
	if e.type == "round_end" or e.type == "match_end":
		stats.moda = m
