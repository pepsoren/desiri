extends Node
## Pictures of what Merjensy puts on the screen (beam, light, warnings, outlines), through her own eyes and
## through an enemy's, to screens/merjensy/.
## Needs a window:
##   tools/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/merjensy_shots.tscn [-- own | enemy]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")

const YARD := Vector3(-62, 0, 0)
const FOLDER := "res://screens/merjensy/"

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
	main.ui.play(8941)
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
		foes[i].place(YARD + Vector3(-6, 0.03, 10 + i), 0)
	for i in range(1, mates.size()):
		mates[i].place(YARD + Vector3(-4, 0.03, 10 + i), 0)
	var only := OS.get_cmdline_user_args()
	if not "enemy" in only:
		await _own_eyes(me, foes[0], mates[0])
	if not "own" in only:
		await _their_eyes(me, foes[0], mates[0])
	Session.leave()
	get_tree().quit()


## Plants a lamp of `p` at `spot`.
func _throw(p: Player, spot: Vector3) -> void:
	var was: Variant = aims.get(p.id)
	aims[p.id] = spot
	await _ticks(2)
	p.kit.phase[Kit.TWO] = Kit.Phase.READY # no waiting for the next throw
	p.kit.left[Kit.TWO] = 0
	await _press(p, Command.ABILITY_2, 3)
	await _ticks(36)
	aims[p.id] = was


func _lamp_near(p: Player, spot: Vector3) -> Vector3:
	for t in Session.things.all:
		if t.owner == p.slot and t.slot == Kit.TWO and NetworkTime.tick < t.gone and t.pos.distance_to(spot) < 1.0:
			return t.pos + Vector3(0, 0.35, 0)
	print("no lamp near ", spot)
	return spot


## [one spot, another behind a wall from it]
func _walled(metres: float) -> Array:
	var space: PhysicsDirectSpaceState3D = Session.local.get_world_3d().direct_space_state
	for i in 4000:
		var a := Vector3(-60 + (i % 80) * 0.5, 0, -20 + (i / 80) * 0.8)
		var b := a + Vector3(0, 0, -metres)
		var open := func(at: Vector3) -> bool:
			var query := PhysicsShapeQueryParameters3D.new()
			var shape := CapsuleShape3D.new()
			shape.radius = 1.2
			shape.height = 2.6
			query.shape = shape
			query.transform.origin = at + Vector3(0, 1.4, 0)
			query.collision_mask = 1
			return space.intersect_shape(query, 1).is_empty()
		if open.call(a) and open.call(b) and MapData.segment_blocked(a + Vector3(0, 1.6, 0), b + Vector3(0, 1.0, 0)):
			return [a, b]
	return [YARD, YARD + Vector3(0, 0, -metres)]


func _own_eyes(me: Player, foe: Player, mate: Player) -> void:
	var merj: int = Heroes.find("merjensy")
	var a := YARD + Vector3(-1.8, 0, -7)
	var b := YARD + Vector3(3.2, 0, -9)
	_put(me, merj, YARD, YARD + Vector3(0, 0.6, -8))
	_put(foe, 0, YARD + Vector3(9, 0, -12), YARD)
	_put(mate, 0, YARD + Vector3(-2.6, 0, -8), YARD)
	await _ticks(20)
	await _throw(me, a)
	await _throw(me, b)
	_put(foe, 0, YARD + Vector3(3.8, 0, -10), YARD + Vector3(0, 1.4, 0))
	Session.server._seats[mate.id].hp = 90.0
	aims[me.id] = YARD + Vector3(0.5, 0.4, -8)
	await _ticks(30)
	await _save("own_01_light_and_outline")
	aims[me.id] = foe.global_position + Vector3(0, 1.0, 0)
	keys[me.id] = Command.FIRE
	await _ticks(10)
	await _save("own_02_beam")
	keys[me.id] = 0
	await _ticks(10)
	aims[me.id] = _lamp_near(me, a)
	keys[me.id] = Command.FIRE
	await _ticks(20)
	await _save("own_03_feed")
	keys[me.id] = 0
	Session.server._seats[foe.id].hp = 200.0
	aims[me.id] = _lamp_near(me, b)
	await _ticks(10)
	await _press(me, Command.ABILITY_1)
	await _ticks(30)
	await _save("own_04_flicker")
	await _ticks(22)
	await _save("own_05_burst")
	await _ticks(60)
	await _save("own_06_after")
	# Every light, with somebody behind a wall
	var spots := _walled(7.0)
	_put(me, merj, spots[0], spots[1] + Vector3(0, 1, 0))
	_put(foe, 0, spots[1], spots[0])
	mate.place(YARD + Vector3(-4, 0.03, 12), 0)
	await _ticks(30)
	await _save("own_07_wall_before")
	await _press(me, Command.ULTIMATE)
	await _ticks(50)
	await _save("own_08_ult_windup")
	await _ticks(60)
	await _save("own_09_ult_through_wall")
	await _ticks(520)


