extends Node
## One process of tests/net/talk.sh: the dedicated server with a match going on, or one of three people in it who write
## down what they hear the heroes say. Two of them are one crew, the third the other.

const MAIN := preload("res://main/main.tscn")
const Sound := preload("res://ui/sound.gd")

const SECS := 45.0 # listened to

var args := {role = "server", port = "8891"}
var main: Node3D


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
	get_tree().create_timer(110).timeout.connect(func() -> void: get_tree().quit(1))
	Engine.max_fps = 60
	Sound.forced = args.role != "server"
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "server": "1", "port": args.port, "test": "1"} if args.role == "server" else {"scripted": "1", "name": args.role}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	if args.role == "server":
		await _serve()
	else:
		await _play()


func _people() -> Array:
	return main.game.roster.keys().filter(func(id: int) -> bool: return not main.game.roster[id].bot)


func _serve() -> void:
	var game: Node = main.game
	game.test["apart"] = true # both crews get people
	var there := await until(func() -> bool: return _people().size() == 3 and _people().all(func(id: int) -> bool: return game.picks.rules.picks.has(id)), 40.0)
	print("server: %d people" % _people().size())
	if there:
		await wait(1.0)
		game.talk.told.connect(func(crew: int, id: int, _hero: String, slot: String, _kind: String) -> void: print("told %d %.2f %d_%s" % [crew, NetworkTime.tick / 60.0, id, slot]))
		game.rules.time_left = 20.0
		await wait(SECS * 0.6)
		for p: Node in Session.players.values(): # so that some are called
			p.kit.charge = p.hero.charge
		await wait(SECS * 0.4 + 6.0)
	Session.leave()
	get_tree().quit(0 if there else 1)


func _play() -> void:
	var game: Node = main.game
	for attempt in 5: # the server may still be reading itself in
		await wait(1.5)
		main.ui.join("127.0.0.1", int(args.port))
		if await until(func() -> bool: return Session.local != null and not game.state.is_empty() or Session.client == null, 15.0) and Session.local:
			break
	if not Session.local:
		print("never got in")
		get_tree().quit(1)
		return
	await until(func() -> bool: return _people().size() == 3, 40.0)
	print("crew %d id %d" % [Session.local.crew, Session.local.id])
	main.ui.voices.said.connect(func(p: Node, slot: String, _text: String) -> void: print("heard %.2f %s_%s" % [NetworkTime.tick / 60.0, p.id, slot]))
	await wait(SECS)
	print("done")
	Session.leave()
	get_tree().quit()
