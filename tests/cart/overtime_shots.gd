extends "res://tests/main/shots.gd"
## The HUD in overtime, for the holders and for the other crew: as it begins, and with the bar running down.
## Needs a window:
##   tests/motion/window.sh 120 <log> --audio-driver Dummy res://tests/cart/overtime_shots.tscn -- --height=1080 --map=hill --out=<folder>

const FRAC := 0.55

var out := ""


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1) + "/"
	folder = out
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(1.0)
	main.ui.play(8747)
	await _wait(2.0)
	var me: Player = Session.local
	var rules: RoundRules = main.game.rules
	main.ui.lock_hero(Built.find("sunday"))
	rules.debug_skip_vote()
	await _wait(6.0) # the doors' own words are gone
	for p: Player in Session.players.values():
		if p != me:
			p.brain = Callable() # they stand where they are put and hold fire
	var mate: Player = _others(me.crew)[0]
	var foe: Player = _others(1 - me.crew)[0]
	for side: String in ["holders", "others"]:
		var crew := me.crew if side == "holders" else 1 - me.crew
		var holder := me if side == "holders" else foe
		rules.overtime = false
		rules.time_left = 200.0
		var cart: Vector3 = await _set_out(rules, crew)
		var along: Vector3 = -(Session.cart.at(main.game.now).basis.z)
		var aside := Vector3(-along.z, 0, along.x).normalized()
		var beside := _floor(cart + aside * 3.2, cart)
		var back := _floor(MapData.path_point(MapData.route_path(crew, rules.routes[crew]),
				maxf(rules.cart_s - 7.5, 0.0)), cart)
		face = cart + Vector3(0, 0.8, 0)
		_put(holder, beside, cart)
		if holder != me:
			_put(me, back, face)
		await _wait(0.3)
		rules.time_left = 0.05
		await _wait(0.45)
		await _save("overtime_%s_1_start" % side)
		# the line is gone, the holder is still on it and goes along with it
		for i in 28:
			await _wait(0.1)
			_put(holder, _floor(rules.cart_pos + aside * 3.2, rules.cart_pos), rules.cart_pos)
		await _save("overtime_%s_2_held" % side)
		cart = rules.cart_pos
		beside = _floor(cart + aside * 3.2, cart)
		back = _floor(cart - along * 8.5, cart)
		face = cart + Vector3(0, 0.8, 0)
		var far := _floor(cart - aside * 2.0 - along * 11.0, cart)
		_put(holder, far if holder != me else back, cart)
		await _wait(1.5)
		await _save("overtime_%s_3_running" % side)
		_put(holder, beside, cart)
		if side == "others": # one of mine gets up on it: stopped, never taken
			_put(mate, _floor(cart - aside * 3.0, cart), cart)
			await _wait(0.5)
			await _save("overtime_%s_4_contested" % side)
		_put(mate, MapData.base_spawns(mate.crew)[mate.slot % 5], Vector3.ZERO)
	# the shop, at home, has a clock of its own
	_put(me, MapData.base_spawns(me.crew)[me.slot % 5], Vector3.ZERO)
	await _wait(0.3)
	main.ui.shop.open("shop")
	await _wait(0.6)
	await _save("overtime_shop")
	print("done")
	get_tree().quit()


## The cart set out on `crew`'s way with nobody near, and where it stands.
func _set_out(rules: RoundRules, crew: int) -> Vector3:
	for p: Player in Session.players.values():
		_put(p, MapData.base_spawns(p.crew)[p.slot % 5], Vector3.ZERO)
	rules.debug_set_cart(crew, FRAC)
	await _wait(0.6)
	return rules.cart_pos


## The floor at `at`, or where the cart stands if there is none near.
func _floor(at: Vector3, cart: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, cart.y + 2.4, at.z), Vector3(at.x, cart.y - 6.0, at.z), 1)
	var hit: Dictionary = main.map.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else at
