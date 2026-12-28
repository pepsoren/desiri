extends "res://tests/vfx/shots.gd"
## Every effect of the new healer as a strip of moments, through his own eyes, a friend's and an enemy's, near and far, at
## 1080p, to screens/vfx/mender_*.png (with `hill` to screens/vfx/mender_hill_*.png). Needs a window:
##   tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/mender_shots.tscn -- [only=own] [hill] [reduced] spit|quill|healed|leap|fetch|burst|marked|cost
## then tests/vfx/strips.sh mender

const Ground := preload("res://abilities/ground.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const M := "mender"
var field := FIELD
var hill := false


func _ready() -> void:
	hill = "hill" in OS.get_cmdline_user_args()
	screen = SubViewport.new()
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": "hill" if hill else "city", "scripted": "1", "name": "You"}
	screen.add_child(main)
	Session.local_brain = _brain
	Vfx.reduced = "reduced" in OS.get_cmdline_user_args()
	_run()


func _strip(title: String, ticks: Array) -> void:
	await super((M + "_hill_" if hill else M + "_") + title, ticks)


## The ground `v` metres from the field, `v.y` above it.
func _at(v: Vector3) -> Vector3:
	var at := field + v * Vector3(1, 0, 1)
	if hill:
		var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
		var down := Ground.ray(space, Vector3(at.x, field.y + 7.0, at.z), Vector3(at.x, field.y - 9.0, at.z))
		at.y = down.position.y if down else field.y
	return at + Vector3(0, v.y, 0)


## On the hill: a slope with a clear way from 7 metres behind the field to 26 before it, ground one can stand on all along.
func _find() -> void:
	if not hill or field != FIELD:
		return
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var stands: PackedVector3Array = MapData.terrain.stands()
	var known := {}
	for p in stands:
		known[Vector3i((p / 2.0).round())] = true
	var best := -1.0
	var found := field
	for i in range(0, stands.size(), 3):
		field = stands[i]
		var rise := 0.0
		var clear := true
		var eye := _at(Vector3(0, 1.6, 7))
		for v: Vector3 in [Vector3(0, 0, 7), Vector3(-3, 0, -4), Vector3(3, 0, -4), Vector3(0, 0, -4), Vector3(-2, 0, -9), Vector3(2, 0, -9), Vector3(-3, 0, -14), Vector3(3, 0, -14), Vector3(0, 0, -20), Vector3(0, 0, -25), Vector3(-6, 0, -4)]:
			var g := _at(v)
			var there := false
			for k in 27:
				there = there or known.has(Vector3i((g / 2.0).round()) + Vector3i(k % 3 - 1, k / 3 % 3 - 1, k / 9 - 1))
			clear = there and absf(g.y - field.y) < 3.5 and Ground.ray(space, eye, g + Vector3(0, 0.7, 0)).is_empty()
			rise = maxf(rise, absf(g.y - field.y))
			if not clear:
				break
		if clear and rise > best:
			best = rise
			found = field
	field = found
	print("field ", field, " rise ", best)


## `who` is all that stands here: player -> [hero, where, looks at], places from the field.
func _scene(own: String, at: Vector3, look: Vector3, others := {}) -> void:
	_write()
	_find()
	Session.things.clear(-1, main.game.now)
	walks.clear()
	await _ticks(4)
	_put(me, Heroes.find(own), _at(at), _at(look))
	var i := 0
	for p: Player in foes + mates:
		i += 1
		if others.has(p):
			var o: Array = others[p]
			_put(p, Heroes.find(o[0]), _at(o[1]), _at(o[2]))
		else:
			_put(p, 0, Vector3(field.x + (40 + i * 2 if hill else 60), field.y + (30.0 if hill else 0.0), field.z + 20 + i * 2), field)
	await _ticks(45)


## So that an arc from `p` comes down on `to`.
func _aim_arc(p: Player, to: Vector3, slot: int) -> void:
	var a: RefCounted = p.hero.abilities[slot]
	var eye := p.eye()
	var t := eye.distance_to(to) / float(a.speed)
	aims[p.id] = to + Vector3(0, 0.5 * a.gravity * t * t, 0)


func _chest(p: Player) -> Vector3:
	return p.global_position + Vector3(0, 1.15, 0)


func spit() -> void:
	if _wants("own_spit"):
		await _scene(M, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.6, 0, -15), Vector3(0, 1.4, 0)]})
		_aim_arc(me, _chest(foes[0]), Kit.WEAPON)
		await _ticks(10)
		await _press(me, Command.FIRE)
		await _strip("own_spit", [8, 10, 13, 17, 22, 27, 33, 36, 39, 44, 52, 62])
	if _wants("own_wall"):
		await _scene(M, Vector3(0, 0, -6), Vector3(5.0, 1.9, -10.0))
		await _press(me, Command.FIRE)
		await _strip("own_wall", [12, 20, 26, 29, 33, 40, 60, 110, 240])
	if _wants("own_floor"):
		await _scene(M, Vector3.ZERO, Vector3(0, 0, -6))
		await _press(me, Command.FIRE)
		await _strip("own_floor", [12, 16, 20, 23, 30, 60])
	if _wants("seen_spit"): # an enemy's, from the side, at a friend of mine
		await _scene("ines", Vector3(-6.0, 0, -4.5), Vector3(0, 1.2, -5), {foes[0]: [M, Vector3(0, 0, 1), Vector3(0, 1.4, -10)], mates[0]: ["morra", Vector3(0, 0, -10), Vector3(0, 1.4, 0)]})
		_aim_arc(foes[0], _chest(mates[0]), Kit.WEAPON)
		await _ticks(10)
		await _press(foes[0], Command.FIRE)
		await _strip("seen_spit", [10, 12, 14, 16, 19, 22, 25, 28, 31, 34, 38, 46])
	if _wants("faced_spit"): # at me
		await _scene("ines", Vector3(0, 0, -12), Vector3(0, 1.4, 0), {foes[0]: [M, Vector3(0, 0, 0), Vector3(0, 1.4, -12)]})
		_aim_arc(foes[0], _chest(me) + Vector3(0.7, 0, 0), Kit.WEAPON)
		await _ticks(10)
		await _press(foes[0], Command.FIRE)
		await _strip("faced_spit", [12, 16, 20, 24, 28, 32])
	if _wants("far_spit"): # a friend's, 25 m off
		await _scene("ines", Vector3(3, 0, 6), Vector3(0, 1.0, -20), {mates[0]: [M, Vector3(-5, 0, -19), Vector3(5, 1.4, -19)], foes[0]: ["sunday", Vector3(6, 0, -19), Vector3(-5, 1.4, -19)]})
		_aim_arc(mates[0], _chest(foes[0]), Kit.WEAPON)
		await _ticks(10)
		await _press(mates[0], Command.FIRE)
		await _strip("far_spit", [13, 17, 21, 25, 29, 32, 35, 42])


