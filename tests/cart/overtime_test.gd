extends Node3D
## Ten bots play overtime to its end, headless and faster than real time: the cart is set out on a crew's way,
## they fight over it, and the clock is run out under a holder.   tests/cart/overtime.sh [ring valla hill]

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Check := preload("res://tests/sim/check.gd")
const MAP := preload("res://map/map.tscn")

const TICKS_PER_FRAME := 60
const WARM := 1200 # ticks from the cart being set out to the clock running out, for both crews to be at it
const LONGEST := 60 * 200 # ticks of one overtime: more is for ever
const CASES := [[0, 0.78], [1, 0.78], [0, 0.3], [1, 0.3]] # crew, how far home the cart is set out

var args := {map = "city", seed = "5"}
var game: Game
var c := Check.new()
var tick := 0
var _case := -1
var _set_at := -1 # the tick the cart was set out, -1 waiting for a round
var _began := -1 # the tick overtime began
var _seen := {}
var _up := {} # id -> ticks alive on end: who just came back has not been told anything yet
var _delivered := 0
var _ready_to_run := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var map := MAP.instantiate()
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
	c.group = args.map
	_next()
	_ready_to_run = true


func _next() -> void:
	_case += 1
	_set_at = -1
	_began = -1
	if _case >= CASES.size():
		c.that(_delivered > 0, "the holders brought it home in overtime at least once")
		print("%s: %d passed, %d failed" % [args.map, c.passed, c.failed])
		_ready_to_run = false
		get_tree().quit(1 if c.failed else 0)


func _physics_process(_dt: float) -> void:
	for i in TICKS_PER_FRAME:
		if not _ready_to_run:
			return
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)
		_step()


func _step() -> void:
	var rules := game.rules
	var crew: int = CASES[_case][0]
	if _set_at < 0:
		if rules.phase == RoundRules.Phase.VOTE:
			rules.debug_skip_vote()
		elif rules.phase == RoundRules.Phase.PLAY and rules.holder < 0:
			rules.debug_set_cart(crew, CASES[_case][1])
			_set_at = tick
		return
	if _began < 0:
		# the clock runs out as soon as they have had time to get there and the rules would let it run on
		rules.time_left = maxf(rules.time_left, 30.0)
		if rules.phase != RoundRules.Phase.PLAY:
			c.that(false, "case %d: the round was over before overtime (%s)" % [_case, rules.result])
			_next()
		elif tick - _set_at >= WARM and rules._runs_on():
			rules.time_left = 0.01
			_seen = {holder = rules.holder, from = rules.cart_s, steal = 0.0, ticks = 0, with = 0, contested = 0,
				most = 0, thieving = 0, away = 0, longest = 0}
			_began = tick
		elif tick - _set_at > WARM + 60 * 180:
			c.that(false, "case %d: no holder got to the cart for three minutes" % _case)
			_next()
		return
	if rules.phase == RoundRules.Phase.PLAY:
		_watch(rules)
		if tick - _began > LONGEST:
			c.that(false, "case %d: overtime went on for %d s" % [_case, LONGEST / 60])
			_next()
		return
	_judge(rules)
	_next()


func _watch(rules: RoundRules) -> void:
	if not rules.overtime:
		return
	var here := rules._at_cart(rules.holder)
	var there := rules._at_cart(1 - rules.holder)
	_seen.ticks += 1
	_seen.with += int(here > 0)
	_seen.most = maxi(_seen.most, here)
	_seen.contested += int(here > 0 and there > 0)
	_seen.away = 0 if here > 0 else _seen.away + 1
	_seen.longest = maxi(_seen.longest, _seen.away)
	_seen.steal = maxf(_seen.steal, rules.steal)
	if tick - _began > 60: # once both have had their orders
		for p: Player in Session.players.values():
			_up[p.id] = _up.get(p.id, 0) + 1 if p.alive else 0
			if _up[p.id] > 60 and p.crew != rules.holder and game.bots.brains[p.id].crew_job == "steal":
				_seen.thieving += 1


func _judge(rules: RoundRules) -> void:
	var reason: String = rules.result.get("reason", "")
	var holder: int = _seen.holder
	var seconds: float = _seen.ticks / 60.0
	print("  case %d: crew %d from %.0f%%: %s after %.1f s, cart %.0f m on; a holder at it %.0f%% of that, at most %d; contested %.0f%%; longest off it %.1f s"
		% [_case, holder, CASES[_case][1] * 100.0, reason, seconds, rules.cart_s - _seen.from,
		100.0 * _seen.with / maxi(1, _seen.ticks), _seen.most, 100.0 * _seen.contested / maxi(1, _seen.ticks), _seen.longest / 60.0])
	c.that(_seen.ticks > 0, "case %d: it went into overtime" % _case)
	c.that(reason in ["delivered", "time"], "case %d: it ends delivered or by time: %s" % [_case, reason])
	c.that(rules.holder == holder and _seen.steal == 0.0, "case %d: nothing stolen, no bar (%.2f)" % [_case, _seen.steal])
	c.that(_seen.thieving == 0, "case %d: no bot set to steal (%d ticks)" % [_case, _seen.thieving])
	c.that(_seen.longest <= roundi(Tuning.OVERTIME_GRACE * 60) + 1, "case %d: never longer off it than the grace" % _case)
	if reason == "delivered":
		_delivered += 1
		c.that(rules.scores[holder] >= Tuning.POINTS_DELIVERED, "case %d: delivered scores two" % _case)
