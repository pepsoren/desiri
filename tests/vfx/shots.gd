extends "res://tests/abilities/shots.gd"
## Every effect of every hero as a strip of moments, through one's own eyes and through another's, at 1080p,
## to screens/vfx/<name>_<tick>.png. Needs a window:
##   tools/window_m.sh 120 <log> --audio-driver Dummy res://tests/vfx/shots.tscn -- sunday [only=toll]
## then tests/vfx/strips.sh puts them side by side.

const OUT := "res://screens/vfx/"
const Heroes := preload("res://heroes/list.gd")
const Vfx := preload("res://vfx/vfx.gd")
const FIELD := Vector3(-62, 0, 0)

var me: Player
var foes: Array
var mates: Array
var only := ""


func _run() -> void:
	screen.size = Vector2i(1920, 1080)
	screen.msaa_3d = Viewport.MSAA_4X
	DirAccess.make_dir_recursive_absolute(OUT)
	var which := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.get_slice("=", 1)
		else:
			which = a
	await get_tree().create_timer(1.0).timeout
	main.ui.play(8781)
	await get_tree().create_timer(1.0).timeout
	main.game.rules.time_left = 0.05
	await _ticks(40)
	main.ui.hide()
	main.game.rules.time_left = 9999.0
	me = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
	foes = bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	mates = bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	await call(which)
	_write()
	Session.leave()
	get_tree().quit()


func _shot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	_kept.append([shot, screen.get_texture().get_image()])


var _kept := [] # [name, picture]: written when nothing is going on, or time would stand still in between


func _write() -> void:
	for k: Array in _kept:
		k[1].save_png(OUT + k[0] + ".png")
	_kept.clear()


## A picture at each of these ticks from now.
func _strip(title: String, ticks: Array) -> void:
	var start := NetworkTime.tick
	for t: int in ticks:
		while NetworkTime.tick < start + t:
			await get_tree().process_frame
		await _shot("%s_%03d" % [title, t])
	print("strip ", title)


## A clip: pictures as fast as they can be kept, each named after the tick it was taken at.
func _film(title: String, ticks: int) -> void:
	var start := NetworkTime.tick
	var last := -2
	while last < ticks:
		await RenderingServer.frame_post_draw
		if NetworkTime.tick - start >= last + 2:
			last = NetworkTime.tick - start
			_kept.append(["%s_%03d" % [title, last], screen.get_texture().get_image()])
	print("film ", title)


func _wants(title: String) -> bool:
	return only == "" or title.contains(only)


func _reset(hero: String, place := FIELD) -> void:
	_write()
	Session.things.clear(-1, main.game.now)
	walks.clear()
	await _ticks(4)
	var k := Heroes.find(hero)
	_put(me, k, place, place + Vector3(0, 1.2, -8))
	for i in foes.size():
		_put(foes[i], 0, place + Vector3(60, 0, 20 + i * 2), place)
	for i in mates.size():
		_put(mates[i], 0, place + Vector3(60, 0, -20 - i * 2), place)


## `p` as `hero` at `at` (from the field's middle), looking at `look`.
func _seat(p: Player, hero: String, at: Vector3, look: Vector3) -> void:
	_put(p, Heroes.find(hero), FIELD + at, FIELD + look)


