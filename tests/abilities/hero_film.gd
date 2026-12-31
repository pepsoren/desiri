extends "res://tests/abilities/reva_shots.gd"
## Films a hero's moves in the city, 30 pictures a second, through their own eyes and through an enemy's:
##   tests/motion/window.sh 100 <log> --audio-driver Dummy res://tests/abilities/hero_film.tscn -- --out=<folder> --film=azza [own | enemy] [--moves=look,walk,weapon,alt,one,ult]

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
		elif move == "look":
			await _look(r)
		elif _who == "lejen":
			await _lejen(r, move, way)
		elif move == "weapon":
			await _press(r, Command.FIRE, 70)
			await _ticks(60)
		else:
			await _press(r, KEY[move], 3)
			await _ticks(LONG[move])
		_filming = ""
		print("filmed ", title, " ", move)


## Looks about as with a mouse: slowly, in jerks, round to the side and back.
func _look(r: Player) -> void:
	var from := aims[r.id] as Vector3
	var eye := r.global_position + Vector3(0, r.hero.eye, 0)
	var side := 0.0
	var up := 0.0
	for leg: Array in [[0.5, 0, 40], [-0.5, 5, 26], [1.1, -6, 16], [1.1, -6, 24], [0.0, 0, 12], [-1.2, 12, 14], [-1.2, 12, 26], [0.0, -14, 22], [0.0, 0, 30], [0.0, 0, 30]]:
		var a := side
		var b := up
		for t: int in leg[2]:
			var k := smoothstep(0.0, 1.0, (t + 1.0) / float(leg[2]))
			side = lerpf(a, leg[0], k)
			up = lerpf(b, leg[1] * 0.035, k)
			aims[r.id] = eye + Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, up) * (from - eye)
			await _ticks(1)
	aims[r.id] = from


## weapon: six shots and the loading. alt: all six at once. one: the walk with a burst in it. ult: six clicks. both: in the walk.
func _lejen(r: Player, move: String, way: Vector3) -> void:
	if move in ["one", "both"]:
		walks[r.id] = way
		await _press(r, Command.ABILITY_1, 3)
		await _ticks(30)
	match move:
		"weapon":
			for i in 6:
				await _press(r, Command.FIRE, 2)
				await _ticks(34)
			await _ticks(110)
		"alt":
			await _press(r, Command.ALT, 3)
			await _ticks(190)
		"one":
			await _press(r, Command.ALT, 3)
			await _ticks(170)
		"ult", "both":
			await _press(r, Command.ULTIMATE, 3)
			await _ticks(50)
			for i in 6:
				await _press(r, Command.FIRE, 2)
				await _ticks(34)
			await _ticks(40)
	walks.erase(r.id)


func _own_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _ticks(260) # what the round says first is gone
	await _all(me, foes[0], "own", func(_at: Vector3, _way: Vector3) -> void: pass)


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	_folder()
	for p: Player in foes.slice(1) + mates:
		_put(p, 0, YARD + Vector3(4 + p.slot, 0, -14), YARD)
	await _all(foes[0], null, "enemy", func(at: Vector3, way: Vector3) -> void:
		_put(me, 0, at + way * 3.2 + way.cross(Vector3.UP) * -2.4, at + Vector3(0, 0.9, 0)))
