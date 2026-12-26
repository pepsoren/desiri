extends "res://tests/main/shots.gd"
## A picture of everything the shop and the cards show, to screens/shop/. Needs a window:
##   tools/window_m.sh 70 <log> res://tests/shop/shots.tscn -- --height=1080

const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		screen.push_input(e)


func _point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at * screen.size.y / 1080.0
	e.global_position = e.position
	screen.push_input(e, true)


func _middle(b: Button) -> Vector2:
	return b.get_global_rect().get_center()


func _own(id: int, what: Dictionary, scrap := 0.0) -> void:
	var purse = main.game.shop.rules.purses[id]
	for key: String in what:
		var at := Items.find(key)
		purse.items[at[0]] = Items.code(at[1], what[key])
	purse.scrap = scrap


func _run() -> void:
	folder = "res://screens/shop/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _wait(1.0)
	main.ui.play(8741)
	await _wait(2.0)
	var me: Player = Session.local
	var rules: RoundRules = main.game.rules
	var shop: Control = main.ui.shop
	_rename(false)
	_mates_pick()
	main.ui.look_at_hero(0)
	rules.time_left = 24.9
	await _wait(0.6)
	await _save("01_pick")
	shop.open("cards")
	await _wait(0.4)
	await _save("02_cards")
	for i in 3:
		shop.take_point(3)
	_point(_middle(shop.cards[1]))
	await _wait(0.4)
	await _save("03_cards_spending")
	shop.reset_cards()
	for i in range(1, 5):
		main.ui.look_at_hero(i)
		await _wait(0.4)
		await _save("04_cards_%s" % Heroes.hero(i).key)
	main.ui.look_at_hero(0)
	shop.show_tab("shop")
	rules.time_left = 17.9
	_point(_middle(shop.tiles[2][0]))
	await _wait(0.4)
	await _save("05_shop_first")
	_point(Vector2(20, 1060))
	_press(KEY_1)
	await _wait(0.3)
	await _save("06_shop_keys")
	_press(KEY_1)
	await _wait(0.4)
	await _save("07_shop_bought")
	shop.close()
	main.ui.lock_hero(0)
	rules.time_left = 0.2
	await _wait(0.8)

	# round three or so
	var sets := [{"salt": 2, "hobnails": 1, "watch": 1}, {"crowbar": 1, "coat": 2, "flask": 1}, {"dye": 1, "coat": 1, "pack": 2},
			{"hobnails": 2, "rations": 1, "watch": 2}, {"salt": 1, "bandage": 3}, {"salt": 1, "coat": 1, "battery": 1},
			{"crowbar": 3}, {"hobnails": 1, "flask": 2, "pack": 1}, {"dye": 2, "watch": 1}, {"coat": 3, "rations": 1}]
	var all := [me.id] + _others(me.crew).map(func(p: Player) -> int: return p.id) + _others(1 - me.crew).map(func(p: Player) -> int: return p.id)
	for i in all.size():
		_own(all[i], sets[i], [740.0, 120.0, 310.0, 55.0, 480.0, 0.0, 0.0, 0.0, 0.0, 0.0][i])
	rules.scores.assign([2, 1])
	_put(me, MapData.base_spawns(0)[0], Vector3.ZERO)
	await _wait(0.8)
	await _save("08_home")
	_press(KEY_B)
	_point(_middle(shop.tiles[0][0]))
	await _wait(0.4)
	await _save("09_shop_home")
	_press(KEY_B)
	rules.debug_set_cart(0, 0.4)
	for p: Player in _others(1):
		_put(p, MapData.base_spawns(1)[p.slot % 5], Vector3.ZERO)
	var at := rules.cart_pos + Vector3(-6, 0, 2.0)
	_put(me, at, at + Vector3(10, 0, 0))
	face = at + Vector3(8, 1.0, 0)
	var foe: Player = _others(1)[0]
	_put(foe, at + Vector3(7, 0, -1.0), at)
	await _wait(0.9)
	await _save("10_play")
	Input.action_press("scoreboard")
	await _wait(0.4)
	await _save("11_scoreboard")
	Input.action_release("scoreboard")
	me.protected = false
	me.safe_until = 0
	Session.server.damage(me, 900, foe.id)
	await _wait(1.0)
	await _save("12_down")
	_press(KEY_B)
	await _wait(0.4)
	await _save("13_shop_down")
	_press(KEY_B)
	rules.scores.assign([4, 3])
	rules._end_round(0, Tuning.POINTS_DELIVERED, "delivered")
	await _wait(0.3)
	rules.time_left = 0.2
	await _wait(1.2)
	await _save("14_match_end")
	Session.leave()
	get_tree().quit()
