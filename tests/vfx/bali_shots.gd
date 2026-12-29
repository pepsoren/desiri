extends "res://tests/vfx/mender_shots.gd"
## Every effect of Bali's as a strip of moments, through his own eyes, a friend's and an enemy's, near and at 25 m, at
## 1080p, to screens/vfx/bali_*.png (with `hill` to screens/vfx/bali_hill_*.png). Needs a window:
##   tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/bali_shots.tscn -- [only=own] [hill] [reduced] [film] thrust|walls|leaps|vault|throw|marks|fists|back|built|cut|costs|some
## then tests/vfx/strips.sh bali. With `film` each is kept as a clip, a picture every second tick: tests/vfx/film.sh bali

const State := preload("res://abilities/bali_state.gd")
const B := "bali"
var film := false


func _ready() -> void:
	film = "film" in OS.get_cmdline_user_args()
	super()


## only= may name several: only=own_throw,far
func _wants(title: String) -> bool:
	return only == "" or Array(only.split(",")).any(func(o: String) -> bool: return title.contains(o))


func _strip(title: String, ticks: Array) -> void:
	title = (B + "_hill_" if hill else B + "_") + title
	if film:
		await _film(title, mini(ticks[-1], 130))
		return
	var start := NetworkTime.tick
	for t: int in ticks:
		while NetworkTime.tick < start + t:
			await get_tree().process_frame
		await _shot("%s_%03d" % [title, t])
	print("strip ", title)


## Those that `only` names, from whichever part.
func some() -> void:
	for part: String in ["thrust", "walls", "leaps", "vault", "throw", "marks", "fists", "back", "cut", "built"]:
		await call(part)


func thrust() -> void:
	if _wants("own_thrust"):
		await _scene(B, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.1, 0, -3.4), Vector3(0, 1.4, 0)]})
		keys[me.id] = Command.FIRE
		await _strip("own_thrust", [4, 7, 8, 9, 10, 12, 14, 16, 20, 44, 46, 50])
		keys[me.id] = 0
	if _wants("own_free"):
		await _scene(B, Vector3.ZERO, Vector3(0, 1.4, -8))
		keys[me.id] = Command.FIRE
		await _strip("own_free", [7, 8, 9, 10, 12, 14, 17, 21, 26])
		keys[me.id] = 0
	if _wants("seen_thrust"): # an enemy's, from the side, into a friend of mine
		await _scene("ines", Vector3(5.0, 0, -0.5), Vector3(0, 1.1, -1.8), {foes[0]: [B, Vector3.ZERO, Vector3(0, 1.4, -8)], mates[0]: ["morra", Vector3(0, 0, -3.3), Vector3(0, 1.4, 0)]})
		keys[foes[0].id] = Command.FIRE
		await _strip("seen_thrust", [6, 8, 9, 10, 11, 13, 15, 18, 22])
		keys[foes[0].id] = 0
	if _wants("faced_thrust"): # at me
		await _scene("ines", Vector3(0, 0, -4.4), Vector3(0, 1.3, 0), {foes[0]: [B, Vector3.ZERO, Vector3(0, 1.4, -8)]})
		keys[foes[0].id] = Command.FIRE
		await _strip("faced_thrust", [6, 8, 9, 10, 12, 14])
		keys[foes[0].id] = 0
	if _wants("far_thrust"):
		await _scene("ines", Vector3(0, 0, 6), Vector3(0, 1.0, -18.5), {foes[0]: [B, Vector3(-2, 0, -19), Vector3(8, 1.4, -19)], mates[0]: ["sunday", Vector3(1.3, 0, -19), Vector3(0, 1.4, -19)]})
		keys[foes[0].id] = Command.FIRE
		await _strip("far_thrust", [7, 9, 10, 11, 13, 16])
		keys[foes[0].id] = 0


