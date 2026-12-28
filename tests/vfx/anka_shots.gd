extends "res://tests/vfx/shots.gd"
## Every effect of Anka's as a strip of moments, through her own eyes and through others' at 5 m and at 20 m, at 1080p, to
## screens/vfx/anka_*.png. Needs a window; each part takes about 45 s:
##   tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/anka_shots.tscn -- hammer|breaks|magnet|far|charge|slam|restart|own_restart|steps
## then tests/vfx/strips.sh anka

const State := preload("res://abilities/anka_state.gd")
const A := "anka"
var wall := Vector3.INF # a wall to run into, found in the yard: a place 5 m before it
var out := Vector3.ZERO


func _ready() -> void:
	super()
	Vfx.reduced = false


## Looks for a high wall with free ground before it.
func _find_wall() -> void:
	if wall != Vector3.INF:
		return
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for i in 24:
		var w := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 24.0)
		var from := FIELD + Vector3(0, 1.0, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + w * 30.0, 1))
		if hit and hit.normal.dot(-w) > 0.98 and hit.position.distance_to(from) > 6.0:
			var high := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), from + Vector3(0, 1.6, 0) + w * 31.0, 1))
			var right := w.cross(Vector3.UP) * 1.5
			var aside := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + right, from + right + w * 31.0, 1))
			if high and aside and absf(high.position.distance_to(from + Vector3(0, 1.6, 0)) - hit.position.distance_to(from)) < 0.3 and absf(aside.position.distance_to(from + right) - hit.position.distance_to(from)) < 0.3:
				wall = hit.position * Vector3(1, 0, 1)
				out = hit.normal
				print("wall ", wall, " ", out)
				return
	print("no wall")


## Through the eyes of an enemy `d` metres before her and a little to the side; she looks at `aim`.
func _watched(d: float, hero := "ines", aim := Vector3(0, 1.4, 8)) -> Player:
	await _reset(hero, FIELD + Vector3(d * 0.28, 0, d * 0.96))
	aims[me.id] = FIELD + Vector3(0, 1.1, 0)
	_seat(foes[0], A, Vector3.ZERO, aim)
	await _ticks(40)
	return foes[0]


func hammer() -> void:
	if _wants("own_hammer"):
		await _reset(A)
		_seat(foes[0], "ines", Vector3(-0.5, 0, -3.0), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0, 1.3, -8)
		await _ticks(60)
		keys[me.id] = Command.FIRE
		await _strip("anka_own_hammer", [18, 24, 26, 28, 31, 36, 84, 87, 91])
		keys[me.id] = 0
	if _wants("own_floor"):
		await _reset(A)
		aims[me.id] = FIELD + Vector3(0, 0, -2.6)
		await _ticks(60)
		await _press(me, Command.FIRE)
		await _strip("anka_own_floor", [24, 27, 32, 44, 60, 90])
	if _wants("seen_hammer"):
		var her: Player = await _watched(5.0)
		_seat(mates[0], "morra", Vector3(-0.8, 0, 2.6), Vector3(0, 1.4, 0))
		await _ticks(20)
		keys[her.id] = Command.FIRE
		await _strip("anka_seen_hammer", [18, 24, 27, 30, 35, 44, 84, 88, 94])
		keys[her.id] = 0
	if _wants("far_hammer"):
		var her: Player = await _watched(20.0)
		_seat(mates[0], "morra", Vector3(-0.8, 0, 2.6), Vector3(0, 1.4, 0))
		await _ticks(20)
		await _press(her, Command.FIRE)
		await _strip("anka_far_hammer", [20, 25, 28, 32, 40, 52])


