extends Node
## Pictures of everything Ines does, through her own eyes and through an enemy's, to screens/ines/.
## Needs a window:
##   tools/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/ines_screens.tscn [-- own | enemy]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Shots := preload("res://abilities/ines_shots.gd")

const YARD := Vector3(-62, 0, 0)
const FOLDER := "res://screens/ines/"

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
	main.ui.play(8967)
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
		_put(p, 0, Vector3(40 + p.slot, 0, 20), Vector3(60, 1, 20)) # out of the way
	var foes := bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	var mates := bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	var only := OS.get_cmdline_user_args()
	if not "enemy" in only:
		await _own_eyes(me, foes, mates)
	if not "own" in only:
		await _their_eyes(me, foes, mates)
	Session.leave()
	get_tree().quit()


var ines := -1


func _fresh() -> void:
	Session.things.all.clear()


## Fires once at each point.
func _shoot(p: Player, at: Array) -> void:
	for spot: Vector3 in at:
		aims[p.id] = spot
		p.next_fire = 0
		p.reload_end = -1
		p.ammo = 6
		await _ticks(2)
		await _press(p, Command.FIRE)
		await _ticks(2)


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	ines = Heroes.find("ines")
	var front := YARD + Vector3(0, 1.4, -10)
	var spots := [YARD + Vector3(-5, 0.4, -11), YARD + Vector3(-2.5, 2.4, -12), YARD + Vector3(0.5, 0.1, -7),
			YARD + Vector3(3.5, 1.8, -12), YARD + Vector3(7, 0.2, -14)]
	var reset := func() -> void:
		_fresh()
		_put(me, ines, YARD, front)
		_put(foes[0], 0, YARD + Vector3(-1.2, 0, -8), YARD + Vector3(0, 1.4, 0))
		_put(foes[1], 0, YARD + Vector3(2.4, 0, -11), YARD + Vector3(0, 1.4, 0))
		_put(mates[0], 0, YARD + Vector3(-6, 0, -6), YARD + Vector3(-6, 1.4, -20))
	reset.call()
	await _ticks(30)
	await _save("own_01_idle")
	await _shoot(me, spots)
	aims[me.id] = front
	await _ticks(30)
	await _save("own_02_hanging")
	aims[me.id] = Shots.hanging(me, me._tick).filter(func(x: Dictionary) -> bool: return me.eye().distance_to(x.at) < 16.0)[-1].at
	await _ticks(10)
	await _save("own_03_reel_ready")
	aims[me.id] = front
	await _ticks(10)
	await _press(me, Command.ABILITY_1)
	await _ticks(20)
	await _save("own_04_recall_windup")
	await _ticks(20)
	await _save("own_05_recall_flight")
	await _ticks(60)
	await _save("own_06_after_embers")
	aims[me.id] = YARD + Vector3(1, 0, -5)
	await _ticks(10)
	await _save("own_07_embers_near")
	aims[me.id] = front
	me.kit.charge = me.hero.charge
	await _press(me, Command.ULTIMATE)
	await _ticks(60)
	await _save("own_08_all_windup")
	await _ticks(40)
	await _save("own_09_all_flight")
	await _ticks(80)
	reset.call()
	await _shoot(me, [YARD + Vector3(0, 4.5, -12)])
	aims[me.id] = Shots.hanging(me, me._tick)[0].at
	await _ticks(6)
	await _press(me, Command.ABILITY_2)
	await _ticks(36)
	await _save("own_10_reeling")


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	ines = Heroes.find("ines")
	var her: Player = foes[0]
	var reset := func() -> void:
		_fresh()
		_put(me, 0, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.3, 0))
		_put(her, ines, YARD, YARD + Vector3(0, 1.4, -9))
		_put(foes[1], 0, Vector3(40, 0, 24), Vector3(60, 1, 24))
		_put(mates[0], 0, YARD + Vector3(-3.5, 0, -6), YARD + Vector3(0, 1.4, 0))
	reset.call()
	await _ticks(30)
	await _save("enemy_01_her")
	# misses that pass me and hang around and behind
	await _shoot(her, [YARD + Vector3(-2.2, 1.6, -9), YARD + Vector3(2.0, 2.4, -9), YARD + Vector3(3.6, 0.3, -9), YARD + Vector3(-5, 0.1, -7)])
	aims[her.id] = me.global_position + Vector3(0, 1.3, 0)
	aims[me.id] = her.global_position + Vector3(0, 1.3, 0)
	await _ticks(30)
	await _save("enemy_02_hanging")
	aims[me.id] = YARD + Vector3(1.5, 1.6, -14)
	await _ticks(10)
	await _save("enemy_03_hanging_behind_me")
	aims[me.id] = her.global_position + Vector3(0, 1.3, 0)
	await _ticks(10)
	await _press(her, Command.ABILITY_1)
	await _ticks(20)
	await _save("enemy_04_recall_lines")
	aims[me.id] = YARD + Vector3(1.0, 1.0, -14)
	await _ticks(8)
	await _save("enemy_05_recall_lines_from")
	await _ticks(14)
	await _save("enemy_06_flight")
	aims[me.id] = her.global_position + Vector3(0, 1.0, 0)
	await _ticks(60)
	await _save("enemy_07_embers")
	her.kit.charge = her.hero.charge
	await _press(her, Command.ULTIMATE)
	await _ticks(55)
	await _save("enemy_08_all_windup")
	await _ticks(42)
	await _save("enemy_09_all_flight")
	await _ticks(60)
	# from across the yard
	reset.call()
	await _shoot(her, [YARD + Vector3(-6, 2.5, -9), YARD + Vector3(5, 3, -9)])
	_put(me, 0, YARD + Vector3(0, 0, -20), YARD + Vector3(0, 1.3, 0))
	aims[her.id] = me.global_position
	await _ticks(30)
	await _save("enemy_10_far")
