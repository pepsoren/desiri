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


## Puts {key: level} into their slots, in that order.
func _own(id: int, what: Dictionary, scrap := 0.0) -> void:
	var purse = main.game.shop.rules.purses[id]
	purse.items = Items.none()
	var slot := 0
	for key: String in what:
		purse.items[slot] = Items.code(Items.find(key), what[key])
		slot += 1
	purse.scrap = scrap
	main.game.shop.rules.revision += 1


func _run() -> void:
	folder = "res://screens/shop/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--width="): # a wide screen, laid out as the game lays one out
			var wide := int(a.get_slice("=", 1))
			screen.size = Vector2i(wide, screen.size.y)
			screen.size_2d_override = Vector2i(roundi(1080.0 * wide / screen.size.y), 1080)
	folder += "%dx%d/" % [screen.size.x, screen.size.y]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _wait(1.0)
	main.ui.play(8741)
	await _wait(2.0)
	var me: Player = Session.local
	var rules: RoundRules = main.game.rules
	var shop: Control = main.ui.shop
	_rename(false)
	_mates_pick()
	main.ui.look_at_hero(1)
	main.ui.lock_hero(1)
	rules.time_left = 39.9
	await _wait(1.2)
	var sets := [{"whetstone": 1, "pack": 1}, {"ladle": 2, "stew": 1}, {"fuse": 1, "salt": 1, "coat": 1}, {"hose": 1, "hobnails": 1},
			{"thermos": 1, "watch": 2}]
	var all := [me.id] + _others(me.crew).map(func(p: Player) -> int: return p.id)
	for i in all.size():
		_own(all[i], sets[i % sets.size()], 740.0 if i == 0 else 120.0)
	await _wait(0.4)
	_press(KEY_B)
	_point(Vector2(20, 1070))
	await _wait(0.6)
	await _save("shop-open")
	_point(_middle(shop.tiles[0][1]))
	await _wait(0.5)
	await _save("shop-hover")
	_press(KEY_2)
	_point(Vector2(20, 1070))
	await _wait(0.4)
	await _save("shop-keys")
	_press(KEY_6)
	await _wait(0.2)
	_own(me.id, {"whetstone": 3, "salt": 1, "plate": 2, "oil": 2, "stew": 1, "pack": 3}, 610.0)
	await _wait(0.6)
	_point(_middle(shop.slots[2]))
	await _wait(0.5)
	await _save("shop-full")
	_press(KEY_5)
	_point(Vector2(20, 1070))
	await _wait(0.4)
	await _save("shop-selling")
	_press(KEY_B)
	await _wait(0.2)
	rules.time_left = 0.2
	await _wait(1.0)
	rules.scores.assign([1, 0])
	rules.debug_set_cart(0, 0.4)
	var at := rules.cart_pos + Vector3(-6, 0, 2.0)
	_put(me, at, at + Vector3(10, 0, 0))
	face = at + Vector3(8, 1.0, 0)
	var foe: Player = _others(1)[0]
	_put(foe, at + Vector3(7, 0, -1.0), at)
	_own(me.id, {"whetstone": 2, "salt": 1, "plate": 2, "oil": 2, "stew": 1, "pack": 3}, 385.0)
	await _wait(1.2)
	await _save("hud")
	Input.action_press("scoreboard")
	await _wait(0.5)
	await _save("scoreboard")
	Input.action_release("scoreboard")
	_put(me, MapData.base_spawns(0)[0], Vector3.ZERO)
	await _wait(0.6)
	await _save("hud-home")
	me.protected = false
	me.safe_until = 0
	Session.server.damage(me, 900, foe.id)
	await _wait(1.0)
	_press(KEY_B)
	await _wait(0.5)
	await _save("shop-down")
	get_tree().quit()
