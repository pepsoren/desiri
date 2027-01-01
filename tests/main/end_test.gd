extends Node
## The end of a match as the host and a guest see it: 4 to 4, the host takes the point, and both must get the
## last page. Started by live.py's `end`. --shot=file.png saves what this machine shows then (needs a window).

const MAIN := preload("res://main/main.tscn")
const Heroes := preload("res://main/heroes_link.gd")

var args := {role = "Hal", port = "8855", life = "47"}
var main: Node3D
var result := {phases = [], page = false, page_for = 0.0, left = ""}
var _shot_at := -1.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"scripted": "1", "name": args.role, "map": args.get("map", "hill"), "hero": args.get("hero", "")}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await get_tree().create_timer(0.5).timeout
	Session.left.connect(func(why: String) -> void: result.left = why)
	Session.local_brain = func(_p: Node, _c: RefCounted) -> void: pass
	if args.role != "Hal":
		main.ui.join("127.0.0.1", int(args.port))
		return
	main.ui.host(int(args.port))
	await _until(func() -> bool: return main.game.lobby._ready_ids.size() == 1 and main.game.lobby.people.values().all(func(p: Dictionary) -> bool: return p.name != ""))
	if args.has("apart"):
		main.game.lobby.switch()
	main.ui._lobby.play_button.pressed.emit()
	var rules: RoundRules = main.game.rules
	await get_tree().create_timer(2.0).timeout
	rules.debug_skip_vote()
	await get_tree().create_timer(1.0).timeout
	rules.scores = [4, 4]
	for i in 60 * 20: # nobody else there: the bots are kept home
		await get_tree().physics_frame
		if rules.phase != RoundRules.Phase.PLAY:
			break
		for p: Node in Session.players.values():
			var home: Vector3 = MapData.base_spawns(p.crew)[p.slot % 5]
			p.place(rules.cart_pos + Vector3(3.0, 0.5, 0) if p.is_local else home, p.yaw)


func _process(dt: float) -> void:
	if not main or not main.is_node_ready() or main.game.state.is_empty() or not Session.local:
		return
	var state: Dictionary = main.game.state
	if result.phases.is_empty() or result.phases[-1] != state.phase:
		result.phases.append(state.phase)
	if state.phase == RoundRules.Phase.PLAY:
		result.play_scores = state.scores
	if state.phase != RoundRules.Phase.MATCH_END:
		return
	result.scores = state.scores
	result.won = state.match_winner == Session.local.crew
	if main.ui._finish.visible and main.ui._finish.is_visible_in_tree():
		result.page = true
		result.page_for += dt
		result.stand = main.ui._finish._mates.size()
		result.turned = main.ui._finish.stats
		result.table = main.game.flow.table.map(func(r: Dictionary) -> Dictionary:
			var row := r.duplicate()
			row.items = Array(r.items)
			return row)
	if args.has("shot") and _shot_at < 0.0 and result.page_for > 3.0:
		_shot_at = 1.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
	if result.page_for > 7.0 and not result.has("all"):
		var page: Node = main.ui._finish
		page._crew = Heroes.list().map(func(h: Dictionary) -> Array: return [0, h.title, h.key, {}]) # each hero there is can stand there
		page._stand(0)
		for mate: Array in page._mates:
			mate[1].show_act(-1, 0, 0.0, dt)
		result.all = page._mates.size() == Heroes.list().size()
		_finish()


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _finish() -> void:
	if result.has("done"):
		return
	result.done = true
	print("RESULT " + JSON.stringify(result))
	await get_tree().create_timer(3.0).timeout
	for i in 100: # the other one may be behind on a busy machine and still be looking
		if not Session.server or multiplayer.get_peers().is_empty():
			break
		await get_tree().create_timer(0.1).timeout
	get_tree().quit()
