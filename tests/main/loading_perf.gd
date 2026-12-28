extends Node
## Frame times of the first minute of a match, in a real window: what hitches, and how long it took to get in.
## A hosted match with bots, the vote skipped, this player carried to wherever the fighting is.
##   tools/window.sh 100 <log> --audio-driver Dummy res://tests/main/loading_perf.tscn -- [--seconds=60] [--map=hill]
## For a cold shader cache give the run its own XDG_DATA_HOME, and the driver its own cache.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")

var seconds := 60.0
var map_key := "hill"
var main: Node3D
var frames: Array = [] # [seconds since in, ms]
var _last := 0
var _asked := 0
var _in := -1
var _moved := 0.0
var _comp := []
var _loading := [] # ms of the frames before being in


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		if a.begins_with("--map="):
			map_key = a.get_slice("=", 1)
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": map_key, "scripted": "1", "loading": "1", "name": "Perf"}
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	for i in 120: # behind the menu, as somebody would be
		await get_tree().process_frame
	main.game.test.skip_vote = true
	_asked = Time.get_ticks_usec()
	main.ui.play(8877, "127.0.0.1")


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	if _asked == 0:
		return
	var loading: Variant = main.ui.get("loading")
	if _in < 0:
		if Session.local and not main.game.state.is_empty() and not (loading != null and loading.up):
			_in = now
		else:
			_loading.append(ms)
		return
	var t := (now - _in) / 1e6
	frames.append([t, ms, main.game.state.get("phase", -1)])
	var comp := [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)]
	if ms > 35.0:
		print("SLOW %.0f ms at %.2f phase %d compiled %s -> %s hero %s nodes %d" % [ms, t, main.game.state.get("phase", -1), _comp, comp, Session.local.hero.key, get_tree().get_node_count()])
	_comp = comp
	_drive(t)
	if t >= seconds:
		_report()
		_asked = 0
		Session.leave()
		get_tree().quit()


## Every few seconds near an enemy, looking at them.
func _drive(t: float) -> void:
	var me: Player = Session.local
	if not me or t - _moved < 3.0 or main.game.rules.phase != RoundRules.Phase.PLAY:
		return
	_moved = t
	for q: Player in Session.players.values():
		if q.crew != me.crew and q.alive:
			var off := Vector3(8, 0, 0).rotated(Vector3.UP, t)
			var at := q.global_position + off
			var to := -off
			if me.alive:
				me.place(at, atan2(-to.x, -to.z))
			return


func _report() -> void:
	var all := frames.map(func(f: Array) -> float: return f[1])
	all.sort()
	var worst := frames.duplicate()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var over := func(ms: float) -> int: return all.filter(func(f: float) -> bool: return f > ms).size()
	var load_ms := 0.0
	var load_worst := 0.0
	for f: float in _loading:
		load_ms += f
		load_worst = maxf(load_worst, f)
	print("LOADING %.1f s until in, worst frame while waiting %.0f ms" % [load_ms / 1000.0, load_worst])
	print("FRAMES %d in %.0f s: median %.1f ms, 99%% %.1f, 99.9%% %.1f, worst %.0f; over 33 ms: %d, over 50: %d, over 100: %d" % [all.size(), seconds,
			all[all.size() / 2], all[int(all.size() * 0.99)], all[int(all.size() * 0.999)], all[-1], over.call(33.0), over.call(50.0), over.call(100.0)])
	var phases := {}
	for f: Array in frames: # what is on the screen differs from phase to phase, and so does its cost
		phases.get_or_add(f[2], []).append(f[1])
	for ph: int in phases:
		phases[ph].sort()
		print("PHASE %d: %.0f s, median %.1f ms" % [ph, phases[ph].reduce(func(a: float, b: float) -> float: return a + b) / 1000.0, phases[ph][phases[ph].size() / 2]])
	var first := frames.filter(func(f: Array) -> bool: return f[0] < 5.0 and f[1] > 33.0).size()
	print("FIRST5S over 33 ms: %d" % first)
	print("WORST ", worst.slice(0, 12).map(func(f: Array) -> String: return "%.0fms@%.1fs" % [f[1], f[0]]))