func ines() -> void:
	var S := "ines"
	if _wants("own_shot"):
		await _reset(S)
		_seat(foes[0], "sunday", Vector3(0.4, 0, -9), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.4, 1.3, -9)
		await _ticks(30)
		await _press(me, Command.FIRE)
		await _strip("ines_own_shot", [1, 3, 6, 10])
		aims[me.id] = FIELD + Vector3(3.2, 1.3, -9) # past them, into the wall
		await _ticks(50)
		await _press(me, Command.FIRE)
		await _strip("ines_own_wall", [1, 3, 6, 12, 24, 60])
	if _wants("seen_shot"):
		await _reset("sunday", FIELD + Vector3(4, 0, 6))
		aims[me.id] = FIELD + Vector3(0, 1.0, -3)
		_seat(foes[0], S, Vector3(-3, 0, -1), Vector3(5, 1.2, -5))
		_seat(mates[0], "morra", Vector3(4, 0, -4.4), Vector3(0, 1.4, 0))
		await _ticks(30)
		await _press(foes[0], Command.FIRE)
		await _strip("ines_seen_shot", [1, 3, 6, 10, 16])
	if _wants("recall"):
		for own: bool in [true, false]:
			var who: Player = me if own else foes[0]
			await _reset(S if own else "sunday", FIELD if own else FIELD + Vector3(4, 0, 6))
			if not own:
				aims[me.id] = FIELD + Vector3(0, 1.0, -4)
				_seat(who, S, Vector3(-2, 0, 1), Vector3(-2, 1.4, -8))
			for i in 4:
				aims[who.id] = FIELD + Vector3(-6 + i * 3.4, 1.6 + 0.7 * (i % 2), -9)
				await _ticks(8)
				await _press(who, Command.FIRE)
				await _ticks(44)
			aims[who.id] = FIELD + Vector3(0, 1.3, -9)
			await _shot("ines_%s_recall_000" % ("own" if own else "seen"))
			await _press(who, Command.ABILITY_1)
			await _strip("ines_%s_recall" % ("own" if own else "seen"), [20, 34, 40, 46, 54])
	if _wants("reel"):
		await _reset(S)
		aims[me.id] = FIELD + Vector3(3.6, 1.9, -9)
		await _ticks(10)
		await _press(me, Command.FIRE)
		await _ticks(50)
		await _shot("ines_own_reel_000")
		await _press(me, Command.ABILITY_2)
		await _strip("ines_own_reel", [12, 26, 34, 44])
	if only == "film":
		await _reset(S)
		_seat(foes[1], "sunday", Vector3(0.3, 0, -9), Vector3(0, 1.4, 0))
		_seat(foes[2], "koshen", Vector3(1.4, 0, -13), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.3, 1.3, -9)
		await _ticks(30)
		await _press(me, Command.ULTIMATE)
		await _film("ines_film", 200)
	if _wants("bore") or only.begins_with("bore_"):
		for from: String in ["own", "seen", "faced", "close"]:
			if only.begins_with("bore_") and only != "bore_" + from:
				continue
			var who: Player = me if from == "own" else foes[0]
			await _reset(S if from == "own" else "sunday", FIELD + {own = Vector3.ZERO, seen = Vector3(4, 0, 6), faced = Vector3(1.2, 0, -9), close = Vector3(1.6, 0, -2.6)}[from])
			if from == "own":
				_seat(foes[1], "sunday", Vector3(0.3, 0, -7), Vector3(0, 1.4, 0))
				_seat(foes[2], "koshen", Vector3(0.6, 0, -11), Vector3(0, 1.4, 0))
				aims[me.id] = FIELD + Vector3(0.4, 1.3, -9)
			else:
				aims[me.id] = FIELD + ({seen = Vector3(0, 1.0, -2), faced = Vector3(0, 1.3, 0), close = Vector3(-0.8, 1.2, -0.3)}[from])
				_seat(who, S, Vector3(-1, 0, 0), Vector3(-1, 1.4, -8) if from != "faced" else Vector3(0.7, 1.4, -9))
			await _ticks(20)
			await _press(who, Command.ULTIMATE)
			await _strip("ines_%s_bore" % from, [5, 11, 18, 26, 34, 44, 56, 61, 63, 66, 74, 98, 104, 148, 158, 172] if from == "own" else [16, 26, 40, 56, 61, 63, 66, 98])


