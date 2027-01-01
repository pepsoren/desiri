extends "res://tests/abilities/merjensy_shots.gd"
## Every mix of a hero's outfit and weapon skins, side by side: plain, outfit only, weapon only, both. Standing,
## running and attacking from two sides, and through their own eyes; Merjensy's lamps in the ground. --hero=end: the
## winners' stage. `things`, for Sella: only what she throws and hangs from.
## Needs a window:
##   tests/motion/window.sh 100 <log> --audio-driver Dummy res://tests/look/skins_shots.tscn -- --out=<folder> --hero=ines

const SKINS := {"ines": ["winter", "winter"], "merjensy": ["white", "white"], "sella": ["rain", "rain"]}
const GAP := 1.5
const LINE := YARD + Vector3(1.2, 0, -3) ## Clear of the crates, with room to run.

var _dir := ""
var _who := "ines"
var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _foes: Array = []


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
		elif a.begins_with("--hero="):
			_who = a.trim_prefix("--hero=")
	DirAccess.make_dir_recursive_absolute(_dir)
	await get_tree().create_timer(1.0).timeout
	main.options["no-pick"] = "1"
	main.game.champ_select = false
	main.ui.play(8878)
	await get_tree().create_timer(1.0).timeout
	await _ticks(90)
	main.game.rules.time_left = 0.05
	await _ticks(60)
	var me: Player = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for i in bots.size():
		bots[i].brain = _brain
		keys[bots[i].id] = 0
		Session.set_hero(bots[i], 0)
		bots[i].place(YARD + Vector3(-12, 0.03, 20 + i), 0)
	if _who == "end":
		await _end(me, bots.filter(func(p: Player) -> bool: return p.crew == me.crew))
		Session.leave()
		get_tree().quit()
		return
	_foes = bots.filter(func(p: Player) -> bool: return p.crew != me.crew).slice(0, _mixes().size())
	for i in 2:
		var view := SubViewport.new()
		view.size = Vector2i(480 * _foes.size(), 760)
		view.world_3d = screen.find_world_3d()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		var cam := Camera3D.new()
		cam.fov = 19 if _who == "sella" else 22
		view.add_child(cam)
		_views.append(view)
		_cams.append(cam)
	if "things" in OS.get_cmdline_user_args():
		await _pods(me)
		await _under_it(me)
		await _own_pods(me)
	else:
		await _third(me)
		await _first(me)
	if _who == "merjensy":
		await _lamps(me)
	Session.leave()
	get_tree().quit()


func _mixes() -> Array:
	var s: Array = SKINS[_who]
	return [["", ""], [s[0], ""], ["", s[1]], [s[0], s[1]]] if s[1] else [["", ""], [s[0], ""]]


func _dress(p: Player, mix: Array) -> void:
	p.wear(_who, mix[0], mix[1])


func _line_up(at: Vector3) -> void:
	for i in _foes.size():
		var spot := at + Vector3((i - (_foes.size() - 1) / 2.0) * GAP, 0, 0)
		_put(_foes[i], Heroes.find(_who), spot, spot + Vector3(0, 1.5, 60))
		_dress(_foes[i], _mixes()[i])


## Both cameras on the middle of the line, `a` and `b` say from where.
func _aim(a: Vector3, b: Vector3) -> void:
	var mid := Vector3.ZERO
	for p: Player in _foes:
		mid += p.view.global_position / _foes.size()
	mid.y += 0.85 if _who == "sella" else 1.05
	for i in 2:
		_cams[i].look_at_from_position(mid + [a, b][i], mid)


func _shoot(shot: String, a := Vector3(0, 0.3, 7), b := Vector3(0, 0.3, -7)) -> void:
	_aim(a, b)
	await RenderingServer.frame_post_draw
	_aim(a, b)
	await RenderingServer.frame_post_draw
	for i in 2:
		_views[i].get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_dir, _who, shot, "ab"[i]])


