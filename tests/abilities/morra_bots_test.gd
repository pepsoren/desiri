extends "res://tests/main/bots_test.gd"
## Bot matches that watch Morra: that they use everything and nothing breaks over whole rounds.
## --heroes=all  each crew has a Morra and a Sunday (what the game deals), --heroes=morra  only a Morra each.
## Started by morra_bots.py in this folder.

const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Kite := preload("res://abilities/morra_kite.gd")

var m := {uses = {}, lives = [], other_lives = [], kills = 0, deaths = 0, seconds = 0.0, bolts = 0, bolt_hits = 0, kite_shot_down = 0,
	modes = [0.0, 0.0, 0.0, 0.0, 0.0], healed = 0, rode = 0.0, cart_stakes = 0, charged = [], ready = 0, max_charge = 0, morras = 0}
var _born := {}
var _mode := {}
var _health := {}
var _full := {}
var _morra: int


func _ready() -> void:
	_morra = Heroes.find("morra")
	await super._ready()
	stats.morra = m # filled as it goes: the run ends by the clock, maybe in the middle of a match
	game.bot_heroes = args.get("heroes", "all") == "all"
	Session.player_died.connect(_on_died)
	Session.server.acted.connect(_on_acted)


func _on_acted(i: Dictionary) -> void:
	m.uses[i.ability] = m.uses.get(i.ability, 0) + 1
	var p: Player = Session.players[i.player]
	if p.hero.index != _morra:
		return
	m.bolts += int(i.ability == "bolt")
	m.bolt_hits += int(i.ability == "bolt_end" and (i.victim > 0 or i.victim < 0 or i.stopped == "thing"))
	m.cart_stakes += int(i.ability == "staked" and i.cart != 0)


func _on_died(victim: int, killer: int) -> void:
	var v: Player = Session.players[victim]
	var k: Player = Session.players.get(killer)
	var life: float = (tick - _born.get(victim, tick)) / 60.0
	_born.erase(victim)
	if v.hero.index == _morra:
		m.lives.append(snappedf(life, 0.1))
		m.deaths += 1
	else:
		m.other_lives.append(snappedf(life, 0.1))
	if k and k.hero.index == _morra:
		m.kills += 1


func _watch() -> void:
	super._watch()
	if args.get("heroes", "all") == "morra" and tick % 30 == 0:
		for crew in 2:
			var mine: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == crew)
			if mine and not mine.any(func(p: Player) -> bool: return p.hero.index == _morra):
				Session.set_hero(mine[0], _morra)
				Session.server.refit(mine[0])
	if game.rules.phase != RoundRules.Phase.PLAY:
		_born.clear()
		_full.clear()
		_health.clear()
		return
	for p: Player in Session.players.values():
		var seat = Session.server._seats[p.id]
		# health back while they were hurt less than the four seconds before regeneration is the kite's
		if _health.has(p.id) and p.alive and p.health > _health[p.id] and tick - seat.hurt_at < 230 and tick - seat.hurt_at > 1:
			m.healed += p.health - _health[p.id]
		_health[p.id] = p.health
		if not p.alive:
			continue
		if not _born.has(p.id):
			_born[p.id] = tick
		if p.hero.index != _morra:
			continue
		m.seconds += 1.0 / 60.0
		m.max_charge = maxi(m.max_charge, p.kit.charge)
		if p.kit.charge >= p.hero.charge and not _full.has(p.id):
			_full[p.id] = true
			m.charged.append(snappedf((tick - _play_from) / 60.0, 0.1))
		if p.kit.phase[Kit.TWO] == 2 and not p.is_on_floor():
			m.rode += 1.0 / 60.0
		var t = Kite.kite(Session.things, p.slot, tick)
		if t:
			var how := Kite.mode(t)
			m.modes[how] += 1.0 / 60.0
			if how == Kite.DOWN and _mode.get(p.id, 0) != Kite.DOWN:
				m.kite_shot_down += 1
			_mode[p.id] = how


func _on_event(e: Dictionary) -> void:
	super._on_event(e)
	if e.type == "round_end":
		m.morras = Session.players.values().filter(func(p: Player) -> bool: return p.hero.index == _morra).size()
