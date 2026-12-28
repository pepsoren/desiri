extends "res://tests/motion/korda_play.gd"
## Jubal played through his own eyes in the real game, every picture kept: his moves in order, then the chains in
## which one cuts another. As korda_play.gd:
##   tests/motion/window.sh 100 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/mender_play.tscn -- --out=<folder> [--parts=spit,quill,leap,fetch,run,chain,still,seen]


func _ready() -> void:
	K = Heroes.find("mender")
	_parts = ["spit", "quill", "leap", "fetch", "run", "chain"]
	super._ready()


func _begin(me: Player, _far_side: bool) -> void:
	Session.things.all.clear()
	walks.clear()
	_put(me, K, at(0), at(40, 0, 1.6))
	await _ticks(70)


func _spit(me: Player) -> void:
	await _ticks(15)
	await _press(me, Command.FIRE, 2)
	await _ticks(60)
	await _press(me, Command.FIRE, 130)
	await _ticks(50)


## Missed: half its wait, and the next one is off Pinto's back in time.
func _quill(me: Player) -> void:
	await _ticks(15)
	await _press(me, Command.ALT, 3)
	await _ticks(150)
	await _press(me, Command.ALT, 3)
	await _ticks(40)


func _leap(me: Player) -> void:
	await _ticks(20)
	await _press(me, Command.ABILITY_1, 3)
	await _ticks(110)


func _fetch(me: Player) -> void:
	me.kit.charge = 1000000
	aims[me.id] = at(12, 0, 0.9)
	await _ticks(20)
	await _press(me, Command.ULTIMATE, 3)
	await _ticks(230)


func _run(me: Player = null) -> void:
	walks[me.id] = fwd
	await _ticks(60)
	await _press(me, Command.JUMP)
	await _ticks(50)
	await _press(me, Command.FIRE, 2)
	await _ticks(45)
	walks.clear()
	await _ticks(35)


## A leap out of a spit, a spit as he lands, a quill out of that.
func _chain(me: Player) -> void:
	walks[me.id] = fwd
	await _press(me, Command.FIRE, 2)
	await _ticks(13)
	await _press(me, Command.ABILITY_1, 3)
	await _press(me, Command.FIRE, 95)
	await _press(me, Command.ALT, 3)
	await _ticks(30)
	walks.clear()
	await _ticks(40)


func _still(_me: Player) -> void:
	await _ticks(560)


## All four from the side, by another player with a camera of its own.
func _seen(me: Player) -> void:
	var he: Player = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)[0]
	_put(me, 0, at(6, 60), at(6, 80))
	_put(he, K, at(0), at(40, 0, 1.6))
	main.ui.hide()
	for layer: Node in main.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var eye := Camera3D.new()
	eye.fov = 50
	main.add_child(eye)
	eye.current = true
	var here := _part
	_part = ""
	await _ticks(60)
	_part = here
	var follow := func() -> void:
		var to: Vector3 = he.view.global_position
		eye.look_at_from_position(to + fwd * 3.4 + side * 3.6 + Vector3(0, 1.5, 0), to + fwd * 0.6 + Vector3(0, 1.1, 0))
	get_tree().process_frame.connect(follow)
	await _ticks(30)
	await _press(he, Command.FIRE, 80)
	await _ticks(50)
	await _press(he, Command.ALT, 3)
	await _ticks(70)
	await _press(he, Command.ABILITY_1, 3)
	await _ticks(110)
	he.kit.charge = 1000000
	aims[he.id] = he.global_position + fwd * 11 + Vector3(0, 0.3, 0)
	await _press(he, Command.ULTIMATE, 3)
	await _ticks(60)
	get_tree().process_frame.disconnect(follow)
	await _ticks(130)
	eye.queue_free()
