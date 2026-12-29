extends Node
## The first scene. A server, a test and whoever asked for something on the command line go straight to main/main.tscn.
## Everybody else sees grapple's logo (ui/logo.gd), and the game is loaded under it so that the logo costs no time:
## the files are read in a thread while the hook flies, and what only this thread can do, and stops every frame for
## two seconds, is done while the logo stands still. Then the menu is really there, and the sheet is pulled off it.

const Logo := preload("res://ui/logo.gd")
const Settings := preload("res://ui/settings.gd")
const Buses := preload("res://ui/buses.gd")
const Pane := preload("res://ui/window.gd")

const MAIN := "res://main/main.tscn"
const BELL := "res://art/sunday_bell.glb" # the one model among the scripts: before anything moves, as it holds up a frame
const STRAIGHT := ["server", "scripted", "test", "host", "lobby", "online", "practice", "tutorial", "join"]
const LATE := 2 # of the people behind the menu may still come in the third of a second before the pull
const SETTLE := 0.3 # seconds at most for the window to come to its size

var _readers: Array[Thread] = []
var _kept: Array[Array] = [] # what each of them has read, until the game has it


func _ready() -> void:
	if wants_logo(OS.get_cmdline_user_args()):
		_show()
	else:
		_open.call_deferred(load(MAIN))


static func wants_logo(said: PackedStringArray) -> bool:
	if "--logo" in said: # a test of it
		return true
	return DisplayServer.get_name() != "headless" \
			and not Array(said).any(func(a: String) -> bool: return a.trim_prefix("--").get_slice("=", 0) in STRAIGHT)


func _exit_tree() -> void:
	for reader in _readers:
		reader.wait_to_finish()


func _show() -> void:
	var settings := Settings.new()
	settings.load_file()
	Pane.mode(settings.window)
	Pane.screen(settings.screen)
	if AudioServer.get_bus_index("Interface") < 0:
		Buses.add("Interface", "Master")
	Buses.level("Master", settings.volume)
	Buses.level("Interface", settings.interface_volume)
	var logo := Logo.new()
	logo.name = "Logo"
	logo.calm = settings.reduce_flashes
	for paths in _at_once(settings.map):
		_read(paths)
	get_tree().root.add_child.call_deferred(logo)
	_kept.append([load(BELL)])
	await _settled()
	logo.play()
	Grapple.join_came.connect(logo.skip) # somebody who is on the way to a friend has no time for it
	if Grapple.join_waits():
		logo.skip()
	logo.rests.connect(func() -> void:
		for paths in _at_rest(settings.map):
			_read(paths))
	await logo.stands
	while _readers.any(func(reader: Thread) -> bool: return reader.is_alive()):
		await get_tree().process_frame
	var main := _open(_kept[0][0])
	get_tree().root.move_child(logo, -1) # the last one hears a key first
	if not main.stands:
		await main.stood
	while main.view.coming() > (0 if logo.hurried() else LATE): # the people behind the menu, one a frame
		await get_tree().process_frame
	logo.go_on()
	queue_free()


func _settled() -> void:
	var until := Time.get_ticks_msec() + int(SETTLE * 1000.0)
	var was := Vector2i.ZERO
	var same := 0
	while same < 3 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		same = same + 1 if DisplayServer.window_get_size() == was else 0
		was = DisplayServer.window_get_size()


## Reads all of these in a thread of its own.
func _read(paths: PackedStringArray) -> void:
	var into := []
	_kept.append(into)
	var reader := Thread.new()
	_readers.append(reader)
	reader.start(func() -> void:
		for path in paths:
			into.append(load(path)))


## What the game, its map and its menu would otherwise read while everything waits for them, a list for each thread.
## First the scripts, which only one thread can read at a time, and what is heard.
static func _at_once(map: String) -> Array[PackedStringArray]:
	var scripts := PackedStringArray([MAIN, "res://map/light/%s.res" % map])
	scripts.append_array(_all("res://vfx", ".gd"))
	return [scripts, _all("res://sounds", ".ogg")]


## Then what goes to the graphics card. That holds up a frame here and there, so not before the logo has stopped moving.
static func _at_rest(map: String) -> Array[PackedStringArray]:
	var things := _all("res://map/city", ".glb") # some of its things stand on the hill as well
	for thing: String in ["cart", "door", "blimp_grapple", "blimp_tether"]:
		things.append("res://art/%s.glb" % thing)
	var paints := PackedStringArray(["res://ui/fonts/desiri.otf", "res://ui/fonts/inter.ttf", "res://ui/art/logo.png"])
	for folder: String in ["res://desiri_look/shaders", "res://vfx/shaders"]:
		paints.append_array(_all(folder, ".gdshader"))
	return [_all("res://map/%s/look" % map, ".glb"), things, paints]


static func _all(folder: String, ending: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in ResourceLoader.list_directory(folder): # as they are named here, in a build too
		if file.ends_with(ending):
			out.append(folder.path_join(file))
	return out


func _open(scene: PackedScene) -> Node:
	var main := scene.instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	if _readers.is_empty(): # nothing was shown: this one is done
		queue_free()
	return main