## Against a wall, and what somebody built.
func breaks() -> void:
	_find_wall()
	if _wants("own_wall"):
		await _reset(A, wall + out * 2.4)
		aims[me.id] = wall + Vector3(0, 1.3, 0)
		await _ticks(60)
		await _press(me, Command.FIRE)
		await _strip("anka_own_wall", [24, 27, 32, 44, 60, 110])
	if _wants("seen_wall"):
		await _reset("ines", wall + out * 5.0 + out.cross(Vector3.UP) * 3.5)
		_put(foes[0], Heroes.find(A), wall + out * 2.4, wall + Vector3(0, 1.3, 0))
		aims[me.id] = wall + Vector3(0, 1.2, 0) + out
		await _ticks(60)
		await _press(foes[0], Command.FIRE)
		await _strip("anka_seen_wall", [25, 28, 33, 44, 60, 110])
	for own: bool in [true, false]:
		if not _wants("own_built" if own else "seen_built"):
			continue
		await _reset(A if own else "ines", FIELD if own else FIELD + Vector3(3.5, 0, 3.5))
		var her: Player = me if own else foes[0]
		var smith: Player = foes[1] if own else mates[0]
		if not own:
			_seat(her, A, Vector3.ZERO, Vector3(0, 1.2, -8))
			aims[me.id] = FIELD + Vector3(0, 1.0, -2)
		_seat(smith, "merjensy", Vector3(-4, 0, -3.0), Vector3(0, 0, -2.7))
		await _ticks(30)
		await _press(smith, Command.ABILITY_2, 6)
		await _ticks(70)
		aims[her.id] = FIELD + Vector3(0, 0.9, -2.7)
		await _ticks(10)
		await _press(her, Command.FIRE)
		await _strip("anka_%s_built" % ("own" if own else "seen"), [24, 27, 31, 38, 50, 70])


func _feed(her: Player, load_: int) -> void:
	her.kit.memory[State.LOAD] = load_


## Lifted, shot into by three, full, and let go of.
func _magnet(title: String, her: Player, gunner: Player, at_: Array) -> void:
	keys[her.id] = Command.ALT
	await _strip(title + "_lift", [8, 14, 24])
	keys[gunner.id] = Command.FIRE
	for i in 60: # until one is in it
		if her.kit.memory[State.LOAD] > 0:
			break
		await get_tree().process_frame
	await _strip(title + "_catch", [1, 3, 6, 10, 16])
	keys[gunner.id] = 0
	_feed(her, 90)
	await _strip(title + "_half", [6, 20])
	_feed(her, State.holds(her.kit))
	await _strip(title + "_full", [8, 30, 50, 70])
	print("full? ", her.kit.memory[State.LOAD], " of ", State.holds(her.kit), " shown ", her.track.shown & State.LOW if not her.is_local else -1)
	keys[her.id] = 0
	await _strip(title + "_blast", at_)


func magnet() -> void:
	if _wants("own_magnet"):
		await _reset(A)
		_seat(foes[0], "ines", Vector3(1.0, 0, -8), Vector3(0, 1.4, 0))
		aims[me.id] = FIELD + Vector3(0.3, 1.4, -8)
		aims[foes[0].id] = FIELD + Vector3(0, 1.4, 0)
		await _ticks(50)
		await _magnet("anka_own_magnet", me, foes[0], [6, 10, 12, 14, 18, 26, 40])
	if _wants("seen_magnet"):
		var her: Player = await _watched(5.0, "ines")
		await _magnet("anka_seen_magnet", her, me, [6, 10, 12, 14, 18, 26, 40])
	if _wants("puff"):
		var her: Player = await _watched(5.0, "ines")
		await _press(her, Command.ALT, 20)
		await _strip("anka_seen_puff", [8, 11, 14, 20])
	if _wants("drop"):
		var her: Player = await _watched(5.0, "ines")
		keys[her.id] = Command.ALT
		await _ticks(24)
		_feed(her, 130)
		await _ticks(20)
		her.kit.status[Kit.SILENCE] = 40
		await _strip("anka_seen_drop", [2, 6, 12, 20, 34, 60])
		keys[her.id] = 0


