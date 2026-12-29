extends "res://tests/main/menu_shots.gd"
## The menu in motion, as a player goes through it, for one film; and how long its frames take.
##   film:    tests/motion/window.sh 170 <log> --fixed-fps 60 --resolution 1280x720 --write-movie <file.avi> res://tests/main/menu_film.tscn -- --size=1280x720
##   timing:  tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/main/menu_film.tscn -- --timing

var _times := [] # [ms, what goes on]
var _doing := ""
var _last := 0
var _shown: TextureRect


func _ready() -> void:
	if not "--timing" in OS.get_cmdline_user_args():
		var shown := TextureRect.new()
		shown.texture = screen.get_texture()
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(shown)
		_shown = shown
	super._ready()
	if not "--timing" in OS.get_cmdline_user_args():
		AudioServer.set_bus_mute(0, false)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _doing:
		_times.append([(now - _last) / 1000.0, _doing])
	_last = now
	if _shown: # the film keeps the middle of the window, whatever size the desktop gave it
		var scale := get_viewport().get_screen_transform().get_scale()
		var window := Vector2(DisplayServer.window_get_size())
		var whole := Vector2(screen.size) * minf(window.x / screen.size.x, window.y / screen.size.y)
		_shown.size = whole / scale
		_shown.position = (window - whole) / 2.0 / scale


func _did(what: String, seconds: float) -> void:
	_doing = what
	await _wait(seconds)


## menu_shots asks for its one page: this is all of it in a row.
func _page(_name: String) -> void:
	var ui: Node = main.ui
	var menu: Control = ui._menu
	if args.has("timing"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	print("window ", DisplayServer.window_get_size())
	print("FILM from %d" % Engine.get_frames_drawn())
	await _did("still", 1.2)
	for word: Control in [menu.games_button, menu.solo_button, menu.heroes_button, menu.solo_button]:
		word.grab_focus()
		await _did("pill", 0.7)
	menu.play_button.grab_focus()
	await _did("pill", 0.8)
	social.fill() # somebody asks: the bell comes
	await _did("bell", 2.0)
	ui.friends.bell.pressed.emit()
	await _did("sidebar", 2.6)
	ui.friends.shut.pressed.emit()
	await _did("sidebar", 0.9)
	menu.games_button.pressed.emit()
	await _did("games", 1.6)
	for code: String in ["KTMR", "LNAA"]:
		ui._games._bring_out(code)
		await _did("games", 0.8)
	_crew(1, false)
	await _did("lobby", 3.2)
	Session.leave()
	main.game.lobby._clear()
	await _did("back", 0.4)
	ui.to_menu()
	await _did("back", 1.2)
	menu.heroes_button.pressed.emit()
	await _did("heroes", 2.6)
	ui.heroes_page.close()
	await _did("back", 1.6)
	_doing = ""
	print("FILM to %d" % Engine.get_frames_drawn())
	var by := {}
	for t: Array in _times:
		(by.get_or_add(t[1], []) as Array).append(t[0])
	for what: String in by:
		var all: Array = by[what]
		all.sort()
		print("TIME %-8s %4d frames, middle %.1f ms, 99 of 100 under %.1f, longest %.1f" % [what, all.size(), all[all.size() / 2], all[int(all.size() * 0.99)], all[-1]])


func _save(_name: String) -> void:
	pass
