extends Node
## The cart sounds like what it is: rubber and steel on Danton, wood elsewhere, also after the map changes. Real rules, no
## screen, no sound card:   godot --headless --audio-driver Dummy --path . res://tests/sound/cart_test.tscn -- [first map]
const MAIN := preload("res://main/main.tscn")
const Sound := preload("res://ui/sound.gd")
const Foley := preload("res://ui/foley.gd")
const Player := preload("res://player/player.gd")
const OTHER := {"ring": "valla", "valla": "ring", "hill": "ring", "city": "ring"}

var main: Node3D
var heard := {}
var failed := 0


func check(ok: bool, text: String) -> void:
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ready() -> void:
	var first: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "ring"
	Sound.forced = true
	Engine.max_fps = 90
	main = MAIN.instantiate()
	main.options = {"map": first, "scripted": "1", "name": "You", "test": "1", "host": "1", "port": str(8940 + first.length()), "hero": "ines"}
	add_child(main)
	while not Session.local or main.game.state.is_empty():
		await get_tree().process_frame
	var foley: Node = main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == Foley)[0]
	foley.sound.played.connect(func(s: String, _a: Variant, _b: Variant, _c: Variant, _d: Variant) -> void: heard[s] = true)
	await get_tree().create_timer(4.0).timeout # the screen has to be up
	await _rolls(foley, first)
	MapData.use(OTHER[first]) # as after a vote; the cart itself is moved by hand
	await _rolls(foley, OTHER[first])
	print("%d wrong" % failed)
	get_tree().quit(failed)


func _rolls(foley: Node, map: String) -> void:
	heard.clear()
	foley.set_process(false)
	var kind := "truck" if map == "ring" else "cart"
	var at: Vector3 = foley.sound._ear().origin + Vector3(-7, -1, 5) # past whoever listens
	var playing := false
	for i in 330: # eleven seconds: rolls nine, stands two
		if i < 270:
			at.x += 1.5 / 30.0
		foley.hud.cart_at = at
		foley._cart_wheels(1.0 / 30.0)
		playing = playing or (foley._cart.playing and i > 60 and i < 260)
		if i % 30 == 0:
			await get_tree().process_frame
	check(foley._cart.get_meta("name") == kind + "_loop" and playing, "%s: rolls as %s" % [map, foley._cart.get_meta("name")])
	check(foley._cart.stream and foley._cart.stream.loop and foley._cart.stream.resource_path.ends_with(kind + "_loop.ogg"), "%s: that file, going round" % map)
	check(not foley._cart.playing, "%s: silent when it stands" % map)
	var cart: Array = heard.keys().filter(func(s: String) -> bool: return s.begins_with("cart_") or s.begins_with("truck_"))
	cart.sort()
	check(cart == [kind + "_creak", kind + "_go", kind + "_stop"], "%s: %s" % [map, cart])
