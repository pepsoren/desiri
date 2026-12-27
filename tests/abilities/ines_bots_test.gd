extends "res://tests/main/bots_test.gd"
## Bot matches with an Ines on each crew (and whoever else the bots pick): does she use everything, hit
## with it, and finish rounds without errors. Started by ines_bots.py in this folder.

const Heroes := preload("res://heroes/list.gd")

var s := {uses = {}, sent = 0, shots = 0, hits = 0, recall_hits = 0, final_hits = 0, kills = 0, deaths = 0, seconds = 0.0,
	most_hanging = 0, reel_near = 0}
var _ines := -1


func _ready() -> void:
	_ines = Heroes.find("ines")
	await super._ready()
	stats.ines = s # whatever was played counts, whether or not the match came to its end
	Session.player_died.connect(func(victim: int, killer: int) -> void:
		if Session.players[victim].hero.index == _ines:
			s.deaths += 1
		if Session.players.has(killer) and Session.players[killer].hero.index == _ines:
			s.kills += 1)
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if i.ability in ["recall", "reel", "bore"]:
			s.uses[i.ability] = s.uses.get(i.ability, 0) + 1
			s.sent += i.get("shots", 0)
			s.final_hits += i.get("hit", []).size()
			if i.ability == "bore":
				_tell(i))
	Session.server.judged.connect(func(i: Dictionary) -> void:
		if Session.players[i.shooter].hero.index == _ines:
			s.shots += 1
			s.hits += int(i.victim != 0))
	Session.player_added.connect(_watch_hurt)
	for p: Player in Session.players.values():
		_watch_hurt(p)


## Recalled shots do 40; nothing else does exactly that.
func _watch_hurt(p: Player) -> void:
	p.hurt.connect(func(amount: int) -> void:
		s.recall_hits += int(amount == 40))


func _watch() -> void:
	super._watch()
	if game.rules.phase != RoundRules.Phase.PLAY:
		return
	for p: Player in Session.players.values():
		if p.hero.index == _ines and p.alive:
			s.seconds += 1.0 / 60.0
			if tick % 10 == 0:
				s.most_hanging = maxi(s.most_hanging, preload("res://abilities/ines_shots.gd").hanging(p, tick).size())


## Where a blast went and who was about: [metres, degrees off the line, in plain sight] of the enemies within 45 m.
func _tell(i: Dictionary) -> void:
	var p: Player = Session.players[i.player]
	var way: Vector3 = (i.to - i.from).normalized()
	var about := []
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and q.global_position.distance_to(i.from) < 45.0:
			var to: Vector3 = q.global_position + Vector3(0, 1.1, 0) - i.from
			about.append([snappedf(to.length(), 0.1), snappedf(rad_to_deg(way.angle_to(to)), 0.1), get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(i.from, i.from + to, 1)).is_empty()])
	print("BORE ", tick, " by ", p.id, " hit ", i.hit, " ends ", snappedf(i.from.distance_to(i.to), 0.1), " ", i.met, " about ", about)
