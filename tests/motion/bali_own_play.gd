extends "res://tests/motion/bali_play.gd"
## What Bali sees of himself in the real game, every picture kept, and beside them what his hands did in each: <part>.txt.
##   tests/motion/window.sh 110 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/bali_own_play.tscn -- --out=<folder> [--parts=feet,blows,leap,vault,ult,cord,hurt,chest,high,low] [--view=80..110] [--wide]
## Contact sheets out of them: tests/motion/bali_own_film.py

const LOOKS := ["feet", "blows", "leap", "vault", "ult", "cord", "hurt", "chest", "high", "low"]

var _view := 0.0
var _said: PackedStringArray = []


func _ready() -> void:
	super._ready()
	if not "--parts=" in " ".join(OS.get_cmdline_user_args()):
		_parts = LOOKS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			_view = a.trim_prefix("--view=").to_float()
	if "--wide" in OS.get_cmdline_user_args():
		screen.size = Vector2i(1260, 540)


func _process(dt: float) -> void:
	if _part and Session.local:
		var own: Node3D = Session.local.look_node()._own
		_said.append("%d %s %.2f" % [_n, own.move if own.visible and own.move else "-" if own.visible else "outside", own.at])
	super._process(dt)


func _play(part: String, me: Player) -> void:
	_said.clear()
	await super._play(part, me)
	var f := FileAccess.open("%s/%s.txt" % [_dir, part], FileAccess.WRITE)
	f.store_string("\n".join(_said))


func _begin(me: Player, far: bool) -> void:
	if _view > 0.0 and main.ui.settings.view != _view:
		main.ui.settings.view = _view
		main.ui.apply.look_through(me)
	_foe(at(14, 3))
	await super._begin(me, far)
	if not "--hud" in OS.get_cmdline_user_args():
		main.ui.hide()
		for layer: Node in main.find_children("*", "CanvasLayer", true, false):
			layer.hide()


## The one who stands in the way.
func _foe(where: Vector3) -> Player:
	var he: Player = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0 and p.crew != Session.local.crew)[0]
	_put(he, 0, where, at(0))
	_heal(he)
	return he


func _feet(me: Player) -> void:
	await _ticks(40)
	walks[me.id] = fwd
	await _ticks(60)
	await _press(me, Command.JUMP)
	await _ticks(45)
	aims[me.id] = at(20, 14, 1.6)
	await _ticks(25)
	aims[me.id] = at(20, -4, 2.6)
	await _ticks(25)
	walks.clear()
	await _ticks(50)


func _blows(me: Player) -> void:
	_foe(at(2.6))
	await _ticks(10)
	await _press(me, Command.FIRE, 110)
	await _ticks(40)
	walks[me.id] = side
	await _press(me, Command.FIRE, 75)
	walks.clear()
	await _ticks(40)


func _leap(me: Player) -> void:
	_foe(at(6.5))
	aims[me.id] = at(6.5, 0, 1.2)
	await _ticks(10)
	await _press(me, Command.ALT, 3)
	await _ticks(75)
	me.kit.left[Kit.ALT] = 0
	_foe(at(14, 8))
	aims[me.id] = at(30, 0, 2.0)
	await _press(me, Command.FIRE, 12)
	await _ticks(12)
	await _press(me, Command.ALT, 3)
	await _ticks(44)
	await _press(me, Command.FIRE, 30)
	await _ticks(50)


func _ult(me: Player) -> void:
	var he := _foe(at(7.0))
	aims[me.id] = at(7.0, 0, 1.1)
	await _ticks(10)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(50)
	aims[me.id] = at(7.0, 0, 1.4)
	await _press(me, Command.ALT, 3) # after it, foot first
	await _ticks(60)
	_heal(he)
	await _press(me, Command.FIRE, 62)
	await _ticks(20)
	_heal(he)
	var to: Vector3 = he.view.global_position
	me.place(to - fwd * 1.7, 0.0) # near enough to take it out by hand
	aims[me.id] = to + Vector3(0, 1.0, 0)
	await _ticks(20)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(30)
	await _press(me, Command.FIRE, 20)
	await _ticks(40)


func _cord(me: Player) -> void:
	aims[me.id] = at(16, 0, 1.0)
	await _ticks(10)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(60)
	walks[me.id] = side
	await _ticks(20)
	await _press(me, Command.FIRE, 40)
	walks.clear()
	me.kit.left[Kit.ONE] = mini(me.kit.left[Kit.ONE], 30) # the cord does not wait its seven seconds
	await _ticks(56)
	await _press(me, Command.FIRE, 40)
	await _ticks(40)


## Out of a wall right before him: where both hands can take it, before his face, and out of the ground.
func _chest(me: Player) -> void:
	_block(at(2.0, 0, 2), Vector3(5, 4, 0.4))
	await _pulls(me, at(1.8, 0, 0.60))


func _high(me: Player) -> void:
	_block(at(2.6, 0, 2), Vector3(5, 4, 0.4))
	await _pulls(me, at(2.4, 0, 1.75))


func _low(me: Player) -> void:
	await _pulls(me, at(1.7))


func _pulls(me: Player, to: Vector3) -> void:
	aims[me.id] = to
	await _ticks(10)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(70)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(70)


func _hurt(me: Player) -> void:
	await _ticks(10)
	me.hurt.emit(40)
	await _ticks(20)
	await _press(me, Command.FIRE, 14)
	me.hurt.emit(60)
	await _ticks(40)


func _heal(p: Player) -> void:
	Session.server._seats[p.id].hp = p.hero.health
	p.health = p.hero.health
