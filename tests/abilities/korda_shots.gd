extends "res://tests/abilities/shots.gd"
## Pictures of what Korda does, through their own eyes and through an enemy's, to screens/korda/. Needs a window:
##   tests/motion/window.sh 110 <log> --audio-driver Dummy res://tests/abilities/korda_shots.tscn [-- own | enemy | far | hill]
## own: theirs; enemy: what one shot at sees; far: an enemy at 20 m and the echo, dome and grey; hill: on the other map.

const OUT := "res://screens/korda/"
const Heroes := preload("res://heroes/list.gd")
const State := preload("res://abilities/korda_state.gd")
const Ground := preload("res://abilities/ground.gd")
const Marks := preload("res://abilities/korda_marks.gd")

var K: int = Heroes.find("korda")
var base := YARD
var fwd := Vector3(0, 0, -1)
var side := Vector3(1, 0, 0)
var prefix := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	var hill := "hill" in OS.get_cmdline_user_args()
	main.options = {"map": "hill" if hill else "city", "scripted": "1", "name": "You"}
	screen.add_child(main)
	Session.local_brain = _brain
	_go(hill)


func _go(hill: bool) -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	main.ui.play(8939)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	main.game.rules.time_left = 0.05
	await _ticks(60)
	main.game.rules.time_left = 100000.0
	var me: Player = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
	var foes := bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	var mates := bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	for p: Player in bots:
		_put(p, 0, YARD + Vector3(30, 0, -20 + p.slot * 2), YARD)
	if hill:
		prefix = "hill_"
		_find_hill()
	var only := OS.get_cmdline_user_args()
	if hill:
		await _own_first(me, foes, mates)
		await _far_eyes(me, foes, mates)
	elif "own" in only:
		await _own_first(me, foes, mates)
		await _own_far(me, foes, mates)
	elif "enemy" in only:
		await _their_eyes(me, foes, mates)
	elif "far" in only:
		await _far_eyes(me, foes, mates)
	Session.leave()
	get_tree().quit()


## A level stretch of the hill with 22 m to see along.
func _find_hill() -> void:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for spot: Vector3 in MapData.terrain.stands():
		if MapData.kept(spot):
			continue
		for i in 8:
			var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
			var to := Ground.ray(space, spot + w * 20.0 + Vector3(0, 4, 0), spot + w * 20.0 + Vector3(0, -4, 0))
			if to and absf(to.position.y - spot.y) < 1.0 and Ground.ray(space, spot + Vector3(0, 1.0, 0), to.position + Vector3(0, 1.0, 0)).is_empty() \
					and Ground.ray(space, spot + w.cross(Vector3.UP) * 3.0 + Vector3(0, 1, 0), to.position + w.cross(Vector3.UP) * 3.0 + Vector3(0, 1, 0)).is_empty():
				base = spot
				fwd = w
				side = w.cross(Vector3.UP)
				return


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(OUT + prefix + shot + ".png")
	print("saved ", prefix + shot)


func at(d: float, across := 0.0, up := 0.0) -> Vector3:
	var p := base + fwd * d + side * across
	if MapData.terrain:
		var hit := Ground.ray(main.get_world_3d().direct_space_state, p + Vector3(0, 4, 0), p + Vector3(0, -4, 0))
		if hit:
			p.y = hit.position.y
	return p + Vector3(0, up, 0)


func _turn(p: Player, far: bool) -> void:
	p.kit.memory[State.SIDE] = 1 if far else 0


func _clear(foes: Array, mates: Array) -> void:
	Session.things.all.clear()
	var i := 0
	for p: Player in foes + mates:
		_put(p, 0, base - fwd * 25.0 + side * (i * 2.0 - 9.0), base)
		i += 1
	await _ticks(2)


