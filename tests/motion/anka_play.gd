extends "res://tests/vfx/anka_shots.gd"
## Anka played for a film, with its sound: the game's own mix, one picture a sixtieth of a second.
##   tests/motion/window.sh 170 <log> --fixed-fps 60 --write-movie <file.avi> res://tests/motion/anka_play.tscn -- play
## Each part's first and last picture in the file is printed, for cutting.


func _ready() -> void:
	super()
	AudioServer.set_bus_mute(0, false)
	screen.size = Vector2i(1280, 720)
	NetworkTime._max_ticks_per_frame = 1 # one tick a picture, however long one takes to save
	NetworkTime._stall_threshold = 1000.0
	Engine.max_fps = 0
	var shown := TextureRect.new()
	shown.texture = screen.get_texture()
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shown)


func _strip(_title: String, ticks: Array) -> void:
	await _ticks(ticks[-1])


func _part(what: String, how: Callable) -> void:
	var from := Engine.get_frames_drawn()
	await how.call()
	print("part %s %d %d" % [what, from, Engine.get_frames_drawn()])


func play() -> void:
	screen.size = Vector2i(1280, 720)
	# blows, at a run too
	await _reset(A, FIELD + Vector3(0, 0, 3))
	_seat(foes[0], "ines", Vector3(-0.4, 0, -4.4), Vector3(0, 1.4, 0))
	aims[me.id] = FIELD + Vector3(-0.2, 1.3, -8)
	await _ticks(70)
	await _part("blows", func() -> void:
		walks[me.id] = Vector3(0, 0, -1)
		await _ticks(42)
		walks.clear()
		keys[me.id] = Command.FIRE
		await _ticks(190)
		keys[me.id] = 0
		await _ticks(50))
	# the magnet
	await _reset(A)
	_seat(foes[0], "ines", Vector3(0.8, 0, -7), Vector3(0, 1.4, 0))
	aims[me.id] = FIELD + Vector3(0.3, 1.4, -8)
	aims[foes[0].id] = FIELD + Vector3(0, 1.4, 0)
	await _ticks(60)
	await _part("magnet", func() -> void: await _magnet("", me, foes[0], [80]))
	# one taken along into a wall
	_find_wall()
	await _reset(A, wall + out * 8.0)
	aims[me.id] = wall + Vector3(0, 1.4, 0)
	_put(foes[0], Heroes.find("morra"), wall + out * 4.4, wall + out * 9.0 + Vector3(0, 1.4, 0))
	await _ticks(60)
	await _part("charge", func() -> void:
		await _press(me, Command.ABILITY_1)
		await _ticks(130))
	# killed, and up again
	for seen: bool in [false, true]:
		if seen:
			await _watched(6.0, "ines")
			aims[me.id] = FIELD + Vector3(0, 0.7, 0)
		else:
			await _reset(A)
			_seat(foes[0], "ines", Vector3(1.0, 0, -4), Vector3(0, 1.4, 0))
			aims[me.id] = FIELD + Vector3(0.3, 1.4, -8)
		var her: Player = foes[0] if seen else me
		her.kit.charge = 999999
		await _ticks(40)
		await _part("restart_seen" if seen else "restart", func() -> void:
			await _dies(her, me if seen else foes[0])
			await _ticks(70)
			await _press(her, Command.ULTIMATE)
			await _ticks(215))
