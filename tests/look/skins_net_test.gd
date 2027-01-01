extends Node
## One of the two machines of skins_net.py: both play Merjensy, on opposite crews, in different clothes.

const MAIN := preload("res://main/main.tscn")
const Heroes := preload("res://main/heroes_link.gd")
const P := RoundRules.Phase
const WEARS := {Hal = ["white", ""], Ana = ["", "white"]}

var args := {role = "Hal", port = "8876"}
var main: Node3D
var result := {early = [], veiled = {}}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(40).timeout.connect(_finish)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "scripted": "1", "name": args.role, "test": "1", "bots": "8"} # the one place left is on the other crew
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await get_tree().create_timer(0.3).timeout
	var game: Node = main.game
	if args.role == "Hal":
		main.ui.play(int(args.port))
	else:
		main.ui.join("127.0.0.1", int(args.port))
	await _until(func() -> bool: return Session.local != null and _phase() == P.PICK and _people().size() == 2)
	var me: Node = Session.local
	game.picks.ask(Heroes.find("merjensy"), false)
	await get_tree().create_timer(0.5).timeout
	game.picks.dress(WEARS[args.role][0], WEARS[args.role][1])
	await get_tree().create_timer(0.5).timeout
	# what this machine may know while they choose
	result.early = game.picks.view.keys().filter(func(id: int) -> bool: return game.roster.get(id, {}).get("crew", -1) != me.crew)
	game.picks.ask(Heroes.find("merjensy"), true)
	await _until(func() -> bool: return _phase() == P.VOTE)
	await get_tree().create_timer(1.0).timeout
	for p: Node in _people():
		result.veiled[game.roster[p.id].name] = [p.hero.key, p.skins.outfit, p.skins.weapon]
	if args.role == "Hal":
		await get_tree().create_timer(1.0).timeout # the other machine has looked by now
		game.rules.time_left = minf(game.rules.time_left, 1.0)
	await _until(func() -> bool: return _phase() == P.PLAY)
	await get_tree().create_timer(1.5).timeout
	result.seen = {}
	for p: Node in _people():
		result.seen[game.roster[p.id].name] = [p.hero.key, p.skins.outfit, p.skins.weapon]
	result.bare = Session.players.values().all(func(p: Node) -> bool: return p.id > 0 or p.skins == {"outfit": "", "weapon": ""})
	result.scenes = game.picks.scenes()
	if args.role == "Hal":
		await get_tree().create_timer(2.0).timeout
	_finish()


func _phase() -> int:
	return main.game.state.get("phase", -1)


func _people() -> Array:
	return Session.players.values().filter(func(p: Node) -> bool: return p.id > 0 and main.game.roster.has(p.id))


func _until(what: Callable) -> void:
	while not what.call():
		await get_tree().process_frame


func _finish() -> void:
	print("RESULT ", JSON.stringify(result))
	Session.leave()
	get_tree().quit()
