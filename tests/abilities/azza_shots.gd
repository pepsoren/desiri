extends "res://tests/abilities/shots.gd"
## Pictures of what Azza does, through her own eyes and through an enemy's, on either map, to screens/azza/
## or screens/azza-hill/. Also the pick screen, her abilities page and the end screen. Needs a window:
##   tests/motion/window.sh 120 <log> --audio-driver Dummy res://tests/abilities/azza_shots.tscn [-- hill] [own | enemy | menus | moves]
## With `lejen` the menus are of him.
## `moves` is twelve moments of her as an enemy near her sees them, without anything over the picture.

const Heroes := preload("res://heroes/list.gd")
const Shown := preload("res://main/heroes_link.gd") # the pick screen counts from its own list
const MapData := preload("res://map/map_data.gd")
const Ground := preload("res://abilities/ground.gd")
const Tuning := preload("res://sim/tuning.gd")

var A: int = Heroes.find("azza")
var out := "res://screens/azza/"
var yard := YARD # where the pictures are taken


func _ready() -> void:
	var hill := "hill" in OS.get_cmdline_user_args()
	if hill:
		out = "res://screens/azza-hill/"
	DirAccess.make_dir_recursive_absolute(out)
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": "hill" if hill else "city", "scripted": "1", "name": "You"}
	screen.add_child(main)
	Session.local_brain = _brain
	_run()


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(out + shot + ".png")
	print("saved ", shot)


## The floor at `at`, on the hill; the city is flat.
func _floor(at: Vector3) -> float:
	if not MapData.terrain:
		return 0.0
	var space: PhysicsDirectSpaceState3D = Session.local.get_world_3d().direct_space_state
	var down := Ground.ray(space, Vector3(at.x, yard.y + 6.0, at.z), Vector3(at.x, yard.y - 8.0, at.z))
	return down.position.y if down else yard.y


## `v` from the yard: x and z along the ground, y above the floor there.
func _at(x: float, y: float, z: float) -> Vector3:
	var at := yard + Vector3(x, 0, z)
	at.y = _floor(at) + y
	return at


## A place on the hill with a clear, sloping stretch towards -z.
func _find_yard() -> void:
	if not MapData.terrain:
		return
	var space: PhysicsDirectSpaceState3D = Session.local.get_world_3d().direct_space_state
	var stands: PackedVector3Array = MapData.terrain.stands()
	var best := -1.0
	for i in range(0, stands.size(), 17):
		var from: Vector3 = stands[i]
		yard = from
		var rise := 0.0
		var clear := true
		for z: float in [-4.0, -9.0, -13.0]:
			for x: float in [-3.0, 0.0, 3.0]:
				var y := _floor(from + Vector3(x, 0, z))
				if absf(y - from.y) > 2.0 or Ground.ray(space, from + Vector3(0, 1.6, 0), Vector3(from.x + x, y + 1.2, from.z + z)):
					clear = false
					break
				rise = maxf(rise, absf(y - from.y))
			if not clear:
				break
		if clear and rise > best and rise < 1.6:
			best = rise
			yard = from
			if rise > 1.0:
				break
		else:
			yard = from
	print("yard ", yard, " rise ", best)


func _stage(me: Player, hers: Player, them: Player, mates: Array, foes: Array, from: Vector3, at: Vector3) -> void:
	Session.things.all.clear()
	var other: Player = them
	var look_at := at
	_put(hers, A, from, look_at)
	_put(other, 0, at - Vector3(0, 1.4, 0), from + Vector3(0, 1.4, 0))
	for i in foes.size():
		_put(foes[i], 0, _at(7.0 + i * 1.5, 0, 6), _at(7.0 + i * 1.5, 1.4, -9))
	for i in mates.size():
		_put(mates[i], 0, _at(-7.0 - i * 1.5, 0, 6), _at(-7.0 - i * 1.5, 1.4, -9))


func _run() -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	var only := OS.get_cmdline_user_args()
	if "menus" in only:
		screen.size = Vector2i(1920, 1080) # the size the menus are drawn for
	main.ui.play(8937)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	if "menus" in only:
		await _menus()
		Session.leave()
		get_tree().quit()
		return
	var rules: RoundRules = main.game.rules
	rules.time_left = 0.05
	await _ticks(60)
	var me: Player = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
	var foes := bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	var mates := bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	_find_yard()
	if "moves" in only:
		await _her_moves(me, foes, mates)
		Session.leave()
		get_tree().quit()
		return
	if not "enemy" in only:
		await _own_eyes(me, foes, mates)
	if not "own" in only:
		await _their_eyes(me, foes, mates)
	Session.leave()
	get_tree().quit()