func quill() -> void:
	if _wants("own_quill"):
		await _scene(M, Vector3.ZERO, Vector3(0, 1.4, -8), {mates[0]: ["sunday", Vector3(-0.8, 0, -11), Vector3(-2, 1.4, -30)]})
		_aim_arc(me, _chest(mates[0]), Kit.ALT)
		Session.server._seats[mates[0].id].hp = 100
		await _ticks(10)
		await _press(me, Command.ALT)
		await _strip("own_quill", [10, 12, 14, 17, 20, 24, 28, 34, 48, 62, 76, 120])
	if _wants("own_missed"):
		await _scene(M, Vector3.ZERO, Vector3(3.6, 1.6, -9))
		await _press(me, Command.ALT)
		await _strip("own_missed", [11, 14, 18, 22, 26, 34, 60, 230, 255])
	if _wants("seen_quill"): # an enemy's, from the side
		await _scene("ines", Vector3(-6.0, 0, -4.5), Vector3(0, 1.2, -5), {foes[0]: [M, Vector3(0, 0, 1), Vector3(0, 1.4, -10)], foes[1]: ["morra", Vector3(0, 0, -10), Vector3(0, 1.4, 0)]})
		_aim_arc(foes[0], _chest(foes[1]), Kit.ALT)
		await _ticks(10)
		await _press(foes[0], Command.ALT)
		await _strip("seen_quill", [11, 13, 15, 17, 20, 23, 26, 30, 50, 90, 150, 330])