func walls() -> void:
	if _wants("own_wall"):
		await _scene(B, Vector3(0, 0, -6), Vector3(3.6, 1.7, -9.4))
		var way: Vector3 = (_at(Vector3(5.0, 1.9, -10.0)) - me.eye()).normalized()
		var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(me.eye(), me.eye() + way * 14.0, 1))
		if hit:
			_put(me, Heroes.find(B), hit.position * Vector3(1, 0, 1) + hit.normal * 2.2 + Vector3(0, field.y, 0), hit.position)
			await _ticks(20)
		keys[me.id] = Command.FIRE
		await _strip("own_wall", [7, 9, 10, 12, 15, 20, 30, 60])
		keys[me.id] = 0
	if _wants("own_floor"):
		await _scene(B, Vector3.ZERO, Vector3(0, 0, -2.2))
		keys[me.id] = Command.FIRE
		await _strip("own_floor", [8, 9, 11, 14, 20, 30])
		keys[me.id] = 0


func leaps() -> void:
	if _wants("own_leap"):
		await _scene(B, Vector3(0, 0, 3), Vector3(0, 1.4, -12), {foes[0]: ["sunday", Vector3(0.1, 0, -6), Vector3(0, 1.4, 0)]})
		await _press(me, Command.ALT)
		await _strip("own_leap", [4, 9, 12, 16, 20, 24, 28, 32, 34, 36, 40, 50])
	if _wants("own_missed"):
		await _scene(B, Vector3(0, 0, 3), Vector3(0, 1.4, -12))
		await _press(me, Command.ALT)
		await _strip("own_missed", [6, 12, 18, 26, 34, 42, 46, 50, 60])
	if _wants("seen_leap"):
		await _scene("ines", Vector3(7, 0, -1), Vector3(0, 1.1, -2), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0, 1.4, -12)], mates[0]: ["morra", Vector3(0, 0, -5), Vector3(0, 1.4, 0)]})
		await _press(foes[0], Command.ALT)
		await _strip("seen_leap", [6, 10, 13, 16, 19, 22, 25, 28, 31, 34, 40, 52])
	if _wants("missed_leap"):
		await _scene("ines", Vector3(7, 0, 0), Vector3(0, 1.1, -2), {foes[0]: [B, Vector3(0, 0, 4), Vector3(0, 1.4, -12)]})
		await _press(foes[0], Command.ALT)
		await _strip("missed_leap", [8, 14, 20, 28, 36, 42, 45, 48, 54, 66])
	if _wants("faced_leap"):
		await _scene("ines", Vector3(0.4, 0, -9), Vector3(0, 1.2, 0), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0.4, 1.4, -9)]})
		await _press(foes[0], Command.ALT)
		await _strip("faced_leap", [8, 14, 20, 26, 32, 38, 42])
	if _wants("far_leap"):
		await _scene("ines", Vector3(0, 0, 6), Vector3(0, 1.0, -18.5), {foes[0]: [B, Vector3(-5, 0, -19), Vector3(8, 1.4, -19)], mates[0]: ["sunday", Vector3(3, 0, -19), Vector3(0, 1.4, -19)]})
		await _press(foes[0], Command.ALT)
		await _strip("far_leap", [8, 14, 20, 26, 30, 33, 36, 44])


