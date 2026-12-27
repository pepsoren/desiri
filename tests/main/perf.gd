extends Node
## Frame times of a real, hosted bot match drawn at full size, seen by a player who is a bot too.
##   tools/window_m.sh 90 <log> res://tests/main/perf.tscn -- [--seconds=60] [--map=hill] [--hero=ines] [--off=shadows,msaa,bodies,hud,fx]
## Prints the times, the slowest frames with what happened just before them, and one line RESULT {json}.

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")

var main: Node3D
var screen: SubViewport
var frames := [] # [ms whole frame, ms scripts, ms ticks, ms drawing on the processor, ms on the card, second]
var acts := [] # [second, what]
var began := -1.0
var brain: RefCounted
var off := PackedStringArray()
var seconds := 60.0
var port := 8839
var _last := 0


func _ready() -> void:
	var hero := "ines"
	var where := "city"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		elif a.begins_with("--map="):
			where = a.get_slice("=", 1)
		elif a.begins_with("--hero="):
			hero = a.get_slice("=", 1)
		elif a.begins_with("--off="):
			off = a.get_slice("=", 1).split(",")
	seed(7)
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.msaa_3d = Viewport.MSAA_DISABLED if "msaa" in off else get_viewport().msaa_3d
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	RenderingServer.viewport_set_measure_render_time(screen.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": where, "scripted": "1", "name": "You", "hero": hero, "test": "1", "skip-vote": "1"}
	screen.add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.ui.play(port)
	Engine.max_fps = 0
	while not Session.local or not Session.server:
		await get_tree().process_frame
	brain = Brain.new()
	brain.nav = main.game.bots.nav
	brain.others = func() -> Array: return Session.players.values()
	Session.local_brain = func(p: Node, c: RefCounted) -> void:
		if not main.game.bots.brains.has(p.id):
			brain.goal = p.global_position
			main.game.bots.brains[p.id] = brain
		brain.think(p, c)
	Session.local.brain = Session.local_brain # they came in before there was a brain to give them
	Session.server.acted.connect(func(i: Dictionary) -> void: _note(str(i.ability)))
	Session.player_died.connect(func(_v: int, _k: int) -> void: _note("death"))
	await get_tree().create_timer(4.0).timeout
	_strip()
	began = _now()


func _strip() -> void:
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		if "shadows" in off:
			l.shadow_enabled = false
	if "bodies" in off:
		for p: Node in Session.players.values():
			p.view.hide()
	if "hud" in off:
		main.ui.hide()
	if "fx" in off:
		for e: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			for k in ["ssao_enabled", "ssil_enabled", "glow_enabled", "volumetric_fog_enabled", "sdfgi_enabled", "ssr_enabled"]:
				e.environment.set(k, false)


func _now() -> float:
	return Time.get_ticks_usec() / 1e6


func _note(what: String) -> void:
	acts.append([_now(), what])


func _process(_dt: float) -> void:
	var t := Time.get_ticks_usec()
	if began > 0.0:
		var rid := screen.get_viewport_rid()
		frames.append([(t - _last) / 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(rid), _now()])
		if _now() - began > seconds:
			_finish()
	_last = t


func _finish() -> void:
	began = -1.0
	var out := {frames = frames.size(), off = ",".join(off)}
	var names := ["frame", "scripts", "ticks", "draw_cpu", "gpu"]
	for i in 5:
		var v := frames.map(func(f: Array) -> float: return f[i])
		v.sort()
		out[names[i]] = [v[v.size() / 2], v[v.size() * 95 / 100], v[v.size() * 99 / 100], v[-1]].map(func(x: float) -> float: return snappedf(x, 0.01))
		print("%-9s middle %6.2f   95%% %6.2f   99%% %6.2f   worst %7.2f ms" % [names[i], out[names[i]][0], out[names[i]][1], out[names[i]][2], out[names[i]][3]])
	out.over_16 = frames.filter(func(f: Array) -> bool: return f[0] > 16.7).size()
	out.draws = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	out.tris = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	out.nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var worst := frames.duplicate()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in worst.slice(0, 12):
		var near := acts.filter(func(a: Array) -> bool: return a[0] <= f[5] and a[0] > f[5] - 0.25).map(func(a: Array) -> String: return a[1])
		print("slow %6.1f ms (scripts %.1f, ticks %.1f, draw %.1f, gpu %.1f) after %s" % [f[0], f[1], f[2], f[3], f[4], near])
	print("RESULT ", JSON.stringify(out))
	Session.leave()
	get_tree().quit()
