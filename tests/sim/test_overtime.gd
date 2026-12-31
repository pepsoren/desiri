extends "res://tests/sim/test_rules.gd"
## Overtime: the clock runs out with the holders at the cart on its way home.

const TICK := 1.0 / 60


func run(check: RefCounted, _tree: SceneTree) -> void:
	c = check
	for test in [_starts, _not_without, _no_steal, _delivered, _grace_runs, _grace_shrinks, _cannot_stall, _told]:
		c.group = "overtime: " + (test as Callable).get_method().trim_prefix("_")
		(test as Callable).call()


func _nobody() -> Array:
	return []


func _both(r: RoundRules) -> Array:
	return _escort(r, 0) + _escort(r, 1)


## `crew` has walked its cart out for `seconds` and the clock has a moment to go.
func _near_end(crew: int, seconds := 20.0) -> RoundRules:
	var r := _captured(crew)
	_run_for(r, seconds, _escort.bind(r, crew))
	r.time_left = 0.2
	r.take_events()
	return r


## The same, and the clock has run out with a holder at the cart.
func _begun(crew: int, seconds := 20.0) -> RoundRules:
	var r := _near_end(crew, seconds)
	_run_for(r, 0.25, _escort.bind(r, crew))
	return r


## Seconds from now until overtime is over with nobody at the cart.
func _left_alone(r: RoundRules) -> float:
	return _time_until(r, _nobody, func() -> bool: return r.phase == RoundRules.Phase.RESULT, 10.0, TICK)


func _count(events: Array, type: String) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e.type == type).size()


func _starts() -> void:
	for crew in 2:
		var r := _near_end(crew)
		_run_for(r, 0.1, _escort.bind(r, crew))
		c.that(not r.overtime, "not before the clock is out")
		_run_for(r, 1.0, _escort.bind(r, crew))
		c.that(r.overtime and r.phase == RoundRules.Phase.PLAY, "a holder at the cart on its way home: it goes on")
		c.that(r.time_left == 0.0, "the clock stands at nothing")
		var events := r.take_events()
		c.that(_count(events, "overtime") == 1 and _count(events, "time_up") == 0, "told once, and no time up")
		c.that(events.any(func(e: Dictionary) -> bool: return e.type == "overtime" and e.crew == crew), "it says whose")
		var s := r.cart_s
		_run_for(r, 2.0, _escort.bind(r, crew))
		c.that(r.cart_s > s, "the holders bring it on")
		var contested := _near_end(crew)
		_run_for(contested, 0.5, _both.bind(contested))
		c.that(contested.overtime, "contested or not")


func _not_without() -> void:
	# nobody holds the cart, however far the point is taken
	var r := _new()
	_run_for(r, Tuning.CAPTURE_TIME * 0.5, _on_point.bind(0))
	r.time_left = 0.2
	_run_for(r, 0.5, _on_point.bind(0))
	_over_by_time(r, -1, "nobody has the cart")
	for crew in 2:
		# stolen and still on its way back to the point
		r = _near_end(crew)
		r.time_left = 60.0
		_steal_by(r, 1 - crew)
		c.that(r.holder == 1 - crew and r.path_crew == crew, "stolen, on the old way")
		r.time_left = 0.2
		_run_for(r, 0.5, _escort.bind(r, 1 - crew))
		_over_by_time(r, crew, "the cart still on the other crew's half")
		# taken and never moved: it is still in the middle
		r = _captured(crew)
		r.time_left = 0.2
		_run_for(r, 0.5, _both.bind(r))
		c.that(r.cart_s == 0.0 or r.phase != RoundRules.Phase.PLAY, "it never moved")
		_over_by_time(r, crew, "still in the middle")
		# nobody of the holders at it
		r = _near_end(crew)
		_run_for(r, 0.5, _nobody)
		_over_by_time(r, crew, "nobody at it")
		r = _near_end(crew)
		_run_for(r, 0.5, _escort.bind(r, 1 - crew))
		_over_by_time(r, crew, "only the others at it")
		for why: String in ["dead", "under"]:
			r = _near_end(crew)
			var one := func() -> Array:
				var p := P(crew * 10, crew, r.cart_pos, why != "dead")
				p["under"] = why == "under"
				return [p]
			_run_for(r, 0.5, one)
			_over_by_time(r, crew, "a holder who is %s does not count" % why)


func _over_by_time(r: RoundRules, winner: int, why: String) -> void:
	c.that(r.phase == RoundRules.Phase.RESULT and not r.overtime and r.result.get("reason", "") == "time"
		and r.result.get("winner", -9) == winner, "over at once, %s: %s" % [why, r.result])
	c.that(_count(r.take_events(), "overtime") == 0, "and no overtime told (%s)" % why)


