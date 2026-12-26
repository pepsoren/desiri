extends "res://tests/abilities/shots.gd"
## Pictures of what Reva does, through his own eyes and through an enemy's, to screens/reva/. Needs a window:
##   tools/window_m.sh 90 <log> --audio-driver Dummy res://tests/abilities/reva_shots.tscn [-- own | enemy | pick]

const OUT := "res://screens/reva/"
const Heroes := preload("res://heroes/list.gd")

var R: int = Heroes.find("reva")


func _save(shot: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(OUT + shot + ".png")
	print("saved ", shot)


func _run() -> void:
	if not "pick" in OS.get_cmdline_user_args():
		super._run()
		return
	screen.size = Vector2i(1920, 1080) # the size the menus are drawn for
	await get_tree().create_timer(1.0).timeout
	main.ui.play(8937)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	var pick: Control = main.ui._vote
	pick.doors[R].pressed.emit()
	await _ticks(30)
	await _save("pick_01_doors")
	pick.abilities_wanted.emit()
	await _ticks(60)
	await _save("pick_02_abilities")
	Session.leave()
	get_tree().quit()


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	var reset := func() -> void:
		Session.things.all.clear()
		_put(me, R, YARD + Vector3(0, 0, 3), YARD + Vector3(0, 1.2, -8))
		_put(foes[0], 0, YARD + Vector3(-1.2, 0, -5), YARD + Vector3(0, 1.4, 3))
		_put(foes[1], 0, YARD + Vector3(3.0, 0, -9), YARD + Vector3(0, 1.4, 3))
		_put(mates[0], 0, YARD + Vector3(-5, 0, 6), YARD + Vector3(-5, 1.4, -20))
	reset.call()
	await _ticks(40)
	await _save("own_01_idle")
	await _press(me, Command.FIRE)
	await _ticks(3)
	await _save("own_02_throw")
	await _ticks(9)
	await _save("own_03_blade_leaving")
	await _ticks(22)
	await _save("own_04_blade_far")
	await _ticks(20)
	await _save("own_05_blade_coming")
	while me.kit.shown() & 1:
		await get_tree().process_frame
	await _ticks(5)
	await _save("own_06_caught")
	await _ticks(60)
	reset.call()
	await _ticks(20)
	walks[me.id] = Vector3(0, 0, -1)
	await _press(me, Command.ALT, 4)
	await _ticks(3)
	await _save("own_07_dash")
	walks.clear()
	await _ticks(30)
	reset.call()
	await _ticks(20)
	await _press(me, Command.ABILITY_1)
	walks[me.id] = Vector3(0, 0, -1)
	await _ticks(25)
	await _save("own_08_rush")
	walks.clear()
	await _ticks(250)
	reset.call()
	await _ticks(20)
	await _press(me, Command.ULTIMATE)
	await _ticks(18)
	await _save("own_09_unseen_windup")
	await _ticks(70)
	await _save("own_10_unseen")


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	var reva: Player = foes[0]
	var reset := func() -> void:
		Session.things.all.clear()
		_put(me, 0, YARD + Vector3(0, 0, -3.6), YARD + Vector3(0, 1.1, 0))
		_put(reva, R, YARD, YARD + Vector3(0, 1.5, -9))
		_put(foes[1], 0, YARD + Vector3(5, 0, 6), YARD + Vector3(5, 1.4, -9))
		_put(mates[0], 0, YARD + Vector3(-6, 0, -4), YARD)
	reset.call()
	await _ticks(40)
	await _save("enemy_01_idle")
	aims[reva.id] = YARD + Vector3(9, 1.5, 0)
	await _ticks(20)
	await _save("enemy_02_side")
	_put(me, 0, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.1, 0))
	aims[reva.id] = YARD + Vector3(1.5, 1.5, -9)
	await _ticks(20)
	await _press(reva, Command.FIRE)
	await _ticks(4)
	await _save("enemy_03_throw")
	await _ticks(12)
	await _save("enemy_04_blade_coming")
	await _ticks(34)
	await _save("enemy_05_blade_going_home")
	await _ticks(80)
	reset.call()
	_put(me, 0, YARD + Vector3(3, 0, -12), YARD + Vector3(0, 1.1, -5))
	await _ticks(20)
	walks[reva.id] = Vector3(0, 0, -1)
	await _ticks(20)
	await _save("enemy_06_running")
	await _press(reva, Command.ALT, 4)
	await _ticks(4)
	await _save("enemy_07_dash")
	walks.clear()
	await _ticks(40)
	reset.call()
	_put(me, 0, YARD + Vector3(6, 0, -5), YARD + Vector3(0, 1.1, -3))
	await _ticks(20)
	await _press(reva, Command.ABILITY_1)
	walks[reva.id] = Vector3(0, 0, -1)
	await _ticks(30)
	await _save("enemy_08_rush")
	walks.clear()
	await _ticks(250)
	reset.call()
	_put(me, 0, YARD + Vector3(0, 0, -8), YARD + Vector3(0, 1.0, 0))
	await _ticks(20)
	await _press(reva, Command.ULTIMATE)
	await _ticks(18)
	await _save("enemy_09_unseen_windup")
	await _ticks(60)
	await _save("enemy_10_unseen_at_8m")
	_put(me, 0, YARD + Vector3(0, 0, -2.6), YARD + Vector3(0, 1.0, 0))
	await _ticks(30)
	await _save("enemy_11_shimmer_close")
	_put(me, 0, YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1.0, 0))
	await _ticks(10)
	aims[me.id] = reva.global_position + Vector3(0, 1.0, 0)
	keys[me.id] = Command.FIRE
	await _ticks(14)
	keys[me.id] = 0
	await _save("enemy_12_hurt_shows")
	await _ticks(60)
	# one of my own crew, unseen, as I see them
	reset.call()
	_put(me, 0, YARD + Vector3(0, 0, -3.6), YARD + Vector3(0, 1.1, 0))
	_put(mates[0], R, YARD + Vector3(0.6, 0, -0.5), YARD + Vector3(0, 1.4, -9))
	_put(reva, 0, YARD + Vector3(9, 0, 8), YARD)
	await _ticks(20)
	await _press(mates[0], Command.ULTIMATE)
	await _ticks(60)
	await _save("friend_01_unseen")
