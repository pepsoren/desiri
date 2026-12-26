extends Node
## Somebody far away who plays the real game, driven by a bot's brain. Started by tests/net/far.py, which reads
## the RESULT line. Notes what a person on that connection would see: shots that hit on this screen and what the
## server said, how often they are pulled back, silence, and the match itself.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Gun := preload("res://player/gun.gd")
const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")

var args := {at = "127.0.0.1:8930", web = "", life = "60", name = "Far", picture = ""}
var main: Node3D
var ui: CanvasLayer
var brain: Brain
var began := Time.get_ticks_msec()
var result := {events = [], menu = [], left = [], gaps = [], pulled = [], rtt = [], lead = [], shots = 0, seen = 0, confirmed = 0, kept = 0, damage = 0,
		snapshots = 0, ticks = 0, deaths = 0, frozen = 0, cart_jumps = []}
var _last := -1
var _last_at := 0.0
var _next := 0.0
var _hoped: Array[int] = [] # until when each hit on this screen may still be confirmed
var _over := false


func _ready() -> void:
	process_priority = 100
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_fps = 60
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "scripted": "1", "name": args.name}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	ui = main.ui
	if args.at != "game": # else: the places the game itself knows
		ui.door.places = Array(str(args.at).split(",", false))
		ui.door.web = args.web
	ui.door.changed.connect(func() -> void: result.menu.append([_age(), ui.door.State.keys()[ui.door.state], ui.door.people]))
	Session.local_brain = _think
	Session.left.connect(func(why: String) -> void: result.left.append([_age(), why]))
	Session.player_added.connect(_added)
	main.game.happened.connect(func(e: Dictionary) -> void:
		result.events.append([_age(), e.type, main.game.state.get("scores", [])])
		if e.type == "match_end" and args.has("whole"):
			await wait(1.5)
			await _picture("end")
			_finish())
	get_tree().create_timer(float(args.life)).timeout.connect(_finish)
	for i in 80: # what a person does: wait for the menu to say it is there, then one click
		await wait(0.1)
		if ui.door._best:
			break
	await wait(0.5)
	await _picture("menu")
	result.clicked = _age()
	ui._menu.play_button.pressed.emit()
	while not Session.local:
		await wait(0.05)
		if _age() > 40:
			return _finish()
	result.inside = _age()
	result.by_web = ui.door.by_web()
	while main.game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		await wait(0.5)
	await wait(12.0)
	while Session.local and not Session.local.alive:
		await wait(0.5)
	await wait(2.0)
	await _picture("play")
	Input.action_press("scoreboard")
	await wait(0.6)
	await _picture("scores")
	Input.action_release("scoreboard")


func _age() -> float:
	return snappedf((Time.get_ticks_msec() - began) / 1000.0, 0.01)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(what: String) -> void:
	if args.picture and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s-%s.png" % [args.picture, what])


func _added(p: Player) -> void:
	if not p.is_local:
		return
	p.shot.connect(_on_shot.bind(p))
	p.did.connect(func(slot: int, _moment: int, met: bool) -> void:
		if slot == 0:
			result.shots += 1
		if met:
			_saw_a_hit())
	p.hit_landed.connect(func(_v: int, damage: int) -> void:
		result.confirmed += 1
		result.damage += damage
		if _hoped: # the oldest one still waiting for the server's word
			_hoped.pop_front()
			result.kept += 1)
	p.died.connect(func(_k: int) -> void: result.deaths += 1)
	p.corrected.connect(func(m: float) -> void:
		if p.alive:
			result.pulled.append(snappedf(m, 0.001)))


func _think(p: Player, c: Command) -> void:
	if not brain:
		brain = Brain.new()
		brain.nav = Nav.new(p.get_world_3d().direct_space_state)
		brain.others = func() -> Array: return Session.players.values()
	var state: Dictionary = main.game.state
	if state.is_empty():
		return
	brain.goal = Session.cart.outside(state.cart_pos + Vector3(2.5 if p.crew == 0 else -2.5, 0, 2.5), 0.5, p._tick)
	brain.think(p, c)
	result.ticks += 1


## Would this one hit, by what is on this screen?
func _on_shot(from: Vector3, to: Vector3, p: Player) -> void:
	result.shots += 1
	var end := from + (to - from).normalized() * (from.distance_to(to) + 1.0)
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible:
			var d := Gun.body_hit(from, end, q.view.global_position, q.hero.body_radius, q.hero.body_height)
			if d >= 0 and d <= from.distance_to(to) + 0.6:
				_saw_a_hit()
				return


func _saw_a_hit() -> void:
	result.seen += 1
	_hoped.append(Time.get_ticks_msec() + 1000)


func _process(_dt: float) -> void:
	if not Session.client or not Session.local or _over:
		return
	var state: Dictionary = main.game.state
	if state.get("phase", -1) == RoundRules.Phase.VOTE and state.my_route < 0 and not state.my_votes.has(Session.local.id):
		ui.choose(1)
	var now := Time.get_ticks_msec() / 1000.0
	while _hoped and _hoped[0] < now * 1000.0:
		_hoped.pop_front()
	if now >= _next:
		_next = now + 1.0
		result.rtt.append(roundi(NetworkTimeSynchronizer.rtt * 1000.0))
		result.lead.append(snappedf(Session.local._tick - Session.local.drawn_tick, 0.1))
	var newest: int = Session.client.newest
	if newest == _last:
		return
	if _last >= 0:
		if now - _last_at > 0.15:
			result.gaps.append(snappedf(now - _last_at, 0.01))
		result.snapshots += 1
	_last = newest
	_last_at = now


func _finish() -> void:
	if _over:
		return
	_over = true
	result.here = Session.local != null
	result.age = _age()
	result.state = main.game.state.get("scores", [])
	print("RESULT ", JSON.stringify(result))
	Session.leave()
	get_tree().quit()
