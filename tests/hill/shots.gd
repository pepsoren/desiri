extends "res://tests/main/shots.gd"
## The hill in the interface: the Map list, the vote, the minimap, and rings on a slope. Needs a window:
##   tests/motion/window.sh 80 <log> res://tests/hill/shots.tscn -- --height=1080
## Saved to screens/hill/.

const MORRA := 4
const MERJENSY := 3


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "hill"


func _run() -> void:
	folder = "res://screens/hill/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await _wait(1.0)
	main.ui._menu.games_button.pressed.emit()
	await _wait(0.8)
	await _save("01_menu")
	main.ui._games.show_up(false)
	main.ui.play(8729)
	await _wait(2.0)
	var me: Player = Session.local
	var rules: RoundRules = main.game.rules
	main.ui.lock_hero(MORRA)
	rules.time_left = 24.0
	await _wait(0.6)
	await _save("02_vote")
	main.ui.choose(1)
	await _wait(0.5)
	await _save("03_voted")
	rules.debug_skip_vote()
	rules.routes = [1, 0] as Array[int]
	get_tree().call_group("bots", "queue_free")
	for step: Array in [["gorge", 0, 0.3], ["town", 1, 0.45], ["base", 0, 0.9]]:
		rules.debug_set_cart(step[1], step[2])
		await _wait(0.5)
		var pose: Transform3D = Session.cart.at(Session.now if "now" in Session else main.game.now)
		_put(me, pose * Vector3(2.6, 0, 6.5), pose.origin)
		face = pose.origin + Vector3(0, 1.2, 0)
		await _wait(0.5)
		await _save("04_%s" % step[0])
	# her ring on a slope
	var path := MapData.route_path(0, 1)
	var at := path[18]
	_put(me, at, path[24])
	face = path[24] + Vector3(0, 0.3, 0)
	_set_kit({}, 1.0)
	await _wait(0.3)
	press = Command.ULTIMATE
	await _wait(0.7)
	press = 0
	await _wait(0.5)
	await _save("05_ultimate_on_slope")
	print("done")
	get_tree().quit()
