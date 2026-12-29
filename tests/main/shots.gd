extends Node
## A scripted player hosts a game, plays through the moments that matter and saves a picture of each
## to screens/<height>/. Needs a window:
##   tools/window.sh 100 <log> res://tests/main/shots.tscn -- --height=1080 [--dark] [--long]
## --dark puts the dark concept painting behind the interface, --long gives everyone a 16 letter name.

const MAIN := preload("res://main/main.tscn")
const Heroes := preload("res://main/heroes_link.gd")
const Built := preload("res://heroes/list.gd")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Nav := preload("res://bots/nav.gd")

var main: Node3D
var screen: SubViewport
var nav: Nav
var folder := ""
var where := "city" # the map
var goal := Vector3.INF
var face := Vector3.INF
var fight := false
var press := 0 # ability keys held down, as Command bits
var _path := PackedVector3Array()
var _path_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var height := 720
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--height="):
			height = int(a.get_slice("=", 1))
		elif a.begins_with("--map="):
			where = a.get_slice("=", 1)
	folder = "res://screens/%d/" % height
	# Drawn off screen at exactly this size, laid out as the game lays out a screen of this shape.
	# The window manager picks the window's own size, so the window cannot be trusted for this.
	screen = SubViewport.new()
	screen.size = Vector2i(height * 16 / 9, height)
	screen.size_2d_override = Vector2i(1920, 1080)
	screen.size_2d_override_stretch = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen) # the players and their cameras go in it too
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.options = {"map": where, "scripted": "1", "name": "You"}
	screen.add_child(main)
	Session.local_brain = _think
	_run()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, limit := 8.0) -> void:
	var waited := 0.0
	while not done.call() and waited < limit:
		await _wait(0.05)
		waited += 0.05


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var image := screen.get_texture().get_image()
	image.save_png(folder + shot + ".png")
	print("saved %s %s" % [shot, image.get_size()])


func _think(p: Player, c: Command) -> void:
	if not nav:
		nav = Nav.new(p.get_world_3d().direct_space_state)
	c.yaw = p.yaw
	c.pitch = p.pitch
	c.buttons |= press
	var walk := Vector3.ZERO
	if goal != Vector3.INF:
		if c.tick - _path_at > 30 or _path.is_empty():
			_path = nav.path(p.global_position, goal)
			_path_at = c.tick
		while _path.size() > 1 and p.global_position.distance_to(_path[0]) < 0.9:
			_path.remove_at(0)
		walk = _path[0] - p.global_position
		walk.y = 0
		if walk.length() < 0.5:
			walk = Vector3.ZERO
		else:
			c.aim_at(Vector3.ZERO, walk.normalized())
	if face != Vector3.INF:
		c.aim_at(p.eye(), face)
	if fight:
		var enemy := _nearest(p)
		if enemy:
			c.aim_at(p.eye(), enemy.center() + Vector3(0, 0.1, 0))
			c.buttons |= Command.FIRE
	if walk != Vector3.ZERO:
		var local := Basis(Vector3.UP, -c.yaw) * walk.normalized()
		c.set_direction(Vector2(local.x, local.z))


func _nearest(p: Player) -> Player:
	var best: Player = null
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and not nav.blocked(p.eye(), q.center()):
			if not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = q
	return best


func _others(crew: int) -> Array:
	return Session.players.values().filter(func(p: Player) -> bool: return p.crew == crew and p.id < 0)


const NAMES := ["You", "Vale", "Ash", "Dover", "Kettle", "Rusk", "Brin", "Moss", "Pike", "Tarn"]
const LONG := ["Wilhelmina_Longe", "MMMMMMMMMMMMMMMM", "Bartholomew Quay", "WWWWWWWWWWWWWWWW", "Konstantinos1234",
		"Anastasia_Orlova", "mmmmmmmmmmmmmmmm", "Maximiliano Ruiz", "QQQQQQQQQQQQQQQQ", "Sixteen_Letters!"]