func _menus() -> void:
	var pick: Control = main.ui._vote
	await _save("pick_00_vote")
	pick.doors[Shown.find("lejen" if "lejen" in OS.get_cmdline_user_args() else "azza")].pressed.emit()
	await _ticks(30)
	await _save("pick_01_doors")
	pick.abilities_wanted.emit()
	await _ticks(60)
	await _save("pick_02_abilities")
	main.ui.show_kit(false)
	var rules: RoundRules = main.game.rules
	rules.time_left = 0.05
	await _ticks(90)
	var me: Player = Session.local
	for p: Player in Session.players.values():
		if p.id < 0:
			p.brain = _brain
			keys[p.id] = 0
		if p.crew == me.crew:
			Session.set_hero(p, A if p == me or p.slot % 2 == 0 else 0)
	await _ticks(20)
	rules._end_round(me.crew, Tuning.SCORE_TO_WIN, "captured")
	rules.time_left = 0.05
	await _ticks(150)
	await _save("end_01_crew")


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	var them: Player = foes[0]
	var rest: Array = foes.slice(1)
	var reset := func(far: float) -> void:
		_stage(me, me, them, mates, rest, _at(0, 0, 0), _at(0, 1.4, -far))
	reset.call(9.0)
	await _ticks(200) # until the big word is gone
	await _save("own_01_idle")
	await _press(me, Command.FIRE)
	await _ticks(1)
	await _save("own_02_ball_leaving")
	await _ticks(8)
	await _save("own_03_ball_flying")
	await _ticks(7)
	await _save("own_04_ball_bursts")
	await _ticks(20)
	await _save("own_05_core_filling")
	await _ticks(60)
	reset.call(9.0)
	aims[me.id] = _at(0, 0, -9)
	await _ticks(20)
	await _press(me, Command.ALT)
	await _ticks(14)
	await _save("own_06_frost_windup")
	await _ticks(24)
	await _save("own_07_frost_creeping")
	await _ticks(60)
	await _save("own_08_frost")
	await _ticks(720)
	reset.call(10.0)
	await _ticks(20)
	await _press(me, Command.ABILITY_1)
	await _ticks(12)
	await _save("own_09_drain_windup")
	await _ticks(24)
	await _save("own_10_drain_orb")
	me.health = 100
	Session.server._seats[me.id].hp = 100
	await _ticks(28)
	await _save("own_11_stolen_life")
	await _ticks(600)
	reset.call(11.0)
	await _ticks(20)
	await _press(me, Command.ULTIMATE)
	await _ticks(50)
	await _save("own_12_black_windup")
	await _ticks(42)
	await _save("own_13_black_orb")
	await _ticks(40)
	await _save("own_14_black_orb_far")
	await _ticks(34)
	await _save("own_15_black_burst")
	await _ticks(60)
	await _save("own_16_flames")
	await _ticks(260)
	reset.call(20.0)
	walks[me.id] = Vector3(0, 0, -1)
	await _ticks(40)
	await _save("own_17_runs")
	await _press(me, Command.JUMP)
	await _ticks(12)
	await _save("own_18_jumps")
	walks.erase(me.id)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	var her: Player = foes[0]
	var rest: Array = foes.slice(1)
	var reset := func(far: float, side: float) -> void:
		_stage(me, her, me, mates, rest, _at(0, 0, 0), _at(side, 1.4, -far))
		aims[her.id] = _at(side, 1.4, -far)
	reset.call(3.0, 0.0)
	await _ticks(200)
	await _save("enemy_01_body_front")
	aims[her.id] = _at(6, 1.4, 0)
	await _ticks(30)
	await _save("enemy_02_body_side")
	aims[her.id] = _at(0, 1.4, 9)
	await _ticks(30)
	await _save("enemy_03_body_back")
	reset.call(15.0, 0.0)
	aims[me.id] = _at(0, 1.2, 0)
	await _ticks(60)
	await _save("enemy_04_at_15m")
	reset.call(10.0, 0.0)
	aims[me.id] = _at(0, 1.2, 0)
	aims[her.id] = _at(1.2, 1.2, -10)
	await _ticks(60)
	await _press(her, Command.FIRE)
	await _ticks(12)
	await _save("enemy_05_ball_coming")
	await _ticks(8)
	await _save("enemy_06_ball_burst")
	await _ticks(70)
	reset.call(10.0, 0.0)
	aims[me.id] = _at(0, 0.6, -4)
	aims[her.id] = _at(0, 0, -7)
	await _ticks(20)
	await _press(her, Command.ALT)
	await _ticks(14)
	await _save("enemy_07_frost_windup")
	await _ticks(24)
	await _save("enemy_08_frost_creeping")
	await _ticks(60)
	await _save("enemy_09_in_the_frost")
	await _ticks(720)
	reset.call(10.0, 0.0)
	aims[me.id] = _at(0, 1.2, 0)
	aims[her.id] = _at(0, 1.2, -10)
	await _ticks(20)
	await _press(her, Command.ABILITY_1)
	await _ticks(12)
	await _save("enemy_10_drain_windup")
	await _ticks(20)
	her.health = 100
	Session.server._seats[her.id].hp = 100
	await _save("enemy_11_drain_orb")
	await _ticks(36)
	await _save("enemy_12_stolen_life")
	await _ticks(600)
	reset.call(12.0, 0.0)
	aims[me.id] = _at(0, 1.4, 0)
	await _ticks(20)
	await _press(her, Command.ULTIMATE)
	await _ticks(50)
	await _save("enemy_13_black_windup")
	await _ticks(50)
	await _save("enemy_14_black_orb")
	await _ticks(36)
	await _save("enemy_15_black_orb_close")
	_put(me, 0, _at(0, 0, -16), _at(0, 1.2, 0))
	await _ticks(10)
	await _press(her, Command.ULTIMATE)
	await _ticks(8)
	await _save("enemy_16_black_burst")
	await _ticks(60)
	await _save("enemy_17_flames")


