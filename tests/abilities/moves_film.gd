extends "res://tests/abilities/morra_shots.gd"
## Films how people move, 30 pictures a second, into --out=<folder>: jumps, up a wall, Ines's Reel, Morra's Ride.
##   tests/motion/window.sh 100 <log> --audio-driver Dummy res://tests/abilities/moves_film.tscn -- --out=<folder> [jump|reel|ride|ridden]

const Shots := preload("res://abilities/ines_shots.gd")
const Wire := preload("res://net/wire.gd")
const EVERY := 2 # ticks

var _filming := ""
var _next := 0
var _n := 0
var _dir := ""


func _process(_dt: float) -> void:
	if not _filming or NetworkTime.tick < _next:
		return
	_next = maxi(_next + EVERY, NetworkTime.tick)
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [_dir, _filming, _n], 0.88)
	_n += 1


func _film(name_: String) -> void:
	_filming = name_
	_n = 0
	_next = NetworkTime.tick
	print("film ", name_)


func _own(me: Player, foes: Array, mates: Array) -> void:
	_dir = ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(_dir)
	var only := OS.get_cmdline_user_args()
	var all := not ["jump", "reel", "ride", "ridden"].any(func(k: String) -> bool: return k in only)
	var ines: int = Heroes.find("ines")
	var sunday: int = Heroes.find("sunday")
	var space := me.get_world_3d().direct_space_state
	var from := Vector3(-62, 1.0, -12.5)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(30, 0, 0), 1))
	var wall: Vector3 = hit.position * Vector3(1, 0, 1)
	for p: Player in foes + mates:
		_put(p, 0, Vector3(100 + p.slot, 0, 0), Vector3(120, 1.4, 0))
	if all or "jump" in only: # one in the open, one against the wall, both jump at once
		_put(me, sunday, wall + Vector3(-7, 0, 5.0), wall + Vector3(-1.5, 1.6, 0))
		_put(foes[0], ines, wall + Vector3(-0.6, 0, 0), wall + Vector3(-0.6, 1.4, 20))
		_put(foes[1], ines, wall + Vector3(-3.0, 0, 0), wall + Vector3(-3.0, 1.4, 20))
		await _ticks(60)
		walks[foes[0].id] = Vector3(1, 0, 0)
		_film("jump")
		for i in 3:
			await _ticks(20)
			_press(foes[0], Command.JUMP)
			await _press(foes[1], Command.JUMP)
			await _ticks(50)
			print("top ", foes[0].global_position, foes[1].global_position)
		_filming = ""
		walks.clear()
		_put(foes[0], 0, Vector3(100, 0, 0), Vector3(120, 1.4, 0))
		_put(foes[1], 0, Vector3(101, 0, 0), Vector3(120, 1.4, 0))
	if all or "reel" in only:
		for look: Vector3 in [Vector3(-62, 4.5, -12), Vector3(-50, 3.0, -9)]:
			_put(me, ines, Vector3(-62, 0, 4), Vector3(-62, 4.5, -10))
			await _ticks(40)
			var at := Vector3(-62, 4.5, -8)
			Shots.add_mark(Session.server, me, NetworkTime.tick - 100, Wire.round_pos(at))
			aims[me.id] = at
			await _ticks(15)
			if not _filming:
				_film("reel")
			await _ticks(15)
			await _press(me, Command.ABILITY_2)
			await _ticks(20)
			aims[me.id] = look + (look - Vector3(-62, 4.5, -8)) * 3.0
			await _ticks(90)
		_filming = ""
	if all or "ride" in only:
		_put(me, MORRA, Vector3(-62, 0, 6), Vector3(-62, 1.6, -20))
		_put(foes[0], sunday, Vector3(-60, 0, -10), Vector3(-62, 1.4, 6))
		await _ticks(100)
		_film("ride")
		await _ticks(20)
		await _press(me, Command.ABILITY_2)
		await _ticks(60)
		aims[me.id] = foes[0].global_position + Vector3(0, 1.0, 0)
		walks[me.id] = Vector3(-1, 0, -0.6)
		await _ticks(40)
		keys[me.id] = Command.FIRE
		await _ticks(60)
		walks[me.id] = Vector3(1, 0, -0.6)
		await _ticks(60)
		keys[me.id] = 0
		await _press(me, Command.JUMP)
		walks.clear()
		await _ticks(60)
		_filming = ""
		await _ticks(30)
	if all or "ridden" in only:
		_put(me, sunday, Vector3(-62, 0, 10), Vector3(-62, 3, 0))
		_put(foes[0], MORRA, Vector3(-65, 0, 0), Vector3(-62, 1.4, 10))
		await _ticks(100)
		_film("ridden")
		await _press(foes[0], Command.ABILITY_2)
		await _ticks(60)
		walks[foes[0].id] = Vector3(1, 0, 0.2)
		aims[me.id] = Vector3(-62, 3.5, 0)
		await _ticks(150)
		await _press(foes[0], Command.JUMP)
		walks.clear()
		await _ticks(70)
		_filming = ""


func _theirs(_me: Player, _foes: Array, _mates: Array) -> void:
	pass
