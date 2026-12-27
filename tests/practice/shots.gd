extends Node
## Pictures of the practice yard, 1920x1080, to --out=FOLDER. Needs a window:
##   tests/motion/window.sh 90 <log> --audio-driver Dummy res://tests/practice/shots.tscn -- --out=/path [--only=a,b]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Yard := preload("res://map/yard/yard.gd")

var main: Node3D
var screen: SubViewport
var folder := ""
var only: PackedStringArray = []
var aim := Vector3(0, 1.5, 0)
var keys := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			folder = a.get_slice("=", 1) + "/"
		if a.begins_with("--only="):
			only = a.get_slice("=", 1).split(",")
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
	main.options = {"map": "hill", "scripted": "1", "practice": "1", "hero": "sunday", "name": "You"}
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


func _stand(hero: String, at: Vector3, look: Vector3, wait := 1.2) -> void:
	keys = 0
	main.game.practice.set_hero(hero)
	Session.local.place(at + Vector3(0, 0.03, 0), atan2(-(look.x - at.x), -(look.z - at.z)))
	aim = look
	await _wait(wait)


func _wants(shot: String) -> bool:
	return only.is_empty() or shot in only


## A picture from a camera of its own.
func _from(shot: String, at: Vector3, look: Vector3, fov := 70.0) -> void:
	if not _wants(shot):
		return
	var was := screen.get_camera_3d()
	var camera := Camera3D.new()
	camera.fov = fov
	screen.add_child(camera)
	camera.look_at_from_position(at, look)
	camera.make_current()
	main.ui.visible = false
	await _wait(0.4)
	await _save(shot)
	main.ui.visible = true
	was.make_current()
	camera.queue_free()


func _run() -> void:
	await _wait(2.5)
	var practice: Node = main.game.practice
	if _wants("entrance"):
		await _stand("sunday", Vector3(-27.3, 1.2, 0), Vector3(0, 0.6, -3))
		await _save("entrance")
	if _wants("lane"):
		await _stand("moda", Vector3(-20.5, 0, -16.2), Vector3(12, 1.0, -16.6))
		await _save("lane")
	if _wants("movement"):
		await _stand("reva", Vector3(3, 0, 6.5), Vector3(14, 1.8, 20))
		await _save("movement")
	if _wants("climb"):
		await _stand("reva", Vector3(10.5, 0, 17), Vector3(20, 2.6, 19.3))
		await _save("climb")
	if _wants("panel"):
		await _stand("merjensy", Vector3(-24.5, 0, 4), Vector3(-10, 1.0, 9))
		main.ui.yard_panel.open = true
		await _wait(0.6)
		await _save("panel")
		main.ui.yard_panel.open = false
	if _wants("fight"):
		practice.set_no_waits(true)
		practice.set_shooting(true)
		await _stand("azza", Vector3(7.5, 0, 5.5), Yard.PIT + Vector3(-0.8, 1.0, -0.8))
		keys = Command.FIRE
		await _wait(1.3)
		keys = 0
		await _wait(0.25)
		await _save("fight")
		practice.set_shooting(false)
		practice.set_no_waits(false)
	if _wants("friends"):
		await _wait(8.0)
		await _stand("merjensy", Vector3(-23.0, 0, 8.6), Vector3(-18.0, 1.0, 7.2))
		await _save("friends")
	if _wants("pit"):
		practice.set_cart(true)
		await _stand("sella", Vector3(3, 0, -4), Vector3(18, 1.0, 5), 2.5)
		await _save("pit")
		practice.set_cart(false)
	if _wants("dummy"):
		await _stand("ines", Vector3(-16.6, 0, -13.4), Vector3(-14, 1.1, -14))
		await _save("dummy")
	await _from("above", Vector3(-33, 36, 34), Vector3(0, -3, 0), 62.0)
	await _from("west", Vector3(-6, 5.0, 2), Vector3(-30, 2.0, -2), 75.0)
	await _from("corner", Vector3(-22, 2.0, 12), Vector3(-30, 1.0, 22), 75.0)
	print("done")
	Session.leave()
	get_tree().quit()
