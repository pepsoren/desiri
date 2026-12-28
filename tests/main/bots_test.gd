extends Node3D
## Whole matches with ten bots and no network, ticked by hand as fast as the machine allows.
## Started by bots.py, which reads the RESULT line.

const Heroes := preload("res://main/heroes_link.gd")
const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const MAP := preload("res://map/map.tscn")

const TICKS_PER_FRAME := 60
const STILL := 1.0 # metres: less than this from where it stood is standing still

var args := {map = "city", matches = "1", seed = "1", budget = "600", verbose = "", captures = ""} # captures: every round ends with the first one, to see who gets it
var game: Game
var map: Node3D
var tick := 0
var matches := 0
var started := 0
var stats := {rounds = 0, captured = 0, kept = 0, stolen = 0, steals = 0, thieves = 0, timed_out = 0,
	nothing = 0, play_seconds = [], wins = [0, 0], points = [0, 0], deaths = 0, shots = 0,
	still = 0.0, still_where = "", still_any = 0.0, tick_usec = 0.0, ticks = 0, errors = 0,
	taken = [0, 0, 0], home = [0, 0, 0], first = [0, 0], # by route: the first captor's, and those it brought home by it
	heroes = {}, # key -> [seconds alive in play, kills, deaths, longest it stood still by accident]
	lives = [], point_kills = 0, balcony_kills = 0}

var _steals := 0
var _play_from := -1
var _anchor := {} # id -> [position, tick accidental, tick any]
var _ready_to_run := false
# Lives that began at a tunnel: id -> {life, from: tick they came into the lane, -1 while still inside}
var _tunnel_lives := {}
var _life := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = int(args.seed)
	game.map_wanted = args.map
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	game.happened.connect(_on_event)
	Session.player_died.connect(_on_death)
	Session.server.judged.connect(func(_i: Dictionary) -> void: stats.shots += 1)
	started = Time.get_ticks_msec()
	_ready_to_run = true


func _physics_process(_dt: float) -> void:
	if not _ready_to_run:
		return
	var from := Time.get_ticks_usec()
	for i in TICKS_PER_FRAME:
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)
		_watch()
		if matches >= int(args.matches):
			break
	stats.tick_usec += Time.get_ticks_usec() - from
	stats.ticks = tick
	if matches >= int(args.matches) or Time.get_ticks_msec() - started > int(args.budget) * 1000:
		_ready_to_run = false
		stats.tick_usec /= maxi(1, tick)
		stats.matches = matches
		stats.seconds = (Time.get_ticks_msec() - started) / 1000.0
		print("RESULT ", JSON.stringify(stats))
		get_tree().quit()


## True while `p` is in a tunnel room of their own.
func _in_room(p: Player) -> bool:
	return MapData.in_own_room(p.crew, p.global_position)


## How long each life that began at a tunnel lasted in the lane: [seconds, died].
func _watch_lives() -> void:
	for p: Player in Session.players.values():
		if p.life != _life.get(p.id, -1):
			var first: bool = not _life.has(p.id)
			_life[p.id] = p.life
			_end_life(p.id, false)
			if not first and p.alive and game.rules.tunnels_open(p.crew):
				_tunnel_lives[p.id] = -1
		if _tunnel_lives.get(p.id, 0) == -1 and p.alive and not _in_room(p):
			_tunnel_lives[p.id] = tick


func _end_life(id: int, died: bool) -> void:
	var from: int = _tunnel_lives.get(id, 0)
	if from > 0:
		stats.lives.append([snappedf((tick - from) / 60.0, 0.01), died])
	_tunnel_lives.erase(id)


func _on_death(victim: int, killer: int) -> void:
	stats.deaths += 1
	var v: Player = Session.players.get(victim)
	var k: Player = Session.players.get(killer)
	if v and k and game.rules.phase == RoundRules.Phase.PLAY and game.rules.holder < 0 \
			and absf(v.global_position.x) < 15.5 and absf(v.global_position.z) < 16.0:
		stats.point_kills += 1
		var at := k.global_position
		if at.y > 2.5 and absf(at.x) < 14.5 and absf(at.z) > 9.4 and absf(at.z) < 15.0:
			stats.balcony_kills += 1
	if game.rules.phase == RoundRules.Phase.PLAY:
		if k and k != v:
			_hero(k)[1] += 1
		if v:
			_hero(v)[2] += 1
	_end_life(victim, true)


func _hero(p: Player) -> Array:
	if not stats.heroes.has(p.hero.key):
		stats.heroes[p.hero.key] = [0.0, 0, 0, 0.0]
	return stats.heroes[p.hero.key]


