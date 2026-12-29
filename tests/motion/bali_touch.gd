extends "res://tests/motion/touch.gd"
## Bali and his spear: as touch.gd, with the moves of bali_sheet.gd. tests/motion/touch.sh bali [move,move ...]
const Sheet := preload("res://tests/motion/bali_sheet.gd")


func _go() -> void:
	await process_frame
	var Puppet: GDScript = load("res://tests/motion/bali_puppet.gd") # not before the singletons are there
	var args := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	Puppet.floor_under(world)
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	# the shaft and the blade, along the spear from its butt
	var out := {"moves": {}, "bones": [], "parts": [], "haft": [0.0, 2.15, 0.020], "head": null}
	var plays := Sheet.plays()
	for move in args[2].split(","):
		var b: RefCounted = Puppet.new(world, hero, move != "menu")
		if move in ["run", "stop", "runthrust", "jump"]:
			b.walk = Vector2(0, 1)
		elif move == "walk":
			b.walk = Vector2(0, 0.33)
		elif move in ["back", "left", "right"]:
			b.walk = {"back": Vector2(0, -1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[move]
		var body: Node3D = b.body
		var sk: Skeleton3D = body.figure.skeleton
		if out.bones.is_empty():
			for n in sk.get_bone_count():
				out.bones.append(sk.get_bone_name(n))
			for mi: MeshInstance3D in body.figure.find_children("*", "MeshInstance3D", true, false):
				if mi.skin and mi.visible:
					_part(out, mi, sk)
		for i in roundi(plays[move][0] * 60.0):
			b.step()
		await physics_frame
		plays[move][1].call(b)
		var frames := []
		for f in roundi(plays[move][2] * 60.0):
			b.step()
			if f % 3 or not body.spear.visible:
				continue
			sk.force_update_all_bone_transforms()
			var to: Transform3D = body.figure.global_transform.affine_inverse()
			var bones := []
			for n in sk.get_bone_count():
				bones.append(_flat(to * sk.global_transform * sk.get_bone_global_pose(n)))
			frames.append({"bones": bones, "thing": _flat((to * body.spear.global_transform).orthonormalized()), "t": f / 60.0, "by": "%s %.2f" % [body.move, body.at]})
		out.moves[move] = frames
		body.won = -1
		b.p.free()
	FileAccess.open(args[1], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
