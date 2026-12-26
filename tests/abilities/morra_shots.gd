extends "res://tests/abilities/shots.gd"
## Pictures of everything Morra does, through their own eyes and through an enemy's, to screens/morra/
## (or --out=<folder>). Needs a window:
##   tools/window.sh 90 <log> --audio-driver Dummy res://tests/abilities/morra_shots.tscn [-- own | enemy]

const Kite := preload("res://abilities/morra_kite.gd")
const Heroes := preload("res://heroes/list.gd")

const PORT := 27137
const OPEN := Vector3(-62, 0, 0)
const FAR := Vector3(-34, 0, 0)
const ARCADE := Vector3(-40, 0, 0)

var out := "res://screens/morra/"
var MORRA: int = Heroes.find("morra")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6).path_join("")
	super()


func _save(shot: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(out + shot + ".png")
	print("saved ", shot)


func _run() -> void:
	await get_tree().create_timer(1.0).timeout # the clock only runs in a game
	main.ui.play(PORT)
	await get_tree().create_timer(1.0).timeout
	await _ticks(120)
	var rules: RoundRules = main.game.rules
	rules.time_left = 0.05
	await _ticks(60)
	var me: Player = Session.local
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
	var foes := bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	var mates := bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	# everyone who is not in the picture stands out of the way
	for i in range(2, foes.size()):
		_put(foes[i], 0, Vector3(100 + i, 0, 0), Vector3(120, 1.4, 0))
	for i in range(1, mates.size()):
		_put(mates[i], 0, Vector3(100 + i, 0, 4), Vector3(120, 1.4, 4))
	var only := OS.get_cmdline_user_args()
	if "charge" in only:
		await _charge(me, foes, mates)
		Session.leave()
		get_tree().quit()
		return
	if "extra" in only:
		await _extra(me, foes, mates)
		Session.leave()
		get_tree().quit()
		return
	if not "enemy" in only:
		await _own(me, foes, mates)
	if not "own" in only:
		await _theirs(me, foes, mates)
	Session.leave()
	get_tree().quit()


func _kite(p: Player) -> RefCounted:
	return Kite.kite(Session.things, p.slot, NetworkTime.tick)


## A point to look at from where they stand: `dist` metres off along +x, `up` degrees above level.
func _toward(p: Player, up: float, turn := 0.0) -> void:
	var way := Vector3(cos(deg_to_rad(turn)), 0, sin(deg_to_rad(turn)))
	aims[p.id] = p.global_position + Vector3(0, 1.62, 0) + way * 10.0 + Vector3(0, tan(deg_to_rad(up)) * 10.0, 0)


func _own(me: Player, foes: Array, mates: Array) -> void:
	var ahead := Vector3(10, 1.4, 0)
	var reset := func(at: Vector3) -> void:
		_put(me, MORRA, at, at + ahead)
		_put(foes[0], 0, at + Vector3(14, 0, -1), at + Vector3(0, 1.4, 0))
		_put(foes[1], 0, at + Vector3(22, 0, 4), at + Vector3(0, 1.4, 0))
		_put(mates[0], 0, at + Vector3(4, 0, 2.5), at + Vector3(20, 1.4, 2.5))
	reset.call(OPEN)
	await _ticks(100)
	_toward(me, -12)
	await _ticks(10)
	await _save("own_01_ahead")
	_toward(me, 72)
	await _ticks(20)
	await _save("own_02_look_up_at_kite")
	aims[me.id] = foes[0].global_position + Vector3(0, 1.2, 0)
	await _ticks(10)
	await _press(me, Command.FIRE)
	await _ticks(7)
	await _save("own_03_bolt")
	_toward(me, -32)
	await _ticks(20)
	await _save("own_04_circle")
	_toward(me, -22)
	await _ticks(10)
	await _press(me, Command.ABILITY_1)
	await _ticks(20)
	await _save("own_05_stake_windup")
	await _ticks(60)
	_toward(me, 16)
	await _ticks(20)
	await _save("own_06_staked")
	walks[me.id] = Vector3(-1, 0, 0)
	_toward(me, 8)
	await _ticks(90)
	walks.erase(me.id)
	await _ticks(10)
	await _save("own_07_staked_walked_off")
	await _press(me, Command.ABILITY_1)
	await _ticks(20)
	await _save("own_08_reel")
	await _ticks(120)
	reset.call(OPEN)
	await _ticks(100)
	_toward(me, 20)
	await _ticks(10)
	await _press(me, Command.ABILITY_2)
	await _ticks(20)
	await _save("own_09_ride_windup")
	await _ticks(30)
	_toward(me, -5)
	await _ticks(10)
	await _save("own_10_riding")
	_toward(me, -35)
	await _ticks(40)
	await _save("own_11_hanging_down")
	_toward(me, 60)
	await _ticks(10)
	await _save("own_12_hanging_up")
	await _press(me, Command.ABILITY_2)
	await _ticks(60)
	reset.call(OPEN)
	await _ticks(100)
	_toward(me, 25)
	await _press(me, Command.ULTIMATE)
	await _ticks(50)
	await _save("own_13_cloth_windup")
	await _ticks(80)
	_toward(me, 38)
	await _ticks(10)
	await _save("own_14_cloth_up")
	_toward(me, -28)
	await _ticks(20)
	await _save("own_15_cloth_circle")
	_toward(me, 30)
	_kite(me).health = 210
	await _ticks(20)
	await _save("own_16_cloth_hurt")
	_kite(me).health = 0
	await _ticks(30)
	await _save("own_17_shot_down")
	await _ticks(120)
	_toward(me, -20)
	await _ticks(10)
	await _save("own_18_down_waiting")
	await _ticks(520)
	reset.call(ARCADE)
	_toward(me, 14)
	await _ticks(120)
	await _save("own_19_under_roof")
	_toward(me, 40)
	await _ticks(10)
	await _save("own_20_under_roof_up")


func _theirs(me: Player, foes: Array, mates: Array) -> void:
	var morra: Player = foes[0]
	var reset := func(at: Vector3, back: float) -> void:
		_put(me, 0, at + Vector3(back, 0, 0), at + Vector3(0, 3.5, 0))
		_put(morra, MORRA, at, at + Vector3(20, 1.4, 0))
		_put(foes[1], 0, at + Vector3(1.5, 0, -2.5), at + Vector3(20, 1.4, -2.5))
		_put(mates[0], 0, at + Vector3(back + 1, 0, 3), at)
		aims[me.id] = at + Vector3(0, 3.5, 0)
	reset.call(OPEN, 14.0)
	await _ticks(100)
	await _save("enemy_01_near")
	aims[me.id] = OPEN + Vector3(0, 6, 0)
	_kite(morra).health = 140
	await _ticks(20)
	await _save("enemy_02_kite_hurt")
	reset.call(OPEN, 34.0)
	await _ticks(100)
	await _save("enemy_03_far")
	reset.call(OPEN, 60.0)
	await _ticks(100)
	await _save("enemy_04_very_far")
	reset.call(OPEN, 14.0)
	await _ticks(100)
	_toward(morra, -22)
	await _ticks(10)
	await _press(morra, Command.ABILITY_1)
	await _ticks(100)
	walks[morra.id] = Vector3(0, 0, -1)
	await _ticks(60)
	walks.erase(morra.id)
	await _ticks(20)
	await _save("enemy_05_staked")
	var peg: RefCounted = Session.things.of(morra.slot, Kit.ONE, NetworkTime.tick)
	if peg:
		peg.health = 45
		peg.changed = NetworkTime.tick
		me.place(peg.pos + Vector3(5, 0.03, 0.5), me.yaw)
		aims[me.id] = peg.pos + Vector3(0, 1.0, 0)
		await _ticks(20)
		await _save("enemy_06_peg_hurt")
	await _press(morra, Command.ABILITY_1)
	await _ticks(90)
	reset.call(OPEN, 14.0)
	await _ticks(100)
	_toward(morra, 20, 180)
	await _ticks(10)
	await _press(morra, Command.ABILITY_2)
	await _ticks(90)
	aims[me.id] = morra.global_position + Vector3(0, 1.0, 0)
	await _ticks(10)
	await _save("enemy_07_riding")
	await _press(morra, Command.ABILITY_2)
	await _ticks(60)
	reset.call(OPEN, 18.0)
	await _ticks(100)
	await _press(morra, Command.ULTIMATE)
	await _ticks(50)
	await _save("enemy_08_cloth_windup")
	await _ticks(100)
	await _save("enemy_09_cloth")
	_kite(morra).health = 0
	await _ticks(25)
	aims[me.id] = OPEN + Vector3(0, 2.0, 0)
	await _ticks(5)
	await _save("enemy_10_shot_down")
	await _ticks(620)
	await _save("enemy_11_back_unfurling")
	reset.call(ARCADE, 9.0)
	aims[me.id] = ARCADE + Vector3(0, 2.6, 0)
	await _ticks(120)
	await _save("enemy_12_under_roof")
	# firing at them, to see their bolts come in
	reset.call(OPEN, 16.0)
	await _ticks(100)
	aims[morra.id] = me.global_position + Vector3(0, 1.2, 0)
	aims[me.id] = morra.global_position + Vector3(0, 1.3, 0)
	await _press(morra, Command.FIRE)
	await _ticks(10)
	await _save("enemy_13_bolt_coming")


## The hurt bar from the side, the owner's warning, and folding under a balcony.
func _extra(me: Player, foes: Array, mates: Array) -> void:
	var clear := func() -> void:
		_put(foes[1], 0, Vector3(110, 0, 0), Vector3(120, 1.4, 0))
		_put(mates[0], 0, Vector3(110, 0, 4), Vector3(120, 1.4, 4))
	var morra: Player = foes[0]
	clear.call()
	_put(me, 0, OPEN + Vector3(0, 0, -9), OPEN + Vector3(0, 5, 0))
	_put(morra, MORRA, OPEN, OPEN + Vector3(20, 1.4, 0))
	await _ticks(100)
	_kite(morra).health = 140
	aims[me.id] = OPEN + Vector3(0, 5, 0)
	await _ticks(20)
	await _save("extra_01_kite_hurt")
	_put(morra, 0, Vector3(110, 0, 8), Vector3(120, 1.4, 8))
	_put(me, MORRA, OPEN, OPEN + Vector3(10, 1.4, 0))
	await _ticks(100)
	_toward(me, 70)
	_kite(me).health = 150
	await _ticks(8)
	await _save("extra_02_own_kite_hit")
	var under := Vector3(-8, 0, -12.5)
	_put(me, MORRA, under, under + Vector3(0, 1.4, 8))
	await _ticks(100)
	aims[me.id] = under + Vector3(0.6, 3.0, 1.0)
	await _ticks(10)
	await _save("extra_03_own_folded")
	_put(me, 0, under + Vector3(1, 0, 7), under + Vector3(0, 2, 0))
	_put(morra, MORRA, under, under + Vector3(0, 1.4, 8))
	await _ticks(100)
	aims[me.id] = under + Vector3(0, 2.4, 0)
	await _ticks(10)
	await _save("extra_04_enemy_folded")


## One charge in the air, seen from the side by an enemy.
func _charge(me: Player, foes: Array, mates: Array) -> void:
	_put(foes[1], 0, Vector3(110, 0, 0), Vector3(120, 1.4, 0))
	_put(mates[0], 0, Vector3(110, 0, 4), Vector3(120, 1.4, 4))
	var morra: Player = foes[0]
	_put(morra, MORRA, OPEN, OPEN + Vector3(30, 1.5, 0))
	_put(me, 0, OPEN + Vector3(3, 0, -4.5), OPEN + Vector3(3, 1.4, 0))
	await _ticks(100)
	await _press(morra, Command.FIRE)
	await _ticks(2)
	await _save("charge_01_in_flight")
