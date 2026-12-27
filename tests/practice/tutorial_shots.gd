extends Node
## A picture of every step of the tutorial, 1920x1080, to --out=FOLDER, and of the menu after it and after
## the yard. Needs a window:
##   tests/motion/window.sh 120 <log> --audio-driver Dummy res://tests/practice/tutorial_shots.tscn -- --out=/path

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Yard := preload("res://map/yard/yard.gd")
const Tutorial := preload("res://main/tutorial.gd")

var main: Node3D
var screen: SubViewport
var folder := ""
var aim := Vector3(0, 1.5, 0)
var keys := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			folder = a.get_slice("=", 1) + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.msaa_3d = Viewport.MSAA_4X
	screen.use_debanding = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": "hill", "scripted": "1", "tutorial": "1", "name": "You"}
	Session.local_brain = _brain
	screen.add_child(main)
	_run()


func _brain(p: Player, c: Command) -> void:
	c.aim_at(p.eye(), aim)
	c.buttons = keys


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(folder + shot + ".png")
	print("saved ", shot)


func _stand(at: Vector3, look: Vector3, wait := 0.8) -> void:
	keys = 0
	Session.local.place(at + Vector3(0, 0.03, 0), atan2(-(look.x - at.x), -(look.z - at.z)))
	aim = look
	await _wait(wait)


func _tut() -> Tutorial:
	return main.game.practice as Tutorial


func _to(step: String) -> void:
	keys = 0
	while _tut().step_name() != step:
		_tut().skip()
		await _wait(0.1)
	await _wait(0.6)


func _target() -> Player:
	for id in _tut().targets:
		if Session.players[id].alive:
			return Session.players[id]
	return null


func _press(slot: int, held: float) -> void:
	keys = Kit.BUTTONS[slot]
	await _wait(held)
	keys = 0


func _key(event: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = event
		e.pressed = down
		main.ui._input(e)
	await _wait(0.2)


func _run() -> void:
	await _wait(2.5)
	await _stand(Vector3(-27.3, 1.2, 0), Vector3(-19, 0.8, 4))
	await _save("01_walk")

	await _to("jump")
	await _stand(Vector3(-17.5, Yard.RUN_TOP, 21), Vector3(-10, 1.6, 21))
	await _save("02_jump")

	await _to("wall")
	await _stand(Vector3(13.5, 0, 18.2), Vector3(21, 2.2, 19.2))
	await _save("03_wall")
	await _wait(12.5) # and as it says it to someone stuck
	await _save("03_wall_stuck")

	await _to("shoot")
	await _stand(Vector3(14.5, 0, 17), Vector3(14.5, 0.9, 6), 1.0)
	await _save("04_shoot")
	aim = _target().center()
	keys = Command.FIRE
	await _wait(0.12)
	await _save("04_shoot_fire")
	await _wait(1.2)
	keys = 0

	await _to("frost")
	await _stand(Vector3(17, 0, 1), Vector3(9.5, 0.05, 0.5))
	keys = Kit.BUTTONS[Kit.ALT]
	await _wait(0.8)
	await _save("05_frost_aim")
	keys = 0
	for i in 40:
		if _tut().due >= 0:
			break
		await _wait(0.1)
	await _wait(0.25)
	await _save("05_frost_done")

	await _to("drain")
	await _stand(Vector3(21, 0, 6.5), Tutorial.DRAINED + Vector3(0, 1.0, 0), 1.0)
	await _save("06_drain")
	aim = _target().center()
	await _press(Kit.ONE, 0.1)
	await _wait(0.75)
	await _save("06_drain_flying")

	await _to("ult")
	await _stand(Vector3(7, 0, 3), Yard.PIT + Vector3(0, 0.8, 0), 1.0)
	await _save("07_ult")
	await _press(Kit.ULTIMATE, 0.1)
	await _wait(2.6)
	await _save("07_ult_burst")

	await _to("capture")
	await _stand(Vector3(7, 0, 4), Vector3(0, 1.0, 0), 1.0)
	await _save("08_capture")
	await _stand(Vector3(3.2, 0, 3.2), Vector3(0, 0.9, 0), 2.4)
	await _save("08_capture_bar")
	for i in 80:
		if _tut().due >= 0:
			break
		await _wait(0.1)
	await _wait(0.3)
	await _save("08_capture_done")

	await _to("haul")
	await _stand(Vector3(3, 0, 3.0), Vector3(-18, 0.8, 0), 0.4)
	keys = Command.FORWARD
	aim = Vector3(-18, 1.2, 1.5)
	await _wait(0.55)
	keys = 0
	for i in 3:
		keys = Command.FORWARD
		await _wait(0.2)
		keys = 0
		await _wait(0.9)
	aim = _tut().rules.cart_pos + Vector3(-4, 0.9, 0)
	await _wait(0.3)
	await _save("09_haul")

	await _to("thief")
	await _stand(Vector3(-11, 0, 4), Vector3(1, 1.0, 0.4), 1.5)
	await _save("10_thief")

	await _to("shop")
	await _stand(Vector3(-20, 0, 3), Vector3(0, 1.0, 0), 0.8)
	await _save("11_shop_line")
	await _key("shop")
	await _wait(0.4)
	await _save("11_shop_open")
	await _key("slot_1")
	await _key("slot_1")
	await _wait(0.3)
	await _save("11_shop_bought")

	for i in 60:
		if _tut().step_name() == "end":
			break
		await _wait(0.1)
	await _wait(0.6)
	await _save("12_end")

	# the menu's picture again, from the tutorial and from the yard
	await main.game.flow.leave()
	await _wait(3.5)
	await _save("13_menu_after_tutorial")
	main.ui._menu.solo_button.pressed.emit()
	await _wait(0.6)
	await _save("14_menu_solo")
	main.ui._menu.close_boxes()
	main.ui.yard("")
	await _wait(2.0)
	await main.game.flow.leave()
	await _wait(3.5)
	await _save("15_menu_after_yard")
	print("done")
	Session.leave()
	get_tree().quit()
