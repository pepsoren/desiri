extends "res://tests/abilities/shots.gd"
## Pictures of what Koshen puts in the world and on the screen, through their own eyes and through an
## enemy's, to screens/koshen/. Needs a window:
##   tools/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/koshen_shots.tscn [-- own | enemy]

const OUT := "res://screens/koshen/"
const Heroes := preload("res://heroes/list.gd")

var K: int = Heroes.find("koshen")


func _save(shot: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(OUT + shot + ".png")
	print("saved ", shot)


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	var down := YARD + Vector3(0, 0, -8)
	var reset := func() -> void:
		Session.things.all.clear()
		_put(me, K, YARD + Vector3(0, 0, 3), down)
		_put(foes[0], 0, YARD + Vector3(-2.5, 0, -10), YARD + Vector3(0, 1.4, 0))
		_put(foes[1], 0, YARD + Vector3(3.0, 0, -13), YARD + Vector3(0, 1.4, 0))
		_put(mates[0], 0, YARD + Vector3(-4, 0, 6), YARD + Vector3(-4, 1.4, -20))
	reset.call()
	await _ticks(30)
	keys[me.id] = Command.ABILITY_2
	await _ticks(25)
	await _save("own_01_dig_aim")
	aims[me.id] = YARD + Vector3(-14, 0, 3) # by the spawn room: not there
	await _ticks(15)
	await _save("own_02_dig_aim_refused")
	aims[me.id] = down
	await _ticks(10)
	keys[me.id] = 0
	await _ticks(34)
	aims[me.id] = YARD + Vector3(0, 0, 0.5)
	await _ticks(12)
	await _save("own_03_digging")
	await _ticks(30)
	aims[me.id] = YARD + Vector3(0, 0, -2)
	await _ticks(10)
	await _save("own_04_holes_open")
	await _press(me, Command.JUMP)
	while me.kit.under == 0:
		await get_tree().process_frame
	await _ticks(10)
	await _save("own_05_under")
	while me.kit.under > 0:
		await get_tree().process_frame
	await _ticks(400)
	reset.call()
	await _ticks(20)
	aims[me.id] = foes[0].global_position + Vector3(0, 1.3, 0)
	await _press(me, Command.ALT)
	await _ticks(10)
	await _save("own_06_rubble_in_hand")
	await _ticks(17)
	await _save("own_07_rubble_flying")
	await _ticks(60)
	reset.call()
	aims[me.id] = YARD + Vector3(0, 0.3, -9)
	await _ticks(20)
	await _press(me, Command.ABILITY_1)
	walks[foes[0].id] = Vector3(1, 0, 0)
	_put(foes[1], 0, Vector3(-55, 0, -15.1), YARD) # behind a wall
	await _ticks(45)
	walks[foes[1].id] = Vector3(0, 0, 1)
	await _save("own_08_listening")
	aims[me.id] = Vector3(-55, 1.0, -15.1)
	walks[foes[0].id] = Vector3(-1, 0, 0)
	await _ticks(36)
	await _save("own_09_ripples")
	walks.clear()
	await _ticks(200)
	reset.call()
	aims[me.id] = YARD + Vector3(0, 0, -10)
	await _ticks(20)
	_put(foes[0], 0, YARD + Vector3(-1.5, 0, -10), YARD + Vector3(0, 1.4, 0))
	keys[me.id] = Command.ULTIMATE
	await _ticks(25)
	await _save("own_10_cave_aim")
	keys[me.id] = 0
	await _ticks(80)
	await _save("own_11_cave_cracking")
	await _ticks(55)
	await _save("own_12_cave_dropped_and_held")
	await _ticks(260)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	var koshen: Player = foes[0]
	var reset := func() -> void:
		Session.things.all.clear()
		_put(me, 0, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 0.6, -2))
		_put(koshen, K, YARD + Vector3(0, 0, 2), YARD + Vector3(0, 0, -6))
		_put(foes[1], 0, YARD + Vector3(-5, 0, 7), YARD + Vector3(0, 1.4, -9))
		_put(mates[0], 0, YARD + Vector3(-4, 0, -11), YARD)
	reset.call()
	await _ticks(30)
	await _press(koshen, Command.ABILITY_2, 6)
	await _ticks(30)
	await _save("enemy_01_digging_both_ends")
	await _ticks(45)
	await _save("enemy_02_holes_open")
	aims[me.id] = YARD + Vector3(0, 0.3, -6)
	_put(koshen, K, YARD + Vector3(0, 0, 4.0), YARD)
	walks[koshen.id] = Vector3(0, 0, -1)
	while koshen.kit.under == 0:
		await get_tree().process_frame
	walks.clear()
	await _ticks(20)
	await _save("enemy_03_knock_at_exit")
	await _ticks(300)
	reset.call()
	aims[me.id] = koshen.global_position + Vector3(0, 1.2, 0)
	await _ticks(20)
	aims[koshen.id] = me.global_position + Vector3(0, 1.4, 0)
	await _press(koshen, Command.ALT)
	await _ticks(32)
	await _save("enemy_04_rubble_coming")
	await _ticks(60)
	reset.call()
	_put(koshen, K, YARD + Vector3(0, 0, 0), me.global_position)
	await _ticks(20)
	await _press(koshen, Command.ABILITY_1)
	await _ticks(60)
	await _save("enemy_05_listened_for")
	await _ticks(200)
	reset.call()
	aims[me.id] = YARD + Vector3(0, 0, -4)
	aims[koshen.id] = me.global_position
	await _ticks(20)
	await _press(koshen, Command.ULTIMATE, 6)
	await _ticks(80)
	await _save("enemy_06_cave_cracking_under_me")
	await _ticks(60)
	await _save("enemy_07_held")
	await _ticks(20)
	aims[me.id] = me.global_position + Vector3(0.1, 0, -1.2)
	await _ticks(10)
	await _save("enemy_08_held_looking_down")
	await _ticks(40)
	_put(me, 0, YARD + Vector3(0, 0, -17), YARD + Vector3(0, 0, -9))
	await _ticks(5)
	await _save("enemy_09_sunken")
	await _ticks(200)
	# another of mine held, seen from outside
	reset.call()
	_put(me, 0, YARD + Vector3(0, 0, -15), YARD + Vector3(0, 0.6, -9))
	_put(mates[0], 0, YARD + Vector3(0, 0, -9), YARD)
	aims[koshen.id] = YARD + Vector3(0, 0, -9)
	await _ticks(20)
	await _press(koshen, Command.ULTIMATE, 6)
	await _ticks(150)
	await _save("enemy_10_friend_held")
