extends "res://tests/main/menu_shots.gd"
## The crates on the menu, the page where one is opened and the bar at the end of a match; the same in motion for a
## film; and how long the frames of an opening take. Needs a window:
##   pictures: tests/motion/window.sh 90 <log> --audio-driver Dummy res://tests/main/crate_shots.tscn -- --out=<folder> [--pages=three,none,opening,end] [--prize=ines/outfit/winter] [--social=0]
##   timing:   the same with --pages=timing
##   film:     tests/motion/window.sh 170 <log> --audio-driver Dummy --fixed-fps 60 --write-movie <file.avi> res://tests/main/crate_shots.tscn -- --pages=film --out=<folder> [--one: only the first crate]
##             its sound is in the .avi from the frame after "FILM from" on, its pictures are in the folder

const Box := preload("res://ui/crate/box.gd")
const Sound := preload("res://ui/sound.gd")
const Warm := preload("res://ui/crate/warm.gd")

var _times := [] # [ms, what goes on]
var _doing := ""
var _last := 0
var _shown: TextureRect
var _film_on := false
var _drawn := 0


func _ready() -> void:
	args.pages = "three,none,opening,end"
	args.prize = "ines/outfit/winter"
	if "--pages=film" in OS.get_cmdline_user_args():
		_shown = TextureRect.new()
		_shown.texture = screen.get_texture()
		_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(_shown)
	super._ready()
	if _shown:
		AudioServer.set_bus_mute(0, false)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _doing:
		_times.append([(now - _last) / 1000.0, _doing])
		if _doing == "name" and now - _last > 14000:
			print("slow: %.1f ms, %.2f s after the name came up, next one %s" % [(now - _last) / 1000.0, main.ui.crate._named, main.ui.crate._coming])
	_last = now
	if _film_on:
		main.game.rules.time_left = 41.0 # the match goes by the clock on the wall, the film does not
		screen.get_texture().get_image().save_jpg(args.out + "/f%05d.jpg" % _drawn, 0.93)
		_drawn += 1
	if _shown: # the film keeps the middle of the window, whatever size the desktop gave it
		var scale := get_viewport().get_screen_transform().get_scale()
		var window := Vector2(DisplayServer.window_get_size())
		var whole := Vector2(screen.size) * minf(1.0, minf(window.x / screen.size.x, window.y / screen.size.y))
		_shown.size = whole / scale
		_shown.position = ((window - whole) / 2.0).floor() / scale


func _stock(crates: int, level: int, points := 40) -> void:
	var locker: RefCounted = main.game.locker
	locker.crates = crates
	locker.level = level
	locker.points = points
	locker.won = {}
	locker.worn = {}


## The first crate holds what was asked for, whatever the dice say.
func _rig(prize: String) -> void:
	main.game.locker._drawn = Array(prize.split("/"))


func _there() -> void:
	while main.ui.crate.prize.is_empty():
		await get_tree().process_frame


func _until(state: int) -> void:
	while main.ui.crate.stage.box.state != state:
		await get_tree().process_frame


