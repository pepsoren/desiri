extends Node
## How healing looks: what the healer reads over a friend, and the face and numbers whoever is healed sees. Needs a window:
##   tools/window.sh 40 <log> res://tests/main/heal_shots.tscn -- --out=<folder>
## The first is real healing in the practice yard; the second is given by hand.

const Main := preload("res://main/main.gd")
const Command := preload("res://net/command.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Built := preload("res://heroes/list.gd")
const Player := preload("res://player/player.gd")

var main: Main
var screen: SubViewport
var out := "res://screens/heal/"
var buttons := 0
var aim := Vector3.INF


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1).trim_suffix("/") + "/"
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	AudioServer.set_bus_mute(0, true)
	Session.local_brain = func(p: Player, c: Command) -> void:
		c.yaw = p.yaw
		c.pitch = p.pitch
		if aim != Vector3.INF:
			c.aim_at(p.eye(), aim)
		c.buttons = buttons
	main = Main.new()
	main.options = {"scripted": "1", "map": "hill", "practice": "1", "hero": "mender"}
	screen.add_child(main)
	await _wait(2.0)
	var me: Player = Session.local
	var friend: Player
	for q: Player in Session.players.values():
		if q != me and q.crew == me.crew and (not friend or q.global_position.distance_to(me.global_position) < friend.global_position.distance_to(me.global_position)):
			friend = q
	if not friend:
		print("FAIL no friend in the yard")
		get_tree().quit(1)
		return
	var from := friend.global_position + Vector3(0, 0.1, 5.0)
	me.place(from, 0.0)
	aim = friend.center()
	Session.server.bleed(friend, 120.0, 20.0)
	await _wait(0.4)
	buttons = Command.ALT
	await _wait(0.2)
	buttons = 0
	for i in 1:
		await _wait(0.35)
		await _save("healer_%d" % i)
	me.health = 70
	for i in 4: # dummies have no face: Merjensy's and then Morra's too
		main.ui.hud.mending.add(-900, Heroes.hero(Built.find("merjensy")), 0 if i == 0 else 18)
		if i == 3:
			main.ui.hud.mending.add(-901, Heroes.hero(Built.find("morra")), 12)
		await _wait(0.3)
		if i > 0:
			await _save("healed_%d" % i)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _save(what: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	screen.get_texture().get_image().save_png(out + what + ".png")
	print("saved ", what)