func _third(me: Player) -> void:
	_put(me, 0, YARD + Vector3(-12, 0, 18), YARD)
	_line_up(LINE)
	await _ticks(50)
	await _shoot("stand")
	await _shoot("quarter", Vector3(5, 0.5, 5), Vector3(-5, 0.5, -5))
	for p: Player in _foes:
		walks[p.id] = Vector3(0, 0, 1)
	await _ticks(20)
	for i in 2:
		await _ticks(4)
		await _shoot("run%d" % i, Vector3(3, 0.3, 6.5), Vector3(-3, 0.3, -6.5))
	print("running at ", _foes.map(func(p: Player) -> float: return snappedf(p.velocity.length(), 0.1)))
	for p: Player in _foes:
		walks.erase(p.id)
	await _ticks(20)
	_line_up(LINE)
	await _ticks(40)
	for p: Player in _foes:
		keys[p.id] = Command.FIRE
	await _ticks(4)
	await _shoot("attack")
	await _ticks(8)
	await _shoot("attack2", Vector3(5, 0.5, 5), Vector3(-5, 0.5, 5))
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(80)
	for p: Player in _foes:
		keys[p.id] = Command.ABILITY_2
	await _ticks(8)
	await _shoot("two")
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(60)
	for p: Player in _foes:
		p.place(YARD + Vector3(-14, 0.03, 20 + _foes.find(p)), 0)


func _eyes(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png("%s/%s_own_%s.png" % [_dir, _who, shot])


func _first(me: Player) -> void:
	for i in _mixes().size():
		_put(me, Heroes.find(_who), YARD, YARD + Vector3(0, 1.2, -20))
		_dress(me, _mixes()[i])
		await _ticks(45)
		await _eyes("%d_idle" % i)
		keys[me.id] = Command.FIRE
		await _ticks(5)
		await _eyes("%d_attack" % i)
		await _ticks(9)
		await _eyes("%d_attack2" % i)
		keys[me.id] = 0
		await _ticks(70)
		keys[me.id] = Command.ABILITY_2
		await _ticks(7)
		await _eyes("%d_two" % i)
		keys[me.id] = 0
		await _ticks(50)


## A plain and a white lamp a step apart.
func _lamps(me: Player) -> void:
	for i in 2:
		_put(_foes[i], Heroes.find(_who), YARD + Vector3(i * 1.4 - 0.7, 0, -4), YARD)
		_dress(_foes[i], [["", ""], ["", "white"]][i])
	await _ticks(20)
	for i in 2:
		await _throw(_foes[i], YARD + Vector3(i * 1.4 - 0.7, 0, 1))
		_foes[i].place(YARD + Vector3(-14, 0.03, 20 + i), 0)
	await _ticks(30)
	_views[0].size = Vector2i(1280, 720)
	_cams[0].look_at_from_position(YARD + Vector3(0, 1.3, 5), YARD + Vector3(0, 0.35, 1))
	_cams[0].fov = 32
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_views[0].get_texture().get_image().save_png("%s/merjensy_lamps.png" % _dir)


## The whole crew in something, one of each.
func _end(me: Player, mates: Array) -> void:
	var worn := [["ines", "winter", ""], ["sella", "rain", ""], ["ines", "", "winter"], ["merjensy", "", "white"]]
	Session.set_hero(me, Heroes.find("merjensy"))
	me.wear("merjensy", "white", "")
	for i in mates.size():
		Session.set_hero(mates[i], Heroes.find(worn[i][0]))
		mates[i].wear(worn[i][0], worn[i][1], worn[i][2])
	await _ticks(20)
	var rules: RoundRules = main.game.rules
	rules._end_round(me.crew, Tuning.SCORE_TO_WIN, "delivered")
	while rules.phase != RoundRules.Phase.MATCH_END:
		rules.time_left = minf(rules.time_left, 0.05)
		await _ticks(1)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png("%s/end.png" % _dir)


func _look(shot: String, from: Vector3, to: Vector3, fov := 30.0, size := Vector2i(1280, 720), along: Node3D = null) -> void:
	_views[0].size = size
	_cams[0].fov = fov
	for i in 2:
		var at := along.global_position if along else Vector3.ZERO
		_cams[0].look_at_from_position(at + from, at + to)
		await RenderingServer.frame_post_draw
	_views[0].get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _who, shot])