func vault() -> void:
	if _wants("own_vault"):
		await _scene(B, Vector3(0, 0, 3), Vector3(0, 0.6, -9), {foes[0]: ["sunday", Vector3(0.1, 0, -9), Vector3(0, 1.4, 0)]})
		me.kit.charge = 1000000
		await _press(me, Command.ULTIMATE)
		await _strip("own_vault", [6, 11, 15, 20, 28, 38, 46, 54, 62, 70, 74, 78, 84, 88, 92, 96, 104, 120])
	if _wants("own_dive_missed"):
		await _scene(B, Vector3(0, 0, 3), Vector3(0, 0, -7))
		me.kit.charge = 1000000
		await _press(me, Command.ULTIMATE)
		await _strip("own_dive_missed", [56, 70, 76, 82, 86, 88, 90, 92, 96, 104, 112, 120, 128])
	if _wants("seen_vault"): # an enemy's, from the side: he comes down on a friend
		await _scene("ines", Vector3(9.5, 0, 0), Vector3(0, 2.6, -2.5), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0, 0.4, -8)], mates[0]: ["morra", Vector3(0, 0, -8), Vector3(0, 1.4, 0)]})
		foes[0].kit.charge = 1000000
		await _press(foes[0], Command.ULTIMATE)
		await _strip("seen_vault", [8, 12, 16, 22, 30, 38, 46, 54, 62, 70, 76, 80, 84, 88, 92, 96, 104, 120])
	if _wants("missed_vault"):
		await _scene("ines", Vector3(7.5, 0, 1), Vector3(0, 0.8, -4), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0, 0, -5)]})
		foes[0].kit.charge = 1000000
		await _press(foes[0], Command.ULTIMATE)
		await _strip("missed_vault", [70, 76, 80, 84, 86, 88, 90, 94, 100, 108, 114, 120, 126])
	if _wants("under_vault"): # and I am where he comes down
		await _scene("ines", Vector3(0.6, 0, -8.5), Vector3(0, 2.6, 0), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0.6, 0.2, -7)]})
		foes[0].kit.charge = 1000000
		await _press(foes[0], Command.ULTIMATE)
		aims[me.id] = _at(Vector3(0, 1.0, 0))
		await _strip("under_vault", [16, 40, 60, 72, 76, 80, 84, 88, 92, 98, 110])
	if _wants("far_vault"):
		await _scene("ines", Vector3(0, 0, 6), Vector3(0, 1.8, -18.5), {foes[0]: [B, Vector3(-4.5, 0, -15), Vector3(2.6, 0, -19)], mates[0]: ["sunday", Vector3(2.6, 0, -19), Vector3(0, 1.4, -19)]})
		foes[0].kit.charge = 1000000
		await _press(foes[0], Command.ULTIMATE)
		await _strip("far_vault", [12, 18, 30, 45, 60, 72, 78, 82, 86, 90, 94, 104])


func _throws(by: Player, at: Player) -> void:
	aims[by.id] = _chest(at) + Vector3(0, 0.1, 0) if at else aims[by.id]
	await _ticks(10)
	await _press(by, Command.ABILITY_1)


func throw() -> void:
	if _wants("own_throw"):
		await _scene(B, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.6, 0, -13), Vector3(0, 1.4, 0)]})
		await _throws(me, foes[0])
		await _strip("own_throw", [8, 16, 23, 26, 28, 30, 33, 37, 41, 43, 45, 48, 54, 70, 110, 160])
	if _wants("seen_throw"):
		await _scene("ines", Vector3(4.6, 0, 3), Vector3(0, 1.3, -4.5), {foes[0]: [B, Vector3(0, 0, 0), Vector3(0, 1.4, -8)], mates[0]: ["morra", Vector3(0, 0, -10), Vector3(0, 1.4, 0)]})
		await _throws(foes[0], mates[0])
		await _strip("seen_throw", [8, 16, 22, 26, 29, 31, 33, 35, 38, 41, 43, 46, 52, 66, 90, 130])
	if _wants("wall_throw"):
		await _scene("ines", Vector3(2, 0, 1), Vector3(3.0, 1.4, -7), {mates[0]: [B, Vector3(-1, 0, -1), Vector3(5.0, 1.9, -10.0)]})
		await _throws(mates[0], null)
		await _strip("wall_throw", [24, 30, 34, 37, 40, 43, 47, 55, 80, 130])
	if _wants("far_throw"):
		await _scene("ines", Vector3(0, 0, 6), Vector3(0, 1.3, -18.5), {foes[0]: [B, Vector3(-2.6, 0, -15), Vector3(4, 5.4, -18)], mates[0]: ["sunday", Vector3(2.2, 0, -21), Vector3(0, 1.4, -19)]})
		await _throws(foes[0], mates[0])
		await _strip("far_throw", [12, 24, 29, 33, 37, 41, 45, 48, 54, 80, 130])


