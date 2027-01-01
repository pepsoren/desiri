class_name RoundRules
extends RefCounted
## The whole round, vote to match end, and before a match the choosing of heroes (PICK) and the wait until every
## machine is ready for the map (GATHER), if it is to have them: see pick_first(). No nodes, no timers; the caller steps it.
## players entries: {id, crew, pos (feet), alive, bot (optional, default false),
## aboard (optional, default false): stands on the cart, so they are at it however it tilts,
## under (optional, default false): shut in under a bell, so they count for nobody at the point or the cart}

enum Phase { VOTE, PLAY, RESULT, MATCH_END, PICK, GATHER }
const EPS := 0.00001

var phase: Phase = Phase.VOTE
var time_left := Tuning.VOTE_TIME
var picking := false ## Matches begin with PICK and GATHER.
var gathered := false ## The caller says so during GATHER: every machine is ready.
var round_number := 1
var scores: Array[int] = [0, 0]

var routes: Array[int] = [-1, -1] # secret: use public_state()
var holder := -1
var first_captor := -1
var capture_crew := -1
var capture := 0.0 # 0..1
var steal := 0.0 # 0..1
var path_crew := -1 # whose route the cart is on
var overtime := false # the clock is out and the round runs on, see _runs_on()
var cart_s := 0.0 # metres along that route from the point
var cart_pos := Vector3(0, MapData.point_y(), 0) # floor point under the cart
var cart_body := Vector3.INF # where people see and touch it, a moment behind; INF: at cart_pos
var cart_moving := false
var gained: Array[int] = [0, 0] # this round, already in scores
var result := {} # {winner (-1 none), points: [a, b] of the whole round, reason: delivered, captured (it won the match) or time}
var match_winner := -1
var events: Array[Dictionary] = [] # server side; drain with take_events()

var _votes: Array[Dictionary] = [{}, {}] # per crew: id -> {route, bot}
var _players: Array = []
var _deep := -1 # the crew on whose half the cart is out past the tunnels' line, see _mind_line()
var _over_for := 0.0 # seconds of overtime
var _away := 0.0 # seconds on end that nobody of the holders has been at the cart, in overtime
var _revealed: Array[bool] = [false, false]
var _rng: Array[RandomNumberGenerator] = [] # one per crew so votes never affect each other


func _init(seed_value: int = -1) -> void:
	var base := RandomNumberGenerator.new()
	if seed_value < 0:
		base.randomize()
	else:
		base.seed = seed_value
	for c in 2:
		var r := RandomNumberGenerator.new()
		r.seed = hash([base.randi(), base.randi(), c])
		_rng.append(r)
	_start_vote()


## From now on every match begins with the choosing of heroes, this one too.
func pick_first() -> void:
	picking = true
	_start_match()


## Nobody is out yet: the doors are shut and one crew knows little of the other.
static func is_shut(at: int) -> bool:
	return at == Phase.VOTE or at == Phase.PICK or at == Phase.GATHER


## Heroes are being chosen: before the match, or where that is left out during its first vote.
func choosing() -> bool:
	return phase == Phase.PICK or phase == Phase.VOTE and not picking


func take_events() -> Array[Dictionary]:
	var out := events.duplicate()
	events.clear()
	return out


func cast_vote(id: int, crew: int, route: int, bot := false) -> void:
	if phase != Phase.VOTE or crew < 0 or crew > 1 or route < 0 or route >= MapData.route_count():
		return
	_votes[1 - crew].erase(id)
	_votes[crew][id] = {"route": route, "bot": bot}


## Everyone who has a say has had it: no more than `seconds` to go of a vote or of a match's end.
func hurry(seconds: float) -> void:
	if phase in [Phase.VOTE, Phase.PICK, Phase.MATCH_END]:
		time_left = minf(time_left, seconds)


func has_voted(id: int, crew: int) -> bool:
	return _votes[crew].has(id)