## An enemy's eyes `far` metres in front of her and a little to the side of the staff.
func _near(eye: Camera3D, her: Player, shot: String, far := 3.3, turn := 0.45, up := 1.55) -> void:
	var on := her.global_position
	eye.global_position = on + Basis(Vector3.UP, her.yaw + turn) * Vector3(0, up, -far)
	eye.look_at(on + Vector3(0, 1.22 if up > 1.0 else 0.9, 0))
	eye.current = true
	await _save(shot)


func _her_moves(me: Player, foes: Array, mates: Array) -> void:
	var her: Player = foes[0]
	var eye := Camera3D.new()
	eye.fov = 50
	main.add_child(eye)
	main.ui.visible = false
	for c: Node in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var reset := func() -> void:
		_stage(me, her, me, mates, foes.slice(1), _at(0, 0, 0), _at(9, 1.4, -14))
		for p: Player in mates + foes.slice(1):
			p.place(_at(0, 0, 14), 0)
		aims[her.id] = _at(0, 1.5, -12)
	reset.call()
	await _ticks(90)
	await _near(eye, her, "moves_01_stands")
	walks[her.id] = Vector3(0, 0, -1)
	await _ticks(38)
	await _near(eye, her, "moves_02_runs", 3.6, 0.9)
	keys[her.id] = Command.JUMP
	await _ticks(14)
	await _near(eye, her, "moves_03_jumps", 3.8, 0.9)
	keys[her.id] = 0
	reset.call()
	await _ticks(60)
	await _press(her, Command.FIRE)
	await _ticks(8)
	await _near(eye, her, "moves_04_fireball", 3.6, 0.7)
	await _ticks(80)
	aims[her.id] = _at(0, 0, -7)
	await _press(her, Command.ALT)
	await _ticks(23)
	await _near(eye, her, "moves_05_cold_field_lifts", 3.8)
	await _ticks(12)
	await _near(eye, her, "moves_06_cold_field_sets_down", 3.8)
	await _ticks(90)
	aims[her.id] = _at(0, 1.5, -12)
	await _press(her, Command.ABILITY_1)
	await _ticks(12)
	await _near(eye, her, "moves_07_drain_reaches", 3.6, 0.8)
	await _ticks(20)
	await _near(eye, her, "moves_08_drain_draws_in", 3.6, 0.8)
	await _ticks(100)
	await _press(her, Command.ULTIMATE)
	await _ticks(64)
	await _near(eye, her, "moves_09_blackfire_raised", 5.0)
	await _ticks(17)
	await _near(eye, her, "moves_10_blackfire_let_go", 5.0, 0.8)
	await _ticks(120)
	Session.server.damage(her, 60, me.id)
	await _ticks(7)
	await _near(eye, her, "moves_11_is_hit")
	await _ticks(60)
	Session.server.damage(her, 999, me.id)
	await _ticks(125)
	await _near(eye, her, "moves_12_goes_down", 3.6, 0.45, 1.5)
