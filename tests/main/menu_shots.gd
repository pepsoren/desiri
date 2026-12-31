extends Node
## Pictures of the pages outside a match, with stand-ins for Meet, Social and the lobby. Needs a window:
##   tests/motion/window.sh 90 <log> --audio-driver Dummy res://tests/main/menu_shots.tscn -- --out=<folder> [--size=1920x1080] [--map=hill] [--heroes=reva,sella,…] [--pages=menu,solo,…] [--social=0] [--bare] [--poster=anka]
## Pages: menu solo bots invite invites social plain plain_tab crew guest_crew games games_empty offline joining drop lobby guest_lobby
## bots_drop name heroes settings sound credits loading editor rename korda morra anka bali, and mid_pill mid_solo mid_page mid_social
## mid_back (caught while still moving).
## --social=0: nobody is signed in. --bare leaves the interface away, --poster is whose picture the loading page shows.
## --cam=x,y,z,x,y,z,fov looks from somewhere else (several, split by "/").

const MAIN := preload("res://main/main.tscn")
const StandIn := preload("res://tests/main/stand_in/install.gd")
const CREW := [["Mika", 0, "bali"], ["Rune", 0, "sella"], ["Lena", 0, "anka"]]
const FOES := [["Tobi", 1, "korda"], ["Noor", 1, "azza"]]
var main: Node3D
var meet: Node
var social: Node
var screen := SubViewport.new()
var args := {"out": "res://screens/menu", "size": "1920x1080", "map": "hill", "pages": "menu", "heroes": "", "social": "1"}
var _port := 8861


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var size := Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	screen.size = size
	# as the game lays out a screen of this shape
	var by := maxf(1920.0 / size.x, 1080.0 / size.y)
	screen.size_2d_override = Vector2i(roundi(size.x * by), roundi(size.y * by))
	screen.size_2d_override_stretch = true
	screen.msaa_3d = Viewport.MSAA_4X
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": args.map, "scripted": "1", "name": "the designer" if args.has("named") else "Player"}
	await get_tree().process_frame # the root takes no children while this one is coming in
	var stood := StandIn.into(get_tree().root, main, args.social != "0")
	meet = stood[0]
	social = stood[1]
	screen.add_child(main)
	await _wait(1.0)
	var stage: Node3D = main.view._stage
	if args.heroes:
		var only: Array[String] = []
		only.assign(args.heroes.split(","))
		stage.open(args.map, only)
	await _wait(2.5)
	main.ui.visible = not args.has("bare")
	if args.has("cam"):
		var n := 0
		for cam: String in args.cam.split("/"):
			var v := cam.split_floats(",")
			stage.shot = stage.shot.duplicate()
			stage.shot.camera = Vector3(v[0], v[1], v[2])
			stage.shot.at = Vector3(v[3], v[4], v[5])
			stage.shot.fov = v[6]
			await _wait(0.4)
			await _save("cam%d" % n)
			n += 1
		get_tree().quit()
		return
	main.ui.door.set_process(false) # it would look for a server again
	main.ui.door.state = main.ui.door.State.OPEN
	main.ui.door.people = 0
	main.ui._menu._heard()
	for page: String in args.pages.split(","):
		await _home()
		await _page(page)
		await _save(page)
	get_tree().quit()


## Back to the plain main page, at rest.
func _home() -> void:
	var ui: Node = main.ui
	ui.cancel_join()
	ui.loading.close()
	ui.to_menu()
	ui.settings.hero = "ines"
	if main.game.lobby.on:
		Session.leave()
		main.game.lobby._clear()
		main.game.lobby.set("quiet", false)
	if social:
		social.fill()
		social.notes = []
		social.changed.emit()
	meet.fill()
	meet.state = meet.State.THERE
	meet.takes = 0.0
	meet.answer = ""
	meet.code = ""
	meet.changed.emit()
	main.view.get_viewport().gui_release_focus()
	screen.gui_release_focus()
	await _wait(1.2)


