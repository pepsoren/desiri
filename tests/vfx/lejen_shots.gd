extends "res://tests/vfx/mender_shots.gd"
## Every effect of Lejen's as a strip of moments, through his own eyes, a friend's and an enemy's, near, at 10 and at 25 m, at
## 1080p, to screens/vfx/lejen_*.png (with `hill` to screens/vfx/lejen_hill_*.png). Needs a window:
##   tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/lejen_shots.tscn -- [only=own,far] [hill] [reduced] [ui] [lent] pistol|empty|walk|hands|full|both|some
## then tests/vfx/strips.sh lejen. While he has no body yet, or with `lent`, a plain one is lent to him: lejen_lent.gd.

const L := "lejen"
var with_ui := false


func _ready() -> void:
	if "lent" in OS.get_cmdline_user_args() or not ResourceLoader.exists("res://heroes/lejen_look.gd"):
		Heroes.all()[Heroes.find(L)].look = "res://tests/vfx/lejen_lent.gd"
	with_ui = "ui" in OS.get_cmdline_user_args()
	super()


func _wants(title: String) -> bool:
	return only == "" or Array(only.split(",")).any(func(o: String) -> bool: return title.contains(o))


func _strip(title: String, ticks: Array) -> void:
	main.ui.visible = with_ui
	title = (L + "_hill_" if hill else L + "_") + title
	var start := NetworkTime.tick
	for t: int in ticks:
		while NetworkTime.tick < start + t:
			await get_tree().process_frame
		await _shot("%s_%03d" % [title, t])
	print("strip ", title)
	main.ui.hide()


func some() -> void:
	for part: String in ["pistol", "empty", "walk", "hands", "full", "both"]:
		await call(part)


func _shoots_at(p: Player, at: Player) -> void:
	aims[p.id] = _chest(at)
	await _ticks(10)


func pistol() -> void:
	if _wants("own_shot"):
		await _scene(L, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.2, 0, -10), Vector3(0, 1.4, 0)]})
		await _shoots_at(me, foes[0])
		await _press(me, Command.FIRE)
		await _strip("own_shot", [0, 1, 3, 5, 9, 14, 22, 32, 44])
	if _wants("own_wall"):
		await _scene(L, Vector3(0, 0, -4), Vector3(5.0, 1.9, -10.0))
		await _press(me, Command.FIRE)
		await _strip("own_wall", [0, 2, 5, 10, 20, 40])
	for far: Array in [["seen10_shot", Vector3(4.5, 0, 6), Vector3(-3, 0, -3), Vector3(3.5, 0, -5)], ["seen25_shot", Vector3(0, 0, 6), Vector3(-4, 0, -19), Vector3(4, 0, -19)]]:
		if _wants(far[0]):
			await _scene("ines", far[1], (far[2] + far[3]) * 0.5 + Vector3(0, 1.2, 0), {foes[0]: [L, far[2], far[3]], mates[0]: ["morra", far[3], far[2]]})
			await _shoots_at(foes[0], mates[0])
			await _press(foes[0], Command.FIRE)
			await _strip(far[0], [2, 4, 6, 9, 14, 22, 34, 50, 70])
	if _wants("faced_shot"):
		await _scene("ines", Vector3(0.3, 0, -10), Vector3(0, 1.3, 0), {foes[0]: [L, Vector3.ZERO, Vector3(0.9, 1.5, -10)]})
		await _press(foes[0], Command.FIRE)
		await _strip("faced_shot", [2, 4, 6, 9, 14, 26])


func empty() -> void:
	if _wants("own_empty"):
		await _scene(L, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.1, 0, -5), Vector3(0, 1.4, 0)]})
		await _press(me, Command.ALT)
		await _strip("own_empty", [6, 8, 12, 18, 24, 30, 38, 46, 54, 60, 70, 84])
	for far: Array in [["seen10_empty", Vector3(4.5, 0, 6), Vector3(-2, 0, -3), Vector3(2.5, 0, -4)], ["seen25_empty", Vector3(0, 0, 6), Vector3(-3, 0, -19), Vector3(2, 0, -19)]]:
		if _wants(far[0]):
			await _scene("ines", far[1], (far[2] + far[3]) * 0.5 + Vector3(0, 1.2, 0), {foes[0]: [L, far[2], far[3]], mates[0]: ["morra", far[3], far[2]]})
			await _shoots_at(foes[0], mates[0])
			await _press(foes[0], Command.ALT)
			await _strip(far[0], [10, 14, 20, 26, 34, 44, 54, 64, 80])