func _own_first(me: Player, foes: Array, mates: Array) -> void:
	await _clear(foes, mates)
	_put(me, K, at(0), at(10, 0, 1.3))
	_put(foes[0], 0, at(8), at(0, 0, 1.4))
	await _ticks(220) # the round's banner goes
	await _save("own_01_thread_idle")
	await _press(me, Command.FIRE, 1)
	await _ticks(4)
	await _save("own_02_needle")
	keys[me.id] = Command.FIRE
	await _ticks(36)
	await _save("own_03_needles_tie")
	keys[me.id] = 0
	await _ticks(20)
	await _save("own_04_tied")
	await _press(me, Command.RELOAD)
	await _ticks(30)
	await _save("own_05_rewinding")
	await _ticks(90)
	aims[me.id] = at(6)
	keys[me.id] = Command.ABILITY_1
	await _ticks(20)
	await _save("own_06_loop_aim")
	keys[me.id] = 0
	await _ticks(8)
	await _save("own_07_loop_thrown")
	await _ticks(24)
	await _save("own_08_loop_winding")
	_put(foes[0], 0, at(7, 2.0), at(0, 0, 1.4))
	aims[me.id] = at(6, 0, 0.3)
	await _ticks(24)
	await _save("own_09_loop_catch")
	await _ticks(40)
	await _save("own_10_loop_playing")
	walks[me.id] = fwd
	await _ticks(50)
	walks.clear()
	await _save("own_11_in_loop")


func _own_far(me: Player, foes: Array, mates: Array) -> void:
	await _clear(foes, mates)
	_put(me, K, at(0), at(10, 0, 1.3))
	_put(foes[0], 0, at(3.2), at(0, 0, 1.4))
	await _ticks(20)
	await _press(me, Command.ALT)
	await _ticks(5)
	await _save("own_12_flip_windup")
	await _ticks(10)
	await _save("own_13_flip_far")
	await _ticks(30)
	await _save("own_14_lash_idle")
	_put(foes[0], 0, at(9), at(0, 0, 1.4))
	aims[me.id] = at(9, 0, 1.2)
	await _press(me, Command.FIRE, 1)
	await _ticks(5)
	await _save("own_15_lash_windup")
	await _ticks(3)
	await _save("own_16_lash_flying")
	await _ticks(8)
	await _save("own_17_lash_hit")
	await _ticks(60)
	_put(foes[0], 0, at(12, 2.0), at(0, 0, 1.4))
	_put(foes[1], 0, at(12, 3.5), at(0, 0, 1.4))
	await _ticks(200)
	_put(foes[0], 0, at(14), at(0, 0, 1.4))
	await _ticks(30)
	aims[me.id] = at(14, 0, 1.2)
	await _press(me, Command.ABILITY_2)
	await _ticks(10)
	await _save("own_18_playback_wind")
	await _ticks(10)
	await _save("own_19_strip")
	await _ticks(40)
	aims[me.id] = at(12.5, 1.8, 1.1)
	await _ticks(10)
	await _save("own_20_echo")
	await _press(me, Command.FIRE, 1)
	await _ticks(18)
	await _save("own_21_echo_shot")
	await _ticks(200)
	await _clear(foes, mates)
	_put(me, K, at(0), at(10, 0, 1.3))
	_turn(me, true)
	await _ticks(20)
	await _press(me, Command.ALT)
	await _ticks(20)
	await _save("own_22_flip_first_guard")
	me.kit.charge = me.hero.charge
	await _ticks(20)
	await _press(me, Command.ULTIMATE)
	await _ticks(50)
	await _save("own_23_reel_windup")
	await _ticks(44)
	await _save("own_24_reel_open")
	_put(foes[0], 0, at(8), at(0, 0, 1.4))
	aims[me.id] = at(8, 0, 1.2)
	await _ticks(30)
	await _save("own_25_in_dome")
	keys[me.id] = Command.FIRE
	await _ticks(20)
	await _save("own_26_dome_lash")
	keys[me.id] = 0