func step(dt: float, players: Array) -> void:
	_players = players
	cart_moving = false
	var t := dt if overtime else minf(dt, time_left) # in overtime the clock stands at nothing and the game goes on
	time_left = maxf(time_left - t, 0.0)
	var expired := time_left <= EPS
	match phase:
		Phase.PICK:
			if expired:
				phase = Phase.GATHER
				time_left = Tuning.GATHER_TIME
				gathered = false
				events.append({"type": "gather_start"})
		Phase.GATHER:
			if expired or gathered and time_left <= Tuning.GATHER_TIME - Tuning.GATHER_LEAST:
				_start_vote()
		Phase.VOTE:
			if expired:
				_start_play()
		Phase.PLAY:
			if holder < 0:
				_step_capture(t)
			else:
				_step_cart(t)
				_mind_line()
			if phase != Phase.PLAY: # a capture won the match
				return
			if holder >= 0 and path_crew == holder and cart_s >= _length(path_crew) - 0.001:
				_end_round(holder, Tuning.POINTS_DELIVERED, "delivered")
			elif overtime:
				if not _stays_on(t):
					_end_round(first_captor, Tuning.POINTS_CAPTURED, "time")
			elif expired:
				if _runs_on():
					_start_overtime()
				else:
					_end_round(first_captor, Tuning.POINTS_CAPTURED, "time")
		Phase.RESULT:
			if expired:
				_after_result()
		Phase.MATCH_END:
			if expired:
				scores = [0, 0]
				match_winner = -1
				round_number = 1
				events.append({"type": "match_start"})
				_start_match()


func respawn_points(crew: int) -> PackedVector3Array:
	if not tunnels_open(crew):
		return MapData.base_spawns(crew)
	return MapData.tunnel_spots(tunnel_half(), respawn_room(crew))


## The tunnel room `crew` comes back in: the one for where the cart is, or of two whichever has fewer enemies
## near its doors. Only while tunnels_open(crew).
func respawn_room(crew: int) -> int:
	var rooms := MapData.rooms_for(routes[path_crew], cart_s)
	if rooms.size() == 1:
		return rooms[0]
	var near: Array[int] = [0, 0]
	var closest: Array[float] = [INF, INF]
	for room in 2:
		for door in MapData.room_doors(tunnel_half(), room):
			for p: Dictionary in _players:
				if p.alive and p.crew != crew:
					var d: float = (p.pos as Vector3).distance_to(door.out)
					closest[room] = minf(closest[room], d)
					near[room] += int(d <= Tuning.TUNNEL_ENEMY_RADIUS)
	# Fewer enemies near; if level, the one whose nearest enemy is farther.
	var south := near[1] < near[0] or (near[1] == near[0] and closest[1] > closest[0])
	return MapData.Room.SOUTH if south else MapData.Room.NORTH


## The door to leave by right now: fewest enemies near it and in sight of it, then nearest the cart.
func best_door(crew: int, room: int) -> int:
	var best := 0
	var score := INF
	var doors := MapData.room_doors(tunnel_half(), room)
	for i in doors.size():
		var out: Vector3 = doors[i].out
		var threat := 0
		for p: Dictionary in _players:
			if not p.alive or p.crew == crew:
				continue
			var d: float = (p.pos as Vector3).distance_to(out)
			threat += int(d <= Tuning.TUNNEL_ENEMY_RADIUS)
			if d <= Tuning.TUNNEL_SIGHT_RADIUS and not MapData.segment_blocked(
					(p.pos as Vector3) + Vector3(0, Tuning.PLAYER_EYE, 0), out + Vector3(0, 1.2, 0)):
				threat += 1
		var s := threat * 1000.0 + MapData.door_way(tunnel_half(), room, i, routes[path_crew], cart_s)
		if s < score:
			score = s
			best = i
	return best


## True when `crew` respawns at tunnels near the cart.
func tunnels_open(crew: int) -> bool:
	var half := tunnel_half()
	return half >= 0 and crew != half


## The crew on whose half the tunnel rooms are open, or -1 while they are shut. It goes by where the cart is,
## never by who holds it: the other crew comes back in them, and a steal changes nothing until the cart is back.
func tunnel_half() -> int:
	return _deep if phase == Phase.PLAY and MapData.has_rooms() else -1


## Everything `crew` is allowed to know. Safe to send to its clients.
func public_state(crew: int) -> Dictionary:
	var enemy := 1 - crew
	var my_votes := {}
	for id: int in _votes[crew]:
		my_votes[id] = _votes[crew][id].route
	var xform := Transform3D(Basis.looking_at(Vector3.LEFT), cart_pos)
	var progress := 0.0
	if path_crew >= 0:
		xform = MapData.cart_pose(_path(path_crew), cart_s)
		progress = cart_s / _length(path_crew)
	return {
		"phase": phase,
		"time_left": time_left,
		"round": round_number,
		"scores": scores.duplicate(),
		"doors_open": not is_shut(phase),
		"my_votes": my_votes,
		"my_route": routes[crew],
		"enemy_route": routes[enemy] if _revealed[enemy] else -1,
		"holder": holder,
		"holder_route": routes[holder] if holder >= 0 else -1,
		"first_captor": first_captor,
		"capture_crew": capture_crew,
		"capture": capture,
		"steal": steal,
		"cart_pos": cart_pos,
		"cart_xform": xform,
		"cart_moving": cart_moving,
		"fought": holder >= 0 and _at_cart(holder) > 0 and _at_cart(1 - holder) > 0,
		"at_cart": 0 if holder < 0 else int(_at_cart(0) > 0) | int(_at_cart(1) > 0) << 1, # one bit a crew
		"path_crew": path_crew,
		"progress": progress,
		"overtime": overtime,
		"grace": clampf(1.0 - _away / _grace(), 0.0, 1.0) if overtime else 0.0, # share left to get back to the cart
		"tunnels_open": tunnels_open(crew),
		"enemy_tunnels_open": tunnels_open(enemy),
		"result": result.duplicate(true),
		"match_winner": match_winner,
	}