func merjensy() -> void:
	var S := "merjensy"
	if _wants("beam"):
		await _reset(S)
		_seat(foes[0], "sunday", Vector3(0.6, 0, -8), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.5, 1.3, -8)
		await _ticks(20)
		keys[me.id] = Command.FIRE
		await _strip("merjensy_own_beam", [4, 12, 30])
		aims[me.id] = FIELD + Vector3(-1.5, 0.6, -10)
		await _strip("merjensy_own_beam", [40])
		keys[me.id] = 0
		await _reset("ines", FIELD + Vector3(4, 0, 5))
		aims[me.id] = FIELD + Vector3(0, 1.1, -3)
		_seat(foes[0], S, Vector3(-3, 0, 0), Vector3(3, 1.2, -5))
		_seat(mates[0], "morra", Vector3(3, 0, -5), Vector3(0, 1.4, 0))
		await _ticks(20)
		keys[foes[0].id] = Command.FIRE
		await _strip("merjensy_seen_beam", [4, 14, 30])
		keys[foes[0].id] = 0
	if _wants("lamp"):
		await _reset("ines", FIELD + Vector3(4, 0, 6))
		aims[me.id] = FIELD + Vector3(0, 0.6, -3)
		_seat(foes[0], S, Vector3(-4, 0, 1), Vector3(0.5, 0.0, -4))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _strip("merjensy_seen_lamp", [10, 22, 32, 36, 44, 90])
		foes[0].health = 90
		aims[foes[0].id] = FIELD + Vector3(0.5, 0.35, -4)
		await _ticks(6)
		keys[foes[0].id] = Command.FIRE
		await _strip("merjensy_seen_feed", [14, 40, 80])
		keys[foes[0].id] = 0
		await _press(foes[0], Command.ABILITY_1)
		await _strip("merjensy_seen_overload", [12, 30, 44, 50, 54, 62, 80])
		await _ticks(10)
		await _reset(S)
		aims[me.id] = FIELD + Vector3(1.0, 0, -5)
		await _ticks(20)
		await _press(me, Command.ABILITY_2, 6)
		await _strip("merjensy_own_lamp", [16, 34, 40, 80])
	if _wants("break"):
		await _reset("ines", FIELD + Vector3(4, 0, 4))
		aims[me.id] = FIELD + Vector3(0.5, 0.45, -4)
		_seat(foes[0], S, Vector3(-4, 0, 1), Vector3(0.5, 0.0, -4))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _ticks(60)
		for t in Session.things.all:
			Session.server.hurt_thing(t, 9999, me)
		await _strip("merjensy_lamp_break", [3, 7, 14, 30])
	if _wants("light"):
		await _reset("ines", FIELD + Vector3(4, 0, 7))
		aims[me.id] = FIELD + Vector3(0, 1.0, -3)
		_seat(foes[0], S, Vector3(-3, 0, -1), Vector3(1.5, 0.0, -5))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _ticks(50)
		await _press(foes[0], Command.ULTIMATE)
		await _strip("merjensy_seen_light", [30, 80, 94, 100, 112, 180])