## Her pods, plain and in the skin: in the air, out of the sling, and on the ground and a wall, fresh, ripe and swelling.
func _pods(me: Player) -> void:
	_put(me, 0, YARD + Vector3(-12, 0, 18), YARD)
	var two: Array = [_foes[0], _foes[2]]
	_line_up(LINE)
	await _ticks(30)
	var space: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
	var hit := {}
	for i in 24: # the nearest upright wall that is not too close
		var eye := LINE + Vector3(0, 1.3, 2)
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		var found := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * 30.0, 1))
		if found and absf(found.normal.y) < 0.05 and way.dot(found.normal) < -0.95 and eye.distance_to(found.position) > 3.5 \
				and (not hit or eye.distance_to(found.position) < eye.distance_to(hit.position)):
			hit = found
	var wall: Vector3 = hit.position
	var out: Vector3 = hit.normal
	var side := out.cross(Vector3.UP)
	for i in 2:
		var p: Player = two[i]
		var ability: RefCounted = p.hero.abilities[Kit.WEAPON]
		for up in 2:
			ability.add_pod(Session.server, p, wall + side * (i * 0.9 - 0.45) + Vector3(0, up * 0.8 - 0.3, 0), out)
		ability.add_pod(Session.server, p, LINE + Vector3(i * 0.9 - 0.45, 0, 3), Vector3.UP)
	var spots := {"wall": [wall + out * 3.0 + side * 1.1 + Vector3(0, 0.3, 0), wall + Vector3(0, 0.1, 0)], "ground": [LINE + Vector3(0, 1.0, 5.6), LINE + Vector3(0, 0.15, 3)]}
	await _ticks(12)
	for at: String in spots:
		await _look("pods_fresh_" + at, spots[at][0], spots[at][1])
	await _ticks(Pod.GROW + 10)
	for at: String in spots:
		await _look("pods_ripe_" + at, spots[at][0], spots[at][1])
	for p: Player in two:
		keys[p.id] = Command.ALT
	await _ticks(20)
	for at: String in spots:
		await _look("pods_swell_" + at, spots[at][0], spots[at][1])
	for p: Player in two:
		keys[p.id] = 0
	await _ticks(60)
	var mid := LINE + Vector3(0, 0.9, 0)
	for p: Player in _foes:
		keys[p.id] = Command.FIRE
	await _ticks(3)
	await _look("hand", mid + Vector3(1.5, 0.3, 5), mid, 38)
	await _ticks(7)
	await _look("thrown", mid + Vector3(4.5, 0.5, 3.0), mid + Vector3(0, 0.2, 1.4), 44)
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(60)
	for p: Player in _foes:
		keys[p.id] = Command.ABILITY_1
	await _ticks(12)
	await _look("sling", mid + Vector3(1.5, 0.3, 5), mid, 38)
	for p: Player in _foes:
		keys[p.id] = 0
	for i in 3:
		await _ticks(8)
		await _look("sling%d" % i, mid + Vector3(4.5, 0.5, 4.0), mid + Vector3(0, 0.2, 1.0), 44)
	await _ticks(80)


const Pod := preload("res://abilities/sella_pod.gd")
const Seed := preload("res://abilities/sella_seed.gd")


