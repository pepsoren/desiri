extends Node
## Overtime as the host and a guest on the other crew are told it. The host stands at its cart, the clock runs out,
## both are at it, then the host steps away, comes back, and leaves for good. Started by overtime_net.py.

const MAIN := preload("res://main/main.tscn")
const Hud := preload("res://ui/hud.gd")

## Overtime seconds -> whether the host is at the cart from then on. The guest is at it all the time.
const HOST_THERE := [[0.0, true], [1.5, false], [3.0, true], [4.0, false]]

var args := {role = "Hal", port = "8857", life = "45", map = "hill"}
var main: Node3D
var result := {events = 0, samples = [], notes = [], goals = [], steal = 0.0, holders = [], end = {}}
var _set := false
var _over := 0.0 # host: seconds of overtime


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"scripted": "1", "name": args.role, "map": args.map}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await get_tree().create_timer(0.5).timeout
	Session.local_brain = func(_p: Node, _c: RefCounted) -> void: pass
	main.game.happened.connect(func(e: Dictionary) -> void:
		if e.type == "overtime":
			result.events += 1)
	if args.role != "Hal":
		main.ui.join("127.0.0.1", int(args.port))
		return
	main.ui.host(int(args.port))
	await _until(func() -> bool: return main.game.lobby._ready_ids.size() == 1 and main.game.lobby.people.values().all(func(p: Dictionary) -> bool: return p.name != ""))
	main.game.lobby.switch() # one on each crew
	main.ui._lobby.play_button.pressed.emit()
	await get_tree().create_timer(2.0).timeout
	main.game.rules.debug_skip_vote()
	await get_tree().create_timer(1.0).timeout
	main.game.rules.debug_set_cart(Session.local.crew, 0.45)
	_set = true
	await get_tree().create_timer(3.0).timeout
	main.game.rules.time_left = 0.1


func _physics_process(dt: float) -> void:
	if not _set or main.game.rules.phase != RoundRules.Phase.PLAY:
		return
	var rules: RoundRules = main.game.rules
	var there := true
	if rules.overtime:
		_over += dt
		for step: Array in HOST_THERE:
			if _over >= step[0]:
				there = step[1]
	for p: Node in Session.players.values(): # the bots are kept home
		var home: Vector3 = MapData.base_spawns(p.crew)[p.slot % 5]
		var at := home
		if p.id > 0 and (not p.is_local or there):
			at = rules.cart_pos + Vector3(0.0 if rules.overtime else 3.0, 0.5, 2.8 if p.is_local else -2.8)
			if not p.is_local and not rules.overtime:
				at = home
		p.place(at, p.yaw)


func _process(_dt: float) -> void:
	if not main or not main.is_node_ready() or main.game.state.is_empty() or not Session.local:
		return
	var state: Dictionary = main.game.state
	var crew: int = Session.local.crew
	result.crew = crew
	if state.overtime:
		var sample := [snappedf(state.grace, 0.01), state.at_cart]
		if result.samples.is_empty() or result.samples[-1] != sample:
			result.samples.append(sample)
		result.steal = maxf(result.steal, state.steal)
		result.time_left = state.time_left
		_add("holders", state.holder)
		_add("goals", Hud.objective(state, crew)[0])
		if main.ui.hud._note_for > 0:
			_add("notes", main.ui.hud._note)
	elif state.phase == RoundRules.Phase.RESULT and not result.samples.is_empty() and result.end.is_empty():
		result.end = state.result
		_finish()


func _add(key: String, what: Variant) -> void:
	if what not in result[key]:
		result[key].append(what)


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _finish() -> void:
	if result.has("done"):
		return
	result.done = true
	print("RESULT " + JSON.stringify(result))
	await get_tree().create_timer(3.0).timeout # the other one may be behind
	get_tree().quit()
