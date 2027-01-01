extends Node
## Looking on while you are down: whose shoulder it is, how it changes, and that it lets go of you again.
##   tests/main/watch.sh

const MAIN := preload("res://main/main.tscn")
const Keys := preload("res://player/keyboard.gd")
const Binds := preload("res://player/binds.gd")

var main: Node3D
var me: Node
var failed := 0


func _ready() -> void:
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "hero": "ines", "bots": "easy", "no-pick": "1"}
	Session.local_brain = func(_p: Node, _c: RefCounted) -> void: pass
	add_child(main)
	await wait(1.0)
	main.ui.play(8940 + OS.get_process_id() % 10)
	while not Session.local or not Session.server or not main.game.bots:
		await get_tree().process_frame
	main.game.test.skip_vote = true
	while main.game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		await get_tree().process_frame
	me = Session.local
	var watch: Node = main.find_child("Watch", true, false)
	check("there is somebody to do the looking", watch != null)
	await wait(1.0)
	check("not while you stand", not watch.on and me.camera.current)

	while me.is_safe(me._tick): # out of the care the match begins with
		await get_tree().physics_frame
	die()
	await wait(0.7)
	check("first the place you fell", not me.alive and not watch.on and me.camera.current)
	await wait(1.3)
	check("then a mate", watch.on and watch.camera.current and watch.at and watch.at.crew == me.crew and watch.at != me)
	check("the numbers know", main.ui.hud.watch == watch and not main.ui.hud._grey.visible)
	check("it is near them", watch.at and watch.camera.global_position.distance_to(watch.at.view.global_position) < 6.0)

	Session.keyboard = Keys.new()
	await wait(0.2) # the menu lets go of the keys
	await get_tree().process_frame # a timer ends after the frame was dealt with: a press then is seen by nobody
	var seen := {}
	var there: int = watch._crew(me).size() + 1
	for i in there:
		seen[watch.at] = true
		await press("fire")
	check("attack goes round every mate who stands, and the cart (%d of %d)" % [seen.size(), there], there > 2 and seen.size() == there and seen.has(null))
	var now: Node = watch.at
	await press("fire")
	await press(Binds.PLACES[1])
	check("and the first ability goes back", watch.at == now)

	var yaw: float = watch._yaw
	me.look.x += 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	check("the mouse looks round them", absf(angle_difference(yaw, watch._yaw)) > 0.7)

	for i in 60 * 8:
		if me.alive:
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check("back in your own head when you stand", me.alive and not watch.on and me.camera.current and main.ui.hud.watch == null)

	# nobody left
	await wait(4.0) # out of the care you stand up with
	for p: Node in Session.players.values():
		if p.crew == me.crew and p != me:
			Session.server.damage(p, 9999, 0)
	die()
	await wait(2.0)
	check("alone there is the cart (%s, %d stand)" % ["looks on" if watch.on else "does not", watch._crew(me).size()], watch.on and watch.at == null)
	Session.keyboard.free()
	print("%d failed" % failed)
	get_tree().quit(mini(failed, 1))


func die() -> void:
	Session.server.damage(me, 9999, 0)


func press(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame
	await get_tree().process_frame


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func check(what: String, good: bool) -> void:
	print("  %s  %s" % ["ok  " if good else "FAIL", what])
	failed += int(not good)
