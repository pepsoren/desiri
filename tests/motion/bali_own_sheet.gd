extends SceneTree
## Strips of what Bali sees of himself, without a window: tests/motion/bali_own_sheet.sh <folder> <move,move> [every=2] [from=own,zoom,atleft,atright,over] [cols=] [size=] [at=0.2-0.6] [fov=80]
const Dump := preload("res://tests/motion/dump.gd")

const Wrist := preload("res://tests/motion/bali_wrist.gd")


## name -> [seconds of nothing before, what is done, seconds shown]
static func plays() -> Dictionary:
	return {
		"rest": [1.0, func(_b: RefCounted) -> void: pass, 0.1],
		"small": [7.0, func(_b: RefCounted) -> void: pass, 1.8],
		"up": [0.0, func(_b: RefCounted) -> void: pass, 0.5],
		"run": [1.5, func(b: RefCounted) -> void: b.walk = Vector2(0, 1), 1.6],
		"stop": [1.5, func(b: RefCounted) -> void: b.walk = Vector2.ZERO, 0.9],
		"jump": [1.0, func(b: RefCounted) -> void: b.jump(), 1.3],
		"thrust": [0.8, func(b: RefCounted) -> void: b.thrust(2), 1.4],
		"thrustrun": [1.5, func(b: RefCounted) -> void: b.thrust(2), 1.4],
		"leap": [0.8, func(b: RefCounted) -> void: b.leap(false, 0.2, 20), 1.1],
		"leaphit": [0.8, func(b: RefCounted) -> void: b.leap(true, 0.0, 16), 1.0],
		"vault": [0.8, func(b: RefCounted) -> void: b.vault(), 2.3],
		"throw": [0.8, func(b: RefCounted) -> void: b.throws(60), 1.0],
		"fists": [0.8, func(b: RefCounted) -> void:
			b.seen.empty = true
			b.thrust(3, ["right", "left", "kick"]), 1.6],
		"bare": [0.8, func(b: RefCounted) -> void: b.seen.empty = true, 0.1],
		"barerun": [1.5, func(b: RefCounted) -> void: b.seen.empty = true, 0.9],
		"jumpkick": [0.8, func(b: RefCounted) -> void: b.jumpkick(), 1.3],
		"cord": [0.8, func(b: RefCounted) -> void: b.back("cord", 20), 1.3],
		"grip": [0.8, func(b: RefCounted) -> void: b.back("grip", 20), 1.1],
		"daze": [0.8, func(b: RefCounted) -> void: b.act = 128, 0.8], "held": [0.8, func(b: RefCounted) -> void: b.act = 7, 0.6],
		"hurt": [0.8, func(b: RefCounted) -> void: b.p.hurt.emit(40), 0.4],
	}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var Puppet: GDScript = load("res://tests/motion/bali_own_puppet.gd")
	var opts := {"every": "2", "from": "own", "at": "0-9", "fov": "80", "look": "0.10_-0.20_-0.48", "near": "0.75"}
	var args := OS.get_cmdline_user_args()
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
		var b: RefCounted = Puppet.new(world, hero)
		if move in ["stop", "thrustrun", "barerun"]:
			b.walk = Vector2(0, 1)
		b.seen.empty = move in ["fists", "bare", "barerun", "jumpkick", "cord", "grip"]
		for i in roundi(play[0] * 60.0):
			b.step()
		await physics_frame
		play[1].call(b)
		for i in roundi(play[2] * 60.0):
			b.step()
			if i % int(opts.every) == 0 and i / 60.0 >= window[0] and i / 60.0 <= window[1]:
				b.body.figure.skeleton.force_update_all_bone_transforms()
				if opts.has("say"):
					_say(b, i / 60.0)
				dump.picture(b.p, move, _cameras(b, opts), "%.2f %s %.2f" % [i / 60.0, b.body.move, b.body.at])
		b.p.free()
	dump.close()
	quit()


## Numbers of both hands: how the shaft lies in the palm, the wrist as bali_wrist.gd has it.
func _say(b: RefCounted, t: float) -> void:
	var a: RefCounted = b.body.arms
	var line := "SAY %.2f %s %.2f" % [t, b.body.move, b.body.at]
	for i in 2:
		var w: Vector3 = Wrist.of(a.rig, a.haft._stands[i], a._arms[i])
		line += "  | %s on %.1f lies %.2f bent %d side %d twist %d elbow %s" % ["RL"[i], a.hold[i], a.haft.lies[i], w.x, w.y, w.z, (a.base * (a.rig.at[a._arms[i][1]] as Vector3)).snapped(Vector3.ONE * 0.01)]
	print(line)


func _cameras(b: RefCounted, opts: Dictionary) -> Dictionary:
	var head: Transform3D = b.p.head.global_transform
	var at: PackedStringArray = String(opts.look).split("_")
	var spot := head * Vector3(at[0].to_float(), at[1].to_float(), at[2].to_float())
	var out := {}
	for name_: String in String(opts.from).split(","):
		if name_ == "own":
			out[name_] = [head, float(opts.fov)]
			continue
		var way: Vector3 = {"zoom": Vector3(-0.1, 0.35, 0.93), "atleft": Vector3(-1, 0.1, 0.05), "atright": Vector3(1, 0.1, 0.05), "over": Vector3(0.0, 1, 0.05), "under": Vector3(0, -1, 0.05), "ahead": Vector3(-0.3, 0.2, -0.95)}[name_]
		var eye := spot + head.basis * way.normalized() * float(opts.near)
		out[name_] = [Transform3D(Basis.looking_at(spot - eye), eye), 50.0]
	return out
