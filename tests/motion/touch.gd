extends SceneTree
## Whether what a hero carries goes through their body. Headless: tests/motion/touch.sh <hero> [move,move]
## This half plays the moves and writes down where every bone and the thing are; touch.py lays the model on it.
const Film := preload("res://tests/motion/film.gd")
const DT := 1.0 / 60.0
const W := 1
const A := 2
const R := 3


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var hero: RefCounted = load("res://heroes/%s.gd" % args[0]).make()
	hero.ready(0)
	var out := {"moves": {}, "bones": [], "parts": []}
	var blow := [[0.383, 0, W], [0.617, 0, R]]
	var plays := {
		"idle": [[4.0, -1, 0]], "run": [[1.6, -1, 0]], "blow": blow + [[1.2, -1, 0]], "blows": blow + blow + blow,
		"magnet": [[0.2, 1, W], [0.6, 1, A], [0.15, 1, R], [1.2, -1, 0]],
		"charge": [[0.3, 2, W], [0.73, 2, A], [0.2, 2, R], [1.2, -1, 0]], "up": [[1.0, -1, 0]], "down": [[1.0, -1, 0]],
		"won": [[4.0, -1, 0]], "lost": [[3.0, -1, 0]]}
	var wanted: PackedStringArray = args[2].split(",") if args.size() > 2 else PackedStringArray(plays.keys())
	for move in wanted:
		var p := Film.Stub.new()
		p.hero = hero
		p.view = Node3D.new()
		p.add_child(p.view)
		p.view.add_child(p.head)
		p.head.position.y = hero.eye
		root.add_child(p)
		var body: Node3D = load("res://heroes/%s_body.gd" % args[0]).new()
		body.player = p
		p.view.add_child(body)
		body.set_rim(Color.WHITE)
		var sk: Skeleton3D = body.figure.skeleton
		if out.bones.is_empty():
			for b in sk.get_bone_count():
				out.bones.append(sk.get_bone_name(b))
			for mi: MeshInstance3D in body.figure.find_children("*", "MeshInstance3D", true, false):
				if mi.skin and mi.visible and not body.hammer.is_ancestor_of(mi):
					_part(out, mi, sk)
		p.head.rotation.x = {"up": 0.9, "down": -0.9}.get(move, 0.0)
		var frames := []
		for part: Array in [[2.0, -1, 0]] + plays[move]:
			var last: bool = part != ([2.0, -1, 0] as Array)
			if last and move in ["won", "lost"]:
				body.won = p.crew if move == "won" else p.crew + 1
			for f in roundi(part[0] / DT):
				if move == "run":
					p.velocity = Vector3(0, 0, -7)
				elif move == "charge" and part[2] == A:
					p.velocity = Vector3(0, 0, -15)
				else:
					p.velocity = Vector3.ZERO
				p.position += p.velocity * DT
				body.show_act(part[1], part[2], f * DT, DT)
				if last and f % 3 == 0:
					sk.force_update_all_bone_transforms()
					var to: Transform3D = body.figure.global_transform.affine_inverse()
					var bones := []
					for b in sk.get_bone_count():
						bones.append(_flat(to * sk.global_transform * sk.get_bone_global_pose(b)))
					frames.append({"bones": bones, "thing": _flat(to * body.hammer.global_transform), "neck": _vec(body.figure.mover.rig.at[3])})
			await process_frame
		out.moves[move] = frames
		body.won = -1 # it is everybody's
		p.free()
	FileAccess.open(args[1], FileAccess.WRITE).store_string(JSON.stringify(out))
	print("wrote ", out.parts.size(), " parts, ", out.moves.keys())
	quit()


static func _vec(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _flat(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]


func _part(out: Dictionary, mi: MeshInstance3D, sk: Skeleton3D) -> void:
	var binds := []
	for n in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(n)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(n))
		binds.append([b, _flat(mi.skin.get_bind_pose(n))])
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var spots := []
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
			spots.append(_vec(v))
		var index := a[Mesh.ARRAY_INDEX] as PackedInt32Array
		out.parts.append({"name": "%s/%d" % [mi.name, s], "binds": binds, "at": spots, "index": Array(index), "bones": Array(a[Mesh.ARRAY_BONES]), "weights": Array(a[Mesh.ARRAY_WEIGHTS])})
