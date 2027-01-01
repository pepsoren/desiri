extends Node
## One process of a live test over real sockets: the dedicated server or one person's client.
## Started by live.py, which reads the RESULT line each prints.

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")
const Player := preload("res://player/player.gd")

var args := {role = "server", port = "8830", plan = "net", life = "40"}
var main: Node3D
var result := {}
var brain: Brain

# server
var play_tick := -1
var done := {}
var samples := [] # [tick, phase, scores, holder, cart x, y, z]
var counts := [] # [seconds, players, bots, people, crew0, crew1]
var age := 0.0

# client
var drawn := [] # [view tick, cart x, y, z]
var moved := 0.0
var _last_at := Vector3.INF
var _next := 0.0

# the pick: when each person does what (seconds of their own life), for live.py's `picks`
const PICK_PLAN := {
	Ana = [[7.0, "taken", 2, true], [8.0, "high", 99, true], [8.5, "low", -3, true], [15.0, "freed", 2, true], [17.0, "locked", 0, true], [64.0, "playing", 1, true]],
	Bo = [[6.0, "look", 3, false]],
	Cy = [[5.0, "first", 2, true]],
	Di = [[8.0, "other_crew", 2, true]],
	Ed = [[0.0, "taken", 2, true], [0.0, "keep", -1, true], [0.0, "again", 0, true]],
}
var _picked := 0
var _asked := [] # [step name, seconds, hero before, locked before]
var _late_at := -1.0

# the whole loop (live.py's `flow`): what each person takes, and the way home they ask for
const FLOW_PLAN := {Ana = [2, 1], Bo = [4, 2], Cy = [1, 0], Di = [3, 0]}
var _done_at := {} # step -> when this client did it
var _vote_at := {} # id -> where this client first saw them behind the shut doors
var _server_left := 99.0


func _ready() -> void:
	process_priority = 100 # looks at what the view has just drawn
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "server": "1", "port": args.port, "test": "1"} if args.role == "server" else {"scripted": "1", "name": args.role}
	if args.has("host"):
		main.options.map = "city"
	if args.plan in ["net", "perf"]:
		main.options["no-pick"] = "1" # these are about the match; champ_test.gd and `picks` are about what comes before it
	# where the real game has it, so messages find the same node on a real server
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	if args.role == "server":
		main.game.seed_value = 5
		main.game.test.apart = true # these look at what one crew may know of the other
		main.game.happened.connect(func(e: Dictionary) -> void: result.get_or_add("events", []).append(e.type))
	else:
		Engine.max_fps = 90
		Session.local_brain = _think
		main.game.keep_record = true
		main.game.happened.connect(func(e: Dictionary) -> void:
			if e.type == "match_start":
				result.matches = result.get("matches", 0) + 1)
		if args.plan == "flow":
			main.ui._countdown.ticked.connect(func(kind: String, n: int) -> void:
				result.get_or_add("ticks", []).append([kind, n, main.game.state.round, Time.get_unix_time_from_system()]))
			main.ui._countdown.released.connect(func(kind: String) -> void:
				result.get_or_add("ticks", []).append([kind, 0, main.game.state.round, Time.get_unix_time_from_system()]))
			Session.left.connect(func(why: String) -> void: result.gone = why)
		await get_tree().create_timer(float(args.get("wait", "1.5"))).timeout
		if args.has("host"):
			main.ui.play(int(args.port))
		else:
			main.ui.join("127.0.0.1", int(args.port))


func _think(p: Player, c: RefCounted) -> void:
	if not brain:
		brain = Brain.new()
		brain.nav = Nav.new(p.get_world_3d().direct_space_state)
		brain.others = func() -> Array: return Session.players.values()
	var state: Dictionary = main.game.state
	if state.is_empty():
		return
	brain.goal = Session.cart.outside(state.cart_pos + Vector3(2.5 if p.crew == 0 else -2.5, 0, 2.5), 0.5, Session.local._tick)
	brain.think(p, c)


func _process(dt: float) -> void:
	age += dt
	if not main or not main.game:
		return
	if args.role == "server":
		_serve()
		return
	var p: Player = Session.local
	var state: Dictionary = main.game.state
	if not p or state.is_empty():
		return
	result.crew = p.crew
	result.id = p.id
	if args.plan == "flow":
		_flow_plan(p, state)
		return
	if args.plan == "picks":
		_pick_plan(p)
	elif state.phase == RoundRules.Phase.VOTE and state.my_route < 0 and not state.my_votes.has(p.id):
		main.ui.choose(0 if p.crew == 0 else 2)
	# above the origin is where a body waits, and may be lifted, before the server has said where it is
	if not result.has("at") and p.global_position.length() < 20.0 and Vector2(p.global_position.x, p.global_position.z) != Vector2.ZERO:
		result.at = [p.global_position.x, p.global_position.y, p.global_position.z]
	if _last_at != Vector3.INF and p.global_position.distance_to(_last_at) < 3.0:
		moved += p.global_position.distance_to(_last_at)
	_last_at = p.global_position
	if age >= _next and Session.client.view_tick > 0 and state.phase == RoundRules.Phase.PLAY:
		_next = age + 0.2
		var at: Vector3 = main.view.cart.position
		drawn.append([p._tick - 1.0 + p.drawn_frac, at.x, at.y, at.z])