## --mirror: both crews play the same five heroes, drawn by the seed. Whoever still wins more has the better side.
## --five=anka,ines,…: these five instead, on both sides.
func _mirror() -> void:
	var picks: RefCounted = game.picks.rules
	if not picks:
		return
	var one: RefCounted = picks.get_script().new(picks.count, 0, int(args.seed) + 1000 * matches) # dealt as the game deals bots
	one.roles = Heroes.list().map(func(h: Dictionary) -> String: return h.role)
	var draw := []
	for i in 5:
		one.add(i, 0, true, 0)
		draw.append(one.picks[i].hero)
	picks.roles = [] # nobody swaps
	if args.has("five"):
		var names: PackedStringArray = args.five.split(",")
		draw = Array(names).map(func(n: String) -> int: return Heroes.find(n))
	for crew in 2:
		var ids: Array = picks.picks.keys().filter(func(id: int) -> bool: return picks.picks[id].crew == crew)
		ids.sort()
		for i in ids.size():
			if not picks.picks[ids[i]].locked:
				picks.picks[ids[i]].hero = draw[i]


func _watch() -> void:
	if args.has("mirror"):
		_mirror()
	var rules := game.rules
	_watch_lives()
	if rules.phase != RoundRules.Phase.PLAY:
		_anchor.clear()
		return
	if args.captures and rules.holder >= 0:
		rules.time_left = 0.0
	if _play_from < 0:
		_play_from = tick
		_steals = 0
	if args.verbose and tick % 900 == 0:
		var line := "t=%d left=%.0f holder=%d cap=%.2f/%d steal=%.2f cart=(%.0f,%.0f)" % [tick, rules.time_left, rules.holder, rules.capture, rules.capture_crew, rules.steal, rules.cart_pos.x, rules.cart_pos.z]
		for p: Player in Session.players.values():
			line += " %d%s(%.0f,%.0f,%.0f)%s" % [p.crew, game.bots.brains[p.id].crew_job.left(3), p.global_position.x, p.global_position.y, p.global_position.z, "" if p.alive else "x"]
		print(line)
	if tick % 6:
		return
	for p: Player in Session.players.values():
		var b = game.bots.brains[p.id]
		if not p.alive:
			_anchor.erase(p.id)
			continue
		if not _anchor.has(p.id) or p.global_position.distance_to(_anchor[p.id][0]) > STILL:
			_anchor[p.id] = [p.global_position, tick, tick]
		var a: Array = _anchor[p.id]
		var flat := Vector2(p.global_position.x - b.goal.x, p.global_position.z - b.goal.z).length()
		if b.holding and flat < b.radius + 2.0:
			a[1] = tick # standing there on purpose
		if Session.things.over(p.global_position, tick):
			a[1] = tick # held by a bell
		var lost: float = (tick - a[1]) / 60.0
		if args.verbose and (int(lost * 10.0) in [35, 60]):
			print("STILL %.0f %s at %s wanting %s, seen %d ago, dest %s, path %d, round %d, cart %s at %s, velocity %s, %s, unstick %d, next %s%s, against %s" % [lost, b.crew_job, p.global_position, b.goal, tick - b._last_seen, b._dest, b._path.size(), b._round_way, Session.cart.at(tick).origin, Session.cart.at(tick).affine_inverse() * p.global_position, p.velocity, ["on the ground" if p.grounded else "in the air", "pulled" if p.pulled() else "", "under" if p.kit.under > 0 else "", "getting well" if tick < b._retreat_until else "", "ducked" if tick < b._duck_until else "", p.kit.status], b._unstick_until - tick, b._path.slice(0, 2), " jump" if b._leaps else "",
					range(p.get_slide_collision_count()).map(func(n: int) -> String: return "%s %.2v" % [p.get_slide_collision(n).get_collider(), p.get_slide_collision(n).get_normal()])])
		_hero(p)[0] += 0.1
		_hero(p)[3] = maxf(_hero(p)[3], lost)
		if lost > stats.still:
			stats.still = lost
			stats.still_where = "%s at (%.1f, %.1f, %.1f) wanting (%.1f, %.1f, %.1f)" % [b.crew_job, p.global_position.x, p.global_position.y, p.global_position.z, b.goal.x, b.goal.y, b.goal.z]
		stats.still_any = maxf(stats.still_any, (tick - a[2]) / 60.0)


func _on_event(e: Dictionary) -> void:
	match e.type:
		"stolen":
			_steals += 1
			stats.steals += 1
		"round_end":
			for id: int in _tunnel_lives.keys():
				_end_life(id, false)
			stats.rounds += 1
			stats.play_seconds.append(snappedf((tick - _play_from) / 60.0, 0.1))
			_play_from = -1
			var first: int = game.rules.first_captor
			if first >= 0:
				stats.captured += 1
				stats.first[first] += 1
				stats.taken[game.rules.routes[first]] += 1
				stats.home[game.rules.routes[first]] += int(e.reason == "delivered" and e.winner == first)
			else:
				stats.nothing += 1
			if _steals > 0:
				stats.stolen += 1
			if e.reason == "delivered":
				stats["kept" if e.winner == first else "thieves"] += 1
			else:
				stats.timed_out += 1
			for c in 2:
				stats.points[c] += e.points[c]
			if args.verbose:
				print("ROUND END ", e, " steals ", _steals, " first ", first)
		"match_end":
			stats.wins[e.winner] += 1
			matches += 1