# --- test help (server started with --test) ---

func debug_skip_vote() -> void:
	if is_shut(phase):
		_start_play()


## Give `crew` the cart at `fraction` of its own route.
func debug_set_cart(crew: int, fraction: float) -> void:
	debug_skip_vote()
	_take(crew)
	path_crew = crew
	cart_s = clampf(fraction, 0.0, 1.0) * _length(crew)
	cart_pos = MapData.path_point(_path(crew), cart_s)
	_mind_line()


# --- internals ---

func _path(crew: int) -> PackedVector3Array:
	return MapData.route_path(crew, routes[crew])


func _length(crew: int) -> float:
	return MapData.route_length(routes[crew])


func _start_match() -> void:
	if not picking:
		_start_vote()
		return
	_clear_round()
	phase = Phase.PICK
	time_left = Tuning.PICK_TIME
	events.append({"type": "pick_start"})


func _start_vote() -> void:
	_clear_round()
	phase = Phase.VOTE
	time_left = Tuning.VOTE_TIME if round_number == 1 else Tuning.VOTE_TIME_LATER
	events.append({"type": "vote_start"})


func _clear_round() -> void:
	routes = [-1, -1]
	_revealed = [false, false]
	_votes = [{}, {}]
	holder = -1
	first_captor = -1
	gained = [0, 0]
	capture_crew = -1
	capture = 0.0
	steal = 0.0
	path_crew = -1
	_deep = -1
	overtime = false
	cart_s = 0.0
	cart_pos = Vector3(0, MapData.point_y(), 0)
	result = {}


func _start_play() -> void:
	for c in 2:
		routes[c] = _tally(c)
	phase = Phase.PLAY
	time_left = Tuning.PLAY_TIME
	events.append({"type": "play_start"})


func _tally(crew: int) -> int:
	var has_human := false
	for p: Dictionary in _players:
		if p.crew == crew and not p.get("bot", false) \
				and not (_votes[crew].has(p.id) and _votes[crew][p.id].bot):
			has_human = true
	for v: Dictionary in _votes[crew].values():
		if not v.bot:
			has_human = true
	var counts: Array[int] = []
	counts.resize(MapData.route_count())
	for v: Dictionary in _votes[crew].values():
		if not (v.bot and has_human):
			counts[v.route] += 1
	var best: int = counts.max()
	var tied: Array[int] = []
	for r in counts.size():
		if counts[r] == best:
			tied.append(r)
	return tied[_rng[crew].randi_range(0, tied.size() - 1)]


## Whether someone of `crew` who is alive, feet at `pos`, is at a cart standing at `cart`. `under`: they count
## for nobody (a bell, below ground, unseen). `aboard`: they stand on it. The cart's ring asks the same.
static func reaches(crew: int, pos: Vector3, cart: Vector3, under: bool, aboard: bool) -> bool:
	if under or MapData.in_own_room(crew, pos): # no help from safety
		return false
	var d := pos - cart
	return aboard or Vector2(d.x, d.z).length() <= Tuning.CART_REACH and absf(d.y) <= Tuning.CART_REACH_HEIGHT


func _at_cart(crew: int) -> int:
	var n := 0
	var cart := cart_body if cart_body != Vector3.INF else cart_pos
	for p: Dictionary in _players:
		if p.alive and p.crew == crew and reaches(crew, p.pos, cart, p.get("under", false), p.get("aboard", false)):
			n += 1
	return n


