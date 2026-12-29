extends Node
## Pictures of the pages outside a match. Needs a window:
##   tests/motion/window.sh 60 <log> --audio-driver Dummy res://tests/main/menu_shots.tscn -- --out=<folder> [--size=1920x1080] [--map=hill] [--heroes=reva,sella,…] [--pages=menu,friends,solo,name,lobby,loading,heroes,editor,rename,korda,morra,anka,bali] [--bare] [--poster=anka]
## --bare leaves the interface away, --poster is whose picture the loading page shows. --cam=x,y,z,x,y,z,fov looks from somewhere else (several, split by "/").

const MAIN := preload("res://main/main.tscn")
var main: Node3D
var screen := SubViewport.new()
var args := {"out": "res://screens/menu", "size": "1920x1080", "map": "hill", "pages": "menu", "heroes": ""}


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
	main.ui.set_process(false) # it would have the door look again, and there may be no server
	main.ui.door.set_process(false)
	main.ui.door.state = main.ui.door.State.OPEN
	main.ui.door.people = 3
	main.ui._menu._heard()
	for page: String in args.pages.split(","):
		var menu: Control = main.ui._menu
		match page:
			"friends": menu.friends_button.pressed.emit()
			"solo": menu.solo_button.pressed.emit()
			"name": menu.name_button.pressed.emit()
			"settings": main.ui.options.open()
			"heroes", "korda", "morra", "anka", "bali":
				menu.hide()
				main.ui.heroes_page.open()
				await _wait(0.1) # the page takes the focus a moment after it opens
				if page != "heroes":
					main.ui.heroes_page.look(page)
					main.ui.heroes_page.abilities[3].grab_focus()
			"loading":
				main.ui.loading.begin()
				main.ui.loading._shown = 0.6
				if args.has("poster"):
					main.ui.loading._art.texture = load("res://ui/art/%s.webp" % args.poster)
			"editor":
				menu.hide()
				main.ui.heroes_page.open()
				main.ui.heroes_page.look("ines")
				main.ui.heroes_page.make()
				main.ui.heroes_page.take_point(0)
				main.ui.heroes_page.mark_start()
				main.ui.heroes_page.list.show_popup()
			"rename":
				menu.hide()
				main.ui.heroes_page.open()
				await _wait(0.1)
				main.ui.heroes_page.rename()
			"lobby":
				main.ui.set_process(true)
				main.ui.host(8861)
		await _wait(0.7)
		await _save(page)
		main.ui.options.close()
		main.ui.loading.close()
		if main.ui.heroes_page.visible:
			main.ui.heroes_page.close()
			menu.show()
		menu.close_boxes()
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(called: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [args.out, args.map, args.size, called])
	print("saved ", called)