func far() -> void:
	if _wants("far_magnet"):
		var her: Player = await _watched(20.0, "ines")
		await _magnet("anka_far_magnet", her, me, [6, 10, 12, 14, 18, 26, 40])
	if _wants("side_magnet"): # from the side, the whole cone
		await _reset("ines", FIELD + Vector3(11, 0, 0))
		aims[me.id] = FIELD + Vector3(0, 1.2, -4.5)
		_seat(foes[0], A, Vector3.ZERO, Vector3(0, 1.4, -8))
		_seat(mates[0], "morra", Vector3(0.5, 0, -6), Vector3(0, 1.4, 0))
		await _ticks(40)
		keys[foes[0].id] = Command.ALT
		await _ticks(26)
		_feed(foes[0], State.holds(foes[0].kit))
		await _ticks(16)
		keys[foes[0].id] = 0
		await _strip("anka_side_blast", [9, 11, 13, 16, 22, 32, 50])


func charge() -> void:
	if _wants("own_charge"):
		await _reset(A, FIELD + Vector3(0, 0, 4))
		_seat(foes[0], "ines", Vector3(0, 0, -2), Vector3(0, 1.4, 9))
		aims[me.id] = FIELD + Vector3(0, 1.4, -8)
		await _ticks(40)
		await _press(me, Command.ABILITY_1)
		await _strip("anka_own_charge", [10, 20, 28, 36, 44, 54, 62, 70])
	if _wants("seen_charge"):
		await _reset("ines", FIELD + Vector3(5, 0, 3))
		aims[me.id] = FIELD + Vector3(0, 1.0, 0)
		_seat(foes[0], A, Vector3(-2, 0, -4), Vector3(-1, 1.4, 9))
		_seat(mates[0], "morra", Vector3(-1.8, 0, 0.5), Vector3(-2, 1.4, -4))
		_seat(mates[1], "sunday", Vector3(-0.2, 0, 2.5), Vector3(-2, 1.4, -4))
		await _ticks(40)
		await _press(foes[0], Command.ABILITY_1)
		await _strip("anka_seen_charge", [8, 16, 22, 28, 34, 40, 48, 60, 70])
	for from: String in ["own", "seen"]: # one is taken along, the next is brushed aside
		if not _wants(from + "_aside"):
			continue
		var own := from == "own"
		await _reset(A if own else "ines", FIELD + (Vector3(0, 0, 4) if own else Vector3(5, 0, -1)))
		var others: Array = foes if own else mates
		if not own:
			_seat(foes[0], A, Vector3(0, 0, 4), Vector3(0, 1.4, -9))
		_seat(others[0], "morra", Vector3(0, 0, 0.5), Vector3(0, 1.4, 9))
		_seat(others[1], "ines", Vector3(0.5, 0, -2.5), Vector3(0, 1.4, 9))
		aims[me.id] = FIELD + (Vector3(0, 1.4, -8) if own else Vector3(0, 1.0, -2.0))
		await _ticks(40)
		Vfx.stage.recent.clear()
		await _press(me if own else foes[0], Command.ABILITY_1)
		for i in 240:
			if Vfx.stage.recent.has("anka_aside"):
				break
			await get_tree().process_frame
		print("aside played: ", Vfx.stage.recent.has("anka_aside"))
		await _strip("anka_%s_aside" % from, [1, 4, 8, 14, 24])
	if _wants("far_charge"):
		await _reset("ines", FIELD + Vector3(3, 0, 20))
		aims[me.id] = FIELD + Vector3(0, 1.0, 0)
		_seat(foes[0], A, Vector3(0, 0, -4), Vector3(1, 1.4, 9))
		await _ticks(40)
		await _press(foes[0], Command.ABILITY_1)
		await _strip("anka_far_charge", [10, 18, 26, 36, 50, 66])