## The mockup's names, or long ones.
func _rename(long: bool) -> void:
	var me: Player = Session.local
	var mine := [me.id] + _others(me.crew).map(func(p: Player) -> int: return p.id)
	var all := mine + _others(1 - me.crew).map(func(p: Player) -> int: return p.id)
	for i in all.size():
		main.game.roster[all[i]].name = (LONG if long else NAMES)[i]
	main.game._send_roster()


## Crew mates' choices as the mockup has them: [hero, locked].
func _mates_pick() -> void:
	var picks: RefCounted = main.game.picks.rules
	var mates := _others(Session.local.crew)
	var want := [[1, true], [2, true], [3, false], [4, true]]
	for i in mates.size():
		picks.picks[mates[i].id].merge({"hero": want[i][0], "locked": want[i][1], "at": 1 << 40}, true)
		main.game.rules.cast_vote(mates[i].id, Session.local.crew, [1, 1, 0, 1][i])
	picks.revision += 1


func _put(p: Player, at: Vector3, toward: Vector3) -> void:
	if not p.alive:
		Session.server.respawn(p)
	var d := toward - at
	p.place(at + Vector3(0, 0.05, 0), atan2(-d.x, -d.z))
	Session.server._seats[p.id].hp = p.hero.health
	p.health = p.hero.health


## This player's abilities as they are after some play: slot -> [phase, ticks left], and the ultimate's share.
func _set_kit(slots: Dictionary, charge := 0.0) -> void:
	var me: Player = Session.local
	me.kit.reset()
	me.kit.charge = roundi(me.hero.charge * charge)
	for slot: int in slots:
		me.kit.phase[slot] = slots[slot][0]
		me.kit.left[slot] = slots[slot][1]


## A point to look at where Drop finds nowhere to put the bell, as level as there is one.
func _nowhere(me: Player) -> Vector3:
	var drop = me.hero.abilities[Kit.TWO]
	var space := me.get_world_3d().direct_space_state
	for up: float in [0.0, 0.3, 0.8, -0.3, 2.0, 8.0]:
		for i in 16:
			var way := Vector3(1, up, 0).rotated(Vector3.UP, i * TAU / 16.0).normalized()
			if Ground.find(space, me.eye(), way, drop.reach, drop.thing_radius, drop.thing_height) == Vector3.INF:
				return me.eye() + way * 10.0
	push_error("shots: the bell fits wherever we look")
	return me.eye() + Vector3(10, 0, 0)


