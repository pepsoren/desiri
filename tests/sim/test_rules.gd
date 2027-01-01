extends RefCounted

const DT := 0.05
var c: RefCounted


func run(check: RefCounted, _tree: SceneTree) -> void:
	c = check
	for test in [_capture_speeds, _contest_and_drain, _scoring, _escort_and_stop, _steal,
			_retrace_and_second_steal, _tunnels, _votes, _haul_time, _match, _before_it]:
		c.group = (test as Callable).get_method().trim_prefix("_")
		(test as Callable).call()


func P(id: int, crew: int, pos: Vector3, alive := true, bot := false) -> Dictionary:
	return {"id": id, "crew": crew, "pos": pos, "alive": alive, "bot": bot}


func _new(route0 := 1, route1 := 1, seed_value := 7) -> RoundRules:
	var r := RoundRules.new(seed_value)
	r.cast_vote(1, 0, route0)
	r.cast_vote(2, 1, route1)
	r.step(Tuning.VOTE_TIME, [])
	return r


func _on_point(crew: int, count := 1) -> Array:
	var out := []
	for i in count:
		out.append(P(crew * 10 + i, crew, Vector3(i - 2, MapData.POINT_H, 0)))
	return out


func _run_for(r: RoundRules, seconds: float, players: Callable, dt := DT) -> void:
	for i in roundi(seconds / dt):
		r.step(dt, players.call())


func _escort(r: RoundRules, crew: int) -> Array:
	return [P(crew * 10, crew, r.cart_pos)]


## Seconds until cond is true, or -1.
func _time_until(r: RoundRules, players: Callable, cond: Callable, limit := Tuning.PLAY_TIME + 20.0, dt := DT) -> float:
	for i in int(limit / dt):
		r.step(dt, players.call())
		if cond.call():
			return (i + 1) * dt
	return -1.0


func _captured(crew: int, route0 := 1, route1 := 1) -> RoundRules:
	var r := _new(route0, route1)
	_time_until(r, _on_point.bind(crew), func() -> bool: return r.holder == crew)
	return r


func _capture_speeds() -> void:
	for crew in 2:
		for n: int in [1, 2, 3, 5]:
			var speed: float = Tuning.CAPTURE_SPEEDS[mini(n, 3) - 1]
			var r := _new()
			var t := _time_until(r, _on_point.bind(crew, n), func() -> bool: return r.holder == crew, 120.0, 1.0 / 60)
			c.near(t, Tuning.CAPTURE_TIME / speed, 0.04, "crew %d capture with %d" % [crew, n])
			c.that(r.first_captor == crew, "first captor")


func _contest_and_drain() -> void:
	var whole := Tuning.CAPTURE_TIME # one player, empty to full
	var drain := Tuning.CAPTURE_DRAIN_TIME
	var r := _new()
	_run_for(r, whole * 0.4, _on_point.bind(0))
	c.near(r.capture, 0.4, 0.01, "part of a capture")
	_run_for(r, 5.0, func() -> Array: return _on_point(0, 3) + _on_point(1))
	c.near(r.capture, 0.4, 0.01, "frozen when both are there")
	_run_for(r, drain * 0.2, func() -> Array: return [])
	c.near(r.capture, 0.2, 0.01, "drains when empty")
	_run_for(r, whole * 0.1, _on_point.bind(1))
	c.near(r.capture, 0.1, 0.01, "other crew takes the bar down")
	c.that(r.capture_crew == 0, "bar still crew 0's")
	_run_for(r, whole * 0.3, _on_point.bind(1))
	c.that(r.capture_crew == 1 and r.capture > 0.1, "then builds its own")
	_run_for(r, drain, func() -> Array: return [])
	c.that(r.capture == 0.0 and r.capture_crew == -1, "drains to nothing")
	_run_for(r, whole * 1.2, func() -> Array: return [P(1, 0, Vector3(0, 0.4, 0), false)])
	c.that(r.holder == -1 and r.capture == 0.0, "dead players do not capture")


func _deliver(r: RoundRules, crew: int) -> void:
	_time_until(r, _escort.bind(r, crew), func() -> bool: return r.phase == RoundRules.Phase.RESULT)