func koshen() -> void:
	var S := "koshen"
	if _wants("claws"):
		await _reset(S)
		_seat(foes[0], "ines", Vector3(-0.3, 0, -2.0), Vector3(0, 1.4, 0))
		await _ticks(30)
		keys[me.id] = Command.FIRE
		await _strip("koshen_own_claws", [9, 12, 15, 20, 36, 40])
		keys[me.id] = 0
		await _reset("ines", FIELD + Vector3(4, 0, 3))
		aims[me.id] = FIELD + Vector3(0, 1.2, -1.5)
		_seat(foes[0], S, Vector3.ZERO, Vector3(0, 1.3, -8))
		_seat(mates[0], "morra", Vector3(0.2, 0, -2.0), Vector3(0, 1.4, 0))
		await _ticks(30)
		keys[foes[0].id] = Command.FIRE
		await _strip("koshen_seen_claws", [9, 12, 15, 20, 36, 40])
		keys[foes[0].id] = 0
	if _wants("rubble"):
		await _reset(S)
		_seat(foes[0], "sunday", Vector3(0.6, 0, -9), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.5, 1.7, -9)
		await _ticks(20)
		await _press(me, Command.ALT)
		await _strip("koshen_own_rubble", [10, 18, 24, 32, 38])
		await _reset("ines", FIELD + Vector3(4, 0, 5))
		aims[me.id] = FIELD + Vector3(0, 1.0, -3)
		_seat(foes[0], S, Vector3(-4, 0, 0), Vector3(4, 0.3, -5))
		await _ticks(20)
		await _press(foes[0], Command.ALT)
		await _strip("koshen_seen_rubble", [10, 20, 28, 34, 40, 50])
	if _wants("dig"):
		await _reset("ines", FIELD + Vector3(4, 0, 5))
		aims[me.id] = FIELD + Vector3(-1, 0.4, -3)
		_seat(foes[0], S, Vector3(-3.6, 0, -1), Vector3(1.5, 0.0, -6))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _strip("koshen_seen_dig", [10, 36, 54, 60, 66, 100])
		keys[foes[0].id] = Command.JUMP
		moves_forward(foes[0])
		await _strip("koshen_seen_hole", [10, 20, 30, 40, 56, 70])
		keys[foes[0].id] = 0
	if _wants("listen"):
		await _reset("ines", FIELD + Vector3(3, 0, 5))
		aims[me.id] = FIELD + Vector3(-1, 0.7, -2)
		_seat(foes[0], S, Vector3(-1, 0, -2), Vector3(3, 1.2, 5))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_1)
		await _strip("koshen_seen_listen", [10, 24, 40, 60])
	if _wants("cave"):
		await _reset("ines", FIELD + Vector3(4, 0, 9))
		aims[me.id] = FIELD + Vector3(0, 0.6, -2)
		_seat(foes[0], S, Vector3(-7, 0, 3), Vector3(0, 0.0, -3))
		_seat(mates[0], "morra", Vector3(1, 0, -3), Vector3(0, 1.4, 5))
		await _ticks(20)
		await _press(foes[0], Command.ULTIMATE, 6)
		await _strip("koshen_seen_cave", [30, 80, 118, 126, 134, 150])
		await _strip("koshen_seen_held", [20, 60])


func moves_forward(p: Player) -> void:
	walks[p.id] = Vector3(0, 0, -1)


func morra() -> void:
	var S := "morra"
	if _wants("bolt"):
		await _reset(S)
		_seat(foes[0], "sunday", Vector3(0.6, 0, -9), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.5, 1.3, -9)
		await _ticks(30)
		await _press(me, Command.FIRE)
		await _strip("morra_own_bolt", [1, 3, 6, 9, 13])
		await _reset("ines", FIELD + Vector3(4, 0, 5))
		aims[me.id] = FIELD + Vector3(0, 1.4, -4)
		_seat(foes[0], S, Vector3(-4, 0, -2), Vector3(5, 1.4, -7))
		await _ticks(30)
		await _press(foes[0], Command.FIRE)
		await _strip("morra_seen_bolt", [1, 3, 5, 8, 12])
	if _wants("kite"):
		await _reset("ines", FIELD + Vector3(4, 0, 8))
		aims[me.id] = FIELD + Vector3(-1, 1.8, -3)
		_seat(mates[0], S, Vector3(-1, 0, -3), Vector3(3, 1.4, -3))
		_seat(mates[1], "sunday", Vector3(1, 0, -2), Vector3(3, 1.4, -3))
		mates[1].health = 120
		await _ticks(60)
		await _strip("morra_seen_kite", [10, 40])
		await _press(mates[0], Command.ABILITY_1)
		await _strip("morra_seen_stake", [20, 34, 40, 50])
		await _reset("ines", FIELD + Vector3(4, 0, 8))
		aims[me.id] = FIELD + Vector3(-1, 2.6, -3)
		_seat(foes[0], S, Vector3(-1, 0, -3), Vector3(3, 1.4, -3))
		await _ticks(60)
		await _press(foes[0], Command.ABILITY_2)
		await _strip("morra_seen_ride", [20, 36, 44, 60])
		for t in Session.things.all:
			if t.owner == foes[0].slot:
				Session.server.hurt_thing(t, 9999, me)
		await _strip("morra_kite_down", [3, 8, 16, 30])
	if _wants("cloth"):
		await _reset("ines", FIELD + Vector3(4, 0, 10))
		aims[me.id] = FIELD + Vector3(-1, 2.0, -3)
		_seat(foes[0], S, Vector3(-1, 0, -3), Vector3(3, 1.4, 3))
		await _ticks(60)
		await _press(foes[0], Command.ULTIMATE)
		await _strip("morra_seen_cloth", [40, 84, 94, 102, 116, 160])


