extends "res://tests/abilities/korda_shots.gd"
## Any hero played through their own eyes in the real game, every picture kept, one after another.
## Needs a window; the pictures go to --out=<folder>/<part>_0000.jpg
##   tests/motion/window.sh 170 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/own_play.tscn -- --out=<folder> --hero=moda [--parts=wall,ult]
## `seen` as an argument: through the eyes of somebody a few steps before them.

# A part: [what, ...]: [button, ticks it is held, ticks after] or ["walk"|"side"|"back"|"stop"|"look" ..., ticks]
const F := Command.FIRE
const X := Command.ALT
const Q := Command.ABILITY_1
const E := Command.ABILITY_2
const U := Command.ULTIMATE
const ALL := {
	"ines": {
		"shoot": [["wait", 20], [F, 2, 60], [F, 2, 66]],
		"reload": [["wait", 5], [F, 2, 66], [Command.RELOAD, 2, 125]],
		"recall": [["miss", 3], [Q, 2, 85]],
		"reel": [["mark", 14], [E, 2, 110]],
		"ult": [["wait", 10], [U, 2, 70], [F, 2, 45], [F, 2, 45], [F, 2, 75]],
		"run": [["walk", 50], [Command.JUMP, 2, 50], ["side", 40], ["stop", 40]],
		"cut": [["miss", 2], [Q, 2, 50], [F, 2, 20], [Command.RELOAD, 2, 60], ["ready"], [Q, 2, 80]]},
	"moda": {
		"fire": [["wait", 10], [F, 70, 50]],
		"alt": [["wait", 10], [X, 2, 70]],
		"wall": [["wait", 10], [Q, 2, 85]],
		"ult": [["wait", 10], [U, 2, 120]],
		"run": [["walk", 50], [Q, 2, 60], ["ready"], [U, 2, 110], ["stop", 40]],
		"cut": [["wait", 5], [Q, 2, 40], [U, 2, 60], [F, 50, 60], ["ready"], [Q, 2, 25], [X, 2, 60]]},
	"morra": {
		"shoot": [["wait", 10], [F, 90, 40]],
		"stake": [["wait", 10], [Q, 2, 85]],
		"ride": [["wait", 10], [E, 2, 150]],
		"ult": [["wait", 10], [U, 2, 150]],
		"run": [["walk", 50], [Command.JUMP, 2, 50], ["side", 40], ["stop", 40]]},
	"merjensy": {
		"beam": [["wait", 10], [F, 60, 50]],
		"over": [["lamp"], [Q, 2, 90]],
		"lamp": [["wait", 10], [E, 4, 70]],
		"ult": [["wait", 10], [U, 2, 160]],
		"run": [["walk", 50], [Command.JUMP, 2, 50], ["side", 40], ["stop", 40]]},
	"koshen": {
		"claws": [["wait", 10], [F, 120, 50]],
		"alt": [["wait", 10], [X, 2, 80]],
		"listen": [["wait", 10], [Q, 2, 240]],
		"dig": [["far"], [E, 4, 130]],
		"ult": [["far"], [U, 4, 190]],
		"run": [["walk", 50], [F, 60, 30], ["side", 40], ["stop", 40]]},
	"sunday": {
		"swing": [["wait", 10], [F, 120, 70]],
		"ring": [["wait", 10], [Q, 2, 90]],
		"drop": [["far"], [E, 4, 110]],
		"ult": [["wait", 10], [U, 2, 170]],
		"run": [["walk", 50], [F, 60, 30], ["side", 40], ["stop", 40]]},
	"azza": {
		"weapon": [["wait", 10], [F, 90, 60]],
		"alt": [["wait", 10], [X, 2, 80]],
		"one": [["wait", 10], [Q, 2, 90]],
		"ult": [["wait", 10], [U, 2, 170]],
		"run": [["walk", 60], ["stop", 40]]},
}

var _dir := ""
var _part := ""
var _n := 0
var _who := ""
var _parts: PackedStringArray = []
var _see := false
var _foe: Player


func _ready() -> void:
	super._ready()
	screen.size = Vector2i(960, 540)
	Engine.max_fps = 0
	NetworkTime._max_ticks_per_frame = 1 # one tick a physics step however long a picture takes to save
	NetworkTime._stall_threshold = 1000.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
		elif a.begins_with("--hero="):
			_who = a.trim_prefix("--hero=")
		elif a.begins_with("--parts="):
			_parts = a.trim_prefix("--parts=").split(",")
		elif a == "seen":
			_see = true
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
	main.ui.play(8940 + randi() % 40)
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
	_foe = others.filter(func(p: Player) -> bool: return p.crew != me.crew)[0]
	await _ticks(200) # the round's banner goes
	if not "hud" in OS.get_cmdline_user_args():
		main.ui.hud.modulate.a = 0.0 # it covers the hands
	for who in _who.split(","):
		var its: Dictionary = ALL[who]
		for part: String in its:
			if _parts and not _parts.has(part):
				continue
			var r := _foe if _see else me
			Session.things.all.clear()
			walks.clear()
			_put(r, Heroes.find(who), at(0), at(12, 0, 1.2))
			if _see:
				_put(me, 0, at(4.2, 2.2), at(0, 0, 0.9))
			await _ticks(60)
			_part = "%s_%s" % [who, part]
			_n = 0
			for step: Array in its[part]:
				await _do(r, step)
			_part = ""
			print("filmed %s %s: %d pictures" % [who, part, _n])
	Session.leave()
	get_tree().quit()


func _do(me: Player, step: Array) -> void:
	if step[0] is int:
		await _press(me, step[0], step[1])
		await _ticks(step[2])
		return
	match step[0]:
		"wait": await _ticks(step[1])
		"walk", "side", "back":
			walks[me.id] = {"walk": fwd, "side": side, "back": -fwd}[step[0]]
			await _ticks(step[1])
		"stop":
			walks.clear()
			await _ticks(step[1])
		"far": aims[me.id] = at(7, 0, 0)
		"lamp":
			await _press(me, E, 4)
			await _ticks(70)
			for t: RefCounted in Session.things.all:
				if t.owner == me.slot:
					aims[me.id] = t.pos + Vector3(0, 0.35, 0)
			await _ticks(10)
		"ready":
			me.kit.reset()
			me.kit.charge = me.hero.charge
		"mark": # one in the ground, near enough for Reel
			aims[me.id] = at(step[1])
			await _ticks(12)
			await _press(me, F, 2)
			await _ticks(66)
		"miss": # shots that hang in the air ahead of her
			for i: int in step[1]:
				aims[me.id] = at(12, 1.0 - i, 1.2 + 0.25 * i)
				await _ticks(12)
				await _press(me, F, 2)
				await _ticks(62)
			aims[me.id] = at(12, 1.0, 1.2)
			await _ticks(12)