## Asks by the plan and notes, a second later, what the server let this person have.
func _pick_plan(p: Player) -> void:
	var picks: Node = main.game.picks
	var todo: Array = PICK_PLAN.get(args.role, [])
	for i in _asked.size():
		if age >= _asked[i][1] + 0.9 and not result.get("picks", {}).has(_asked[i][0]):
			result.get_or_add("picks", {})[_asked[i][0]] = [picks.hero_of(p.id), picks.locked(p.id)]
	if _picked >= todo.size():
		return
	var step: Array = todo[_picked]
	var due: bool = age >= step[0]
	if args.role == "Ed": # joins during play: acts from the moment a hero is dealt
		if _late_at < 0 and picks.hero_of(p.id) >= 0:
			_late_at = age
			result.dealt = [picks.hero_of(p.id), picks.locked(p.id), picks.late_left()]
		due = _late_at >= 0 and age >= _late_at + 1.0 + _picked * 1.3
	if due:
		if args.role == "Ed" and _picked == 0:
			result.left_to_pick = picks.late_left() # by now the server knows this machine is in
		_picked += 1
		var hero: int = step[2] if step[2] != -1 else picks.hero_of(p.id)
		_asked.append([step[1], age, picks.hero_of(p.id), picks.locked(p.id)])
		picks.ask(hero, step[3])


func _serve() -> void:
	var game: Node = main.game
	var rules: RoundRules = game.rules
	if not rules:
		return
	if samples.is_empty() or samples[-1][0] != game.now:
		var cart: Vector3 = rules.public_state(0).cart_xform.origin
		var solid: Vector3 = Session.cart.at(game.now).origin
		samples.append([game.now, rules.phase, rules.scores.duplicate(), rules.holder, cart.x, cart.y, cart.z, solid.x, solid.y, solid.z])
	if age >= _next:
		_next = age + 0.25
		var people := 0
		var crews := [0, 0]
		for p: Player in Session.players.values():
			people += int(p.id > 0)
			crews[p.crew] += 1
		counts.append([age, Session.players.size(), game.bots.brains.size(), people, crews[0], crews[1]])
	match args.plan:
		"net": _net_plan(game, rules)
		"perf": _perf_plan(rules)
		"flow": _flow_server(rules)
		"picks": # the choosing takes its real time, the vote after it does not matter here
			if rules.phase == RoundRules.Phase.VOTE:
				rules.time_left = minf(rules.time_left, 2.0)


func _once(key: String) -> bool:
	if done.has(key):
		return false
	done[key] = true
	return true


## Chooses like a person would, and writes down what its screens and the other players' bodies show.
func _flow_plan(p: Player, state: Dictionary) -> void:
	var ui: CanvasLayer = main.ui
	var want: Array = FLOW_PLAN.get(args.role, [0, 1])
	if args.has("leave") and age > float(args.leave) and not _done_at.has("leave"):
		_done_at.leave = age
		main.game.flow.leave()
		return
	var step := "hero" if ui._vote.visible else "route" if ui._routes.visible else "finish" if ui._finish.visible else "corner" if ui._corner.visible else "game"
	var seen := [state.round, state.phase, step]
	var steps: Array = result.get_or_add("steps", [])
	if steps.is_empty() or steps[-1] != seen:
		steps.append(seen)
	if age > 4.0 and step == "hero" and not _done_at.has("hero"):
		_done_at.hero = age
		ui.lock_hero(want[0])
	if state.phase == RoundRules.Phase.VOTE:
		if age > 5.5 and step == "route" and not _done_at.has("route%d" % state.round):
			_done_at["route%d" % state.round] = age
			ui.choose(want[1])
	if state.phase == RoundRules.Phase.VOTE and state.round == 1:
		for q: Player in Session.players.values():
			var mine: Dictionary = result.get_or_add("bodies", {}).get_or_add(str(q.id), {crew = q.crew, keys = [], far = 0.0})
			if q.hero.key == "gun" and mine.get("now", "gun") != "gun":
				mine.back = mine.get("back", 0) + 1 # nobody is ever undressed again
			mine.now = q.hero.key
			if not q.hero.key in mine.keys:
				mine.keys.append(q.hero.key)
				mine.get_or_add("when", []).append([snappedf(age, 0.01), snappedf(state.time_left, 0.01)])
			if q != p and age > 7.0: # by now everybody is in and settled
				if not _vote_at.has(q.id):
					_vote_at[q.id] = q.global_position
				mine.far = maxf(mine.far, q.global_position.distance_to(_vote_at[q.id]))
	elif state.phase == RoundRules.Phase.PLAY and not result.has("revealed"):
		if not _done_at.has("play"):
			_done_at.play = age
		elif age > _done_at.play + 1.0:
			result.revealed = {}
			for q: Player in Session.players.values():
				result.revealed[str(q.id)] = q.hero.key
	result.mine = p.hero.key