## Everything Sunday's HUD can say, each photographed.
func _sunday_states(me: Player) -> void:
	var rules: RoundRules = main.game.rules
	rules.debug_set_cart(0, 0.4)
	var at := rules.cart_pos + Vector3(-6, 0, 2.0)
	_put(me, at, at + Vector3(10, 0, 0))
	face = at + Vector3(8, 1.0, 0)
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	_set_kit({}, 0.35)
	await _wait(0.6)
	await _save("s01_ready")
	_set_kit({}, 1.0)
	await _wait(0.2)
	await _save("s02_ultimate_ready")
	_set_kit({Kit.ONE: [Phase.WAITING, 700], Kit.TWO: [Phase.WAITING, 130]}, 0.5)
	await _wait(0.2)
	await _save("s03_waiting")
	_set_kit({}, 0.5)
	press = Command.FIRE
	await _wait(0.12)
	await _save("s04_swing")
	press = 0
	await _wait(1.0)
	press = Command.ABILITY_1
	await _wait(0.15)
	press = 0
	await _wait(0.8)
	await _save("s05_ring_up")
	await _wait(2.0)
	_set_kit({}, 0.6)
	face = at + Vector3(7, 0, 0)
	press = Command.ABILITY_2
	await _wait(0.5)
	await _save("s06_drop_aim")
	face = _nowhere(me) # an aim with no room for the bell
	await _wait(0.3)
	press = 0
	await _wait(0.12)
	await _save("s07_no_room")
	face = at + Vector3(8, 1.0, 0)
	await _wait(1.2)
	_set_kit({}, 0.6)
	me.kit.affect(Kit.SLOW, 120, 40)
	await _wait(0.15)
	await _save("s08_slowed")
	me.kit.affect(Kit.SILENCE, 90)
	await _wait(0.4)
	await _save("s09_staggered")
	await _wait(2.0)
	_set_kit({}, 1.0)
	press = Command.ULTIMATE
	await _wait(0.15)
	press = 0
	await _wait(0.5)
	await _save("s10_toll_windup")
	me.kit.affect(Kit.SILENCE, 60) # someone else's toll lands on it
	main.ui.hud.did(3)
	await _wait(0.15)
	await _save("s11_interrupted")
	await _wait(2.0)
	_set_kit({}, 0.3)
	var foes := _others(1).filter(func(p: Player) -> bool: return p.hero.key == "sunday")
	if foes.is_empty(): # the bots took someone else this time
		return
	var foe: Player = foes[0]
	var now: int = main.game.now
	var bell = Session.things.add(foe, Kit.TWO, me.global_position, now - 30, now, now + 400, 300)
	bell.health = 190
	await _wait(0.5)
	await _save("s12_under_bell")
	Session.things.clear(-1, main.game.now)
	await _wait(0.3)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var long := "--long" in args
	if "--dark" in args:
		var behind := CanvasLayer.new()
		behind.layer = 0
		var art := TextureRect.new()
		art.texture = ImageTexture.create_from_image(Image.load_from_file(
				ProjectSettings.globalize_path("res://").path_join("../../../concepts/round2/haul-canal.png")))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.size = Vector2(1920, 1080)
		behind.add_child(art)
		screen.add_child(behind)
	if "--long" in args:
		folder += "long/"
	elif "--dark" in args:
		folder += "dark/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _wait(1.5)
	await _save("01_menu")
	if "--quick" in args:
		get_tree().quit()
		return
	main.ui._menu.games_button.pressed.emit()
	await _wait(0.8)
	await _save("01b_menu_games")
	main.ui._games.show_up(false)
	await _wait(0.8)
	main.ui.options.open()
	await _wait(0.4)
	await _save("01c_settings")
	main.ui.options.close()
	var me: Player
	main.ui.play(8839)
	await _wait(2.0)
	me = Session.local
	var rules: RoundRules = main.game.rules
	_rename(long)
	_mates_pick()
	main.ui.choose(1)
	main.ui.look_at_hero(0)
	rules.time_left = 18.9
	await _wait(0.6)
	await _save("02_pick")
	Heroes.extra = 15
	await _wait(0.6)
	await _save("02b_pick_20")
	Heroes.extra = 0
	main.ui.lock_hero(0)
	await _wait(0.6)
	await _save("02c_pick_locked")
	rules.time_left = 0.2
	await _wait(0.6)

	# capturing on the point
	goal = Vector3(-4, MapData.POINT_H, 2)
	await _wait(3.5)
	goal = Vector3.INF
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	_put(me, Vector3(-13, 0, 2.0), Vector3.ZERO)
	rules.capture_crew = 0
	rules.capture = 0.6
	await _wait(0.6)
	await _save("03_capture")

	# a fight at the square
	var them := _others(1)
	for i in 3:
		_put(them[i], Vector3(-4 + i * 1.5, MapData.POINT_H, -3 + i * 3.5), me.global_position)
	fight = true
	await _wait(0.75)
	await _save("04_fight")
	fight = false

	# hauling: beside the cart, their tunnels open, a full kit
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	rules.debug_set_cart(0, 0.74)
	var path := MapData.route_path(0, rules.routes[0])
	var cart := rules.cart_pos
	var ahead := MapData.path_point(path, 0.86 * MapData.path_length(path))
	_put(me, cart + Vector3(-5.0, 0, 2.6), cart + Vector3(6, 0, 0))
	face = cart + Vector3(7, 0.6, 0)
	var mine := _others(0)
	_put(mine[0], cart + Vector3(2.6, 0, 2.6), ahead)
	_put(mine[1], cart + Vector3(2.6, 0, -2.6), ahead)
	await _wait(1.2)
	_set_kit({Kit.ONE: [Phase.ACTIVE, 100]}, 1.0)
	main.ui.hud.died(_others(1)[0].id, mine[3].id)
	main.ui.hud.died(mine[1].id, _others(1)[1].id)
	main.ui.hud.died(_others(1)[2].id, me.id)
	await _wait(0.3)
	await _save("05_haul")
	Session.server.damage(me, 60, _others(1)[0].id)
	Session.server.damage(me, 35, _others(1)[1].id)
	Session.server.damage(me, 1000, _others(1)[2].id)
	await _wait(0.6)
	await _save("05b_down")
	Session.server.respawn(me)
	await _wait(0.3)

	# chased: they have it, your tunnels open, a steal half done, hurt and shot at
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	rules.debug_set_cart(1, 0.74)
	cart = rules.cart_pos
	face = cart + Vector3(0, 1.0, 0)
	_put(me, cart + Vector3(9.0, 0, 2.0), cart)
	_put(_others(1)[0], cart + Vector3(2.0, 0, -2.5), me.global_position)
	Session.server._seats[me.id].hp = 46
	me.health = 46
	await _wait(1.0)
	_set_kit({Kit.TWO: [Phase.ACTIVE, 170]}, 0.88) # the bell is down, so the ring is blocked
	main.ui.hud.shot_from(me.global_position + Basis(Vector3.UP, me.look.x) * Vector3(10, 0, 0))
	main.ui.hud.hurt()
	rules.steal = 0.45
	await _wait(0.15)
	await _save("06_chased")

	# you take it back
	_set_kit({Kit.ONE: [Phase.WAITING, 540], Kit.TWO: [Phase.WAITING, 540]}, 0.72)
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	rules.debug_set_cart(1, 0.25)
	cart = rules.cart_pos
	var back := MapData.route_path(1, rules.routes[1])
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	for p: Player in _others(0):
		_put(p, MapData.base_spawns(0)[p.slot % 5], Vector3.ZERO)
	# on the cart's own path, a few steps past it (where it will not roll once stolen): the street's walls stand close by
	_put(me, MapData.path_point(back, 0.25 * MapData.path_length(back) + 4.2), cart)
	face = cart + Vector3(0, 1.0, -0.6)
	await _until(func() -> bool: return rules.steal > 0.55)
	await _save("07_stealing")
	await _until(func() -> bool: return rules.holder == 0)
	await _wait(0.5)
	await _save("08_stolen")

	await _sunday_states(me)

	# a hero who is not built yet plays with the basic gun
	Session.set_hero(me, 0)
	me.ammo = 3
	me.reload_end = -1
	await _wait(0.3)
	await _save("08b_gun_low_ammo")
	Session.set_hero(me, Built.find("sunday"))
	await _wait(0.3)

	# down
	face = Vector3.INF
	var killer: Player = _others(1)[0]
	me.protected = false
	me.safe_until = 0
	Session.server.damage(me, 500, killer.id)
	await _wait(1.2)
	await _save("09_down")
	Session.server.respawn(me)
	await _wait(0.5)

	Input.action_press("scoreboard")
	await _wait(0.4)
	await _save("10_scoreboard")
	Input.action_release("scoreboard")

	main.ui.set_paused(true)
	await _wait(0.5)
	await _save("11_pause")
	main.ui.set_paused(false)
	await _wait(0.5)

	# joined late
	var entry: Dictionary = main.game.picks.rules.picks[me.id]
	entry.locked = false
	entry.until = main.game.now + 420
	main.game.picks.rules.revision += 1
	await _wait(0.6)
	await _save("11b_late")
	entry.locked = true
	main.game.picks.rules.revision += 1
	await _wait(0.3)

	rules._end_round(0, Tuning.POINTS_DELIVERED, "delivered")
	await _wait(1.0)
	await _save("12_result")
	rules.time_left = 0.2
	await _wait(1.0)
	rules.scores.assign([4, 3])
	rules.debug_skip_vote()
	await _wait(0.5)
	rules._end_round(0, Tuning.POINTS_DELIVERED, "delivered")
	await _wait(0.3)
	rules.time_left = 0.2
	await _wait(1.2)
	await _save("13_match_end")
	Session.leave()
	get_tree().quit()
