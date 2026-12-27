extends "res://tests/abilities/reva_shots.gd"
## Films a hero's moves in the city, 30 pictures a second, through their own eyes and through an enemy's:
##   tests/motion/window.sh 100 <log> --audio-driver Dummy res://tests/abilities/hero_film.tscn -- --out=<folder> --film=azza [own | enemy] [--moves=walk,weapon,alt,one,ult]

const EVERY := 2 # ticks
const LONG := {"walk": 90, "weapon": 130, "alt": 80, "one": 80, "ult": 170}
const KEY := {"weapon": Command.FIRE, "alt": Command.ALT, "one": Command.ABILITY_1, "ult": Command.ULTIMATE}

var _filming := ""
var _next := 0
var _n := 0
var _dir := ""
var _who := "azza"
var _moves: PackedStringArray = ["walk", "weapon", "alt", "one", "ult"]


func _process(_dt: float) -> void:
	if not _filming or NetworkTime.tick < _next:
		return
	_next = maxi(_next + EVERY, NetworkTime.tick)
	var to := "%s/%s_%04d.jpg" % [_dir, _filming, _n]
	_n += 1
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_jpg(to, 0.9)


func _folder() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
		elif a.begins_with("--film="):
			_who = a.trim_prefix("--film=")
		elif a.begins_with("--moves="):
			_moves = a.trim_prefix("--moves=").split(",")
	DirAccess.make_dir_recursive_absolute(_dir)


## `r` does them, one after another; `watch` puts whoever looks on in place.
func _all(r: Player, foe: Player, title: String, watch: Callable) -> void:
	var hero: int = Heroes.find(_who)
	for move in _moves:
		Session.things.all.clear()
		var at: Vector3 = YARD + Vector3(0, 0, 6)
		var way := Vector3(0, 0, -1)
		_put(r, hero, at, at + way * 9.0 + Vector3(0, 0.9, 0))
		if foe:
			_put(foe, 0, at + way * 9.0, at)
		watch.call(at, way)
		r.kit.charge = r.kit.mods.charge_full(r.hero)
		await _ticks(40)
		_filming = title + "_" + move
		_n = 0
		_next = NetworkTime.tick
		await _ticks(6)
		if move == "walk":
			walks[r.id] = way
			await _ticks(LONG.walk)
			walks.erase(r.id)
		elif move == "weapon":
			await _press(r, Command.FIRE, 70)
			await _ticks(60)
		else:
			await _press(r, KEY[move], 3)
			await _ticks(LONG[move])
		_filming = ""
		print("filmed ", title, " ", move)


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _all(me, foes[0], "own", func(_at: Vector3, _way: Vector3) -> void: pass)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes.slice(1) + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _all(foes[0], null, "enemy", func(at: Vector3, way: Vector3) -> void:
		_put(me, 0, at + way * 3.2 + way.cross(Vector3.UP) * -2.4, at + Vector3(0, 0.9, 0)))