## The sign over somebody who has it in them: at 8, 20 and 30 metres, and in their own eyes.
func marks() -> void:
	for far: float in [8.0, 20.0, 30.0]:
		if not _wants("marked%d" % int(far)):
			continue
		await _scene("ines", Vector3(0, 0, 6), Vector3(0, 1.4, -8), {mates[0]: [B, Vector3(3, 0, 1), Vector3(-1, 1.4, -7)], foes[0]: ["sunday", Vector3(-1, 0, -7), Vector3(0, 1.4, 9)], foes[1]: ["ines", Vector3(1.6, 0, -7), Vector3(0, 1.4, 9)]})
		await _throws(mates[0], foes[0])
		await _ticks(46)
		_put_keep(foes[0], Vector3(-1, 0, 6 - far))
		_put_keep(foes[1], Vector3(1.6, 0, 6 - far))
		aims[me.id] = _at(Vector3(0.3, 1.4, 6 - far))
		main.ui.show()
		await _strip("marked%d" % int(far), [20, 120, 240, 320])
		main.ui.hide()
	if _wants("own_marked"):
		await _scene("ines", Vector3(0, 0, -9), Vector3(0, 1.2, 0), {foes[0]: [B, Vector3.ZERO, Vector3(0, 1.4, -9)]})
		await _throws(foes[0], me)
		main.ui.show()
		await _strip("own_marked", [30, 38, 41, 44, 60, 150, 300, 380])
		main.ui.hide()


func fists() -> void:
	if _wants("own_fists"):
		await _scene(B, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.1, 0, -9), Vector3(0, 1.4, 0)]})
		aims[me.id] = _at(Vector3(4, 1.4, -9)) # past them: his hands are empty, nobody has it
		await _press(me, Command.ABILITY_1)
		await _ticks(60)
		_put_keep(foes[0], Vector3(0.1, 0, -2.0))
		aims[me.id] = _at(Vector3(0.1, 1.35, -2.0))
		await _ticks(6)
		keys[me.id] = Command.FIRE
		await _strip("own_fists", [6, 7, 8, 10, 13, 26, 27, 28, 30, 34, 46, 47, 48, 50, 54, 60])
		keys[me.id] = 0
	if _wants("seen_fists"):
		await _scene("ines", Vector3(5, 0, -0.5), Vector3(0, 1.1, -1.2), {foes[0]: [B, Vector3.ZERO, Vector3(4, 5, -9)], mates[0]: ["morra", Vector3(0, 0, -2.0), Vector3(0, 1.4, 0)]})
		await _press(foes[0], Command.ABILITY_1)
		await _ticks(60)
		aims[foes[0].id] = _at(Vector3(0, 1.35, -2.0))
		await _ticks(10)
		keys[foes[0].id] = Command.FIRE
		await _strip("seen_fists", [7, 9, 11, 14, 27, 29, 31, 34, 47, 49, 51, 54, 60])
		keys[foes[0].id] = 0
	if _wants("seen_kick"):
		await _scene("ines", Vector3(7, 0, -1), Vector3(0, 1.1, -2), {foes[0]: [B, Vector3(0, 0, 3), Vector3(4, 5, -9)], mates[0]: ["morra", Vector3(0, 0, -4), Vector3(0, 1.4, 0)]})
		await _press(foes[0], Command.ABILITY_1)
		await _ticks(60)
		aims[foes[0].id] = _at(Vector3(0, 1.4, -12))
		await _ticks(10)
		await _press(foes[0], Command.ALT)
		await _strip("seen_kick", [8, 14, 20, 26, 29, 32, 35, 40, 50])


