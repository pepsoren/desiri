extends Node
## Pictures of what Moda puts on the screen (gun, heat, blast, shield, Rally), through his own eyes and
## through an enemy's, to screens/moda/. `heat`: the barrels at each heat, side by side in the light and in shade.
## Needs a window:
##   tests/motion/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/moda_shots.tscn [-- own | enemy | heat]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://heroes/list.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")

const YARD := Vector3(-62, 0, 0)
const FOLDER := "res://screens/moda/"

var main: Node3D
var screen: SubViewport
var keys := {} # player id -> buttons held
var aims := {} # player id -> point looked at
var walks := {} # player id -> direction in the world
var holds := {} # player id -> [heat, steaming]: the gun is kept at that, 0..1
var moda := 0
var ines := 0


func _ready() -> void:
	moda = Heroes.find("moda")
	ines = Heroes.find("ines")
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
	if holds.has(p.id):
		var part: float = holds[p.id][0]
		var steaming: bool = holds[p.id][1]
		p.kit.memory[Minigun.STEAM] = roundi(part * Minigun.steam(p.kit)) + 1 if steaming else 0
		p.kit.memory[Minigun.HEAT] = Minigun.full(p.kit) if steaming else maxi(0, roundi(part * Minigun.full(p.kit)) - 1 + Minigun.COOLS)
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


## Takes away any shield still standing, for the next picture.
func _clear() -> void:
	for t in Session.things.all:
		t.gone = mini(t.gone, NetworkTime.tick)
	await _ticks(10)


func _run() -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	main.ui.play(8943)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	var rules: RoundRules = main.game.rules
	rules.time_left = 0.05
	await _ticks(60)
	var me: Player = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
		Session.set_hero(p, 0)
	var foes := bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	var mates := bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	for i in range(1, foes.size()): # out of the pictures
		foes[i].place(YARD + Vector3(30, 0.03, 8 + 2 * i), 0)
	for i in range(2, mates.size()):
		mates[i].place(YARD + Vector3(30, 0.03, -8 - 2 * i), 0)
	var only := OS.get_cmdline_user_args()
	if "heat" in only:
		await _heat(me, foes[0])
	elif not "enemy" in only:
		await _own_eyes(me, foes[0], mates[0])
	if not "own" in only and not "heat" in only:
		await _their_eyes(me, foes[0], mates[0])
	Session.leave()
	get_tree().quit()


func _own_eyes(me: Player, foe: Player, mate: Player) -> void:
	var there := YARD + Vector3(0, 1.1, -9)
	_put(me, moda, YARD, there)
	_put(foe, 0, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.4, 0))
	_put(mate, 0, YARD + Vector3(-3.5, 0, -6), YARD + Vector3(-3.5, 1.4, -20))
	await _ticks(40)
	await _save("own_01_idle")
	keys[me.id] = Command.FIRE
	await _ticks(20)
	await _save("own_02_spinning_up")
	await _ticks(60)
	Session.server._seats[foe.id].hp = foe.hero.health
	await _save("own_03_firing")
	await _ticks(160)
	Session.server._seats[foe.id].hp = foe.hero.health
	await _save("own_04_hot")
	await _ticks(200) # past the top, and past what a card adds to it
	await _save("own_05_overheated")
	keys[me.id] = 0
	await _ticks(150)
	_put(foe, 0, YARD + Vector3(0, 0, -5), YARD + Vector3(0, 1.4, 0))
	aims[me.id] = foe.global_position + Vector3(0, 1.0, 0)
	await _ticks(20)
	await _press(me, Command.ALT)
	await _ticks(6)
	await _save("own_06_shotgun_wind")
	await _ticks(9)
	await _save("own_07_shotgun_blast")
	await _ticks(60)
	_put(me, moda, YARD, there)
	_put(foe, ines, YARD + Vector3(1.0, 0, -11), YARD + Vector3(0, 1.5, 0))
	await _ticks(20)
	await _press(me, Command.ABILITY_1)
	await _ticks(10)
	await _save("own_08_shield_raise")
	await _ticks(16)
	await _save("own_09_shield_slam")
	await _ticks(40)
	await _save("own_10_shield_up")
	aims[foe.id] = me.global_position + Vector3(0, 1.3, 0)
	await _press(foe, Command.FIRE)
	await _ticks(5)
	await _save("own_11_shield_struck")
	await _ticks(20)
	for t in Session.things.all:
		if t.owner == me.slot:
			t.health = 60
	await _ticks(12)
	await _save("own_12_shield_nearly_broken")
	await _clear()
	_put(me, moda, YARD, there)
	_put(mate, 0, YARD + Vector3(-2.5, 0, -6), YARD + Vector3(0, 1.4, 0))
	_put(foe, 0, YARD + Vector3(9, 0, -12), YARD)
	await _ticks(20)
	await _press(me, Command.ULTIMATE)
	await _ticks(50)
	await _save("own_13_rally_roar")
	await _ticks(45)
	await _save("own_14_rally_given")
	await _ticks(90)
	await _save("own_15_rally_later")
	await _ticks(420)


