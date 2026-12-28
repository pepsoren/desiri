extends SceneTree
## One hand of a hero with joints in its fingers, held in the air with the fingers given, from four sides: for finding
## a table of fingers (see motion/arms.gd). Without a window; use tests/motion/hand_look.sh.

const Dump := preload("res://tests/motion/dump.gd")
const Film := preload("res://tests/motion/film.gd")
const KNUCKLES := Vector3(0, 0, -1)


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args() # dump, hero, left|right, table;table;...
	var hero: RefCounted = load("res://heroes/%s.gd" % args[1]).make()
	hero.ready(0)
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var f: Node3D = load("res://desiri_look/figure.gd").make(args[1], true)
	p.head.add_child(f)
	var arms: RefCounted = load("res://motion/arms.gd").new(f, args[1])
	f.hands = arms
	arms.base = Transform3D(Basis.IDENTITY, Vector3(0, -hero.eye, 0.04))
	var dump := Dump.new(args[0])
	var i := int(args[2] == "left")
	var side := 1.0 - 2.0 * i
	var spot := Vector3(0.18 * side, -0.1, -0.5)
	for t in args[3].split(";"):
		var table := t.split_floats(",")
		arms.settle()
		for k in 2:
			arms.goal[k] = spot * Vector3(1.0 if k == i else -1.0, 1.0, 1.0) + Vector3(0, 0 if k == i else -0.6, 0)
			arms.facing[k] = arms.rig.turned(k, KNUCKLES, Vector3.DOWN)
			for n in 12:
				arms.fingers[k][n] = table[n]
		arms.quick = [1.0, 1.0]
		for n in 20:
			arms.fresh()
			arms.step(p, 1.0 / 60.0)
		await process_frame
		var eyes := {}
		var look := p.head.global_transform * (spot + Vector3(0, 0, -0.06))
		for from: Vector3 in [Vector3(-0.5 * side, 0.12, 0.05), Vector3(0.5 * side, 0.12, 0.05), Vector3(0, 0.5, 0.12), Vector3(-0.2 * side, 0.22, 0.42), Vector3(-0.25 * side, 0.05, -0.45)]:
			var at := Transform3D(Basis.IDENTITY, look + from).looking_at(look)
			eyes[str(eyes.size())] = [at, 30.0]
		dump.picture(p, "hand", eyes, t)
	dump.close()
	quit()
