extends "res://tests/motion/korda_play.gd"
## Sella played through her own eyes in the real game, every picture kept: her moves in order, then the chains in
## which one cuts another. As korda_play.gd:
##   tests/motion/window.sh 100 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/sella_play.tscn -- --out=<folder> [--parts=throw,bag,harvest,sling,seen,ult,run,chain,still]


func _ready() -> void:
	K = Heroes.find("sella")
	_parts = ["throw", "bag", "harvest", "sling", "ult", "run", "chain"]
	super._ready()


func _begin(me: Player, _far_side: bool) -> void:
	Session.things.all.clear()
	walks.clear()
	_put(me, K, at(0), at(12, 0, 0.9))
	await _ticks(70)


## One seed watched to its end, then four as fast as they go.
func _throw(me: Player) -> void:
	await _ticks(15)
	await _press(me, Command.FIRE, 2)
	await _ticks(60)
	await _press(me, Command.FIRE, 135)
	await _ticks(50)


## The bag thrown empty, and filled.
func _bag(me: Player) -> void:
	var here := _part
	_part = ""
	await _press(me, Command.FIRE, 205)
	_part = here
	await _press(me, Command.FIRE, 20)
	await _ticks(130)


func _harvest(me: Player) -> void:
	await _press(me, Command.FIRE, 50)
	await _ticks(30)
	await _press(me, Command.ALT, 3)
	await _ticks(75)


func _sling(me: Player) -> void:
	aims[me.id] = at(11, 0, 0.6)
	await _ticks(20)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(190)


## The same as somebody across the street sees it.
func _seen(me: Player) -> void:
	var here := _part
	_part = ""
	var foe: Player = Session.players.values().filter(func(p: Player) -> bool: return p.crew != me.crew)[0]
	_put(me, 0, at(5.5, 3.6), at(2.5, 0, 1.0))
	_put(foe, K, at(1.5), at(9, 0.6, 0.2))
	await _ticks(60)
	_part = here
	await _ticks(10)
	await _press(foe, Command.ABILITY_1, 3)
	await _ticks(100)
	aims[me.id] = at(9, 0.6, 0.5)
	await _ticks(110)


func _ult(me: Player) -> void:
	await _ticks(10)
	await _press(me, Command.ULTIMATE, 3)
	await _ticks(110)
	walks[me.id] = fwd
	await _ticks(50)
	walks[me.id] = -fwd
	await _ticks(50)
	walks.clear()
	await _press(me, Command.ULTIMATE, 3)
	await _ticks(130)


func _run(me: Player = null) -> void:
	walks[me.id] = fwd
	await _ticks(60)
	await _press(me, Command.JUMP)
	await _ticks(50)
	await _press(me, Command.FIRE, 2)
	await _ticks(45)
	walks.clear()
	await _ticks(35)


## Harvest out of a throw, a throw out of the harvest, the sling out of a throw, a throw in the air.
func _chain(me: Player) -> void:
	walks[me.id] = fwd
	await _press(me, Command.FIRE, 2)
	await _ticks(13)
	await _press(me, Command.ALT, 3)
	await _ticks(14)
	await _press(me, Command.FIRE, 50)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(24)
	await _press(me, Command.FIRE, 3)
	await _press(me, Command.JUMP)
	walks[me.id] = -fwd
	await _ticks(50)
	walks.clear()
	await _ticks(40)


func _still(_me: Player) -> void:
	await _ticks(560)