## A place 14 to 20 m off from which the wall can be seen, from it.
func _far_off(beside: Vector3) -> Vector3:
	var space := main.get_world_3d().direct_space_state
	for d: float in [20.0, 18.0, 16.0, 14.0, 12.0]:
		for b: float in [6.0, -6.0, 3.0, -3.0, 9.0, -9.0, 0.0]:
			var to := out * d + beside * b
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(wall + out * 1.0 + Vector3(0, 1.4, 0), wall + to * 1.04 + Vector3(0, 1.6, 0))).is_empty():
				return to
	return out * 10.0


func slam() -> void:
	_find_wall()
	for from: String in ["own", "seen", "far", "alone"]:
		if not _wants(from + "_slam"):
			continue
		var own := from == "own"
		var beside := out.cross(Vector3.UP)
		await _reset(A if own else "ines", wall + (out * 7.0 if own else out * 5.0 + beside * 5.0 if from != "far" else _far_off(beside)))
		var her: Player = me if own else foes[0]
		if not own:
			_put(her, Heroes.find(A), wall + out * 7.0, wall + Vector3(0, 1.4, 0))
			aims[me.id] = wall + Vector3(0, 1.0, 0) + (out if from != "far" else Vector3.ZERO)
		aims[her.id] = wall + Vector3(0, 1.4, 0)
		if from != "alone":
			_put(foes[1] if own else mates[0], Heroes.find("morra"), wall + out * 3.6, wall + out * 9.0 + Vector3(0, 1.4, 0))
		await _ticks(40)
		await _press(her, Command.ABILITY_1)
		for i in 200:
			if Vfx.stage.recent.has("anka_slam") and Vfx.stage.recent.find("anka_slam") >= 0 and Vfx.stage.recent[-1] != "":
				break
			await get_tree().process_frame
		await _strip("anka_%s_slam" % from, [1, 3, 6, 10, 18, 40])
		Vfx.stage.recent.clear()


func _dies(her: Player, by: Player) -> void:
	her.kit.charge = 999999
	await _ticks(20)
	Session.server.damage(her, 9999, by.id)


func restart() -> void:
	for from: String in ["seen", "far"]:
		if not _wants(from + "_restart"):
			continue
		var her: Player = await _watched(6.0 if from == "seen" else 18.0, "ines")
		aims[me.id] = FIELD + Vector3(0, 0.6, 0)
		her.kit.charge = 999999
		_seat(mates[0], "morra", Vector3(-3.5, 0, 1.5), Vector3(0, 1.4, 0))
		await _ticks(20)
		await _strip("anka_%s_ready" % from, [6, 12, 18])
		await _dies(her, me)
		await _strip("anka_%s_down" % from, [4, 30, 62, 90, 104, 108, 118])
		await _press(her, Command.ULTIMATE)
		await _strip("anka_%s_restart" % from, [6, 20, 50, 80, 105, 116, 120, 122, 125, 130, 140, 165])


func own_restart() -> void:
	await _reset(A)
	_seat(foes[0], "ines", Vector3(1.0, 0, -4), Vector3(0, 1.4, 0))
	aims[me.id] = FIELD + Vector3(0.3, 1.4, -8)
	await _ticks(30)
	await _dies(me, foes[0])
	await _strip("anka_own_down", [10, 60, 100])
	await _press(me, Command.ULTIMATE)
	await _strip("anka_own_restart", [6, 40, 80, 110, 120, 122, 125, 130, 140])


## Her weight: a jump, down again, and a walk.
func steps() -> void:
	await _reset("ines", FIELD + Vector3(4, 0, 3))
	aims[me.id] = FIELD + Vector3(-1, 0.5, 0)
	_seat(foes[0], A, Vector3(0, 0, 0), Vector3(-20, 1.4, 0))
	await _ticks(20)
	await _press(foes[0], Command.JUMP)
	await _strip("anka_seen_land", [4, 40, 54, 58, 62, 66, 74, 90])
	walks[foes[0].id] = Vector3(-1, 0, 0)
	await _strip("anka_seen_steps", [16, 24, 30, 36, 42, 50])
