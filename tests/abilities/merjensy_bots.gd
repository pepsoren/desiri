extends "res://tests/main/bots_test.gd"
## Bot matches that watch Merjensy: what her bot does and what it comes to. One plays her on each crew.
## Started by merjensy_bots.py.

const Kit := preload("res://abilities/kit.gd")
const List := preload("res://heroes/list.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")

var m := {uses = {}, healed = 0.0, self_healed = 0.0, lives = [], seconds = 0.0, lit = 0.0, fed = 0.0, outlined = 0.0, enemy_lamps_shot = 0,
	burst_hits = 0, defused = 0, broken = 0, spots = {}, ready = 0, most = 0, damage = 0, still_hero = "", chances = [], need = 0.0, helped = 0.0, need_fed = 0.0, why = {}}
var _born := {}
var _health := {} # lamp thing id -> health
var _merj := 0
var _full := {}


func _ready() -> void:
	await super._ready()
	stats.merjensy = m
	_merj = List.find("merjensy")
	if args.has("bot"): # another one than the game's, to compare the two
		List.all()[_merj].bot = args.bot
	Session.server.acted.connect(_on_acted)
	Session.server.healed.connect(func(i: Dictionary) -> void: m.healed += i.amount)


func _on_acted(i: Dictionary) -> void:
	var p: Player = Session.players[i.player]
	if p.hero.index != _merj:
		return
	m.uses[i.ability] = m.uses.get(i.ability, 0) + 1
	match i.ability:
		"lamp":
			var at: Vector3 = i.at
			var where := "point" if absf(at.x) < 9 and absf(at.z) < 9 else "hall" if absf(at.x) < 15 else "lanes and rooms' doors" if absf(at.x) < 58 else "by a base"
			m.spots[where] = m.spots.get(where, 0) + 1
		"burst":
			m.burst_hits += i.get("hit", []).size()
			m.defused += int(i.defused)
		"broken":
			m.broken += int(not i.burst)
		"beam":
			m.damage += 9 if i.what == "body" else 0
			m.enemy_lamps_shot += int(i.what == "thing")


func _watch() -> void:
	var still: float = stats.still
	super._watch()
	if stats.still > still:
		for p: Player in Session.players.values():
			if stats.still_where.contains("(%.1f, %.1f, %.1f) wanting" % [p.global_position.x, p.global_position.y, p.global_position.z]):
				m.still_hero = p.hero.key
	if game.rules.phase != RoundRules.Phase.PLAY:
		_born.clear()
		_full.clear()
		return
	for t in Session.things.all:
		if t.ability is Lamp and tick < t.gone:
			m.fed += float(t.extra & Lamp.FED != 0) / 60.0
	if tick % 6 == 0:
		_needs()
	for p: Player in Session.players.values():
		for q: Player in Session.players.values():
			if p.hero.index == _merj and q.crew != p.crew and Session.reveals.shows(p.crew, q.slot):
				m.outlined += 1.0 / 60.0
		if p.hero.index != _merj:
			continue
		if not p.alive:
			if _born.has(p.id):
				m.lives.append(snappedf((tick - _born[p.id]) / 60.0, 0.1))
				_born.erase(p.id)
			continue
		if not _born.has(p.id):
			_born[p.id] = tick
		m.seconds += 1.0 / 60.0
		if p.kit.can_use(Kit.ULTIMATE) and tick % 60 == 0 and args.verbose:
			var lit_now: Array = p.hero.abilities[Kit.TWO].lamps(Session.things, p, tick)
			var friends := 0
			var enemies := 0
			for q: Player in Session.players.values():
				if q.alive and q != p:
					if q.crew == p.crew:
						friends += int(lit_now.any(func(t) -> bool: return t.pos.distance_to(q.global_position) < 10.0))
					else:
						enemies += int(q.global_position.distance_to(p.global_position) < 18.0)
			print("ULT READY lit %d friends %d enemies %d holder %d" % [lit_now.size(), friends, enemies, game.rules.holder])
		if p.kit.charge >= p.hero.charge and not _full.has(p.id):
			_full[p.id] = true
			m.ready += 1
		var lit: int = p.hero.abilities[Kit.TWO].lamps(Session.things, p, tick).size()
		m.lit += lit / 60.0
		m.most = maxi(m.most, lit)


## Of the seconds her friends within 30 m of her are hurt: how many a lamp of hers shines on them, and how many a fed one.
func _needs() -> void:
	for p: Player in Session.players.values():
		if p.hero.index != _merj or not p.alive:
			continue
		var lamps: Lamp = p.hero.abilities[Kit.TWO]
		for q: Player in Session.players.values():
			if q.crew != p.crew or q == p or not q.alive or q.health >= q.max_health() * 0.85 or q.global_position.distance_to(p.global_position) > 30.0:
				continue
			m.need += 0.1
			var on: Array = lamps.lamps(Session.things, p, tick).filter(func(t) -> bool:
				return Lamp.reaches(p.get_world_3d().direct_space_state, Session.things, t.pos, lamps.light, q.global_position, tick))
			m.helped += 0.1 if on else 0.0
			if not on:
				var far := q.global_position.distance_to(p.global_position) > lamps.reach
				var why := "far off" if far else "a lamp is on its way or she waits for the next" if not p.kit.can_use(Kit.TWO) else "a wall between" if game.bots.brains[p.id].nav.blocked(p.eye(), q.global_position + Vector3(0, 0.3, 0)) else "could have"
				m.why[why] = m.why.get(why, 0.0) + 0.1
			m.need_fed += 0.1 if on.any(func(t) -> bool: return t.extra & Lamp.FED != 0) else 0.0
