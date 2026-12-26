extends "res://tests/main/perf.gd"
## What the effects cost: the bot match of tests/main/perf.gd (ten people) with them and without.
##   tools/window_m.sh 90 <log> res://tests/vfx/perf.tscn -- --seconds=45 [--off=effects] [--pictures]
## With --pictures it also keeps the 24 busiest moments of the match in screens/vfx/match_*.png.

const VfxKit := preload("res://vfx/kit.gd")
const Vfx := preload("res://vfx/vfx.gd")

var _busy := 0
var _kept := [] # [how much was going on, Image, second]
var _wait := 0.0
var _count := {}
var _names := [] # what is going on in front of the eye


func _ready() -> void:
	port = 8795 # its own, or another test's player walks in
	super()


func _strip() -> void:
	super()
	Session.player_added.connect(func(_p: Node) -> void: _note("someone comes"))
	main.game.happened.connect(func(e: Dictionary) -> void: _note(e.type))
	VfxKit.off = "effects" in off
	Vfx.stage.visible = not VfxKit.off
	Vfx.stage.played.connect(func(moment: String, at: Vector3, _more: Dictionary) -> void:
		_count[moment] = _count.get(moment, 0) + 1
		if Session.local and moment not in Vfx.stage.ENDLESS and moment not in ["jump", "wade", "splash", "land"] and at.distance_to(Vfx.stage.eye()) < 24.0 and Session.local.camera.is_position_in_frustum(at):
			_busy += 1
			_names.append(moment))


func _process(dt: float) -> void:
	super(dt)
	if began < 0.0 or "--pictures" not in OS.get_cmdline_user_args():
		return
	_wait -= dt
	if _busy >= 3 and Session.local.alive:
		_wait = 0.4
		var worth := _busy
		var what := " ".join(_names)
		_busy = 0
		_names = []
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_kept.append([worth, screen.get_texture().get_image(), what])
	elif _wait <= 0.0:
		_wait = 0.4
		_busy = 0
		_names = []


func _finish() -> void:
	DirAccess.make_dir_recursive_absolute("res://screens/vfx/")
	_kept.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(24, _kept.size()):
		_kept[i][1].save_png("res://screens/vfx/match_%02d.png" % i)
		print("match_%02d  " % i, _kept[i][2])
	print("moments ", _count)
	super()