func _steal_by(r: RoundRules, crew: int) -> void:
	_time_until(r, _escort.bind(r, crew), func() -> bool: return r.holder == crew, 10.0)


func _idle(r: RoundRules) -> void:
	_time_until(r, func() -> Array: return [], func() -> bool: return r.phase == RoundRules.Phase.RESULT)


func _scoring() -> void:
	for a in 2:
		var b := 1 - a
		var r := _captured(a)
		_deliver(r, a)
		c.that(r.scores[a] == 2 and r.scores[b] == 0, "captor %d delivers: 2 (%s)" % [a, r.scores])
		c.that(r.result.winner == a and r.result.reason == "delivered", "result of delivery")
		r = _captured(a)
		_steal_by(r, b)
		_deliver(r, b)
		c.that(r.scores[b] == 2 and r.scores[a] == 1 and r.result.points[b] == 2, "thieves deliver: 2, the captor keeps 1 (%s)" % [r.scores])
		r = _captured(a)
		c.that(r.scores[a] == 1 and r.scores[b] == 0 and r.phase == RoundRules.Phase.PLAY, "a capture counts at once (%s)" % [r.scores])
		_idle(r)
		c.that(r.scores[a] == 1 and r.scores[b] == 0, "time after capture: 1 (%s)" % [r.scores])
		c.that(r.result.reason == "time", "reason time")
		r = _captured(a)
		_steal_by(r, b)
		_idle(r)
		c.that(r.scores[a] == 1 and r.scores[b] == 0, "stolen then time: captor gets 1 (%s)" % [r.scores])
	for a in 2: # 4 to 4: the capture is the match
		var r := _new()
		r.scores = [4, 4]
		_time_until(r, _on_point.bind(a), func() -> bool: return r.phase != RoundRules.Phase.PLAY)
		c.that(r.phase == RoundRules.Phase.RESULT and r.scores[a] == 5 and r.scores[1 - a] == 4 and r.result.reason == "captured", "a capture at 4 all wins (%s)" % [r.scores])
		var wait := _time_until(r, _on_point.bind(1 - a), func() -> bool: return r.phase == RoundRules.Phase.MATCH_END)
		c.near(wait, Tuning.CAPTURE_WIN_TIME, 0.1, "and the match ends at once")
		c.that(r.match_winner == a and r.scores[a] == 5, "for whoever took it")
	var none := _new()
	var t := _time_until(none, func() -> Array: return [], func() -> bool: return none.phase == RoundRules.Phase.RESULT)
	c.near(t, Tuning.PLAY_TIME, 0.1, "round length")
	c.that(none.scores == [0, 0] and none.result.winner == -1, "nobody captured: nothing")
	t = _time_until(none, func() -> Array: return [], func() -> bool: return none.phase == RoundRules.Phase.VOTE)
	c.near(t, Tuning.RESULT_TIME, 0.1, "result shown 6 s")
	c.that(none.holder == -1 and none.first_captor == -1 and none.cart_pos == Vector3(0, 0.4, 0)
		and none.round_number == 2, "fresh round")


func _escort_and_stop() -> void:
	var r := _captured(0)
	_run_for(r, 3.0, func() -> Array: return [])
	c.near(r.cart_s, 0.0, 0.001, "no escort, no movement")
	_run_for(r, 3.0, _escort.bind(r, 0))
	c.near(r.cart_s, 3.0 * 72 / Tuning.HAUL_TIME, 0.05, "moves with a holder")
	var s := r.cart_s
	_run_for(r, 3.0, func() -> Array: return _escort(r, 0) + _escort(r, 1))
	c.near(r.cart_s, s, 0.001, "stops for an enemy")
	c.that(not r.cart_moving and r.steal == 0.0, "no steal while a holder is there")
	_run_for(r, 2.0, func() -> Array: return [P(1, 0, r.cart_pos + Vector3(5.2, 0, 0))])
	c.near(r.cart_s, s, 0.001, "5.2 m is too far")
	_run_for(r, 1.0, func() -> Array: return [P(1, 0, r.cart_pos + Vector3(4.8, 0, 0))])
	c.that(r.cart_s > s, "4.8 m is close enough")
	s = r.cart_s
	_run_for(r, 1.0, func() -> Array: return [P(1, 0, r.cart_pos + Vector3(0, 3.0, 0))])
	c.near(r.cart_s, s, 0.001, "a floor above does not count")


