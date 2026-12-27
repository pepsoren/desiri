extends Node3D
## Match end leads cleanly into a new match, twice. Ten bots, ticked by hand, no network.

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const MAP := preload("res://map/map.tscn")

var game: Game
var map: Node3D
var tick := 0
var passed := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func _ready() -> void:
	get_tree().create_timer(50).timeout.connect(func() -> void: get_tree().quit(1))
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 4
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	var heard := []
	game.happened.connect(func(e: Dictionary) -> void: heard.append(e.type))
	var rules := game.rules
	run(1)
	_fresh("first match")
	for n in [1, 2]:
		print("match %d" % n)
		run_until(func() -> bool: return rules.phase == RoundRules.Phase.PLAY, Tuning.VOTE_TIME + 1)
		check(rules.phase == RoundRules.Phase.PLAY and map.doors_open, "the vote ends and the doors open")
		run(30 * 60)
		check(game.roster.values().any(func(r: Dictionary) -> bool: return r.kills > 0), "there has been fighting")
		# one delivery from winning
		rules.scores.assign([4, 3] if n == 1 else [1, 4])
		var winner := 0 if n == 1 else 1
		rules._end_round(winner, Tuning.POINTS_DELIVERED, "delivered")
		run_until(func() -> bool: return rules.phase == RoundRules.Phase.MATCH_END, 8)
		check(rules.phase == RoundRules.Phase.MATCH_END and rules.match_winner == winner, "crew %d wins the match" % winner)
		run(int(Tuning.MATCH_END_TIME * 60) - 30)
		check(rules.phase == RoundRules.Phase.MATCH_END, "and the result stays up")
		run_until(func() -> bool: return rules.phase == RoundRules.Phase.VOTE, 2)
		run(1)
		check("match_end" in heard and "match_start" in heard, "everyone is told it ended and that a new one began")
		heard.clear()
		_fresh("after match %d" % n)
	run_until(func() -> bool: return rules.holder >= 0, 16 + int(Tuning.PLAY_TIME)) # with Sundays about, the point can change hands for a while
	check(rules.holder >= 0, "and the third match gets as far as a capture")
	_tunnel_life()
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


## One life from a tunnel room: safe inside, two seconds outside, no second helping.
func _tunnel_life() -> void:
	var rules := game.rules
	var server := Session.server
	rules.debug_set_cart(0, 0.8)
	var me: Player
	var foe: Player
	for p: Player in Session.players.values():
		p.brain = Callable() # everyone stands still and holds fire
		if p.crew == 1:
			me = p
		else:
			foe = p
	server.auto_respawn = false
	run(14) # the rooms open a moment after everyone is told
	server.respawn(me)
	var room := rules.respawn_room(1)
	check(MapData.room_of(0, me.global_position) == room, "with tunnels open they come back in a room on the other half")
	var spot := me.global_position
	var door: Dictionary = MapData.room_doors(0, room)[rules.best_door(1, room)]
	var face: Vector3 = door.face - spot
	check(absf(angle_difference(me.yaw, atan2(-face.x, -face.z))) < 0.05, "turned toward the best door")
	var outside: Vector3 = (MapData.room_doors(0, room)[0].out as Vector3)
	var hurt := func() -> bool:
		var before := me.health
		server.damage(me, 20, foe.id)
		return me.health < before
	var step := func(seconds: float, at: Vector3) -> void:
		for i in maxi(1, int(seconds * 60)):
			me.place(at, me.yaw)
			tick += 1
			server.tick(tick)
	step.call(3.0, spot)
	check(not hurt.call() and me.protected, "nobody is hurt in their own room, however long")
	step.call(0.1, outside)
	check(not hurt.call() and me.protected, "protected just after walking out")
	step.call(1.7, outside)
	check(not hurt.call(), "still protected 1.8 s out")
	step.call(0.4, outside)
	check(hurt.call(), "and not after 2 s")
	step.call(0.1, spot)
	check(not hurt.call(), "safe again back inside")
	step.call(0.1, outside)
	check(hurt.call() and not me.protected, "but no second protection")
	# hit in the very tick of walking out
	server.respawn(me)
	step.call(0.0, outside)
	check(not hurt.call(), "protected from the first moment outside")
	# shooting ends it
	server.respawn(me)
	step.call(0.1, outside)
	var shoot := func(_p: Player, c: RefCounted) -> void: c.buttons |= 32
	me.brain = shoot
	tick += 1
	server.tick(tick)
	me.brain = Callable()
	check(hurt.call(), "and it ends when they shoot")
	# the other crew gets nothing from a room that is not theirs
	foe.place(spot, 0)
	check(not MapData.in_own_room(foe.crew, foe.global_position), "the room protects only its own crew")
	# at base: turned to a way out
	rules.debug_set_cart(0, 0.0)
	server.respawn(me)
	var best := PI
	for d in MapData.doors():
		if d.crew == 1:
			var to: Vector3 = (d.box as AABB).get_center() - me.global_position
			best = minf(best, absf(angle_difference(me.yaw, atan2(-to.x, -to.z))))
	check(best < 0.05 and not rules.tunnels_open(1), "a base spawn looks at a door")


func _fresh(when: String) -> void:
	var rules := game.rules
	check(rules.phase == RoundRules.Phase.VOTE and rules.round_number == 1 and rules.scores == [0, 0] and rules.match_winner == -1,
			"%s: a vote, round 1, no score" % when)
	check(rules.holder == -1 and rules.cart_pos.is_equal_approx(Vector3(0, MapData.POINT_H, 0)), "the cart is back on the point")
	check(not map.doors_open, "doors shut")
	var home := 0
	var whole := 0
	var closest := 100.0
	for p: Player in Session.players.values():
		home += int(p.global_position.x < -70 if p.crew == 0 else p.global_position.x > 70)
		whole += int(p.alive and p.health == p.max_health() and p.ammo == (p.hero.gun.mag if p.hero.gun else 0))
		for q: Player in Session.players.values():
			if q != p and q.crew == p.crew:
				closest = minf(closest, p.global_position.distance_to(q.global_position))
	check(Session.players.size() == 10 and home == 10 and whole == 10, "ten players, %d at home, %d whole" % [home, whole])
	check(closest > 1.0, "nobody spawned inside a crew mate (closest %.1f m)" % closest)
	check(game.roster.size() == 10 and game.roster.values().all(func(r: Dictionary) -> bool: return r.kills == 0 and r.deaths == 0), "kills and deaths start at zero")


func run(ticks: int) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		game.tick(tick)


func run_until(done: Callable, seconds: float) -> void:
	var left := int(seconds * 60)
	while left > 0 and not done.call():
		run(1)
		left -= 1