func people() -> void:
	if _wants("kill"):
		await _reset("ines")
		_seat(foes[0], "sunday", Vector3(0.3, 0, -7), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.3, 1.3, -7)
		await _ticks(30)
		await _press(me, Command.FIRE)
		Session.server.damage(foes[0], 9999, me.id)
		await _strip("people_kill", [2, 5, 9, 16, 30, 50])
	if _wants("spawn"):
		await _reset("ines")
		_seat(foes[0], "sunday", Vector3(0.3, 0, -6), Vector3(0, 1.4, 0))
		await _ticks(30)
		Session.server.damage(foes[0], 9999, me.id)
		await _ticks(30)
		Session.server.respawn(foes[0])
		_seat(foes[0], "sunday", Vector3(0.3, 0, -6), Vector3(0, 1.4, 0))
		await _strip("people_spawn", [4, 10, 18, 40, 70])
	if _wants("land"):
		await _reset("ines", FIELD + Vector3(4, 0, 4))
		aims[me.id] = FIELD + Vector3(0, 0.8, -1)
		_seat(foes[0], "koshen", Vector3(-1, 0, -1), Vector3(-8, 1.4, -1))
		await _ticks(20)
		await _press(foes[0], Command.JUMP)
		await _strip("people_land", [4, 40, 58, 62, 66, 74])
		walks[foes[0].id] = Vector3(-1, 0, -0.4)
		await _strip("people_run", [20, 30, 40])


