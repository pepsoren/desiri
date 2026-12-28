extends "res://tests/motion/korda_play.gd"
## Reva played through his own eyes in the real game, every picture kept: his moves in order, then the chains in
## which one cuts another. As korda_play.gd:
##   tests/motion/window.sh 100 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/reva_play.tscn -- --out=<folder> [--parts=throw,dash,rush,ult,run,chain,still]

const ReachOf := 40.0
var _wall := Vector3.ZERO


func _ready() -> void:
	K = Heroes.find("reva")
	_parts = ["throw", "dash", "rush", "ult", "run", "chain"]
	super._ready()


func _begin(me: Player, _far_side: bool) -> void:
	Session.things.all.clear()
	walks.clear()
	_put(me, K, at(0), at(12, 0, 1.3))
	await _ticks(70)


func _home(me: Player) -> void:
	while me.kit.shown() & 1:
		await get_tree().process_frame


## Thrown and caught standing: once and watched to its end, then again the moment it is home, three times.
func _throw(me: Player) -> void:
	await _ticks(20)
	await _press(me, Command.FIRE, 2)
	await _ticks(20)
	await _home(me)
	await _ticks(50)
	await _press(me, Command.FIRE, 170)
	await _home(me)
	await _ticks(45)


## Ahead over open ground, then with the blade away, then into a wall.
func _dash(me: Player) -> void:
	await _ticks(10)
	await _press(me, Command.ALT, 3)
	await _ticks(60)
	me.kit.reset()
	await _press(me, Command.FIRE, 2)
	await _ticks(12)
	await _press(me, Command.ALT, 3)
	await _home(me)
	await _ticks(40)
	var here := _part
	_part = ""
	var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(base + Vector3(0, 1, 0), base + Vector3(-ReachOf, 1, 0), 1))
	_wall = Vector3(hit.position.x, 0, base.z)
	_put(me, K, _wall + Vector3(3.2, 0, 0), _wall + Vector3(-20, 1.5, 0))
	await _ticks(50)
	_part = here
	await _press(me, Command.ALT, 3)
	await _ticks(65)


func _rush(me: Player) -> void:
	walks[me.id] = fwd
	await _ticks(25)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(75)
	await _press(me, Command.FIRE, 2)
	await _ticks(60)
	walks.clear()
	await _ticks(30)


func _ult(me: Player) -> void:
	await _ticks(10)
	await _press(me, Command.ULTIMATE)
	await _ticks(80)
	walks[me.id] = fwd
	await _ticks(40)
	await _press(me, Command.FIRE, 2)
	await _ticks(60)
	walks.clear()
	await _ticks(20)


## A dash out of the throw, a throw out of the dash, a jump with the blade away, Rush in the catch.
func _chain(me: Player) -> void:
	walks[me.id] = fwd
	await _press(me, Command.FIRE, 2)
	await _ticks(8)
	await _press(me, Command.ALT, 3)
	await _ticks(8)
	await _press(me, Command.FIRE, 30)
	await _press(me, Command.JUMP)
	await _ticks(20)
	await _home(me)
	await _press(me, Command.ABILITY_1, 3)
	walks[me.id] = -fwd
	await _ticks(12)
	await _press(me, Command.FIRE, 3)
	await _ticks(50)
	walks.clear()
	await _home(me)
	await _ticks(40)


## Nothing at all: breath, and what the hands do when they have nothing to do.
func _still(_me: Player) -> void:
	await _ticks(560)