func _step_capture(t: float) -> void:
	var on: Array[int] = [0, 0]
	for p: Dictionary in _players:
		var pos: Vector3 = p.pos
		if p.alive and not p.get("under", false) and MapData.on_point(pos):
			on[p.crew] += 1
	if on[0] > 0 and on[1] > 0:
		return
	if on[0] == 0 and on[1] == 0:
		capture = maxf(capture - t / Tuning.CAPTURE_DRAIN_TIME, 0.0)
		if capture <= 0.0:
			capture_crew = -1
		return
	var crew := 0 if on[0] > 0 else 1
	var rate := Tuning.CAPTURE_SPEEDS[mini(on[crew], Tuning.CAPTURE_SPEEDS.size()) - 1] / Tuning.CAPTURE_TIME
	if capture_crew >= 0 and capture_crew != crew and capture > 0.0:
		capture = maxf(capture - rate * t, 0.0) # take down the other crew's bar first
		return
	capture_crew = crew
	capture += rate * t
	if capture >= 1.0 - EPS:
		_take(crew)
		first_captor = crew
		_bring_to(crew, Tuning.POINTS_CAPTURED)
		events.append({"type": "captured", "crew": crew})
		if scores[crew] >= Tuning.SCORE_TO_WIN: # nothing left to play for
			_end_round(crew, gained[crew], "captured")
			time_left = Tuning.CAPTURE_WIN_TIME


func _take(crew: int) -> void:
	holder = crew
	_revealed[crew] = true
	if first_captor < 0:
		first_captor = crew
	capture = 0.0
	capture_crew = -1
	steal = 0.0
	if path_crew < 0 or cart_s <= 0.0:
		path_crew = crew
		cart_s = 0.0


func _step_cart(t: float) -> void:
	var friends := _at_cart(holder)
	var enemies := _at_cart(1 - holder)
	if enemies > 0 and friends == 0:
		if overtime: # nothing is stolen any more
			return
		steal += t / Tuning.STEAL_TIME
		if steal >= 1.0 - EPS:
			_take(1 - holder)
			events.append({"type": "stolen", "crew": holder})
		return
	steal = maxf(steal - t / Tuning.STEAL_DRAIN_TIME, 0.0)
	if friends == 0 or enemies > 0:
		return
	var speed := _length(path_crew) / Tuning.HAUL_TIME
	cart_moving = true
	if path_crew == holder:
		cart_s = minf(cart_s + speed * t, _length(path_crew))
	else: # a stolen cart goes back to the point first
		cart_s -= speed * t
		if cart_s <= 0.0:
			path_crew = holder
			cart_s = 0.0
	cart_pos = MapData.path_point(_path(path_crew), cart_s)


## When the clock runs out: the holders have the cart on their own route, out of the middle, and one of them
## is at it, whoever else is.
func _runs_on() -> bool:
	return holder >= 0 and path_crew == holder and cart_s > 0.0 and _at_cart(holder) > 0


func _start_overtime() -> void:
	overtime = true
	_over_for = 0.0
	_away = 0.0
	steal = 0.0
	events.append({"type": "overtime", "crew": holder})


## Whether overtime goes on: somebody of the holders has been at the cart within the grace.
func _stays_on(t: float) -> bool:
	_over_for += t
	_away = 0.0 if _at_cart(holder) > 0 else _away + t
	return _away < _grace() - EPS


func _grace() -> float:
	var on := clampf(_over_for / Tuning.OVERTIME_SHRINK_TIME, 0.0, 1.0)
	return lerpf(Tuning.OVERTIME_GRACE, Tuning.OVERTIME_GRACE_LEAST, on)


## Past the line, and then until it is well back inside: a cart fought over right on the line must not open
## and shut the tunnels over and over.
func _mind_line() -> void:
	var out := 0.0 if path_crew < 0 else -cart_pos.x if path_crew == 0 else cart_pos.x
	if out > Tuning.TUNNEL_LINE_X:
		_deep = path_crew
	elif out < Tuning.TUNNEL_SHUT_X or _deep != path_crew:
		_deep = -1


## `crew` has `points` from this round, whatever of it they had before.
func _bring_to(crew: int, points: int) -> void:
	scores[crew] += maxi(points - gained[crew], 0)
	gained[crew] = maxi(points, gained[crew])


func _end_round(winner: int, points: int, reason: String) -> void:
	if winner >= 0:
		_bring_to(winner, points)
	result = {"winner": winner, "points": gained.duplicate(), "reason": reason}
	phase = Phase.RESULT
	time_left = Tuning.RESULT_TIME
	overtime = false
	cart_moving = false
	if reason != "captured":
		events.append({"type": "delivered" if reason == "delivered" else "time_up", "crew": winner})
	events.append({"type": "round_end", "winner": winner, "points": gained.duplicate(), "reason": reason})


func _after_result() -> void:
	for c in 2:
		if scores[c] >= Tuning.SCORE_TO_WIN:
			match_winner = c
			phase = Phase.MATCH_END
			time_left = Tuning.MATCH_END_TIME
			events.append({"type": "match_end", "winner": c})
			return
	round_number += 1
	_start_vote()
