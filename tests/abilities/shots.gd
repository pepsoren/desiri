extends Node
## Pictures of everything Sunday does, through their own eyes and through an enemy's, to screens/sunday/.
## Needs a window:
##   tools/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/shots.tscn [-- own | enemy]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")

const YARD := Vector3(-62, 0, 0)
const FOLDER := "res://screens/sunday/"

var main: Node3D
var screen: SubViewport
var keys := {} # player id -> buttons held
var aims := {} # player id -> point looked at
var walks := {} # player id -> direction in the world


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You"}
	screen.add_child(main)
	Session.local_brain = _brain
	_run()


func _brain(p: Player, c: Command) -> void:
	c.yaw = p.yaw
	c.pitch = p.pitch
	if aims.has(p.id):
		c.aim_at(p.eye(), aims[p.id])
	c.buttons = keys.get(p.id, 0)
	if walks.has(p.id):
		var local: Vector3 = Basis(Vector3.UP, -c.yaw) * (walks[p.id] as Vector3)
		c.set_direction(Vector2(local.x, local.z))


func _ticks(n: int) -> void:
	var to := NetworkTime.tick + n
	while NetworkTime.tick < to:
		await get_tree().process_frame


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(FOLDER + shot + ".png")
	print("saved ", shot)


func _put(p: Player, hero: int, at: Vector3, look: Vector3) -> void:
	keys[p.id] = 0
	walks.erase(p.id)
	aims[p.id] = look
	Session.set_hero(p, hero)
	p.kit.reset()
	p.kit.charge = p.hero.charge
	if not p.alive:
		Session.server.respawn(p)
	p.place(at + Vector3(0, 0.03, 0), atan2(at.x - look.x, at.z - look.z))
	var seat = Session.server._seats[p.id]
	seat.hp = p.hero.health
	p.safe_until = 0
	p.from_room = false
	p.health = p.hero.health


func _press(p: Player, button: int, ticks := 2) -> void:
	keys[p.id] |= button
	await _ticks(ticks)
	keys[p.id] &= ~button


func _run() -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	main.ui.play(8937)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	await _save("00_vote")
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
	var only := OS.get_cmdline_user_args()
	if not "enemy" in only:
		await _own_eyes(me, foes, mates)
	if not "own" in only:
		await _their_eyes(me, foes, mates)
	Session.leave()
	get_tree().quit()


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	var front := YARD + Vector3(0, 1.2, -8)
	var reset := func() -> void:
		_put(me, 1, YARD, front)
		_put(foes[0], 0, YARD + Vector3(-0.8, 0, -4), YARD + Vector3(0, 1.4, 0))
		_put(foes[1], 0, YARD + Vector3(2.5, 0, -9), YARD + Vector3(0, 1.4, 0))
		_put(mates[0], 0, YARD + Vector3(-4, 0, -7), YARD + Vector3(-4, 1.4, -20))
	reset.call()
	await _ticks(30)
	await _save("own_01_idle")
	await _press(me, Command.FIRE)
	await _ticks(8)
	await _save("own_02_swing_windup")
	await _ticks(5)
	await _save("own_03_swing_hit")
	await _ticks(40)
	reset.call()
	await _ticks(10)
	await _press(me, Command.ABILITY_1)
	await _ticks(18)
	await _save("own_04_ring_windup")
	keys[foes[1].id] = Command.FIRE
	await _ticks(45)
	await _save("own_05_ring")
	await _ticks(20)
	reset.call()
	aims[me.id] = YARD + Vector3(2.5, 0, -9)
	keys[me.id] = Command.ABILITY_2
	await _ticks(20)
	await _save("own_06_drop_aim")
	keys[me.id] = 0
	await _ticks(20)
	await _save("own_07_drop_marker")
	await _ticks(17)
	await _save("own_08_drop_falling")
	await _ticks(40)
	await _save("own_09_drop_standing")
	reset.call()
	await _ticks(260)
	reset.call()
	await _ticks(10)
	await _press(me, Command.ULTIMATE)
	await _ticks(60)
	await _save("own_10_toll_windup")
	await _ticks(34)
	await _save("own_11_toll_wave")
	await _ticks(25)
	await _save("own_12_toll_after")
	await _ticks(100)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	var sunday: Player = foes[0]
	var reset := func() -> void:
		_put(me, 0, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.2, 0))
		_put(sunday, 1, YARD, YARD + Vector3(0, 1.5, -9))
		_put(foes[1], 0, YARD + Vector3(3.5, 0, 1.5), YARD + Vector3(0, 1.4, -9))
		_put(mates[0], 0, YARD + Vector3(-3, 0, -4), YARD)
	reset.call()
	await _ticks(30)
	await _save("enemy_01_idle")
	aims[sunday.id] = YARD + Vector3(6, 1.5, 0)
	await _ticks(20)
	await _save("enemy_02_side")
	reset.call()
	_put(me, 0, YARD + Vector3(0, 0, -4), YARD + Vector3(0, 1.4, 0))
	await _ticks(20)
	await _press(sunday, Command.FIRE)
	await _ticks(9)
	await _save("enemy_03_swing_windup")
	await _ticks(7)
	await _save("enemy_04_swing_hit")
	await _ticks(50)
	reset.call()
	await _ticks(10)
	await _press(sunday, Command.ABILITY_1)
	await _ticks(22)
	await _save("enemy_05_ring_windup")
	keys[me.id] = Command.FIRE
	await _ticks(40)
	await _save("enemy_06_ring")
	await _ticks(100)
	reset.call()
	aims[sunday.id] = YARD + Vector3(1.2, 0, -5.5)
	await _ticks(10)
	await _press(sunday, Command.ABILITY_2, 6)
	await _ticks(24)
	await _save("enemy_07_marker")
	await _ticks(13)
	await _save("enemy_08_falling")
	await _ticks(30)
	keys[me.id] = Command.FIRE
	aims[me.id] = YARD + Vector3(1.2, 1.4, -5.5)
	await _ticks(60)
	await _save("enemy_09_standing")
	keys[me.id] = 0
	await _ticks(220)
	reset.call()
	aims[sunday.id] = YARD + Vector3(0, 0, -9)
	await _ticks(10)
	await _press(sunday, Command.ABILITY_2, 6)
	await _ticks(24)
	await _save("enemy_10_marker_on_me")
	await _ticks(60)
	await _save("enemy_11_inside")
	await _ticks(260)
	reset.call()
	await _ticks(10)
	await _press(sunday, Command.ULTIMATE)
	await _ticks(65)
	await _save("enemy_12_toll_windup")
	await _ticks(32)
	await _save("enemy_13_toll_wave")
	await _ticks(25)
	await _save("enemy_14_staggered")
