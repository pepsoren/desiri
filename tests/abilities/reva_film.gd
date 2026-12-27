extends "res://tests/abilities/reva_shots.gd"
## Films Reva's dash, the dash into a wall and Rush, 30 pictures a second, through his eyes and through an enemy's:
##   tests/motion/window.sh 100 <log> --audio-driver Dummy res://tests/abilities/reva_film.tscn -- --out=<folder> [own | enemy]

const EVERY := 2 # ticks

var _filming := ""
var _next := 0
var _n := 0
var _dir := ""


func _process(_dt: float) -> void:
	if not _filming or NetworkTime.tick < _next:
		return
	_next = maxi(_next + EVERY, NetworkTime.tick)
	var to := "%s/%s_%04d.jpg" % [_dir, _filming, _n]
	_n += 1
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_jpg(to, 0.9)


func _film(what: String) -> void:
	_filming = what
	_n = 0
	_next = NetworkTime.tick


func _folder() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_dir)


## `r` does them, one after another; `watch` puts whoever looks on in place.
func _three(r: Player, title: String, watch: Callable) -> void:
	var space := r.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(YARD + Vector3(0, 1, 0), YARD + Vector3(-40, 1, 0), 1))
	var wall: Vector3 = Vector3(hit.position.x, 0, YARD.z)
	for shot: Array in [["dash", YARD + Vector3(0, 0, 6), Vector3(0, 0, -1)], ["bump", wall + Vector3(3.2, 0, 0), Vector3(-1, 0, 0)],
			["close", wall + Vector3(0.75, 0, 0), Vector3(-1, 0, 0)], ["rush", YARD + Vector3(0, 0, 6), Vector3(0, 0, -1)]]:
		Session.things.all.clear()
		var at: Vector3 = shot[1]
		var way: Vector3 = shot[2]
		_put(r, R, at, at + way * 30.0 + Vector3(0, 1.5, 0))
		watch.call(at, way)
		await _ticks(40)
		_film(title + "_" + shot[0])
		await _ticks(6)
		if shot[0] != "close":
			walks[r.id] = way
		await _ticks(6)
		await _press(r, Command.ABILITY_1 if shot[0] == "rush" else Command.ALT, 3)
		if shot[0] in ["bump", "close"]:
			walks.erase(r.id)
		await _ticks(80 if shot[0] == "rush" else 44)
		_filming = ""
		walks.erase(r.id)
		print("filmed ", title, " ", shot[0])


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _three(me, "own", func(_at: Vector3, _way: Vector3) -> void: pass)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes.slice(1) + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _three(foes[0], "enemy", func(at: Vector3, way: Vector3) -> void:
		var side := way.cross(Vector3.UP)
		_put(me, 0, at + way * 3.0 - side * 6.5 * signf(side.dot(YARD - at) + 0.01) * -1.0, at + way * 3.0 + Vector3(0, 0.9, 0)))
