extends Node
## The shop page with keys and mouse in a hosted game: opens only when it may, buys, takes back, shuts by itself,
## and never votes for a route by accident.

const MAIN := preload("res://main/main.tscn")
const Player := preload("res://player/player.gd")
const Cards := preload("res://abilities/cards.gd")

var main: Node3D
var passed := 0
var failed := 0


func check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	passed += int(ok)
	failed += int(not ok)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func press(key: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		get_viewport().push_input(e)
	await _wait(0.12)


func click(b: Button, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = b.get_global_rect().get_center()
	move.global_position = move.position
	get_viewport().push_input(move, true)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
		e.position = move.position
		e.global_position = move.position
		e.pressed = down
		get_viewport().push_input(e, true)
	await _wait(0.12)


func _ready() -> void:
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You"}
	add_child(main)
	await _wait(0.5)
	main.ui.play(8748)
	await _wait(1.5)
	var me: Player = Session.local
	var shop: Control = main.ui.shop
	var rules: RoundRules = main.game.rules
	var purse = main.game.shop.rules.purses[me.id]
	rules.time_left = 40.0
	main.ui.look_at_hero(0)

	check(not shop.visible, "shut at first")
	await press(KEY_B)
	check(shop.visible and shop.tab == "shop", "B opens the shop during the vote")
	check(not Session.keyboard or not Session.keyboard.enabled, "and the keys are not the hero's meanwhile")
	await press(KEY_1)
	check(shop.column == 0, "1 picks the first kind")
	check(not main.game.state.my_votes.has(me.id), "and is no vote for a route")
	await press(KEY_2)
	check(Array(purse.items) == [4, 0, 0, 0] and roundi(purse.scrap) == 200, "then 2 buys the crowbar: %s, %d left" % [purse.items, purse.scrap])
	check(shop.column == -1, "and lets go of the column")
	await press(KEY_4)
	await press(KEY_1)
	check(purse.items[3] == 0, "no light pack for the 200 that are left")
	await press(KEY_1)
	await press(KEY_1)
	check(Array(purse.items) == [4, 0, 0, 0], "no salt beside the crowbar")
	await click(shop.tiles[2][2])
	check(purse.items[2] == 7 and roundi(purse.scrap) == 0, "a click buys rations")
	await click(shop.undo_button)
	await click(shop.undo_button)
	check(Array(purse.items) == [0, 0, 0, 0] and roundi(purse.scrap) == 450, "undo gives back both, one by one")
	await press(KEY_ESCAPE)
	check(not shop.visible and not main.ui.paused, "Escape shuts it and does not pause")

	shop.open("cards")
	await _wait(0.1)
	var before: PackedByteArray = main.game.shop.mine("sunday")
	check(shop.visible and shop.tab == "cards" and before == Cards.ready_made("sunday"), "the cards begin with the ready-made set")
	await press(KEY_4)
	check(main.game.shop.mine("sunday")[3] == 0, "4 on a full fourth card starts it again")
	await press(KEY_4)
	check(main.game.shop.mine("sunday")[3] == 1, "and once more gives it a point")
	await click(shop.cards[0], MOUSE_BUTTON_RIGHT)
	check(main.game.shop.mine("sunday")[0] == 2, "a right click takes one")
	await click(shop.cards[0])
	check(main.game.shop.mine("sunday")[0] == 3, "a left click gives one")
	await click(shop.cards[1])
	check(main.game.shop.mine("sunday")[1] == 0, "a sixth card is refused")
	check(Cards.legal("sunday", main.game.shop.mine("sunday")), "what is left is legal")
	check(not FileAccess.file_exists("user://cards.json") or main.game.shop.file == "", "a scripted run writes no file")
	shop.close()
	main.ui.lock_hero(0)
	var mine: PackedByteArray = main.game.shop.mine("sunday")
	await press(KEY_B)
	rules.time_left = 0.1
	await _wait(0.8)
	check(rules.phase == RoundRules.Phase.PLAY and shop.visible and shop.tab == "shop", "still open as the round starts, for you are at home")
	check(me.kit.mods.cards == mine, "with your cards on: %s" % [me.kit.mods.cards])
	check(not shop.tabs.cards.visible, "and the cards locked")
	me.place(Vector3(-40, 0.1, 0), 0.0)
	await _wait(0.4)
	check(not shop.visible and not shop.up, "out in the street it shuts by itself")
	await press(KEY_B)
	check(not shop.visible, "and B does nothing")
	me.protected = false
	me.safe_until = 0
	Session.server.damage(me, 900, 0)
	await _wait(0.3)
	purse.scrap = 1000.0
	await press(KEY_B)
	check(not me.alive and shop.visible, "down, it opens")
	await click(shop.tiles[0][0])
	check(purse.items[0] == 1, "and sells")
	await press(KEY_B)
	check(not shop.visible, "B shuts it")
	print("%d passed, %d failed" % [passed, failed])
	Session.leave()
	get_tree().quit(1 if failed else 0)
