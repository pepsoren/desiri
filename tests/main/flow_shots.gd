extends "res://tests/main/shots.gd"
## A picture of every step of a match's loop, the choosing with one to five people in your crew.
##   tools/window_m.sh 100 <log> res://tests/main/flow_shots.tscn -- --height=1080
## Saved to screens/flow/.

var rules: RoundRules
var mates: Array[int] = [] # made-up people in your crew


func _run() -> void:
	folder = "res://screens/flow/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _wait(1.0)
	main.ui.play(8725)
	await _wait(2.0)
	var me: Player = Session.local
	rules = main.game.rules
	main.game.roster[me.id].name = "You"
	rules.time_left = 29.0
	await _wait(0.3)
	await _save("01_hero")

	# four crew mates who are people: they take and look at heroes as they arrive
	var names := ["Vale", "Ash", "Dover", "Kettle"]
	for i in 4:
		var id := _person(names[i])
		mates.append(id)
		await _wait(0.3)
		main.game.picks.rules.request(id, [1, 2, 4, 0][i], i < 3, main.game.now)
		main.game.picks.rules.revision += 1
	rules.time_left = 27.0
	await _wait(0.6)
	await _save("02_hero_crew")

	main.ui.lock_hero(3)
	await _wait(0.6)
	await _save("03_route_0")
	for i in 4:
		rules.cast_vote(mates[i], me.crew, [1, 0, 1, 2][i])
		rules.time_left = 25.0
		await _wait(0.4)
		await _save("03_route_%d" % (i + 1))
	var mouse := main.ui._routes.plate(2).get_center() as Vector2
	_point(main.ui._routes._page.get_global_transform() * mouse)
	await _wait(0.3)
	await _save("03_route_hover")
	_point(Vector2(1900, 1000))
	main.ui.choose(1)
	await _wait(0.5)
	rules.time_left = 24.0
	await _wait(0.2)
	await _save("04_base_corner_5")
	main.ui._reopened = "route"
	await _wait(0.4)
	await _save("05_route_5")
	main.ui._reopened = "hero"
	await _wait(0.4)
	await _save("05_hero_reopened")
	main.ui._reopened = ""

	# the crew in the base, in their heroes
	var spots := [Vector3(-77.6, 0, -8.4), Vector3(-77.4, 0, -4.2), Vector3(-77.8, 0, -2.0), Vector3(-78.6, 0, -6.8)]
	var mine := Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew and p != me)
	for i in mini(4, mine.size()):
		mine[i].brain = Callable()
		_put(mine[i], spots[i], Vector3(-82, 0, -5))
	var door := Vector3(-75.6, 1.9, -6.0)
	_put(me, Vector3(-82.5, 0, -5.0), door)
	face = door
	for n: Array in [["06_doors_far", 15.0], ["07_doors_9", 9.0], ["08_doors_3", 3.0], ["08_doors_1", 1.0]]:
		rules.time_left = n[1] - 0.12
		await _wait(0.25)
		await _save(n[0])
	await _until(func() -> bool: return rules.phase == RoundRules.Phase.PLAY, 3.0)
	await _wait(0.12)
	await _save("09_doors_open_a")
	await _wait(0.4)
	await _save("09_doors_open_b")
	await _wait(0.9)
	await _save("09_doors_open_c")

	# down, and counted back in
	face = Vector3.INF
	await _wait(1.5)
	var foe: Player = _others(1 - me.crew)[0]
	me.protected = false
	me.safe_until = 0
	Session.server.damage(me, 500, foe.id)
	await _wait(Tuning.RESPAWN_TIME - 2.4)
	await _save("10_down_3")
	await _until(func() -> bool: return me.alive)
	await _wait(0.2)

	# the round's last seconds, then its result and the next round
	_put(me, Vector3(-9, 0, 2), Vector3(0, 1.2, 0))
	face = Vector3(0, 1.4, 0)
	rules.time_left = 9.4
	await _wait(0.5)
	await _save("11_round_9")
	rules.time_left = 2.9
	await _wait(0.2)
	await _save("11_round_3")
	rules.time_left = 30.0
	rules.debug_set_cart(me.crew, 0.6)
	rules._end_round(me.crew, Tuning.POINTS_DELIVERED, "delivered")
	await _wait(1.0)
	await _save("12_result")
	rules.time_left = 2.9
	await _wait(0.25)
	await _save("12_result_next_3")
	await _until(func() -> bool: return rules.phase == RoundRules.Phase.VOTE, 5.0)
	await _wait(0.6)
	await _save("13_round2_route")
	main.ui.choose(0)
	await _wait(0.5)
	await _save("13_round2_base")

	# the end of a match, with numbers
	rules.debug_skip_vote()
	await _wait(0.5)
	rules.scores.assign([4, 3] if me.crew == 0 else [3, 4])
	var them: Array = _others(1 - me.crew)
	main.game.flow.numbers = {me.id: {"hauled": 46.0, "steals": 2.0}, mates[0]: {"damage": 2140.0},
			mates[1]: {"healed": 1310.0}, them[0].id: {"damage": 1800.0}}
	rules._end_round(me.crew, Tuning.POINTS_DELIVERED, "delivered")
	await _until(func() -> bool: return rules.phase == RoundRules.Phase.MATCH_END, 10.0)
	await _wait(1.8)
	await _save("14_finish")
	main.ui._finish.again_pressed.emit()
	main.game.flow.again[mates[0]] = true
	await _wait(0.5)
	await _save("15_finish_again")

	# the other way it can go: they win, a new match first
	rules.time_left = 0.1
	await _until(func() -> bool: return rules.phase == RoundRules.Phase.VOTE, 3.0)
	await _wait(0.5)
	await _save("16_next_match")
	rules.debug_skip_vote()
	await _wait(0.5)
	rules.scores.assign([3, 4] if me.crew == 0 else [4, 3])
	main.game.flow.numbers = {them[1].id: {"hauled": 61.0}, them[2].id: {"steals": 3.0, "damage": 2600.0}, me.id: {"healed": 240.0}}
	rules._end_round(1 - me.crew, Tuning.POINTS_DELIVERED, "delivered")
	await _until(func() -> bool: return rules.phase == RoundRules.Phase.MATCH_END, 10.0)
	await _wait(1.8)
	await _save("17_finish_lost")
	Session.leave()
	get_tree().quit()


## Someone else in the crew who is not a bot, as far as the game can tell.
func _person(named: String) -> int:
	var id := 100 + mates.size()
	var me: Player = Session.local
	main.game._on_peer(id)
	# room in your crew: a bot of yours steps out if the free place was across the way
	var across := Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew and p.id < 0)
	if Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew).size() >= 5:
		main.game.bots.remove(across[0].id)
	Session._next_slot += 1
	Session._added(id, Session._next_slot, me.crew, Vector3.ZERO, 0)
	main.game.roster[id].name = named
	return id


func _point(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	screen.push_input(move)