func _no_steal() -> void:
	var r := _near_end(0)
	_run_for(r, 0.1, _nobody)
	r.time_left = 10.0
	_run_for(r, 2.0, _escort.bind(r, 1))
	_run_for(r, 0.5, _both.bind(r))
	c.that(r.steal > 0.1, "a steal bar is up: %.2f" % r.steal)
	r.time_left = 0.05
	_run_for(r, 0.1, _both.bind(r))
	c.that(r.overtime and r.steal == 0.0, "overtime drops it")
	r.take_events()
	for i in 8:
		_run_for(r, 1.5, _escort.bind(r, 1))
		c.that(r.steal == 0.0 and r.holder == 0 and r.overtime, "enemies alone at it take nothing (%d)" % i)
		var s := r.cart_s
		_run_for(r, 0.5, _escort.bind(r, 0))
		c.that(r.cart_s > s, "and it goes on when a holder is back")
	var at := r.cart_s
	_run_for(r, 1.0, _both.bind(r))
	c.that(r.cart_s == at and not r.cart_moving, "enemies at it still stop it")
	_run_for(r, 5.0, _escort.bind(r, 1))
	c.that(r.holder == 0 and _count(r.take_events(), "stolen") == 0, "never stolen")
	c.that(r.phase == RoundRules.Phase.RESULT and r.result.reason == "time", "it ends by time instead")


func _delivered() -> void:
	for crew in 2:
		var r := _begun(crew)
		_deliver(r, crew)
		c.that(r.result.reason == "delivered" and r.result.winner == crew, "brought home in overtime")
		c.that(r.scores[crew] == Tuning.POINTS_DELIVERED and r.scores[1 - crew] == 0, "for both points")
		c.that(not r.overtime and not r.public_state(crew).overtime, "and overtime is over")
		# taken from the captors, past the middle again, and then the clock
		r = _near_end(crew)
		r.time_left = 100.0
		_steal_by(r, 1 - crew)
		_time_until(r, _escort.bind(r, 1 - crew), func() -> bool: return r.path_crew == 1 - crew)
		_run_for(r, 5.0, _escort.bind(r, 1 - crew))
		r.time_left = 0.2
		_run_for(r, 0.5, _escort.bind(r, 1 - crew))
		c.that(r.overtime and r.holder == 1 - crew, "the thieves get overtime on their own way")
		_left_alone(r)
		c.that(r.result.reason == "time" and r.result.winner == crew, "by time the captor keeps the point")
		c.that(r.scores[crew] == Tuning.POINTS_CAPTURED and r.scores[1 - crew] == 0, "and the thieves get none")
		_run_for(r, Tuning.RESULT_TIME + 0.2, _nobody)
		c.that(r.phase == RoundRules.Phase.VOTE and not r.overtime, "the next round starts clean")


func _grace_runs() -> void:
	var full := Tuning.OVERTIME_GRACE
	var r := _begun(0)
	c.near(r.public_state(0).grace, 1.0, 0.001, "full while a holder is at it")
	_run_for(r, 1.5, _nobody)
	var share: float = r.public_state(0).grace
	c.that(share > 0.4 and share < 0.55, "about half gone after half of it: %.2f" % share)
	c.near(r.public_state(1).grace, share, 0.0001, "both see the same")
	_run_for(r, 0.9, _nobody)
	c.that(r.phase == RoundRules.Phase.PLAY, "not out yet after %.1f s" % 2.4)
	_run_for(r, 0.05, _escort.bind(r, 0))
	c.near(r.public_state(0).grace, 1.0, 0.001, "back at the cart: full at once")
	_run_for(r, 2.4, _nobody)
	c.that(r.phase == RoundRules.Phase.PLAY, "and it counts from there")
	r = _begun(0)
	var t := _left_alone(r)
	c.that(t > full - 0.2 and t <= full + TICK, "nobody at it from the start: %.2f s" % t)


func _grace_shrinks() -> void:
	var lost := (Tuning.OVERTIME_GRACE - Tuning.OVERTIME_GRACE_LEAST) / Tuning.OVERTIME_SHRINK_TIME # a second
	for after: float in [15.0, 30.0, 59.0, 60.0, 200.0]:
		var r := _begun(0)
		_run_for(r, after, _both.bind(r))
		c.that(r.overtime and r.phase == RoundRules.Phase.PLAY, "fought over for %.0f s it still goes on" % after)
		var grace := maxf(Tuning.OVERTIME_GRACE - lost * after, Tuning.OVERTIME_GRACE_LEAST)
		# it goes on shrinking while they are away
		var want := grace if after >= Tuning.OVERTIME_SHRINK_TIME else maxf(grace / (1.0 + lost), Tuning.OVERTIME_GRACE_LEAST)
		var t := _left_alone(r)
		c.near(t, want, 0.06, "after %.0f s of it" % after)


func _cannot_stall() -> void:
	for crew in 2:
		var r := _begun(crew, 1.0)
		var t := _left_alone(r)
		c.that(t > 0.0 and t <= Tuning.OVERTIME_GRACE + TICK, "nobody at the cart ends it within 3 s: %.2f" % t)
		r = _begun(crew, 1.0)
		t = _time_until(r, _escort.bind(r, crew), func() -> bool: return r.phase == RoundRules.Phase.RESULT)
		c.that(t > 0.0 and t < Tuning.HAUL_TIME and r.result.reason == "delivered",
			"never contested it reaches home: %.0f s, %s" % [t, r.result.get("reason", "")])


func _told() -> void:
	for crew in 2:
		var r := _begun(crew)
		for who in 2:
			var s := r.public_state(who)
			c.that(s.overtime and s.grace == 1.0 and s.time_left == 0.0, "crew %d is told" % who)
		c.that(r.public_state(crew).enemy_route == -1, "and nothing about the other way")
		var quiet := _new()
		c.that(not quiet.public_state(0).overtime and quiet.public_state(0).grace == 0.0, "nothing before")