func _steal() -> void:
	var r := _captured(0)
	_run_for(r, 5.0, _escort.bind(r, 0))
	var t := _time_until(r, _escort.bind(r, 1), func() -> bool: return r.holder == 1, 10.0, 1.0 / 60)
	c.near(t, Tuning.STEAL_TIME, 0.04, "steal takes its time")
	c.that(r.first_captor == 0, "captor unchanged")
	r = _captured(0)
	_run_for(r, Tuning.STEAL_TIME * 0.5, _escort.bind(r, 1))
	c.near(r.steal, 0.5, 0.01, "half stolen")
	c.near(r.public_state(0).steal, r.public_state(1).steal, 0.0001, "both see the bar")
	_run_for(r, Tuning.STEAL_DRAIN_TIME * 0.25, func() -> Array: return [])
	c.near(r.steal, 0.25, 0.01, "drains when thieves leave")
	_run_for(r, Tuning.STEAL_DRAIN_TIME * 0.1, func() -> Array: return _escort(r, 0) + _escort(r, 1))
	c.near(r.steal, 0.15, 0.01, "drains when a holder returns")
	c.that(r.holder == 0, "not stolen")


func _retrace_and_second_steal() -> void:
	for a in 2:
		var b := 1 - a
		var r := _captured(a, 0 if a == 0 else 2, 2 if a == 0 else 0)
		_run_for(r, 20.0, _escort.bind(r, a))
		var out_s := r.cart_s
		_steal_by(r, b)
		c.that(r.path_crew == a, "still on the old path")
		var path := MapData.route_path(a, 0)
		var on_path := true
		var seen_s := r.cart_s
		var shrinking := true
		while r.path_crew == a and r.phase == RoundRules.Phase.PLAY:
			r.step(DT, _escort(r, b))
			if r.path_crew == a:
				shrinking = shrinking and r.cart_s < seen_s
				seen_s = r.cart_s
				on_path = on_path and r.cart_pos.distance_to(MapData.path_point(path, r.cart_s)) < 0.01
		c.that(on_path and shrinking, "retraces the old path")
		c.that(r.path_crew == b and r.cart_s < 0.2 and r.cart_pos.distance_to(Vector3(0, 0.4, 0)) < 0.2,
			"switches at the point")
		c.near(out_s, 20.0 * MapData.path_length(path) / Tuning.HAUL_TIME, 0.1, "had gone out")
		_run_for(r, 10.0, _escort.bind(r, b))
		var theirs := MapData.route_path(b, 2)
		c.that(r.cart_pos.distance_to(MapData.path_point(theirs, r.cart_s)) < 0.01 and r.cart_s > 5,
			"takes the thieves' route")
		# second steal: the first crew takes it back
		var s := r.cart_s
		_steal_by(r, a)
		c.that(r.holder == a and r.path_crew == b, "stolen again")
		_run_for(r, 1.0, _escort.bind(r, a))
		c.that(r.cart_s < s, "goes back again")
		_steal_by(r, b)
		s = r.cart_s
		_run_for(r, 1.0, _escort.bind(r, b))
		c.that(r.cart_s > s and r.path_crew == b, "third owner change carries on forward")
		_deliver(r, b)
		c.that(r.scores[b] == 2 and r.scores[a] == 1, "delivered by the other crew")


func _place(r: RoundRules, crew: int, x_out: float) -> void:
	# cart at |x| = x_out on the arcade route
	r.debug_set_cart(crew, 0.0)
	var length := MapData.path_length(MapData.route_path(crew, 1))
	r.debug_set_cart(crew, (length - 72.0 + x_out) / length)


func _in_rooms_of(spots: PackedVector3Array, home: int) -> bool:
	return spots == MapData.tunnel_spots(home, 0) or spots == MapData.tunnel_spots(home, 1)