func _their_eyes(me: Player, foe: Player, mate: Player) -> void:
	var merj: int = Heroes.find("merjensy")
	var a := YARD + Vector3(-1.5, 0, -6)
	var b := YARD + Vector3(2.2, 0, -5)
	_put(me, 0, YARD + Vector3(0, 0, 4), YARD + Vector3(0, 0.8, -6))
	_put(foe, merj, YARD + Vector3(0, 0, -11), YARD + Vector3(0, 1.0, 0))
	_put(mate, 0, YARD + Vector3(-7, 0, -3), YARD)
	await _ticks(20)
	await _throw(foe, a)
	await _throw(foe, b)
	aims[foe.id] = me.global_position + Vector3(0, 1.2, 0)
	await _ticks(20)
	await _save("enemy_01_lamps")
	me.place(YARD + Vector3(-1.5, 0.03, -2.8), 0)
	await _ticks(30)
	await _save("enemy_02_seen_in_light")
	me.place(YARD + Vector3(0.5, 0.03, 0.5), 0)
	aims[me.id] = foe.global_position + Vector3(0, 1.0, 0)
	aims[foe.id] = YARD + Vector3(0.5, 1.2, 0.5)
	keys[foe.id] = Command.FIRE
	await _ticks(20)
	await _save("enemy_03_beam_at_me")
	keys[foe.id] = 0
	aims[foe.id] = _lamp_near(foe, a)
	await _ticks(8)
	keys[foe.id] = Command.FIRE
	await _ticks(20)
	await _save("enemy_04_feed")
	keys[foe.id] = 0
	Session.server._seats[me.id].hp = 200.0
	aims[me.id] = YARD + Vector3(1.0, 0.4, -5.5)
	aims[foe.id] = _lamp_near(foe, b)
	await _ticks(10)
	await _press(foe, Command.ABILITY_1)
	await _ticks(30)
	await _save("enemy_05_flicker")
	me.place(YARD + Vector3(2.2, 0.03, -2.5), 0)
	aims[me.id] = b + Vector3(0, 0.2, -1)
	await _ticks(6)
	await _save("enemy_06_flicker_inside")
	await _ticks(16)
	await _save("enemy_07_burst")
	await _ticks(60)
	me.place(YARD + Vector3(0, 0.03, 3), 0)
	aims[me.id] = foe.global_position + Vector3(0, 1.4, 0)
	aims[foe.id] = YARD + Vector3(0, 1.2, 3)
	foe.kit.charge = foe.hero.charge
	await _ticks(5)
	await _press(foe, Command.ULTIMATE)
	await _ticks(50)
	await _save("enemy_08_ult_windup")
	await _ticks(60)
	aims[me.id] = YARD + Vector3(0, 0.3, -6)
	await _ticks(10)
	await _save("enemy_09_ult_lamps")