## What the one Korda shoots sees: `me` is the enemy.
func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	await _clear(foes, mates)
	var k: Player = foes[0]
	_put(me, 0, at(6), at(0, 0, 1.2))
	_put(k, K, at(0), at(6, 0, 1.2))
	await _ticks(220) # the round's banner goes
	await _save("enemy_01_thread_side")
	aims[k.id] = at(0, 9, 1.0)
	await _ticks(25)
	await _save("enemy_02_thread_profile")
	aims[k.id] = at(-9, 0, 1.0)
	await _ticks(25)
	await _save("enemy_03_back")
	aims[k.id] = at(6, 0, 1.0)
	await _ticks(20)
	keys[k.id] = Command.FIRE
	await _ticks(12)
	await _save("enemy_04_needles")
	await _ticks(30)
	keys[k.id] = 0
	await _ticks(16)
	await _save("enemy_05_tied_me")
	_put(mates[0], 0, at(3, 2.5), at(0, 0, 1.2))
	keys[k.id] = 0
	await _ticks(100)
	aims[k.id] = at(4.5)
	keys[k.id] = Command.ABILITY_1
	await _ticks(10)
	keys[k.id] = 0
	await _ticks(14) # it leaves their hand where they aimed
	aims[k.id] = at(6, 0, 1.0)
	await _save("enemy_06_loop_thrown")
	await _ticks(16)
	await _save("enemy_07_loop_winding")
	await _ticks(30)
	await _save("enemy_08_loop_caught_me")
	await _ticks(50)
	await _save("enemy_09_loop_playing")
	Session.things.all.clear()
	await _ticks(30)
	_put(me, 0, at(3.0), at(0, 0, 1.2))
	_put(k, K, at(0), at(6, 0, 1.2))
	await _ticks(20)
	await _press(k, Command.ALT)
	await _ticks(8)
	await _save("enemy_10_flip_wind")
	await _ticks(7)
	await _save("enemy_11_flip_push")
	await _ticks(40)
	_put(me, 0, at(6), at(0, 0, 1.2))
	await _ticks(20)
	await _save("enemy_12_lash_side")
	aims[k.id] = at(0, 9, 1.0)
	await _ticks(25)
	await _save("enemy_13_lash_profile")
	walks[k.id] = side
	await _ticks(16)
	await _save("enemy_14_lash_running")
	walks.clear()
	_put(k, K, at(0), at(6, 0, 1.2))
	_turn(k, true)
	await _ticks(30)
	await _press(k, Command.FIRE, 1)
	await _ticks(5)
	await _save("enemy_15_lash_windup")
	await _ticks(5)
	await _save("enemy_16_lash_flying")
	await _ticks(10)
	await _save("enemy_17_torn_me")
	await _ticks(120)
	_put(me, 0, at(9), at(0, 0, 1.2))
	await _ticks(230)
	_put(k, K, at(0), at(9, 0, 1.2))
	_turn(k, true)
	await _ticks(20)
	await _press(k, Command.ABILITY_2)
	await _ticks(10)
	await _save("enemy_18_playback_wind")
	await _ticks(30)
	_put(me, 0, at(9, 1.2), at(8, -1.5, 1.0))
	await _ticks(20)
	await _save("enemy_19_my_echo")
	aims[k.id] = at(9, 0, 1.2)
	await _press(k, Command.FIRE, 1)
	await _ticks(20)
	await _save("enemy_20_echo_hurts_me")


## At twenty metres, and the last reel.
func _far_eyes(me: Player, foes: Array, mates: Array) -> void:
	await _clear(foes, mates)
	var k: Player = foes[0]
	var two: Player = foes[1]
	_put(me, 0, at(20), at(0, 0, 1.0))
	_put(k, K, at(0, -1.8), at(20, 0, 1.2))
	_put(two, K, at(0, 1.8), at(20, 0, 1.2))
	_turn(two, true)
	await _ticks(280) # the round's banner goes
	await _save("far_01_both_sides_20m")
	walks[k.id] = side * -1.0
	walks[two.id] = side
	await _ticks(20)
	await _save("far_02_running_20m")
	walks.clear()
	_put(two, 0, base - fwd * 20.0, base)
	_put(k, K, at(8), at(20, 0, 1.2))
	_put(me, 0, at(20), at(8, 0, 1.0))
	await _ticks(20)
	k.kit.charge = k.hero.charge
	await _press(k, Command.ULTIMATE)
	await _ticks(50)
	await _save("far_03_reel_windup")
	await _ticks(44)
	await _save("far_04_reel_opening_from_outside")
	await _ticks(30)
	await _save("far_05_dome_from_outside")
	_put(me, 0, at(15), at(8, 0, 1.0))
	await _ticks(20)
	await _save("far_06_grey")
	await _ticks(60)
	await _save("far_07_inside_dome")
	aims[me.id] = at(8, 0, 6.0)
	await _ticks(10)
	await _save("far_08_dome_above")
	aims[me.id] = at(8, 0, 1.0)
	await _ticks(300)
	await _save("far_09_dome_ending")