func _hand(to: Vector2, seconds: float) -> void:
	var stage: Node = main.ui.crate.stage
	create_tween().tween_property(stage, "hand", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(seconds)


func _page(name: String) -> void:
	var ui: Node = main.ui
	var page: Control = ui.crate
	_stock(0, 3)
	match name:
		"three":
			_stock(3, 7)
			await _wait(0.5)
		"none":
			_stock(2, 9)
			for p: Array in main.game.locker.left():
				main.game.locker.won["/".join(p)] = true
			await _wait(0.5)
		"opening":
			_stock(2, 4)
			_rig(args.prize)
			page.open()
			await _there()
			await _wait(1.9)
			await _save("o1_hint")
			await _hand(Vector2(-0.25, 0.4), 0.3)
			page.press()
			await _wait(0.1)
			await _save("o2_first")
			for i in 3:
				await _wait(0.4)
				page.press()
			await _until(Box.State.TARP)
			await _wait(0.3)
			await _save("o3_tarp")
			page.press()
			while not page.stage.done:
				await get_tree().process_frame
			await _wait(1.5)
			await _save("o4_named")
			page.wear()
			await _wait(0.6)
			await _save("o5_worn")
			page.next()
			await _wait(0.5)
			await _save("o6_next")
			page.close()
			await _wait(0.5)
		"end":
			await _end(40)
			await _save("e1_crew")
			await _wait(1.1)
			await _save("e2_filling")
			await _wait(0.25)
			await _save("e3_falling")
			await _wait(1.6)
			await _save("e4_landed")
			ui._finish.turn()
			await _wait(0.5)
		"timing":
			await _timing()
		"film":
			await _film()


## To the last page of a won match. `points`: on the way to the next level before it.
func _end(points: int) -> void:
	main.ui.play(8862, "127.0.0.1")
	while not Session.local or main.game.state.is_empty() or not main.game.rules:
		await get_tree().process_frame
	await _wait(0.5)
	_stock(0, 1, points)
	var rules: RoundRules = main.game.rules
	rules.scores = [4, 4]
	rules._end_round(Session.local.crew, 1, "captured")
	rules.time_left = 0.1
	while not main.ui._finish.visible:
		await get_tree().process_frame
	rules.time_left = 60.0
	await _wait(0.8)


func _timing() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_doing = "menu"
	await _wait(1.0)
	_doing = "warming"
	_stock(6, 4)
	_rig(args.prize)
	while not Warm.done:
		await get_tree().process_frame
	_doing = ""
	await _wait(0.5)
	var page: Control = main.ui.crate
	for n in 2:
		_doing = "opens"
		var t := Time.get_ticks_msec()
		page.open()
		await _there()
		print("there after %d ms, picture %s" % [Time.get_ticks_msec() - t, page.stage.size])
		var rid: RID = page.stage.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		await _wait(0.5)
		_doing = "blows"
		for i in 4:
			page.press()
			await _wait(0.3)
		_doing = "burst"
		await _until(Box.State.TARP)
		await _wait(0.6)
		_doing = "tarp"
		page.press()
		while not page.stage.done:
			await get_tree().process_frame
		_doing = "name"
		await _wait(1.5)
		print("card %.2f ms, drawing %.2f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid)])
		_doing = "closes"
		page.close()
		await _wait(0.6)
		_doing = ""
		await _wait(0.3)
	var by := {}
	for t: Array in _times:
		by.get_or_add(t[1], []).append(t[0])
	for what: String in by:
		var list: Array = by[what]
		list.sort()
		var sum: float = list.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		print("TIMES %-8s %4d frames  mean %5.2f ms  99th %5.2f ms  worst %6.2f ms  over 16.7: %d" % [what, list.size(), sum / list.size(), list[int(list.size() * 0.99)], list[-1],
				list.filter(func(ms: float) -> bool: return ms > 16.7).size()])


## From the end of a match into two crates.
func _film() -> void:
	print("window %s, picture %s at %s" % [DisplayServer.window_get_size(), _shown.size * get_viewport().get_screen_transform().get_scale(), _shown.position * get_viewport().get_screen_transform().get_scale()])
	Sound.forced = true
	await _end(40)
	print("FILM from %d" % Engine.get_frames_drawn())
	_film_on = true
	await _wait(3.4)
	_stock(1 if args.has("one") else 2, 2, main.game.locker.points)
	_rig(args.prize)
	var page: Control = main.ui.crate
	page.open(true)
	await _there()
	page.stage.hand = Vector2(0.5, -0.1)
	await _wait(0.5)
	for i in 2:
		await _hand(Vector2(-0.22, 0.42), 0.5)
		page.press()
		await _wait(0.3)
		await _hand(Vector2(0.24, -0.35), 0.35)
		page.press()
		await _wait(0.25)
		await _hand(Vector2(0.1, 0.1), 0.3)
		page.press()
		await _wait(0.5)
		page.press()
		await _until(Box.State.TARP)
		await _wait(0.75)
		page.press()
		while not page.stage.done:
			await get_tree().process_frame
		await _wait(1.7)
		page.wear()
		await _wait(1.3)
		if args.has("one"):
			break
		if i == 0:
			_rig("merjensy/weapon/white")
			page.stage.forget()
			page._coming = []
			page._order()
			await _wait(0.4)
			page.next()
			await _there()
			await _wait(0.4)
	page.next()
	await _wait(1.0)
	_film_on = false
	print("FILM to %d" % Engine.get_frames_drawn())