func _tunnels() -> void:
	for a in 2:
		var b := 1 - a
		var side := -1.0 if a == 0 else 1.0
		var r := _new()
		_place(r, a, 30.9)
		c.near(r.cart_pos.x, side * 30.9, 0.01, "cart placed")
		c.that(not r.tunnels_open(b) and r.respawn_points(b) == MapData.base_spawns(b), "closed at 30.9")
		_place(r, a, 31.1)
		c.that(r.tunnels_open(b), "open at 31.1")
		c.that(not r.tunnels_open(a) and r.respawn_points(a) == MapData.base_spawns(a), "holder at base")
		var north := MapData.tunnel_spots(a, MapData.Room.NORTH)
		var south := MapData.tunnel_spots(a, MapData.Room.SOUTH)
		c.that(r.respawn_points(b) == north, "arcade, nobody about: a room on the holder's half")
		var north_door: Vector3 = MapData.room_doors(a, 0)[1].out
		var south_door: Vector3 = MapData.room_doors(a, 1)[0].out
		r.step(0.01, [P(1, a, north_door)])
		c.that(r.respawn_points(b) == south, "picks the quieter room")
		r.step(0.01, [P(1, a, south_door)])
		c.that(r.respawn_points(b) == north, "and the other way")
		# the door to leave by
		r.step(0.01, [])
		var doors := MapData.room_doors(a, 0)
		var nearest := 0
		for i in 3:
			if (doors[i].out as Vector3).distance_to(r.cart_pos) < (doors[nearest].out as Vector3).distance_to(r.cart_pos):
				nearest = i
		c.that(r.best_door(b, 0) == nearest, "nobody about: the door nearest the cart")
		r.step(0.01, [P(1, a, doors[nearest].out)])
		c.that(r.best_door(b, 0) != nearest, "not the door with an enemy at it")
		r.step(0.01, [P(1, b, doors[nearest].out)])
		c.that(r.best_door(b, 0) == nearest, "a friend there is no threat")
		# a steal changes nothing while the cart is still out past the line: it goes by the half, not by who holds it
		_steal_by(r, b)
		c.that(r.holder == b and r.path_crew == a, "stolen")
		c.that(r.tunnels_open(b) and not r.tunnels_open(a), "the thieves keep the tunnels")
		c.that(_in_rooms_of(r.respawn_points(b), a), "and come back on the half the cart is on")
		c.that(r.respawn_points(a) == MapData.base_spawns(a), "those they took it from at base")
		# on the way back they shut once it is inside the line, and stay shut at the point
		_time_until(r, _escort.bind(r, b), func() -> bool: return absf(r.cart_pos.x) < 30.0)
		c.that(r.tunnels_open(b), "still open a metre inside the line")
		_time_until(r, _escort.bind(r, b), func() -> bool: return absf(r.cart_pos.x) < 29.0)
		c.that(not r.tunnels_open(a) and not r.tunnels_open(b), "shut inside 29")
		c.that(r.respawn_points(b) == MapData.base_spawns(b), "at base once it has been pushed back")
		# and then for the other crew on the thieves' own half
		_time_until(r, _escort.bind(r, b), func() -> bool: return r.path_crew == b and absf(r.cart_pos.x) > 30.0)
		c.that(absf(r.cart_pos.x) < 31.0 and not r.tunnels_open(a), "still closed at 30 m out")
		_time_until(r, _escort.bind(r, b), func() -> bool: return absf(r.cart_pos.x) > 31.0)
		c.that(r.tunnels_open(a) and not r.tunnels_open(b), "captor gets tunnels")
		c.that(_in_rooms_of(r.respawn_points(a), b), "on the thieves' half")
		# stolen back out there: the same crew keeps them
		_steal_by(r, a)
		c.that(r.holder == a and r.tunnels_open(a) and not r.tunnels_open(b), "stolen back: still the same crew's")
	# the cart fought over right on the line does not open and shut them over and over
	var line := _new()
	_place(line, 0, 31.1)
	c.that(line.tunnels_open(1), "open")
	for out: Array in [[30.0, true], [29.1, true], [28.9, false], [30.9, false], [31.1, true], [30.9, true]]:
		var length := MapData.path_length(MapData.route_path(0, 1))
		line.debug_set_cart(0, (length - 72.0 + out[0]) / length)
		c.that(line.tunnels_open(1) == out[1], "at %.1f m: %s" % [out[0], "open" if out[1] else "shut"])
	# the canal cart uses the north room, the rooftops cart the south one, whoever is about
	for route: int in [MapData.Route.CANAL, MapData.Route.ROOFTOPS]:
		var room := MapData.Room.NORTH if route == MapData.Route.CANAL else MapData.Room.SOUTH
		for a in 2:
			var r := _new(route, route)
			r.debug_set_cart(a, 0.9)
			var door: Vector3 = MapData.room_doors(a, room)[0].out
			r.step(0.01, [P(1, a, door)])
			c.that(r.tunnels_open(1 - a) and r.respawn_points(1 - a) == MapData.tunnel_spots(a, room), "route %d: room %d" % [route, room])
	# nobody helps the cart from inside their own room
	var r := _captured(0)
	var inside := MapData.tunnel_spots(0, 0)[0]
	c.that(MapData.in_own_room(1, inside), "a spot is in crew 1's room")
	r.cart_pos = inside + Vector3(1, 0, 0)
	r._players = [P(1, 1, inside), P(2, 0, inside)]
	c.that(r._at_cart(1) == 0 and r._at_cart(0) == 1, "in your own room you are not at the cart")


