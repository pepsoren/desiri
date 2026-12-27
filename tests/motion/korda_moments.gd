extends "res://tests/abilities/korda_shots.gd"
## Korda's moves in the real game, each at the moment it says most: through their own eyes or an enemy's at 4 m.
## Saves to screens/korda/moments/. Needs a window:
##   tests/motion/window.sh 110 <log> --audio-driver Dummy res://tests/motion/korda_moments.tscn -- own | enemy


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT + "moments")
	super._ready()
	screen.size = Vector2i(1920, 1080)


var taken := {} # written at the end: writing one stops the game for longer than a move lasts


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	taken[shot] = screen.get_texture().get_image()


func _write() -> void:
	for shot: String in taken:
		taken[shot].save_png(OUT + shot + ".png")


func _body(p: Player) -> Node3D:
	return p.view.find_child("ShowKorda", true, false)._body


## Saves `shot` once the move of `slot` is `t` seconds in.
func _when(p: Player, slot: int, t: float, shot: String) -> void:
	for i in 400:
		if _body(p)._clip == slot and _body(p)._t >= t:
			break
		await get_tree().process_frame
	await _save("moments/" + shot)


func _own_first(me: Player, foes: Array, mates: Array) -> void:
	await _clear(foes, mates)
	_put(me, K, at(0), at(10, 0, 1.3))
	_put(foes[0], 0, at(11), at(0, 0, 1.4))
	await _ticks(220)
	await _save("moments/own_01_rest_first")
	_body(me).own.rest_t = 7.4
	await _ticks(6)
	await _save("moments/own_02_strand_at_rest")
	keys[me.id] = Command.FIRE
	await _ticks(20)
	for i in 60: # right as one leaves
		if _body(me).own.flick[0] < 0.02:
			break
		await get_tree().process_frame
	await _save("moments/own_03_needle")
	keys[me.id] = 0
	await _ticks(30)
	await _press(me, Command.RELOAD)
	await _ticks(30)
	await _save("moments/own_04_rewinding")
	await _ticks(100)
	aims[me.id] = at(8)
	await _press(me, Command.ABILITY_1, 4)
	await _when(me, 2, 0.10, "own_05_loop_in_hand")
	await _when(me, 2, 0.20, "own_06_loop_tossed")
	await _ticks(60)
	aims[me.id] = at(10, 0, 1.3)
	Session.things.all.clear()
	await _ticks(20)
	await _press(me, Command.ALT)
	await _when(me, 1, 0.16, "own_07_flip_hold")
	await _when(me, 1, 0.30, "own_08_flip_turned")


func _own_far(me: Player, foes: Array, mates: Array) -> void:
	await _ticks(60)
	await _save("moments/own_09_rest_far")
	await _press(me, Command.FIRE, 1)
	await _when(me, 0, 0.09, "own_10_lash_drawn")
	await _when(me, 0, 0.17, "own_11_lash_out")
	await _ticks(60)
	await _press(me, Command.ABILITY_2)
	await _when(me, 3, 0.22, "own_12_playback_drawn")
	await _when(me, 3, 0.36, "own_13_playback_cast")
	await _ticks(60)
	_put(me, K, at(0), at(10, 0, 1.3))
	_turn(me, false)
	await _ticks(30)
	await _press(me, Command.ULTIMATE)
	await _when(me, Kit.ULTIMATE, 0.95, "own_14_reel_threads")
	await _when(me, Kit.ULTIMATE, 1.40, "own_15_reel_tight")
	await _when(me, Kit.ULTIMATE, 1.62, "own_16_reel_flung")
	_write()


func _their_eyes(me: Player, foes: Array, mates: Array) -> void:
	fwd = -fwd # the sun in their face
	await _clear(foes, mates)
	for p: Player in foes + mates:
		_put(p, 0, base + side * (30.0 + p.slot * 2.0), base)
	for c: Node in screen.find_children("*", "CanvasLayer", true, false):
		c.hide()
	var k: Player = foes[0]
	_put(me, 0, at(4.2), at(0, 0, 1.1))
	_put(k, K, at(0), at(6, 0, 1.4))
	await _ticks(220)
	await _save("moments/enemy_01_stand_first")
	keys[k.id] = Command.FIRE
	await _ticks(44)
	await _save("moments/enemy_02_needles")
	keys[k.id] = 0
	me.health = me.hero.health
	await _ticks(40)
	await _press(k, Command.RELOAD)
	await _ticks(30)
	await _save("moments/enemy_03_rewinding")
	await _ticks(90)
	aims[k.id] = at(3.2, 1.0)
	await _press(k, Command.ABILITY_1, 4)
	await _when(k, 2, 0.10, "enemy_04_loop_swung_back")
	await _when(k, 2, 0.22, "enemy_05_loop_tossed")
	aims[k.id] = at(6, 0, 1.4)
	await _ticks(20)
	Session.things.all.clear()
	await _ticks(60)
	await _press(k, Command.ALT)
	await _when(k, 1, 0.17, "enemy_06_flip_hold")
	await _when(k, 1, 0.32, "enemy_07_flip_turned")
	await _ticks(60)
	await _save("moments/enemy_08_stand_far")
	await _press(k, Command.FIRE, 1)
	await _when(k, 0, 0.10, "enemy_09_lash_drawn")
	await _when(k, 0, 0.22, "enemy_10_lash_out")
	_put(me, 0, at(4.2), at(0, 0, 1.1))
	await _ticks(60)
	await _press(k, Command.ABILITY_2)
	await _when(k, 3, 0.24, "enemy_11_playback_drawn")
	await _when(k, 3, 0.36, "enemy_12_playback_cast")
	await _ticks(60)
	_put(k, K, at(0), at(6, 0, 1.4))
	_turn(k, false)
	await _ticks(30)
	await _press(k, Command.ULTIMATE)
	await _when(k, Kit.ULTIMATE, 0.40, "enemy_13_reel_gathered")
	await _when(k, Kit.ULTIMATE, 1.35, "enemy_14_reel_overhead")
	await _when(k, Kit.ULTIMATE, 1.62, "enemy_15_reel_thrown_wide")
	Session.things.all.clear()
	_put(me, 0, at(25), at(0, 0, 1.1))
	_put(k, K, at(0), at(25, 0, 1.4))
	_turn(k, false)
	await _ticks(60)
	await _press(k, Command.ULTIMATE)
	await _when(k, Kit.ULTIMATE, 1.35, "enemy_16_reel_from_25_m")
	_write()