func back() -> void:
	if _wants("own_back"): # he goes to them and pulls it out
		await _scene(B, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.1, 0, -8), Vector3(0, 1.4, 0)]})
		await _throws(me, foes[0])
		await _ticks(50)
		_put_keep(foes[0], Vector3(0.1, 0, -2.4))
		aims[me.id] = _at(Vector3(0.1, 1.2, -2.4))
		await _ticks(10)
		await _strip("own_near", [2, 14, 26])
		await _press(me, Command.ABILITY_1)
		await _strip("own_back", [4, 9, 13, 15, 16, 17, 19, 22, 28])
	if _wants("seen_back"):
		await _scene("ines", Vector3(5, 0, -1), Vector3(0, 1.1, -1.2), {foes[0]: [B, Vector3.ZERO, Vector3(0, 1.4, -8)], mates[0]: ["morra", Vector3(0, 0, -2.4), Vector3(0, 1.4, 0)]})
		await _throws(foes[0], mates[0])
		await _ticks(60)
		await _press(foes[0], Command.ABILITY_1)
		await _strip("seen_back", [4, 10, 14, 17, 19, 21, 24, 30])
	if _wants("seen_cord"): # the time is up
		await _scene("ines", Vector3(5.5, 0, 2), Vector3(0, 1.0, -3.6), {foes[0]: [B, Vector3(0, 0, 0), Vector3(0, 1.4, -8)], mates[0]: ["morra", Vector3(0, 0, -8), Vector3(0, 1.4, 0)]})
		await _throws(foes[0], mates[0])
		await _ticks(330)
		await _strip("seen_cord", [20, 60, 80, 90, 94, 97, 100, 103, 106, 109, 112, 116, 122, 130])
	if _wants("own_cord"):
		await _scene(B, Vector3.ZERO, Vector3(4, 1.4, -9))
		await _press(me, Command.ABILITY_1)
		await _ticks(330)
		await _strip("own_cord", [20, 60, 80, 90, 94, 97, 100, 103, 106, 109, 112, 116, 122, 130])


## Thrust, leap, dive and spear against the cart, and against what people build.
func built() -> void:
	for what: String in ["cart", "bell"]:
		if not ["own_%s", "leap_%s", "dive_%s", "throw_%s"].any(func(t: String) -> bool: return _wants(t % what)):
			continue
		if what == "cart":
			main.game.rules.debug_set_cart(0, 0.4)
			await _ticks(20)
			field = main.game.rules.cart_pos
		var spot := Vector3.ZERO if what == "cart" else Vector3(0, 0, -5)
		var stand := func() -> void:
			if what == "bell":
				var now := NetworkTime.tick
				Session.things.add(foes[0], Kit.TWO, _at(spot), now - 20, now, now + 900, 500)
		var others := {foes[0]: ["sunday", Vector3(9, 0, -12), Vector3(0, 1.4, 0)]}
		if _wants("own_" + what):
			await _scene(B, spot + Vector3(0, 0, 3.4), spot + Vector3(0, 0.9, 0), others)
			stand.call()
			keys[me.id] = Command.FIRE
			await _strip("own_" + what, [8, 9, 10, 12, 15, 20])
			keys[me.id] = 0
		for blow: Array in [["leap_", Command.ALT, [16, 24, 27, 30, 33, 38, 46]], ["dive_", Command.ULTIMATE, [70, 90, 100, 106, 112, 118, 126]], ["throw_", Command.ABILITY_1, [20, 28, 31, 34, 37, 42, 60, 110]]]:
			if _wants(blow[0] + what) and not (what == "cart" and blow[0] == "dive_"): # a dive comes down beside it, never on it
				var by := others.duplicate()
				by[mates[0]] = [B, spot + Vector3(0, 0, 4.6 if what == "cart" else 6.5), spot + Vector3(0, 0.9, 0)]
				await _scene("ines", spot + Vector3(3.6, 0, 5.0), spot + Vector3(0, 1.2, 1.0), by)
				stand.call()
				if what == "cart": # it rolls
					spot = main.game.rules.cart_pos - field
					aims[me.id] = _at(spot + Vector3(0, 1.2, 0.5))
					aims[mates[0].id] = _at(spot + Vector3(0, 0.9, 0))
					await _ticks(6)
				mates[0].kit.charge = 1000000
				await _press(mates[0], blow[1])
				await _strip(blow[0] + what, blow[2])
	field = FIELD


