extends "res://tests/motion/korda_play.gd"
## Bali in the real game, every picture kept. As korda_play.gd, with this checkout's tools/window.sh:
##   tools/window.sh 100 <log> --fixed-fps 60 --audio-driver Dummy res://tests/motion/bali_play.tscn -- --out=<folder> --parts=eyes,vault
## Through his own eyes, and from behind his shoulder in the vault: eyes, vault, slope, wall, roof.
## By another player with a camera of its own: side_, front_, three_, far_, hands_ and then moves, thrust, leap, over (the
## vault), ult, home (the spear on its cord), grip (out of a wall), run. far_ is an enemy at 10 metres. So: --parts=side_over,front_ult

var _made: Array[Node] = []


func _ready() -> void:
	K = Heroes.find("bali")
	_parts = ["eyes", "vault"]
	super._ready()
	screen.size = Vector2i(960, 540)


func _begin(me: Player, _far_side: bool) -> void:
	Session.things.all.clear()
	walks.clear()
	for n in _made:
		n.queue_free()
	_made.clear()
	_put(me, K, at(0), at(40, 0, 1.6))
	await _ticks(70)


## A block to stand on, to run up or to be stopped by.
func _block(mid: Vector3, size: Vector3, up := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.47, 0.38)
	mesh.material = paint
	look.mesh = mesh
	body.add_child(look)
	screen.add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(fwd) * Basis(Vector3.RIGHT, up), mid)
	_made.append(body)


func _eyes(me: Player) -> void:
	await _press(me, Command.FIRE, 80)
	await _ticks(30)
	await _press(me, Command.ALT, 3)
	await _ticks(80)


func _over(p: Player, ticks := 130) -> void:
	await _ticks(12)
	p.kit.charge = 1000000
	await _press(p, Command.ULTIMATE, 3)
	await _ticks(ticks)


func _vault(me: Player) -> void:
	aims[me.id] = at(9, 0, 0.0)
	await _over(me)


func _slope(me: Player) -> void:
	_block(at(9, 0, -0.2), Vector3(8, 0.4, 14), deg_to_rad(18))
	_part = ""
	_put(me, K, at(4, 0, 0.9), at(12, 0, 2.6))
	await _ticks(60)
	_part = "slope"
	await _over(me)


func _wall(me: Player) -> void:
	_block(at(1.1, 0, 3), Vector3(8, 6, 0.4))
	_block(at(-4, 0, 3), Vector3(8, 6, 0.4))
	_part = ""
	aims[me.id] = at(1.0, 2.5, 0.4)
	await _ticks(20)
	_part = "wall"
	await _over(me)


func _roof(me: Player) -> void:
	_block(at(0, 0, 2.0), Vector3(6, 4, 6))
	_part = ""
	_put(me, K, at(0.5, 0, 4.1), at(12, 0, 0.0))
	await _ticks(60)
	_part = "roof"
	aims[me.id] = at(11, 0, 0.0)
	await _over(me)


func _play(film: String, me: Player) -> void:
	if not "_" in film:
		await super._play(film, me)
		return
	var he: Player = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0 and p.crew != me.crew)[0]
	var from := film.get_slice("_", 0)
	var what := film.get_slice("_", 1)
	_part = ""
	_put(me, 0, at(6, 60), at(6, 80))
	_put(he, K, at(0), at(9, 0, 0.0) if what == "over" else at(40, 0, 1.6))
	main.ui.hide()
	for layer: Node in main.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var eye := Camera3D.new()
	eye.fov = 34 if from != "far" else 24
	main.add_child(eye)
	eye.current = true
	await _ticks(70)
	var place := {"side": side * 6.2 + fwd * 0.4, "left": -side * 6.2 + fwd * 0.4, "front": fwd * 6.6 + side * 0.8, "three": fwd * 4.4 + side * 4.4, "far": fwd * 10.0 + side * 1.0, "hands": fwd * 1.9 + side * 2.0} as Dictionary
	var follow := func() -> void:
		var to: Vector3 = he.view.global_position
		var up := 1.15
		eye.look_at_from_position(to + (place[from] as Vector3) + Vector3(0, up + 0.25, 0), to + fwd * 0.35 + Vector3(0, up, 0))
	get_tree().process_frame.connect(follow)
	await _ticks(3)
	_part = film
	match what:
		"over": await _over(he, 135)
		"thrust":
			await _press(he, Command.FIRE, 112)
			await _ticks(30)
		"leap":
			await _press(he, Command.ALT, 3)
			await _ticks(75)
		"ult":
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(32)
			await _press(he, Command.FIRE, 75)
			await _ticks(6)
			await _press(he, Command.ALT, 3)
			await _ticks(70)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(70)
		"home": # nobody fetches it: it comes home on the cord
			await _press(he, Command.ABILITY_1, 3)
			_part = ""
			await _ticks(370)
			_part = film
			await _ticks(110)
		"grip": # out of a wall right before him, with both hands
			_block(at(2.6, 0, 2), Vector3(5, 4, 0.4))
			await _ticks(10)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(70)
			await _press(he, Command.ABILITY_1, 3)
			await _ticks(70)
		"run":
			walks[he.id] = fwd
			await _ticks(70)
			await _press(he, Command.FIRE, 60)
			walks[he.id] = side
			await _press(he, Command.FIRE, 40)
			await _press(he, Command.JUMP)
			await _ticks(50)
			walks.clear()
			await _ticks(40)
	_part = ""
	get_tree().process_frame.disconnect(follow)
	eye.queue_free()
	me.camera.current = true
	main.ui.show()
