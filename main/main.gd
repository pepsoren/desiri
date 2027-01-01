extends Node3D
## The game. No arguments: the menu. After `--`:
##   --host              straight into a game with bots
##   --lobby             into a lobby, as HOST does
##   --online            straight onto the shared server, as PLAY does
##   --practice          straight into the practice yard, as --hero if given
##   --tutorial          straight into the tutorial
##   --join=ADDRESS      straight into someone's game (address or address:port)
##   --server            dedicated server, nobody plays here (use with --headless)
##       --front=8821    behind deploy/front, which is told who is on through that port
##       --room          (with --front) a private room: a lobby of friends instead of the match everybody shares
##   --map=hill|ring|valla|city     that map, and no other. Without it the one of the settings; a server takes turns
##   --port=8810 --name=NAME --hero=sunday
##   --scripted          a run by a test: the owner's mouse and settings are left alone. With --link it still listens to grapple
##       --house=127.0.0.1:8811   (with --test) that is the shared server
##       --meet=ws://127.0.0.1:8811/desiri --stars=IP:PORT,IP:PORT   that is the meeting point, and who tells the address outside
##   --test              with --server or --host, then also:
##       --skip-vote --bots=N --cart=CREW:FRACTION --tp=X,Y,Z
##       --levels        levels, crates and skins without grapple
##       --no-pick       no choosing of heroes before the match: it is done behind the doors
##       --end=SECONDS   a match is won so long after its doors open
##       --idle=SECONDS  a room's lobby may stand still so long

const Game := preload("res://main/game.gd")
const View := preload("res://main/view.gd")
const Ui := preload("res://ui/ui.gd")
const Dedicated := preload("res://main/dedicated.gd")
const Settings := preload("res://ui/settings.gd")
const WithGrapple := preload("res://main/with_grapple.gd")

signal stood ## Everything is there: the menu can be used.

var options := {} ## Set before adding to the tree to use instead of the command line.
var map: Node3D: ## The one that is up.
	get:
		return game.map
var game: Game
var view: View
var ui: Ui
var stands := false


func _ready() -> void:
	if options.is_empty():
		for a in OS.get_cmdline_user_args():
			var kv := a.trim_prefix("--").split("=", true, 1)
			options[kv[0]] = kv[1] if kv.size() > 1 else "1"
	game = Game.new()
	game.name = "Game"
	var asked := str(options.get("map", ""))
	if asked in MapData.MAPS:
		game.map_wanted = asked
	else:
		game.map_wanted = _usual_map()
		game.map_turns = options.has("server") and not options.has("room")
	MapData.use(game.map_wanted)
	game.map = game.ready_map(MapData.key)
	game.map.name = "Map"
	add_child(game.map)
	add_child(game)
	game.my_hero = str(options.get("hero", ""))
	game.take_hero = game.my_hero
	if options.has("scripted") or options.has("meet"): # a test never talks to the real meeting point
		Meet.web = str(options.get("meet", ""))
		Meet.stars = Array(str(options.get("stars", "")).split(",", false))
	_test_help()
	game.champ_select = not options.has("no-pick")
	if options.has("bots") and not str(options.bots).is_valid_int(): # --bots=easy, normal or hard
		game.bot_level = str(options.bots)

	var port := int(options.get("port", Session.DEFAULT_PORT))
	if options.has("server"):
		_serve(port)
		return
	ui = Ui.new()
	ui.name = "Ui"
	ui.game = game
	if options.has("scripted"): # scripted runs leave the owner's mouse and settings alone
		ui.capture_mouse = false
		ui.settings.keep = false
		game.shop.file = ""
		game.locker.path = ""
	game.locker.on = options.has("scripted") or options.has("levels") # with_grapple.gd turns it on for the others
	game.shop.load_file()
	game.locker.load_file()
	view = View.new()
	view.name = "View"
	view.game = game
	view.ui = ui
	add_child(view)
	add_child(ui)
	if options.has("test") and options.has("house"):
		ui.door.places = [str(options.house)]
		ui.door.web = ""
	ui.loading.quick = options.has("scripted") and not options.has("loading")
	if asked in MapData.MAPS: # over the settings
		game.map_wanted = asked
	if options.has("name"):
		game.my_name = options.name
		ui.settings.name = options.name
		ui._name.text = options.name
	for i in 2: # the walls must be in the physics world before the bots look at them
		await get_tree().physics_frame
	ui.sound.know_the_map(map.get_world_3d().direct_space_state)
	game.map_changed.connect(func() -> void: ui.sound.know_the_map(map.get_world_3d().direct_space_state))
	var with_grapple := WithGrapple.new()
	with_grapple.name = "WithGrapple"
	with_grapple.game = game
	with_grapple.ui = ui
	add_child(with_grapple)
	stands = true
	stood.emit()
	with_grapple.begin()
	if options.has("tutorial"):
		ui.tutorial()
	elif options.has("practice"):
		ui.yard(str(options.get("hero", "")))
	elif options.has("host"):
		ui.play(port)
	elif options.has("lobby"):
		ui.host(port)
	elif options.has("online"):
		while ui.door.state == ui.door.State.LOOKING:
			await ui.door.changed
		ui.play_online()
	elif options.has("join"):
		ui.join(options.join, port)


## The one chosen in the settings, before they are really read.
func _usual_map() -> String:
	var settings := Settings.new()
	settings.keep = not options.has("scripted") and not options.has("server")
	settings.load_file()
	return settings.map


func _serve(port: int) -> void:
	for i in 2:
		await get_tree().physics_frame
	if options.has("front"):
		var shared := Dedicated.new()
		shared.name = "Dedicated"
		shared.game = game
		shared.room = options.has("room")
		if options.has("test") and options.has("idle"):
			shared.idle = float(options.idle)
		add_child(shared)
		if shared.start(port, int(options.front)) != OK:
			printerr("cannot open port %d" % port)
			get_tree().quit(1)
		return
	Engine.max_fps = 120
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if game.start(port, false) != OK:
		printerr("cannot open port %d" % port)
		get_tree().quit(1)
		return
	print("server on port %d" % port)


func _test_help() -> void:
	if not options.has("test"):
		return
	if options.has("skip-vote"):
		game.test.skip_vote = true
	if options.has("end"):
		game.test.end = float(options.end)
	if str(options.get("bots", "")).is_valid_int():
		game.bot_count = int(options.bots)
	if options.has("cart"):
		var cart: PackedStringArray = str(options.cart).split(":")
		game.test.cart = [clampi(int(cart[0]), 0, 1), float(cart[1]) if cart.size() > 1 else 0.0]
	if options.has("tp"):
		var at: PackedStringArray = str(options.tp).split(",")
		if at.size() == 3:
			game.test.tp = Vector3(float(at[0]), float(at[1]), float(at[2]))
