extends "res://tests/abilities/korda_shots.gd"
## Korda played through their own eyes in the real game, every picture kept: all moves of both sides in order,
## then the chains in which one move cuts another. Needs a window; the pictures go to --out=<folder>/<part>_0000.jpg
##   tests/motion/window.sh 170 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/korda_play.tscn -- --out=<folder> [--parts=first,far,run,ult,chain,cut]
## Slow motion: --fixed-fps 240 and --parts=slow

var _dir := ""
var _part := ""
var _n := 0
var _parts: PackedStringArray = ["first", "far", "run", "ult", "chain", "cut"]


func _ready() -> void:
	super._ready()
	Engine.max_fps = 0
	NetworkTime._max_ticks_per_frame = 1 # one tick a physics step however long a picture takes to save
	NetworkTime._stall_threshold = 1000.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
		elif a.begins_with("--parts="):
			_parts = a.trim_prefix("--parts=").split(",")
	DirAccess.make_dir_recursive_absolute(_dir)


func _process(_dt: float) -> void:
	if not _part:
		return
	var to := "%s/%s_%04d.jpg" % [_dir, _part, _n]
	_n += 1
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_jpg(to, 0.92)


func _go(_hill: bool) -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	main.ui.play(8941)
	while not Session.local or not Session.server or Session.players.size() < 2:
		await get_tree().process_frame
	await _ticks(120)
	main.game.rules.time_left = 0.05
	await _ticks(60)
	main.game.rules.time_left = 100000.0
	var me: Player = Session.local
	var others: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in others:
		p.brain = _brain
		_put(p, 0, YARD + Vector3(30, 0, -20 + p.slot * 2), YARD)
	await _ticks(200) # the round's banner goes
	for part in _parts:
		await _begin(me, part in ["far", "run"])
		_part = part
		_n = 0
		var from := NetworkTime.tick
		await _play(part, me)
		_part = ""
		print("filmed %s: %d pictures, %d ticks" % [part, _n, NetworkTime.tick - from])
	Session.leave()
	get_tree().quit()


func _play(part: String, me: Player) -> void:
	await call("_" + part, me)


func _begin(me: Player, far: bool) -> void:
	Session.things.all.clear()
	walks.clear()
	_put(me, K, at(0), at(12, 0, 1.3))
	_turn(me, far)
	await _ticks(60)


func _first(me: Player) -> void:
	await _ticks(50)
	await _press(me, Command.FIRE, 75)
	await _ticks(45)
	await _press(me, Command.RELOAD)
	await _ticks(115)
	aims[me.id] = at(8, 0, 0.4)
	await _press(me, Command.ABILITY_1, 4)
	await _ticks(70)
	aims[me.id] = at(12, 0, 1.3)
	await _press(me, Command.ALT)
	await _ticks(65)


func _far(me: Player) -> void:
	await _ticks(40)
	await _press(me, Command.FIRE, 130)
	await _ticks(50)
	await _press(me, Command.ABILITY_2)
	await _ticks(75)
	await _press(me, Command.RELOAD)
	await _ticks(110)
	await _press(me, Command.ALT)
	await _ticks(65)


## On their feet: both sides running, turning, a jump.
func _run_about(me: Player) -> void:
	walks[me.id] = fwd
	await _ticks(50)
	await _press(me, Command.JUMP)
	await _ticks(20)
	walks[me.id] = side
	aims[me.id] = at(20, 10, 1.3)
	await _ticks(50)
	walks[me.id] = -fwd
	aims[me.id] = at(12, 0, 1.3)
	await _ticks(50)
	walks.clear()
	await _ticks(40)


func _run(me: Player = null) -> void:
	await _run_about(me)


func _ult(me: Player) -> void:
	await _ticks(20)
	await _press(me, Command.ULTIMATE)
	await _ticks(170)


func _chain(me: Player) -> void:
	await _ticks(20)
	await _press(me, Command.FIRE, 40)
	await _press(me, Command.ALT)
	await _ticks(14)
	await _press(me, Command.FIRE, 60)
	me.kit.left[Kit.ALT] = 0
	me.kit.phase[Kit.ALT] = 0
	await _press(me, Command.ALT)
	await _ticks(14)
	await _press(me, Command.FIRE, 40)
	walks[me.id] = fwd
	await _ticks(20)
	aims[me.id] = at(16, 0, 0.2)
	await _press(me, Command.ABILITY_1, 4)
	await _ticks(50)
	walks.clear()
	await _ticks(20)


func _cut(me: Player) -> void:
	await _press(me, Command.JUMP)
	keys[me.id] = Command.FIRE
	await _ticks(70)
	keys[me.id] = 0
	await _ticks(20)
	_turn(me, true)
	await _ticks(20)
	await _press(me, Command.ABILITY_2)
	await _ticks(8)
	me.kit.reset()
	_turn(me, true)
	await _ticks(40)
	await _press(me, Command.ULTIMATE)
	await _ticks(45)
	me.kit.reset()
	await _ticks(60)


## The three hardest, for --fixed-fps 240: Flip, two of the Lash, the end of Last reel.
func _slow(me: Player) -> void:
	await _ticks(8)
	await _press(me, Command.ALT)
	await _ticks(40)
	await _press(me, Command.FIRE, 70)
	await _ticks(25)
	_part = ""
	await _begin(me, false)
	await _press(me, Command.ULTIMATE)
	await _ticks(58)
	_part = "slow"
	await _ticks(70)