func _heal(by: Player, who: Player) -> void:
	_aim_arc(by, _chest(who), Kit.ALT)
	Session.server._seats[who.id].hp = 60
	await _ticks(10)
	await _press(by, Command.ALT)
	await _ticks(24)


func healed() -> void:
	if _wants("near_healed"):
		await _scene(M, Vector3.ZERO, Vector3(0, 1.4, -8), {mates[0]: ["sunday", Vector3(-0.6, 0, -5), Vector3(-2, 1.4, -30)], mates[1]: ["ines", Vector3(1.6, 0, -6), Vector3(6, 1.4, 0)]})
		await _heal(me, mates[0])
		aims[me.id] = _at(Vector3(0.3, 1.0, -5))
		await _strip("near_healed", [2, 12, 24, 36, 48, 60, 120, 200, 300, 345])
	if _wants("far_healed"):
		await _scene(M, Vector3(0, 0, 5), Vector3(0, 1.4, -8), {mates[0]: ["sunday", Vector3(-0.6, 0, -5), Vector3(-2, 1.4, -30)]})
		await _heal(me, mates[0])
		_put_keep(mates[0], Vector3(-1.0, 0, -25))
		aims[me.id] = _at(Vector3(0.5, 1.0, -25))
		await _strip("far_healed", [10, 25, 40, 55, 70, 85, 120, 180, 280])
	if _wants("foe_healed"):
		await _scene("ines", Vector3(0, 0, 0), Vector3(0, 1.4, -8), {foes[0]: [M, Vector3(3, 0, -9), Vector3(0, 1.4, -6)], foes[1]: ["sunday", Vector3(-1, 0, -6), Vector3(0, 1.4, 5)]})
		await _heal(foes[0], foes[1])
		await _strip("foe_healed", [4, 20, 40, 60, 120, 240])
	if _wants("self_healed"):
		await _scene("ines", Vector3(0, 0, 0), Vector3(0, 1.4, -8), {mates[0]: [M, Vector3(1, 0, -8), Vector3(0, 1.4, 0)]})
		await _heal(mates[0], me)
		main.ui.show()
		await _strip("self_healed", [4, 20, 40, 60, 180, 300])
		main.ui.hide()


## Somewhere else without anything else about them changed.
func _put_keep(p: Player, at: Vector3) -> void:
	p.place(_at(at) + Vector3(0, 0.03, 0), p.yaw)


func leap() -> void:
	if _wants("own_leap"):
		await _scene(M, Vector3(0, 0, 4), Vector3(0, 1.4, -12), {foes[0]: ["sunday", Vector3(3, 0, -9), Vector3(0, 1.4, 0)]})
		await _press(me, Command.ABILITY_1)
		await _strip("own_leap", [3, 8, 16, 22, 25, 28, 32, 38, 50, 66, 74, 80, 92])
	if _wants("seen_leap"): # an enemy's, from the side
		await _scene("ines", Vector3(7, 0, -4), Vector3(0, 1.2, -4), {foes[0]: [M, Vector3(0, 0, 2.5), Vector3(0, 1.4, -12)]})
		await _press(foes[0], Command.ABILITY_1)
		await _strip("seen_leap", [6, 12, 20, 28, 31, 33, 36, 40, 48, 60, 72, 78, 84, 96])
	if _wants("far_leap"):
		await _scene("ines", Vector3(2, 0, 7), Vector3(-0.5, 1.0, -18), {mates[0]: [M, Vector3(1.5, 0, -24), Vector3(-2, 1.4, -8)]})
		await _press(mates[0], Command.ABILITY_1)
		await _strip("far_leap", [6, 20, 28, 31, 35, 40, 48, 60, 72])