func _tally_over_seeds(votes: Array, players: Array) -> Dictionary:
	var seen := {}
	for seed_value in 200:
		var r := RoundRules.new(seed_value)
		for v: Array in votes:
			r.cast_vote(v[0], 0, v[1], v[2])
		r.step(Tuning.VOTE_TIME, players)
		seen[r.routes[0]] = true
	var keys := seen.keys()
	keys.sort()
	return {"seen": keys}


func _votes() -> void:
	var z := Vector3.ZERO
	c.that(_tally_over_seeds([[1, 2, false], [2, 2, false], [3, 0, false]], []).seen == [2], "majority")
	c.that(_tally_over_seeds([[1, 2, false], [2, 0, false]], []).seen == [0, 2], "tie is random among the tied")
	c.that(_tally_over_seeds([], [P(1, 0, z)]).seen == [0, 1, 2], "no votes is random")
	c.that(_tally_over_seeds([[1, 0, false], [2, 2, true], [3, 2, true], [4, 2, true]],
		[P(1, 0, z), P(2, 0, z, true, true)]).seen == [0], "bot votes ignored with a human")
	c.that(_tally_over_seeds([[2, 2, true], [3, 2, true], [4, 1, true]],
		[P(1, 0, z), P(2, 0, z, true, true)]).seen == [0, 1, 2], "ignored even if the human does not vote")
	c.that(_tally_over_seeds([[2, 2, true], [3, 2, true], [4, 1, true]],
		[P(2, 0, z, true, true), P(3, 0, z, true, true), P(9, 1, z)]).seen == [2], "bots count without humans")
	var r := RoundRules.new(1)
	r.cast_vote(1, 0, 0)
	r.cast_vote(1, 0, 2)
	r.cast_vote(2, 0, 7)
	c.that(r.public_state(0).my_votes == {1: 2}, "a vote can change, bad routes dropped")
	r.step(Tuning.VOTE_TIME - 0.1, [])
	c.that(r.phase == RoundRules.Phase.VOTE and not r.public_state(0).doors_open, "vote lasts 15 s")
	r.step(0.1, [])
	c.that(r.phase == RoundRules.Phase.PLAY and r.public_state(0).doors_open, "then doors open")
	r.cast_vote(1, 0, 0)
	c.that(r.routes[0] == 2, "no votes after the vote")