func _flow_server(rules: RoundRules) -> void:
	# when each second really ends here, to set the clients' ticks against
	var kind: String = ["doors", "round", "next", "next", "hero", "load"][rules.phase]
	var n := ceili(rules.time_left)
	if n < ceili(_server_left) or rules.phase != done.get("phase", -1):
		result.get_or_add("seconds", []).append([kind, n, rules.round_number, Time.get_unix_time_from_system()])
	done.phase = rules.phase
	_server_left = rules.time_left
	if rules.phase == RoundRules.Phase.VOTE:
		# the bots walk about behind their doors: the other crew must not see it
		result.voted_at = age
	elif rules.phase == RoundRules.Phase.PLAY:
		if play_tick < 0:
			play_tick = main.game.now
			result.play_at = age
		var t: float = (main.game.now - play_tick) / 60.0
		if t > 1.0 and _once("down"):
			for p: Player in Session.players.values():
				if p.id > 1:
					Session.server.damage(p, 10000, 0)
		if t > 11.0 and _once("end"):
			rules._end_round(0, 2, "delivered")


## Puts the cart in a crew's hands with its people beside it.
func _hand(rules: RoundRules, crew: int, fraction: float) -> void:
	rules.debug_set_cart(crew, fraction)
	var i := 0
	for p: Player in Session.players.values():
		if p.crew == crew and p.id < 0 and i < 2:
			i += 1
			p.place(rules.cart_pos + Vector3(0, 0.05, 2.5 if i == 1 else -2.5), p.yaw)


func _net_plan(game: Node, rules: RoundRules) -> void:
	var tick: int = game.now
	if rules.phase == RoundRules.Phase.VOTE and play_tick < 0:
		var votes := 0
		for crew in 2:
			for id: int in rules.public_state(crew).my_votes:
				votes += int(id > 1)
		if votes == 2 and rules.time_left > 1.0:
			rules.time_left = 1.0
	elif rules.phase == RoundRules.Phase.PLAY:
		if play_tick < 0:
			play_tick = tick
			result.routes = rules.routes.duplicate()
		var t := (tick - play_tick) / 60.0
		if t > 3 and _once("hold0"):
			_hand(rules, 0, 0.2)
			result.hold0 = tick
		if t > 10 and _once("hold1"):
			_hand(rules, 1, 0.3)
			result.hold1 = tick
		if t > 17 and _once("end"):
			rules._end_round(1, 2, "delivered")


func _perf_plan(rules: RoundRules) -> void:
	if rules.phase == RoundRules.Phase.VOTE and rules.time_left > 1.0 and Session.players.values().filter(func(p: Player) -> bool: return p.id > 1).size() == 2:
		rules.time_left = 1.0
	if rules.phase == RoundRules.Phase.PLAY:
		if play_tick < 0:
			play_tick = Engine.get_physics_frames()
			Session.server.measure = true


## A received message as [kind, body] with every key kept, positions rounded for reading.
func _plain(message: Array) -> Array:
	var body: Dictionary = message[1].duplicate(true)
	if body.has("cart_pos"):
		var at: Vector3 = body.cart_pos
		body.cart_pos = [at.x, at.y, at.z]
		var drawn_at: Vector3 = (body.cart_xform as Transform3D).origin
		body.cart_xform = [drawn_at.x, drawn_at.y, drawn_at.z]
	return [message[0], body]


func _finish() -> void:
	if args.role == "server":
		result.samples = samples
		result.counts = counts
		# interface pictures and fonts a dedicated server has in memory: should be none
		result.art = []
		for folder in ["art", "fonts", "icons"]:
			for f in DirAccess.get_files_at("res://ui/" + folder):
				if f.ends_with(".import") and ResourceLoader.has_cached("res://ui/%s/%s" % [folder, f.trim_suffix(".import")]):
					result.art.append(f.trim_suffix(".import"))
		if Session.server and Session.server.measure:
			var cost := Array(Session.server.usec)
			cost.sort()
			result.tick = {n = cost.size(), mean = cost.reduce(func(a: int, b: int) -> int: return a + b) / 1000.0 / cost.size(),
					p50 = cost[cost.size() / 2] / 1000.0, p99 = cost[cost.size() * 99 / 100] / 1000.0, max = cost[-1] / 1000.0}
	else:
		result.drawn = drawn
		result.moved = moved
		result.record = main.game.record.map(_plain)
		result.left = main.ui._message.text
		result.heroes = Session.players.values().map(func(p: Player) -> Dictionary: return {id = p.id, crew = p.crew, hero = p.hero.key, health = p.health})
	print("RESULT ", JSON.stringify(result))
	Session.leave()
	get_tree().quit()