func fetch() -> void:
	if _wants("own_aim"):
		await _scene(M, Vector3.ZERO, Vector3(0, 0, -12), {foes[0]: ["sunday", Vector3(1.5, 0, -12), Vector3(0, 1.4, 0)], foes[1]: ["ines", Vector3(-3, 0, -14), Vector3(0, 1.4, 0)]})
		keys[me.id] = Command.ULTIMATE
		await _strip("own_aim", [12])
		var was: Vector3 = aims[me.id]
		aims[me.id] = field + Vector3(-5, 7.0, -10) # nowhere it can go
		await _strip("own_aim_not", [12])
		aims[me.id] = was
		await _ticks(10)
		keys[me.id] = 0
		await _strip("own_fetch", [6, 20, 36, 44, 52, 60, 70, 78, 86, 92, 95, 98, 102, 108, 120, 150, 220])
	if _wants("inside_fetch"): # an enemy's, and I stand in it
		await _scene("ines", Vector3(1.5, 0, -11), Vector3(0, 0.9, 0), {foes[0]: [M, Vector3(0, 0, 1), Vector3(0, 0, -12)], mates[0]: ["sunday", Vector3(-2, 0, -8), Vector3(0, 1.4, 0)]})
		await _press(foes[0], Command.ULTIMATE, 6)
		main.ui.show()
		await _strip("inside_fetch", [34, 40, 50, 62, 74, 84, 92, 96, 100, 106, 116, 160])
		main.ui.hide()
	if _wants("far_fetch"):
		await _scene("ines", Vector3(0, 0, 9), Vector3(0, 0.8, -14), {foes[0]: [M, Vector3(0, 0, -25), Vector3(0, 0, -14)], mates[0]: ["sunday", Vector3(1.8, 0, -14), Vector3(0, 1.4, 0)], mates[1]: ["morra", Vector3(-2, 0, -12), Vector3(0, 1.4, 0)]})
		await _press(foes[0], Command.ULTIMATE, 6)
		await _strip("far_fetch", [34, 44, 60, 76, 88, 92, 95, 98, 104, 116, 150])


## Sent and gone off: from the first tick it does.
func _until_burst() -> void:
	for i in 400:
		if Vfx.stage.recent.has("mender_burst"):
			return
		await get_tree().process_frame


func burst() -> void:
	for from: String in ["own", "seen", "wall"]:
		if not _wants(from + "_burst"):
			continue
		if from == "own":
			await _scene(M, Vector3.ZERO, Vector3(0, 0, -9), {foes[0]: ["sunday", Vector3(1.8, 0, -8), Vector3(0, 1.4, 0)], foes[1]: ["ines", Vector3(-2.5, 0, -10), Vector3(0, 1.4, 0)]})
		else:
			await _scene("ines", Vector3(6.5, 0, -1) if from == "seen" else Vector3(-1, 0, -4), Vector3(0, 0.8, -7) if from == "seen" else Vector3(5, 0.8, -9),
					{mates[0]: [M, Vector3(-2, 0, 3), Vector3(0, 0, -7) if from == "seen" else Vector3(5.2, 0, -8)], foes[0]: ["sunday", Vector3(1.4, 0, -8.5), Vector3(0, 1.4, 0)]})
		Vfx.stage.recent.clear()
		await _press(me if from == "own" else mates[0], Command.ULTIMATE, 6)
		await _until_burst()
		await _strip(from + "_burst", [0, 2, 4, 6, 9, 13, 18, 26, 40, 70, 150, 240])