func _page(page: String) -> void:
	var ui: Node = main.ui
	var menu: Control = ui._menu
	var games: Control = ui._games
	match page:
		"solo":
			menu.solo_button.pressed.emit()
			await _wait(1.0)
		"bots":
			menu.solo_button.pressed.emit()
			menu.bots_button.grab_focus()
			await _wait(1.0)
		"invite":
			social.fill()
			await _wait(1.6)
		"invites":
			social.fill()
			ui.friends.tab.pressed.emit()
			await _wait(1.4)
		"social":
			social.fill()
			social.notes = []
			social.changed.emit()
			_crew(1, true)
			ui.friends.tab.pressed.emit()
			await _wait(2.5)
		"plain":
			social.plain()
			ui.friends.tab.pressed.emit()
			await _wait(1.4)
		"plain_tab":
			social.plain()
			social.notes = []
			social.changed.emit()
			await _wait(1.2)
		"crew":
			_crew(1, true)
			await _wait(2.5)
		"guest_crew":
			_crew(2, true)
			await _wait(2.5)
		"games", "games_empty", "offline", "drop", "joining":
			if page == "games_empty":
				meet.games = []
			if page == "offline":
				meet.games = []
				meet.state = meet.State.AWAY
			meet.changed.emit()
			if page == "games" and social:
				social.fill()
			ui.open_games()
			await _wait(0.9)
			match page:
				"games":
					games.code.grab_focus()
					games.code.text = "KTM"
					games.code.text_changed.emit("KTM")
					games._bring_out("KTMR")
				"drop":
					games.map_filter.pressed.emit()
				"joining":
					meet.takes = 60.0
					games.code.grab_focus()
					games.code.text = "KTMR"
					games.code.text_changed.emit("KTMR")
					ui.join_by_code("KTMR")
			await _wait(1.0)
		"lobby", "guest_lobby", "bots_drop":
			_crew(2 if page == "guest_lobby" else 1, false)
			await _wait(2.0)
			if page == "bots_drop":
				ui._lobby.bots.pressed.emit()
				await _wait(0.8)
		"name":
			menu.name_button.pressed.emit()
			await _wait(0.9)
		"settings", "sound", "credits":
			ui.options.open()
			if page != "settings":
				ui.options.show_section(page)
			await _wait(1.2)
		"heroes", "korda", "morra", "anka", "bali", "lejen":
			ui.heroes_page.open()
			await _wait(0.2) # the page takes the focus a moment after it opens
			if page != "heroes":
				ui.heroes_page.look(page)
				ui.heroes_page.abilities[3].grab_focus()
			await _wait(1.2)
		"loading":
			ui.loading.begin()
			ui.loading._shown = 0.6
			if args.has("poster"):
				ui.loading._art.texture = load("res://ui/art/%s.webp" % args.poster)
			await _wait(0.7)
		"editor":
			ui.heroes_page.open()
			await _wait(1.0)
			ui.heroes_page.look("ines")
			ui.heroes_page.make()
			ui.heroes_page.take_point(0)
			ui.heroes_page.mark_start()
			ui.heroes_page.list.show_popup()
			await _wait(0.5)
		"rename":
			ui.heroes_page.open()
			await _wait(1.0)
			ui.heroes_page.rename()
			await _wait(0.3)
		"mid_pill":
			menu._settings.grab_focus()
			await _wait(0.12)
		"mid_solo":
			menu.solo_button.grab_focus()
			await _wait(0.6)
			menu.solo_button.pressed.emit()
			await _wait(0.14)
		"mid_page":
			ui.open_games()
			await _wait(0.16)
		"mid_back":
			ui.open_games()
			await _wait(1.0)
			games.show_up(false)
			await _wait(0.2)
		"mid_social":
			social.fill()
			ui.friends.tab.pressed.emit()
			await _wait(0.17)
		_:
			await _wait(0.5)


## A lobby with the drawing's people: `led_by` 1 is this machine's player. Quiet, it is the crew on the main page.
func _crew(led_by: int, quietly: bool) -> void:
	var lobby: Node = main.game.lobby
	meet.code = "KTMR"
	if led_by == 1:
		lobby.open(_port) # a real one on this machine: the list's choice is only there for the server
		_port += 1
	lobby.set("quiet", quietly)
	main.ui.settings.hero = "ines"
	lobby.fill("ines", CREW if quietly else CREW + FOES, led_by)
	if quietly and main.ui.friends and main.ui.friends.open_now:
		main.ui.friends.refresh()
	meet.changed.emit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(called: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [args.out, args.map, args.size, called])
	print("saved ", called)
