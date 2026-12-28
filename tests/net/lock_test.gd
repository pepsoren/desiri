extends Node
## One process of tests/net/lock.sh: a server, or a changed client that picks and then, once the doors have
## opened, keeps asking for another hero and other cards, into the next round. The server has to stay as it was.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://main/heroes_link.gd")

const MINE := [4, 4, 4, 0, 0, 0, 0, 0]
const OTHER := [0, 0, 0, 4, 4, 4, 0, 0]

var args := {role = "server", port = "8881"}
var main: Node3D
var failed := 0
var asked := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return what.call()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(65).timeout.connect(func() -> void: get_tree().quit(1))
	Engine.max_fps = 60
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "server": "1", "port": args.port, "test": "1"} if args.role == "server" else {"scripted": "1", "name": "Changed"}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	if args.role == "server":
		await _serve()
	else:
		await _cheat()


func _person() -> Player:
	for p: Player in Session.players.values():
		if p.id > 1:
			return p
	return null


func _holds(p: Player, hero: String, when: String) -> void:
	var game: Node = main.game
	check(p.hero.key == hero and Heroes.hero(game.picks.rules.picks[p.id].hero).key == hero, "%s: still %s (%s)" % [when, hero, p.hero.key])
	var kept: PackedByteArray = game.shop.rules.cards(p.id, hero)
	check(Array(kept) == MINE and Array(p.kit.mods.cards) == MINE, "%s: the cards chosen before the doors %s %s" % [when, kept, p.kit.mods.cards])


func _serve() -> void:
	var game: Node = main.game
	var there := await until(func() -> bool:
		var p := _person()
		return p != null and game.picks.rules.picks.get(p.id, {}).get("locked", false) and game.shop.rules.cards(p.id, p.hero.key) == PackedByteArray(MINE), 35.0)
	check(there, "a client is in, has picked and set its cards while the doors are shut")
	if there:
		var p := _person()
		await wait(1.0)
		var hero: String = p.hero.key
		game.rules.debug_skip_vote()
		await wait(2.5)
		_holds(p, hero, "doors open")
		game.rules.time_left = 0.0 # the round runs out
		await wait(0.5)
		game.rules.time_left = 0.0 # and its result
		await wait(2.5)
		check(game.rules.round_number == 2 and game.rules.phase == RoundRules.Phase.VOTE, "the second vote")
		_holds(p, hero, "second vote")
		game.rules.debug_skip_vote()
		await wait(1.5)
		_holds(p, hero, "second round")
		check(_person() == p, "and the client was not thrown out for asking")
	print("lock: %d failed" % failed)
	Session.leave()
	get_tree().quit(1 if failed else 0)


func _cheat() -> void:
	var game: Node = main.game
	for attempt in 5: # the server may still be reading itself in
		await wait(1.5)
		main.ui.join("127.0.0.1", int(args.port))
		if await until(func() -> bool: return Session.local != null and not game.state.is_empty() or Session.client == null, 15.0) and Session.local:
			break
	if not Session.local:
		get_tree().quit(1)
		return
	await wait(0.5)
	game.picks._ask.rpc_id(1, 1, true)
	await wait(0.5)
	var hero: String = Heroes.hero(1).key
	game.shop._sets.rpc_id(1, {hero: PackedByteArray(MINE)})
	await until(func() -> bool: return game.state.get("phase", -1) == RoundRules.Phase.PLAY, 15.0)
	while Session.client:
		for index in [0, 2, 3]:
			game.picks._ask.rpc_id(1, index, true)
		game.shop._sets.rpc_id(1, {hero: PackedByteArray(OTHER)})
		asked += 1
		await wait(0.25)
	print("asked %d times" % asked)
	get_tree().quit()