## The cart, the water and people seen through a wall.
func world() -> void:
	var cart: Vector3 = main.view.cart.position
	if _wants("cart"):
		await _reset("ines", cart + Vector3(3.5, 0, 7))
		aims[me.id] = cart + Vector3(0, 1.0, 0)
		await _ticks(40)
		await _shot("world_cart_hit_000")
		await _press(me, Command.FIRE)
		await _strip("world_cart_hit", [2, 5, 10, 18, 30])
		print("strip cart moments ", Vfx.stage.recent)
		await _ticks(60)
		main.game.happened.emit({"type": "captured", "crew": me.crew})
		await _strip("world_captured", [3, 8, 16, 26, 40, 60])
		main.game.happened.emit({"type": "stolen", "crew": 1 - me.crew})
		await _strip("world_stolen", [3, 8, 16, 26, 40, 60])
	if _wants("water"):
		var pool: Vector3 = MapData.water_areas()[1].get_center()
		await _reset("ines", Vector3(pool.x, 0, pool.z + 5))
		aims[me.id] = Vector3(pool.x, 0.0, pool.z - 1)
		await _ticks(40)
		await _press(me, Command.FIRE)
		await _strip("world_water_shot", [2, 6, 12, 20, 32, 50])
		_put(foes[0], Heroes.find("koshen"), Vector3(pool.x - 2, 3, pool.z - 2), Vector3(pool.x + 9, 1, pool.z - 2))
		await _strip("world_water_fall", [20, 34, 42, 50, 60, 76])
		walks[foes[0].id] = Vector3(0, 0, -1)
		await _strip("world_water_wade", [20, 40, 60])
	if _wants("through"):
		await _reset("ines")
		_seat(foes[0], "sunday", Vector3(7, 0, -9), Vector3(0, 1.4, 0))
		_seat(foes[1], "koshen", Vector3(-1.5, 0, -8), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(3, 1.3, -9)
		for f: Player in [foes[0], foes[1]]:
			Session.reveals.show(me.crew, f.slot, Session.reveals.OUTLINE, 400)
		await _strip("world_through", [30, 60, 90])


func sunday() -> void:
	var S := "sunday"
	if _wants("own_swing"):
		await _reset(S)
		_seat(foes[0], "ines", Vector3(-0.5, 0, -3.4), Vector3(0, 1.4, 0))
		await _ticks(30)
		await _press(me, Command.FIRE)
		await _strip("sunday_own_swing", [12, 15, 17, 20, 24])
	if _wants("seen_swing"):
		await _reset("ines", FIELD + Vector3(4, 0, 4))
		aims[me.id] = FIELD + Vector3(0, 1.2, -1.5)
		_seat(foes[0], S, Vector3.ZERO, Vector3(0, 1.3, -8))
		_seat(mates[0], "morra", Vector3(0.3, 0, -3.2), Vector3(0, 1.4, 0))
		await _ticks(30)
		await _press(foes[0], Command.FIRE)
		await _strip("sunday_seen_swing", [10, 15, 17, 20, 24])
	if _wants("own_ring"):
		await _reset(S)
		_seat(foes[0], "ines", Vector3(1.5, 0, -11), Vector3(0, 1.4, 0))
		await _ticks(30)
		await _press(me, Command.ABILITY_1)
		await _ticks(14)
		keys[foes[0].id] = Command.FIRE
		await _strip("sunday_own_ring", [8, 18, 40, 62, 122])
		keys[foes[0].id] = 0
	if _wants("seen_ring"):
		await _reset("ines", FIELD + Vector3(3, 0, 11))
		aims[me.id] = FIELD + Vector3(0, 1.3, 0)
		_seat(foes[0], S, Vector3.ZERO, Vector3(3, 1.4, 11))
		await _ticks(30)
		await _press(foes[0], Command.ABILITY_1)
		await _ticks(10)
		keys[me.id] = Command.FIRE
		await _strip("sunday_seen_ring", [6, 16, 24, 40, 70, 144])
		keys[me.id] = 0
	if _wants("own_drop"):
		await _reset(S)
		aims[me.id] = FIELD + Vector3(1.0, 0, -7)
		_seat(foes[0], "koshen", Vector3(1.0, 0, -7), Vector3(0, 1.4, 0))
		await _ticks(20)
		keys[me.id] = Command.ABILITY_2
		await _ticks(12)
		await _shot("sunday_own_drop_000")
		keys[me.id] = 0
		await _strip("sunday_own_drop", [20, 38, 46, 60])
	if _wants("seen_drop"):
		await _reset("ines", FIELD + Vector3(5, 0, 5))
		aims[me.id] = FIELD + Vector3(0, 1.0, -3)
		_seat(foes[0], S, Vector3(-6, 0, 2), Vector3(0, 0, -3))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _strip("sunday_seen_drop", [20, 36, 44, 52])
		keys[me.id] = Command.FIRE
		await _strip("sunday_seen_bell", [30, 60])
		await _ticks(200)
		for t in Session.things.all:
			print("bell left ", t.health)
		keys[me.id] = 0
	if _wants("bell_break"):
		await _reset("ines", FIELD + Vector3(5, 0, 5))
		aims[me.id] = FIELD + Vector3(0, 1.0, -3)
		_seat(foes[0], S, Vector3(-6, 0, 2), Vector3(0, 0, -3))
		await _ticks(20)
		await _press(foes[0], Command.ABILITY_2, 6)
		await _ticks(70)
		for t in Session.things.all:
			Session.server.hurt_thing(t, 9999, me)
		await _strip("sunday_bell_break", [4, 10, 18, 30])
	if _wants("own_toll"):
		await _reset(S)
		_seat(foes[0], "ines", Vector3(1.5, 0, -9), Vector3(0, 1.4, 0))
		await _ticks(20)
		await _press(me, Command.ULTIMATE)
		await _strip("sunday_own_toll", [30, 80, 93, 98, 106, 120])
	if _wants("seen_toll"):
		await _reset("ines", FIELD + Vector3(3, 0, 11))
		aims[me.id] = FIELD + Vector3(0, 1.2, 0)
		_seat(foes[0], S, Vector3.ZERO, Vector3(3, 1.4, 11))
		_seat(mates[0], "morra", Vector3(-4, 0, 4), Vector3(0, 1.4, 0))
		await _ticks(20)
		await _press(foes[0], Command.ULTIMATE)
		await _strip("sunday_seen_toll", [30, 80, 93, 98, 106, 130])