func marked() -> void:
	for far: float in [6.0, 20.0, 31.0, 40.0]:
		if not _wants("marked%d" % int(far)):
			continue
		await _scene("ines", Vector3(0, 0, 14 if not hill else 5), Vector3(0, 1.4, -8), {mates[0]: [M, Vector3(6, 0, 1), Vector3(0, 0, -7)], foes[0]: ["sunday", Vector3(-1, 0, -7), Vector3(0, 1.4, 9)], foes[1]: ["ines", Vector3(1.2, 0, -7), Vector3(0, 1.4, 9)]})
		Vfx.stage.recent.clear()
		await _press(mates[0], Command.ULTIMATE, 6)
		await _until_burst()
		var z: float = (14.0 if not hill else 5.0) - far
		_put_keep(foes[0], Vector3(-1, 0, z))
		_put_keep(foes[1], Vector3(1.4, 0, z))
		_put_keep(foes[2], Vector3(3.4, 0, z)) # nothing in this one
		aims[me.id] = _at(Vector3(0.6, 1.4, z))
		main.ui.show()
		await _strip("marked%d" % int(far), [30, 90, 200, 330])
		main.ui.hide()
	if _wants("own_marked"):
		await _scene("ines", Vector3(1.5, 0, -11), Vector3(0, 0.9, 0), {foes[0]: [M, Vector3(0, 0, 1), Vector3(0, 0, -12)], mates[0]: ["sunday", Vector3(-1.5, 0, -7), Vector3(0, 1.4, 0)]})
		Vfx.stage.recent.clear()
		await _press(foes[0], Command.ULTIMATE, 6)
		await _until_burst()
		main.ui.show()
		await _strip("own_marked", [20, 60, 200, 330])
		main.ui.hide()


## What drawing all of it takes of a frame in scripts and on the card, with everything going on at once.
func cost() -> void:
	await _scene("ines", Vector3(0, 0, 3), Vector3(0, 1.4, -8), {mates[0]: [M, Vector3(2, 0, 2), Vector3(0, 0, -8)], mates[1]: ["sunday", Vector3(-2, 0, -3), Vector3(0, 1.4, -9)],
			foes[0]: ["sunday", Vector3(-1, 0, -8), Vector3(0, 1.4, 9)], foes[1]: ["ines", Vector3(1.4, 0, -8), Vector3(0, 1.4, 9)], foes[2]: [M, Vector3(4, 0, -9), Vector3(2, 1.4, 2)]})
	var it: Node3D
	for n: Node in main.find_children("*", "Node3D", true, false):
		if n.get_script() and n.get_script().resource_path == "res://abilities/mender_view.gd":
			it = n
	var all := []
	var port := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var measure := func(title: String, seconds: float) -> void:
		var took := []
		var card := []
		var end := Time.get_ticks_msec() + seconds * 1000.0
		while Time.get_ticks_msec() < end:
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			it._process(0.0)
			took.append(Time.get_ticks_usec() - t)
			card.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
		took.sort()
		card.sort()
		all.append("%s: scripts middle %d us, 99%% %d us; card middle %.2f ms, 99%% %.2f ms" % [title, took[took.size() / 2], took[int(took.size() * 0.99)], card[card.size() / 2], card[int(card.size() * 0.99)]])
	await measure.call("nothing", 1.0)
	_aim_arc(mates[0], _chest(mates[1]), Kit.ALT)
	await _press(mates[0], Command.ALT)
	keys[foes[2].id] = Command.FIRE
	await measure.call("a quill in a friend, spit in the air", 2.0)
	aims[mates[0].id] = _at(Vector3(0, 0, -8))
	await _press(mates[0], Command.ULTIMATE, 6)
	await measure.call("the circle", 1.2)
	await measure.call("two with quills in them", 3.0)
	keys[foes[2].id] = 0
	print("\n".join(all))