func walk() -> void:
	if _wants("own_walk"):
		await _scene(L, Vector3(0, 0, 4), Vector3(0, 1.4, -8), {foes[0]: ["ines", Vector3(1.0, 0, -9), Vector3(0, 1.4, 4)]})
		walks[me.id] = Vector3.FORWARD
		await _press(me, Command.ABILITY_1)
		await _strip("own_walk", [2, 6, 12, 40, 80, 150, 205, 214, 224])
	for far: Array in [["seen10_walk", 6.0], ["seen25_walk", -9.0]]:
		if not _wants(far[0]):
			continue
		await _scene("ines", Vector3(1.0, 0, 6), Vector3(0, 1.0, far[1] - 10.0), {foes[0]: [L, Vector3(-3.4, 0, far[1] - 10.0), Vector3(1, 1.4, 6)], mates[0]: ["morra", Vector3(4.5, 0, far[1] - 12.0), Vector3(-3, 1.4, far[1] - 10.0)]})
		walks[foes[0].id] = Vector3(0.55, 0, 0.25 if far[1] > 0.0 else -0.05).normalized()
		await _press(foes[0], Command.ABILITY_1)
		await _strip(far[0], [2, 6, 12, 24, 50, 90, 140, 195, 206, 214, 224, 250])
	if _wants("faced_walk"): # he comes at me, then stands
		await _scene("ines", Vector3(0.6, 0, 0), Vector3(0, 1.5, -9), {foes[0]: [L, Vector3(0, 0, -9), Vector3(0.6, 1.5, 0)]})
		await _press(foes[0], Command.ABILITY_1)
		walks[foes[0].id] = Vector3.BACK
		await _strip("faced_walk", [12, 30, 60])
		walks.erase(foes[0].id)
		await _strip("faced_stand", [30, 50])
	if _wants("struck_walk"): # I shoot him
		await _scene("ines", Vector3(0, 0, 0), Vector3(0, 1.2, -9), {foes[0]: [L, Vector3(0, 0, -10), Vector3(0, 1.4, 0)]})
		await _shoots_at(me, foes[0])
		await _press(me, Command.FIRE)
		await _strip("struck_plain", [4, 7, 10, 14])
		await _ticks(40)
		await _press(foes[0], Command.ABILITY_1)
		await _ticks(20)
		await _shoots_at(me, foes[0])
		await _press(me, Command.FIRE)
		await _strip("struck_walk", [4, 7, 10, 14, 20])


func hands() -> void:
	if _wants("own_hands"):
		await _scene(L, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.2, 0, -10), Vector3(0, 1.4, 0)]})
		me.kit.charge = 1000000
		await _shoots_at(me, foes[0])
		await _press(me, Command.ULTIMATE)
		await _strip("own_hands", [4, 16, 28, 40])
		await _press(me, Command.FIRE)
		await _strip("own_all", [0, 2, 4, 8, 14, 24])
		for i in 5:
			await _ticks(30)
			await _press(me, Command.FIRE)
		await _strip("own_last", [2, 12, 24, 40])
	for far: Array in [["seen10_hands", Vector3(4.5, 0, 6), Vector3(-2, 0, -3), Vector3(3.5, 0, -6)], ["seen25_hands", Vector3(0, 0, 6), Vector3(-3.5, 0, -19), Vector3(4, 0, -19)]]:
		if not _wants(far[0]):
			continue
		await _scene("ines", far[1], (far[2] + far[3]) * 0.5 + Vector3(0, 1.3, 0), {foes[0]: [L, far[2], far[3]], mates[0]: ["sunday", far[3], far[2]]})
		foes[0].kit.charge = 1000000
		await _shoots_at(foes[0], mates[0])
		await _press(foes[0], Command.ULTIMATE)
		await _strip(far[0] + "_draw", [6, 18, 30, 44])
		await _press(foes[0], Command.FIRE)
		await _strip(far[0], [2, 4, 7, 12, 20, 30])
		for i in 2:
			await _ticks(30)
			await _press(foes[0], Command.FIRE)
		await _strip(far[0] + "_left", [16])
		for i in 3:
			await _ticks(30)
			await _press(foes[0], Command.FIRE)
		await _strip(far[0] + "_end", [3, 12, 22, 34])