func _their_eyes(me: Player, foe: Player, mate: Player) -> void:
	_put(me, ines, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.4, 0))
	_put(foe, moda, YARD, YARD + Vector3(0, 1.4, -9))
	_put(mate, 0, YARD + Vector3(-9, 0, -4), YARD)
	await _ticks(40)
	await _save("enemy_01_idle")
	aims[foe.id] = YARD + Vector3(7, 1.4, -3)
	await _ticks(30)
	await _save("enemy_02_side")
	aims[foe.id] = me.global_position + Vector3(0.6, 1.2, 0)
	keys[foe.id] = Command.FIRE
	await _ticks(70)
	await _save("enemy_03_firing_at_me")
	await _ticks(300)
	await _save("enemy_04_overheated")
	keys[foe.id] = 0
	await _ticks(150)
	me.place(YARD + Vector3(0, 0.03, -5), 0)
	Session.server._seats[me.id].hp = me.hero.health
	aims[me.id] = YARD + Vector3(0, 1.4, 0)
	aims[foe.id] = YARD + Vector3(0, 1.2, -5)
	await _ticks(20)
	await _press(foe, Command.ALT)
	await _ticks(8)
	await _save("enemy_05_shotgun_wind")
	await _ticks(8)
	await _save("enemy_06_shotgun_blast")
	await _ticks(60)
	_put(me, ines, YARD + Vector3(0, 0, -10), YARD + Vector3(0, 1.4, 0))
	_put(foe, moda, YARD, YARD + Vector3(0, 1.4, -10))
	await _ticks(20)
	await _press(foe, Command.ABILITY_1)
	await _ticks(12)
	await _save("enemy_07_shield_raise")
	await _ticks(50)
	await _save("enemy_08_shield")
	aims[me.id] = YARD + Vector3(0, 1.3, 0)
	await _press(me, Command.FIRE)
	await _ticks(5)
	await _save("enemy_09_my_shot_stopped")
	me.place(YARD + Vector3(5, 0.03, -5), 0)
	aims[me.id] = YARD + Vector3(0, 1.3, -1.5)
	await _ticks(20)
	await _save("enemy_10_shield_slant")
	await _clear()
	_put(me, ines, YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.4, 0))
	_put(foe, moda, YARD, YARD + Vector3(0, 1.4, -9))
	_put(mate, 0, YARD + Vector3(-9, 0, -4), YARD)
	var theirs: Player = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0 and p.crew == foe.crew and p != foe)[0]
	_put(theirs, 0, YARD + Vector3(2.8, 0, -0.5), YARD + Vector3(2.8, 1.4, -9))
	await _ticks(20)
	await _press(foe, Command.ULTIMATE)
	await _ticks(50)
	await _save("enemy_11_rally_roar")
	await _ticks(60)
	await _save("enemy_12_rally_given")


## Iron, a quarter, half, three quarters, full, and halfway through the steam: his own eyes, then the body
## from beside the gun, each with the sun and without it, which is what shade is here.
func _heat(me: Player, foe: Player) -> void:
	var levels := [[0.0, false], [0.25, false], [0.5, false], [0.75, false], [1.0, false], [0.5, true]]
	var suns: Array = main.find_children("*", "DirectionalLight3D", true, false)
	for body: bool in [false, true]:
		var him := foe if body else me
		holds.clear()
		if body:
			_put(me, ines, YARD + Vector3(2.7, 0, -1.3), YARD + Vector3(0, 1.0, -0.6))
			_put(foe, moda, YARD, YARD + Vector3(0, 1.4, -9))
		else:
			_put(me, moda, YARD, YARD + Vector3(0, 1.3, -9))
			_put(foe, 0, YARD + Vector3(9, 0, 9), YARD)
		for shade: bool in [false, true]:
			for sun: DirectionalLight3D in suns:
				sun.visible = not shade
			for i in levels.size():
				holds[him.id] = levels[i]
				await _ticks(40)
				await _save("heat_%s_%s_%d" % ["body" if body else "own", "shade" if shade else "sun", i])
