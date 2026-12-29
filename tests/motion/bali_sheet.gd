extends SceneTree
## Strips of Bali's moves without a window: tests/motion/bali_sheet.sh <folder> <move,move> [every=3] [from=side,front] [cols=] [size=] [at=0.2-0.6]
const Dump := preload("res://tests/motion/dump.gd")

## name -> [seconds of nothing before, what is done, seconds shown]
static func plays() -> Dictionary:
	return {
		"guard": [0.8, func(_b: RefCounted) -> void: pass, 0.5],
		"ease": [9.0, func(_b: RefCounted) -> void: pass, 5.0],
		"menu": [0.5, func(_b: RefCounted) -> void: pass, 0.3],
		"run": [2.6, func(_b: RefCounted) -> void: pass, 0.9],
		"walk": [2.6, func(_b: RefCounted) -> void: pass, 1.4],
		"back": [2.6, func(_b: RefCounted) -> void: pass, 0.9], "left": [2.6, func(_b: RefCounted) -> void: pass, 0.9], "right": [2.6, func(_b: RefCounted) -> void: pass, 0.9],
		"stop": [2.0, func(b: RefCounted) -> void: b.walk = Vector2.ZERO, 0.9],
		"start": [1.0, func(b: RefCounted) -> void: b.walk = Vector2(0, 1), 2.4],
		"up": [1.0, func(b: RefCounted) -> void: b.pitch = 0.9, 0.7], "down": [1.0, func(b: RefCounted) -> void: b.pitch = -0.9, 0.7],
		"thrust": [0.8, func(b: RefCounted) -> void: b.thrust(2), 1.7],
		"runthrust": [2.6, func(b: RefCounted) -> void: b.thrust(3), 2.2],
		"leap": [0.8, func(b: RefCounted) -> void: b.leap(), 1.4],
		"leaphit": [0.8, func(b: RefCounted) -> void: b.leap(true, 0.0, 20), 1.2],
		"leapup": [0.8, func(b: RefCounted) -> void: b.leap(false, 0.6, 20), 1.4],
		"vault": [0.8, func(b: RefCounted) -> void: b.vault(), 2.6],
		"vaulthit": [0.8, func(b: RefCounted) -> void: b.vault(5.0, true), 2.0],
		"vaultwall": [0.8, func(b: RefCounted) -> void: b.vault(3.0, false, 0.45), 2.4],
		"vaultsteep": [0.8, func(b: RefCounted) -> void: b.vault(0.8, false, 1.1, 36, 4, 0.0, 0.0), 2.3],
		"vaultfar": [0.8, func(b: RefCounted) -> void: b.vault(10.0, false, 1.1, 30, 0, 0.8), 2.4],
		"cord": [0.8, func(b: RefCounted) -> void: b.ult([], "cord", 60), 3.0],
		"throw": [0.8, func(b: RefCounted) -> void: b.ult([], "cord", 60), 1.5],
		"fists": [0.8, func(b: RefCounted) -> void:
			b.seen.empty = true
			b.thrust(3, ["right", "left", "kick"]), 1.7],
		"barerun": [2.6, func(_b: RefCounted) -> void: pass, 0.9],
		"gripwall": [0.8, func(b: RefCounted) -> void: b.ult([], "grip", 40, 1.62), 2.4], "gripfloor": [0.8, func(b: RefCounted) -> void: b.ult([], "grip", 40, 0.1), 2.4],
		"grip": [0.8, func(b: RefCounted) -> void: b.ult([], "grip", 40), 2.4],
		"jumpkick": [0.8, func(b: RefCounted) -> void: b.jumpkick(), 1.5],
		"jump": [2.0, func(b: RefCounted) -> void: b.jump(), 1.1],
		"die": [0.8, func(b: RefCounted) -> void: b.die(), 1.8],
		"won": [0.8, func(b: RefCounted) -> void: b.body.won = 0, 2.6], "lost": [0.8, func(b: RefCounted) -> void: b.body.won = 1, 1.6],
	}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var Puppet: GDScript = load("res://tests/motion/bali_puppet.gd") # not before the singletons are there
	var args := OS.get_cmdline_user_args()
	var opts := {"every": "3", "from": "side,front", "at": "0-9", "fov": "24", "cut": "9"}
	for a in args:
		if "=" in a:
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var world := Node3D.new()
	root.add_child(world)
	Puppet.floor_under(world)
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var dump := Dump.new(opts.dump)
	var window: PackedFloat64Array = String(opts.at).split_floats("-")
	for move in args[1].split(","):
		var play: Array = plays()[move]
		seed(4)
		var b: RefCounted = Puppet.new(world, hero, move != "menu")
		if move in ["run", "stop", "runthrust", "jump", "barerun"]:
			b.walk = Vector2(0, 1)
		elif move == "walk":
			b.walk = Vector2(0, 0.33)
		elif move in ["back", "left", "right"]:
			b.walk = {"back": Vector2(0, -1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[move]
		b.seen.empty = move in ["fists", "barerun", "jumpkick"]
		for i in roundi(play[0] * 60.0):
			b.step()
		await physics_frame
		play[1].call(b)
		for i in roundi(play[2] * 60.0):
			if i == roundi(float(opts.cut) * 60.0): # stunned there
				b.cut()
			b.step()
			if i % int(opts.every) == 0 and i / 60.0 >= window[0] and i / 60.0 <= window[1]:
				b.body.figure.skeleton.force_update_all_bone_transforms()
				dump.picture(b.p, move, _cameras(b, opts), "%.2f %s %.2f" % [i / 60.0, b.body.move, b.body.at])
		b.body.won = -1
		b.p.free()
	dump.close()
	quit()


func _cameras(b: RefCounted, opts: Dictionary) -> Dictionary:
	var at: Vector3 = b.p.position
	var turn := Basis(Vector3.UP, b.p.view.rotation.y)
	var to := at + turn * Vector3(0, 1.0, -0.25)
	var out := {}
	for name_: String in opts.from.split(","):
		var from := {"side": Vector3(7.4, 1.4, -0.6), "left": Vector3(-7.4, 1.4, -0.6), "front": Vector3(1.2, 1.4, -6.6), "back": Vector3(-1.6, 1.9, 5.0), "three": Vector3(3.9, 1.7, -4.4),
				"handr": Vector3(2.0, 1.25, 0.3), "handu": Vector3(-0.4, 0.55, -1.9), "hands": Vector3(1.9, 1.35, -1.3), "handsl": Vector3(-1.8, 1.5, -1.5), "top": Vector3(0.3, 5.5, -0.4), "far": Vector3(3, 1.7, -9.5)}
		var eye: Vector3 = at + turn * (from[name_] as Vector3)
		var look := to
		var wide := float(opts.fov)
		if name_.begins_with("hand"):
			look = at + turn * Vector3(0.05, 1.05, -0.25)
		out[name_] = [Transform3D(Basis.looking_at(look - eye), eye), wide]
	return out