## A kill fills the gun.
func full() -> void:
	if not _wants("own_full"):
		return
	await _scene(L, Vector3.ZERO, Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.2, 0, -10), Vector3(0, 1.4, 0)]})
	await _shoots_at(me, foes[0])
	for i in 2:
		await _press(me, Command.FIRE)
		await _ticks(36)
	Session.server._seats[foes[0].id].hp = 10
	await _press(me, Command.FIRE)
	await _strip("own_full", [2, 5, 8, 12, 16, 20, 24, 30, 40])


## The walk and All hands at once.
func both() -> void:
	if _wants("own_both"):
		await _scene(L, Vector3(0, 0, 3), Vector3(0, 1.4, -8), {foes[0]: ["sunday", Vector3(0.2, 0, -10), Vector3(0, 1.4, 0)]})
		me.kit.charge = 1000000
		walks[me.id] = Vector3.FORWARD
		await _press(me, Command.ULTIMATE)
		await _ticks(40)
		await _press(me, Command.ABILITY_1)
		await _ticks(20)
		await _press(me, Command.FIRE)
		await _strip("own_both", [1, 3, 6, 10, 14, 20])
	if _wants("seen10_both"):
		await _scene("ines", Vector3(0, 0, 4), Vector3(0, 1.3, -6), {foes[0]: [L, Vector3(-1.5, 0, -8), Vector3(0.4, 1.4, 4)]})
		foes[0].kit.charge = 1000000
		walks[foes[0].id] = Vector3(0.2, 0, 1).normalized()
		await _press(foes[0], Command.ULTIMATE)
		await _ticks(40)
		await _press(foes[0], Command.ABILITY_1)
		await _ticks(20)
		aims[foes[0].id] = _at(Vector3(2.0, 1.4, 4))
		await _press(foes[0], Command.FIRE)
		await _strip("seen10_both", [2, 5, 10, 30, 60])
	if _wants("mate10_both"): # a friend's, standing still, and then it ends
		await _scene("ines", Vector3(0, 0, 4), Vector3(0, 1.3, -6), {mates[0]: [L, Vector3(-1.0, 0, -6), Vector3(4.6, 1.7, -10)]})
		mates[0].kit.charge = 1000000
		await _press(mates[0], Command.ULTIMATE)
		await _ticks(40)
		await _press(mates[0], Command.ABILITY_1)
		await _ticks(20)
		await _press(mates[0], Command.FIRE)
		await _strip("mate10_both", [2, 5, 12, 30, 190, 210, 214, 218, 224, 232])


## The walk as somebody sees it who stands in his way, as a clip: every second tick, screens/vfx/lejen_clip_*.png.
func clip() -> void:
	await _scene("ines", Vector3(0.6, 0, 2.5), Vector3(-0.2, 1.3, -9), {foes[0]: [L, Vector3(4.2, 0, -10), Vector3(-6, 1.5, -5)]})
	await _ticks(10)
	await _press(foes[0], Command.ABILITY_1)
	walks[foes[0].id] = Vector3(-0.9, 0, 0.45).normalized()
	_film("lejen_clip", 218)
	await _ticks(75)
	aims[foes[0].id] = _at(Vector3(0.6, 1.5, 2.5))
	walks[foes[0].id] = Vector3(0.12, 0, 1.0).normalized()
	await _ticks(95)
	walks.erase(foes[0].id)
	await _ticks(60)
