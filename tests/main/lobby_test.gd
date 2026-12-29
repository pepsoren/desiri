extends Node
## One person of a lobby test over real sockets, started by live.py's `lobby`. Roles: Hal hosts, Ana goes over
## to the other side, Bo stays, Cy is removed, Di comes when the match runs, Gone hosts and leaves while Bo waits.
## `--shots` instead: pictures of the page, for the host and (with --role=Stay at --port) a guest, into screens/lobby.

const MAIN := preload("res://main/main.tscn")

var args := {role = "Hal", port = "8850", life = "45"}
var main: Node3D
var result := {left = [], sizes = [], over = false}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"scripted": "1", "name": args.role}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await _wait(1.0)
	var lobby: Node = main.game.lobby
	lobby.changed.connect(func() -> void:
		if lobby.on:
			result.sizes.append(lobby.people.size()))
	lobby.over.connect(func() -> void: result.over = true)
	Session.left.connect(func(why: String) -> void: result.left.append(why))
	if args.has("shots"):
		await _shots()
		get_tree().quit()
		return
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	match args.role:
		"Hal": await _host()
		"Stay": main.ui.host(int(args.port)) # for the pictures: only waits
		"Gone":
			main.ui.host(int(args.port))
			await _until(func() -> bool: return _named() == 2, 20.0)
			await _wait(1.0)
			main.ui._lobby.leave_pressed.emit()
			await _wait(1.0)
			result.menu = main.ui._games.up and not main.ui._lobby.up and not main.game.lobby.on # out, and back where games are made
			_finish()
		_: await _guest()


func _host() -> void:
	var ui: Node = main.ui
	var lobby: Node = main.game.lobby
	ui.port = int(args.port)
	ui._menu.games_button.pressed.emit()
	ui._games.host_button.pressed.emit()
	await _wait(0.2)
	result.hosted = lobby.on and lobby.leads() and not lobby.quiet and ui._lobby.up
	Session.leave() # HOST takes any free port: the guests here come by address, to one they know
	ui.host(int(args.port))
	var opened := Time.get_ticks_msec()
	await _until(func() -> bool: return _named() == 4, 25.0)
	result.four = lobby.people.duplicate(true)
	result.alone_in_world = Session.players.is_empty()
	ui._lobby.picked.emit("map", "city")
	ui._lobby.picked.emit("bots", "hard")
	await _wait(1.0)
	for id: int in lobby.people:
		if lobby.people[id].name == "Cy":
			lobby.remove(id)
			break
	await _until(func() -> bool: return Time.get_ticks_msec() - opened > 27000, 40.0) # longer than a silent player is kept
	result.before = lobby.people.duplicate(true)
	ui._lobby.play_button.pressed.emit()
	await _wait(1.0)
	result.phase = main.game.rules.phase if main.game.rules else -1


func _guest() -> void:
	var lobby: Node = main.game.lobby
	main.ui.join("127.0.0.1", int(args.port))
	if args.role != "Di":
		await _until(func() -> bool: return lobby.on, 15.0)
		await _wait(0.2)
		result.page = main.ui._lobby.up and not main.ui._menu.is_home()
		await _until(func() -> bool: return not lobby.mine().is_empty() and lobby.mine().name != "", 5.0)
		if args.role == "Ana":
			await _wait(1.0)
			main.ui._lobby._press(5)
		await _until(func() -> bool:
			if lobby.on:
				result.seen = [lobby.map, lobby.bots]
			return not lobby.on, 40.0)
	await _until(func() -> bool: return Session.local != null or not result.left.is_empty(), 15.0)


func _named() -> int:
	return main.game.lobby.people.values().filter(func(p: Dictionary) -> bool: return p.name != "").size()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, limit: float) -> void:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _finish() -> void:
	result.map = MapData.key
	result.crew = Session.local.crew if Session.local else -1
	result.roster = main.game.roster.values().map(func(r: Dictionary) -> Array: return [r.name, r.crew, r.bot])
	result.lobby_up = main.ui._lobby.up
	print("RESULT " + JSON.stringify(result))
	get_tree().quit()


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute("res://screens/lobby")
	var ui: Node = main.ui
	var crowd := {5: {name = "Matthys", crew = 0}, 6: {name = "Wick", crew = 0}, 7: {name = "WWWWWWWWWWWWWWWW", crew = 1}, 8: {name = "", crew = 0}}
	ui.host(8859)
	main.game.lobby.people.merge(crowd)
	main.game.lobby.changed.emit()
	await _wait(0.3)
	ui._lobby._press(1) # the menu is a window of its own, so this one is taken as the screen is
	await _wait(0.3)
	await _save(get_viewport(), "person")
	Session.leave()
	var screen := SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	for page: Control in [ui._menu, ui._games, ui._lobby]:
		page.reparent(screen, false)
	ui._menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # the pages size themselves
	await _wait(0.5)
	await _save(screen, "menu")
	ui.open_games()
	await _wait(1.0)
	await _save(screen, "games")
	ui.host(8859)
	var lobby: Node = main.game.lobby
	lobby.people.merge(crowd)
	lobby.changed.emit()
	await _wait(0.5)
	await _save(screen, "host")
	Session.leave()
	ui.join("127.0.0.1", int(args.port))
	await _until(func() -> bool: return lobby.on and _named() == 2, 15.0)
	lobby.switch()
	await _wait(1.0)
	await _save(screen, "guest")


func _save(screen: Viewport, shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png("res://screens/lobby/%s.png" % shot)
