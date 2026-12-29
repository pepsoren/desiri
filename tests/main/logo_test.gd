extends Node
## The logo at the start: its times, its waiting, how it is skipped, who sees it; then (--start) the real start of the
## game under it, with --skip somebody who does not want to see it, with --code somebody on the way to a friend.

const Logo := preload("res://ui/logo.gd")
const Start := preload("res://main/start.gd")
const Buses := preload("res://ui/buses.gd")

var failed := 0
var _heard := [] # what came through to the game


func check(ok: bool, text: String) -> void:
	print("  ok    " if ok else "  FAIL  ", text)
	failed += int(not ok)


func _ready() -> void:
	if "--start" in OS.get_cmdline_user_args():
		await _the_start("--skip" in OS.get_cmdline_user_args(), "--code" in OS.get_cmdline_user_args())
	else:
		await get_tree().process_frame # the root takes nobody before
		_who()
		await _whole()
		await _skipped(false)
		await _skipped(true)
		await _calm()
	print("logo: ", "all good" if failed == 0 else "%d failed" % failed)
	get_tree().quit(int(failed > 0))


func _unhandled_input(event: InputEvent) -> void:
	_heard.append(event)


func _press(down := true) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _until(what: Callable, patience: float) -> bool:
	var end := Time.get_ticks_msec() + patience * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return what.call()


func _who() -> void:
	for said: String in ["--server", "--scripted", "--test", "--host", "--lobby", "--online", "--practice", "--tutorial", "--join=10.0.0.2", "--server --port=8810"]:
		check(not Start.wants_logo(said.split(" ")), "none with " + said)
	check(Start.wants_logo(["--logo"]), "one when a test asks")
	check(not Start.wants_logo([]), "none without a screen")


func _new(calm := false) -> Logo:
	var logo := Logo.new()
	logo.calm = calm
	get_tree().root.add_child(logo)
	var seen := []
	logo.set_meta("seen", seen)
	for one: String in ["rests", "stands", "gone"]:
		logo.connect(one, func() -> void: seen.append(one))
	return logo


func _whole() -> void:
	if AudioServer.get_bus_index("Interface") < 0: # as main/start.gd does
		Buses.add("Interface", "Master")
	var logo := _new()
	check(logo._voice.stream != null and logo._voice.bus == &"Interface", "its sound is there")
	logo.play()
	check(logo._voice.playing, "the sound starts with the movement")
	var seen: Array = logo.get_meta("seen")
	check(await _until(func() -> bool: return "stands" in seen, 3.0) and seen == ["rests", "stands"], "it stands")
	OS.delay_msec(700) # as when the map is built
	for i in 5:
		await get_tree().process_frame
	check(is_equal_approx(logo.clock, Logo.STILL) and not logo._voice.playing and logo._pulled() == 0.0, "and waits there in silence, however long")
	_press()
	_press(false)
	logo.queue_free()
	await get_tree().process_frame
	check(_heard.is_empty(), "keys are the logo's as long as it is there")

	logo = _new()
	seen = logo.get_meta("seen")
	logo.play()
	await _until(func() -> bool: return "stands" in seen, 3.0)
	logo.go_on()
	var began := Time.get_ticks_msec()
	check(logo._voice.playing, "the sound goes on with it")
	check(await _until(func() -> bool: return "gone" in seen, 3.0), "the sheet goes")
	var took := (Time.get_ticks_msec() - began) / 1000.0
	check(absf(took - (Logo.OFF - Logo.STILL)) < 0.08, "%.2f s after it was let go" % took)
	check(is_instance_valid(logo) and logo._voice.playing, "and the sound rings on")
	_heard.clear()
	_press()
	_press(false)
	check(_heard.size() == 2, "the keys are the menu's again")
	var id := logo.get_instance_id()
	check(await _until(func() -> bool: return not is_instance_id_valid(id), 4.0), "then nothing is left of it")


func _skipped(standing: bool) -> void:
	_heard.clear()
	var logo := _new()
	var seen: Array = logo.get_meta("seen")
	logo.play()
	if standing:
		await _until(func() -> bool: return "stands" in seen, 3.0)
		logo.go_on()
	else:
		await get_tree().create_timer(0.3).timeout
	_press()
	check(logo.hurried() and _heard.is_empty(), "a key skips it, %s, and goes no further" % ("over the menu" if standing else "in flight"))
	if not standing:
		check(await _until(func() -> bool: return "stands" in seen, 0.3), "it is whole at once")
		await get_tree().create_timer(0.3).timeout
		check(logo._pulled() == 0.0 and not "gone" in seen, "but stays while there is nothing behind it")
		logo.go_on()
	var began := Time.get_ticks_msec()
	check(await _until(func() -> bool: return "gone" in seen, 2.0) and Time.get_ticks_msec() - began < Logo.LEAVE * 1000.0 + 60.0, "and is gone in %d ms" % (Time.get_ticks_msec() - began))
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(logo), "with its sound")


func _calm() -> void:
	var logo := _new(true)
	var seen: Array = logo.get_meta("seen")
	logo.play()
	var most := [0.0]
	var frame := func() -> void: most[0] = maxf(most[0], (logo._sheet as Node2D).position.length())
	get_tree().process_frame.connect(frame)
	await _until(func() -> bool: return "stands" in seen, 3.0)
	logo.go_on()
	await _until(func() -> bool: return logo.clock > 1.6, 2.0)
	var faint: float = logo._sheet.self_modulate.a
	await _until(func() -> bool: return "gone" in seen, 2.0)
	get_tree().process_frame.disconnect(frame)
	check(most[0] == 0.0 and faint > 0.05 and faint < 0.95, "fewer flashes: nothing shakes or slides, it fades (%.2f)" % faint)


func _the_start(skip: bool, code: bool) -> void:
	var root := get_tree().root
	root.add_child.call_deferred((load("res://main/start.tscn") as PackedScene).instantiate())
	check(await _until(func() -> bool: return root.has_node("Logo"), 5.0), "the logo comes first")
	var logo: Logo = root.get_node("Logo")
	var marks := {}
	for one: String in ["stands", "gone"]:
		logo.connect(one, func() -> void: marks[one] = [Time.get_ticks_msec(), root.has_node("Main") and root.get_node("Main").stands])
	if code:
		await _until(func() -> bool: return logo.playing, 2.0)
		Grapple._join_to("nonsense")
	elif skip:
		await get_tree().create_timer(0.5).timeout
		_press()
	check(await _until(func() -> bool: return marks.has("gone"), 45.0), "and goes")
	check(logo == null or not is_instance_valid(logo) or logo.hurried() == (skip or code), "skipped" if skip or code else "not skipped")
	if not marks.has("gone"):
		return
	check(not marks.stands[1] and marks.gone[1], "the game was made while it stood, and is behind it when it goes")
	var main := root.get_node("Main")
	check(get_tree().current_scene == main and main.ui._menu.visible, "the menu is up")
	check(await _until(func() -> bool: return root.get_children().filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("start.tscn")).is_empty(), 1.0), "the first scene is gone")
	if code:
		check(await _until(func() -> bool: return main.ui._menu.message.text == "That match is over", 2.0), "a code that is none: That match is over")
