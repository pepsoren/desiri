extends Node
## A host whose window nobody sees keeps the match going at 60 ticks. Needs a real window, which
## tools/window_m.sh puts on a hidden workspace:
##   tools/window_m.sh 45 <log> res://tests/main/hidden_test.tscn

const MAIN := preload("res://main/main.tscn")
const PATH := "user://hidden_test.cfg"

var main: Node3D
var failed := 0
var ticked := 0


func say(text: String) -> void:
	printerr(text) # not held back in a buffer if the window is closed on us


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	say(("  ok    " if ok else "  FAIL  ") + what)


## Real seconds: a SceneTreeTimer counts a slow frame as an eighth of a second at most.
func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


## Ticks the match really ran, and turns of the main loop, a second.
func _count() -> Vector2i:
	var tick := ticked
	var frame := Engine.get_process_frames()
	var from := Time.get_ticks_msec()
	await _wait(4.0)
	var seconds := (Time.get_ticks_msec() - from) / 1000.0
	return Vector2i(roundi((ticked - tick) / seconds), roundi((Engine.get_process_frames() - frame) / seconds))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	NetworkTime.on_tick.connect(func(_d: float, _t: int) -> void: ticked += 1)
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "Host"}
	add_child(main)
	var ui = main.ui
	await _wait(0.5)
	main.game.bot_count = 3
	ui.play(8707)
	await _wait(1.0)

	# the player's own V-sync (on), and nobody watching for a hidden window
	ui.settings.path = PATH
	ui.settings.vsync = "on"
	ui.settings.fps_cap = 240
	ui.apply.apply("vsync")
	ui.apply.set_process(false)
	await _wait(1.0)
	var got := await _count()
	say("  before: V-sync on, window hidden (it says focused: %s): %d ticks and %d frames a second" % [DisplayServer.window_is_focused(), got.x, got.y])

	# as the game runs for a player
	ui.settings.keep = true
	ui.apply.set_process(true)
	await _wait(3.0)
	got = await _count()
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED and Engine.max_fps == 60, "a window that is not shown drops V-sync and is held to 60")
	check(got.x >= 57 and got.y >= 50, "the match goes on: %d ticks and %d frames a second" % [got.x, got.y])
	ui.apply.set_process(false)
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED and Engine.max_fps == 240, "looked at again: the player's V-sync and limit are back")
	ui.apply.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "focus gone: off at once")

	ui.settings.keep = false
	Session.leave()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	say("hidden: %s" % ("all passed" if not failed else "%d failed" % failed))
	get_tree().quit(1 if failed else 0)