## Broken off in the middle: nothing may hang in the air.
func cut() -> void:
	for part: Array in [["leap", Command.ALT, 20, false], ["rise", Command.ULTIMATE, 34, false], ["dive", Command.ULTIMATE, 76, true], ["spear", Command.ABILITY_1, 60, true], ["wind", Command.ABILITY_1, 14, false]]:
		if not _wants("cut_" + part[0]):
			continue
		await _scene("ines", Vector3(8, 0, 0), Vector3(0, 1.6, -2.5), {foes[0]: [B, Vector3(0, 0, 3), Vector3(0, 0.6, -8)], mates[0]: ["morra", Vector3(0, 0, -8), Vector3(0, 1.4, 0)]})
		foes[0].kit.charge = 1000000
		await _press(foes[0], part[1])
		await _ticks(part[2])
		if part[3]:
			Session.server.damage(foes[0], 9999, me.id)
		else:
			foes[0].kit.affect(Kit.SILENCE, 60)
		await _strip("cut_" + part[0], [0, 3, 6, 12, 24, 50])


## What drawing him takes, everything going on.
func costs() -> void:
	await _scene("ines", Vector3(0, 0, 5), Vector3(0, 1.4, -8), {mates[0]: [B, Vector3(2, 0, 2), Vector3(0, 1.4, -8)], mates[1]: [B, Vector3(-3, 0, 0), Vector3(-1, 0.3, -8)],
			foes[0]: ["sunday", Vector3(-1, 0, -8), Vector3(0, 1.4, 9)], foes[1]: [B, Vector3(3, 0, -6), Vector3(3, 1.2, 0)]})
	var it: Node3D
	for n: Node in main.find_children("*", "Node3D", true, false):
		if n.get_script() and n.get_script().resource_path == "res://abilities/bali_view.gd":
			it = n
	var all := []
	var port := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var measure := func(title: String, seconds: float) -> void:
		var took := []
		var card := []
		var most := 0
		var end := Time.get_ticks_msec() + seconds * 1000.0
		while Time.get_ticks_msec() < end:
			await get_tree().process_frame
			most = maxi(most, Vfx.stage._cords.visible_instance_count)
			var t := Time.get_ticks_usec()
			it._process(0.0)
			took.append(Time.get_ticks_usec() - t)
			card.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
		took.sort()
		card.sort()
		all.append("%s: scripts middle %d us, 99%% %d us; card middle %.2f ms, 99%% %.2f ms; lines at most %d" % [title, took[took.size() / 2], took[int(took.size() * 0.99)], card[card.size() / 2], card[int(card.size() * 0.99)], most])
	await measure.call("nothing", 1.5)
	keys[foes[1].id] = Command.FIRE
	keys[mates[0].id] = Command.FIRE
	await measure.call("two that thrust", 3.0)
	mates[1].kit.charge = 1000000
	await _press(mates[1], Command.ULTIMATE)
	await measure.call("and a vault", 2.2)
	keys[mates[0].id] = 0
	await _ticks(30)
	aims[mates[0].id] = _chest(foes[0])
	await _press(mates[0], Command.ABILITY_1)
	await _ticks(50)
	const Lines := preload("res://vfx/kit.gd")
	for i in 3: # by turns, or whatever else the computer does would be taken for ours
		await measure.call("two that thrust, a cord and the sign", 0.8)
		Lines.off = true
		await measure.call("the same without effects", 0.8)
		Lines.off = false
	print("\n".join(all))


## Smaller and three at a time: writing them took longer than playing them.
func _write() -> void:
	var tasks := []
	for k: Array in _kept:
		k[1].resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		tasks.append(WorkerThreadPool.add_task(k[1].save_png.bind(OUT + k[0] + ".png")))
		if tasks.size() >= 3:
			WorkerThreadPool.wait_for_task_completion(tasks.pop_front())
	for t: int in tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_kept.clear()
