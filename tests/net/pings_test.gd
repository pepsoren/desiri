extends Node
## One process of tests/net/pings.sh: the dedicated server, or one of three people who each press the middle
## button once, in turn, and then say whose pings reached them. Two of them are one crew, the third the other.

const MAIN := preload("res://main/main.tscn")

const TURN := 1.5 # seconds from one's ping to the next's

var args := {role = "server", port = "8883"}
var main: Node3D
var got := {} # owner id -> kind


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
	get_tree().create_timer(60).timeout.connect(func() -> void: get_tree().quit(1))
	Engine.max_fps = 60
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
	var there := await until(func() -> bool: return _people().size() == 3 and _people().all(func(id: int) -> bool: return game.picks.rules.picks.has(id)), 30.0)
	print("server: %d people" % _people().size())
	if there:
		await wait(1.0)
		game.rules.debug_skip_vote()
		for p: Node in Session.players.values():
			p.brain = Callable() # nobody shoots the pingers
		await wait(12.0)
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
	game.pings.shown.connect(func(_kind: int) -> void:
		for owner: int in game.pings.live:
			got[owner] = game.pings.live[owner].kind)
	await until(func() -> bool: return game.state.get("phase", -1) == RoundRules.Phase.PLAY and _people().size() == 3, 30.0)
	await wait(1.5)
	var order := _people()
	order.sort()
	await wait(TURN * order.find(Session.local.id))
	Session.local.look.y = -0.35 # at the ground ahead
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_MIDDLE
		press.pressed = down
		Input.parse_input_event(press)
		await get_tree().process_frame
	await wait(TURN * (4 - order.find(Session.local.id)))
	var owners := got.keys()
	owners.sort()
	print("saw role=%s id=%d crew=%d got=%s" % [args.role, Session.local.id, Session.local.crew, ",".join(owners.map(func(id: int) -> String: return str(id)))])
	Session.leave()
	get_tree().quit()