## Under the seed head: opening, from below, from in front and from behind, and the hands on it.
func _under_it(me: Player) -> void:
	_line_up(LINE)
	await _ticks(20)
	for p: Player in _foes:
		p.kit.charge = p.hero.charge
		keys[p.id] = Command.ULTIMATE
	await _ticks(3)
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(50)
	for i in 4:
		await _ticks(5)
		await _look("seed_opens%d" % i, _middle() + Vector3(0, 0.6, 9), _middle() + Vector3(0, 1.3, 0), 36)
	await _ticks(50)
	var mid := _middle()
	await _look("seed_below", mid + Vector3(1.5, -5.4, 4.0), mid + Vector3(0, 1.0, 0), 52)
	await _look("seed_front", _middle() + Vector3(0, 0.3, 9), _middle() + Vector3(0, 0.7, 0), 32)
	await _look("seed_back", _middle() + Vector3(0, 0.3, -9), _middle() + Vector3(0, 0.7, 0), 32)
	for i in [0, 2, 3]:
		await _look("seed_hands%d" % i, _foes[i].view.global_position + Vector3(0.5, 1.2, 2.6), _foes[i].view.global_position + Vector3(0, 1.15, 0), 32, Vector2i(720, 720))
	for i in [2, 3]:
		await _look("seed_side%d" % i, _foes[i].view.global_position + Vector3(-1.3, 1.45, 1.9), _foes[i].view.global_position + Vector3(0, 1.25, 0), 32, Vector2i(720, 720))
	for p: Player in _foes:
		walks[p.id] = Vector3(0, 0, 1)
	await _ticks(25)
	await _look("seed_goes", _middle() + Vector3(-6, 0.3, 6), _middle() + Vector3(0, 0.7, 0), 36)
	for p: Player in _foes:
		walks.erase(p.id)
		keys[p.id] = Command.ULTIMATE
	for i in 3:
		await _ticks(5)
		await _look("seed_lets_go%d" % i, _middle() + Vector3(0, 0.3, 9), _middle() + Vector3(0, 0.9, 0), 32)
		await _look("seed_falls%d" % i, Vector3(1.0, 1.5, 3.4), Vector3(0, 1.25, 0), 36, Vector2i(720, 720), _foes[3].view)
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(150)
	_line_up(LINE)
	await _ticks(20)
	for p: Player in _foes:
		p.kit.charge = p.hero.charge
		keys[p.id] = Command.ULTIMATE
	await _ticks(3)
	for p: Player in _foes:
		keys[p.id] = 0
	await _ticks(130)
	for p: Player in _foes:
		p.hero.abilities[Kit.ULTIMATE].on_damaged(Session.server, p, Seed.TEAR)
	for i in 3:
		await _ticks(4)
		await _look("seed_torn%d" % i, _middle() + Vector3(0, 0.3, 9), _middle() + Vector3(0, 0.9, 0), 32)
	await _ticks(120)
	for p: Player in _foes:
		p.place(YARD + Vector3(-14, 0.03, 20 + _foes.find(p)), 0)


func _middle() -> Vector3:
	var mid := Vector3.ZERO
	for p: Player in _foes:
		mid += p.view.global_position / _foes.size()
	return mid


## The same through her own eyes.
func _own_pods(me: Player) -> void:
	for i: int in [0, 3, 2]:
		_put(me, Heroes.find(_who), YARD, YARD + Vector3(0, 1.2, -20))
		_dress(me, _mixes()[i])
		await _ticks(45)
		keys[me.id] = Command.ABILITY_1
		await _ticks(13)
		await _eyes("%d_sling" % i)
		keys[me.id] = 0
		await _ticks(13)
		await _eyes("%d_sling2" % i)
		await _ticks(90)
		me.kit.charge = me.hero.charge
		keys[me.id] = Command.ULTIMATE
		await _ticks(3)
		keys[me.id] = 0
		await _ticks(72)
		await _eyes("%d_seed_opens" % i)
		await _ticks(40)
		aims[me.id] = YARD + Vector3(0, 0, -12)
		await _ticks(10)
		await _eyes("%d_seed" % i)
		aims[me.id] = me.global_position + Vector3(0, 9, -5)
		await _ticks(10)
		await _eyes("%d_seed_up" % i)
		aims[me.id] = YARD + Vector3(0, 0, -12)
		keys[me.id] = Command.ULTIMATE
		await _ticks(5)
		keys[me.id] = 0
		await _eyes("%d_seed_lets_go" % i)
		await _ticks(150)