func _haul_time() -> void:
	for crew in 2:
		for route in 3:
			var r := _new(route, route)
			r.debug_set_cart(crew, 0.0)
			var steps := 0
			var last := r.cart_pos
			var biggest := 0.0
			while r.phase == RoundRules.Phase.PLAY and steps < 12000:
				r.step(1.0 / 60, _escort(r, crew))
				biggest = maxf(biggest, last.distance_to(r.cart_pos))
				last = r.cart_pos
				steps += 1
			c.near(steps / 60.0, Tuning.HAUL_TIME, 0.03, "crew %d route %d haul time" % [crew, route])
			c.that(r.result.reason == "delivered" and biggest < 0.1, "smooth delivery")
			c.near(absf(r.cart_pos.x), 72.0, 0.01, "home")


func _match() -> void:
	var r := RoundRules.new(3)
	var rounds := 0
	while r.phase != RoundRules.Phase.MATCH_END and rounds < 10:
		r.step(Tuning.VOTE_TIME, [])
		r.debug_set_cart(1, 0.99)
		_deliver(r, 1)
		rounds += 1
		_time_until(r, func() -> Array: return [], func() -> bool: return r.phase != RoundRules.Phase.RESULT)
	c.that(rounds == 3 and r.scores == [0, 6] and r.match_winner == 1, "first to 5 (%d rounds, %s)" % [rounds, r.scores])
	var t := _time_until(r, func() -> Array: return [], func() -> bool: return r.phase == RoundRules.Phase.VOTE)
	c.near(t, Tuning.MATCH_END_TIME, 0.1, "winner shown 40 s")
	c.that(r.scores == [0, 0] and r.match_winner == -1 and r.round_number == 1, "new match")
	var types := r.take_events().map(func(e: Dictionary) -> String: return e.type)
	for wanted in ["vote_start", "play_start", "delivered", "round_end", "match_end", "match_start"]:
		c.that(wanted in types, "event %s" % wanted)
	c.that(r.events.is_empty(), "events drained")
	var last := _new()
	_time_until(last, func() -> Array: return [], func() -> bool: return last.time_left < 0.5)
	last.debug_set_cart(0, 0.9999)
	last.step(1.0, _escort(last, 0))
	c.that(last.result.reason == "delivered", "delivery on the last tick counts")


func _before_it() -> void:
	var r := RoundRules.new(3)
	r.pick_first()
	r.take_events()
	c.that(r.phase == RoundRules.Phase.PICK and r.choosing() and not r.public_state(0).doors_open, "heroes first, with the doors shut")
	r.cast_vote(1, 0, 1)
	c.that(not r.has_voted(1, 0), "no route yet")
	r.step(Tuning.PICK_TIME - 1.0, [])
	c.that(r.phase == RoundRules.Phase.PICK, "for its whole time")
	r.step(1.0, [])
	c.that(r.phase == RoundRules.Phase.GATHER and not r.choosing(), "then everybody gathers")
	r.gathered = true
	r.step(Tuning.GATHER_LEAST - 0.5, [])
	c.that(r.phase == RoundRules.Phase.GATHER, "for a moment at least")
	r.gathered = false
	r.step(1.0, [])
	c.that(r.phase == RoundRules.Phase.GATHER, "and until all are there")
	r.gathered = true
	r.step(DT, [])
	c.that(r.phase == RoundRules.Phase.VOTE and is_equal_approx(r.time_left, Tuning.VOTE_TIME) and not r.choosing(), "then the route")
	c.that(r.take_events().map(func(e: Dictionary) -> String: return e.type) == ["gather_start", "vote_start"], "each said once")
	r.pick_first()
	r.hurry(Tuning.PICK_READY_TIME)
	r.step(Tuning.PICK_READY_TIME, [])
	r.step(Tuning.GATHER_TIME, [])
	c.that(r.phase == RoundRules.Phase.VOTE, "sooner if all have chosen, and not for ever if somebody never comes")
	r.step(Tuning.VOTE_TIME, [])
	r.scores[0] = Tuning.SCORE_TO_WIN
	r._end_round(0, 0, "delivered")
	for i in 400:
		r.step(0.25, [])
		if r.phase == RoundRules.Phase.PICK:
			break
	c.that(r.phase == RoundRules.Phase.PICK and r.round_number == 1, "the next match begins with it again")
