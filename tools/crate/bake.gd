extends Node
## Works out the tarp over every prize (ui/crate/sheet.gd), once per new skin:
##   nice -n 19 godot --headless --path . res://tools/crate/bake.tscn -- [--only=ines_winter_outfit,…] [--all]
## Without either only those that have none yet. A few minutes each.

const Skins := preload("res://main/skins.gd")
const Thing := preload("res://ui/crate/thing.gd")
const Sheet := preload("res://ui/crate/sheet.gd")
const Cloth := preload("res://tools/crate/cloth.gd")
const B := 0.17
const STEP := 1.0 / 60.0


func _ready() -> void:
	var only: PackedStringArray = []
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		all = all or a == "--all"
	DirAccess.make_dir_recursive_absolute("res://ui/crate/tarps")
	for prize: Array in Skins.prizes():
		var path := Thing.sheet_path(prize[0], prize[1], prize[2])
		if (path.get_file().get_basename() in only) if only else (all or not ResourceLoader.exists(path)):
			await _bake(prize, path)
	get_tree().quit()


func _bake(prize: Array, path: String) -> void:
	seed(12)
	if ResourceLoader.exists(path): # it must not find the old one
		DirAccess.remove_absolute(path)
	var t := Time.get_ticks_msec()
	var thing := Thing.new(prize)
	while not thing.loaded():
		await get_tree().process_frame
	thing.prepare()
	add_child(thing)
	thing.stand()
	var balls := _balls(thing, 0.11 if thing.form == Thing.Form.TALL else 0.08)
	var tall := 0.0
	var wide := 0.0
	var mid := Vector3.ZERO
	for b in balls:
		tall = maxf(tall, b.y + b.w)
		wide = maxf(wide, absf(b.x) + b.w)
	var many := 0
	for b in balls:
		if b.y + B > B + tall - 0.24:
			mid += Vector3(b.x, 0, b.z)
			many += 1
	mid /= maxi(many, 1)
	for i in balls.size():
		balls[i].y += B
	var sheet := Sheet.new()
	sheet.tall = tall
	sheet.crate = Thing.crate_for(thing.form, tall, wide)
	var size := sheet.crate
	sheet.points = 46 if thing.form != Thing.Form.SMALL else 36
	sheet.side = {Thing.Form.TALL: 3.0 * maxf(1.0, tall / 1.95), Thing.Form.SMALL: 2.25, Thing.Form.LONG: 2.9}[thing.form]
	var c := Cloth.new(sheet.side, sheet.points)
	c.collide(balls)
	c.box = Vector3(size.x / 2.0 - 0.06, 0, size.z / 2.0 - 0.06)
	c.plinth = Vector3(size.x / 2.0, B, size.z / 2.0)
	c.lay(B + tall + 0.03)
	# held by its middle on top while it settles, then let go
	c.slip = 0.8
	var n := sheet.points
	for j in range(-1, 2):
		for i in range(-1, 2):
			c.pins[((n >> 1) + j) * n + (n >> 1) + i] = Vector3(mid.x + i * c.gap, B + tall + 0.012, mid.z + j * c.gap)
	for i in 100:
		c.step(STEP)
	c.pins = {}
	c.slip = 0.92
	for i in 25:
		c.step(STEP)
	var frames: Array[PackedVector3Array] = [c.at.duplicate()]
	# the crate comes apart: wind, until its front is down
	c.box = Vector3.ZERO
	c.wind = Vector3(0.6, 1.2, 1.3)
	var at := 0.05
	var speed := 5.2
	var down := -1.0
	var time := 0.0
	while down < 0.0 or time < down + 1.5:
		c.step(STEP)
		time += STEP
		if down < 0.0:
			speed += 1.5 * 9.8 / size.y * sin(at) * STEP
			at += speed * STEP
			if at > PI / 2.0 + asin(B / size.y) * 0.9:
				down = time
				c.wind = Vector3(0, 0.6, -1.6)
		elif time > down + 0.25:
			c.wind = Vector3.ZERO
		if roundi(time / STEP) % 2 == 0:
			frames.append(c.at.duplicate())
	sheet.blown = frames.size()
	# whoever pulls has it by the middle of its back edge and the top
	var from := {}
	for x in range(floori(n * 0.38), ceili(n * 0.62)):
		for y in range(floori(n * 0.38), ceili(n * 0.46)):
			from[y * n + x] = c.at[y * n + x]
	var middle: Vector3 = from.values()[from.size() >> 1]
	var o := 1.0 if thing.form == Thing.Form.TALL else 0.72
	c.weight = 7.0
	c.slip = 0.02
	time = 0.0
	frames.append(c.at.duplicate())
	while time < 2.6:
		time += STEP
		c.pins = {}
		if time < 0.46:
			var x := time / 0.46
			var u := x * x * (1.6 - 0.6 * x)
			var g := 1.0 - 0.6 * minf(1.0, u * 2.5)
			for i: int in from:
				var p: Vector3 = from[i]
				c.pins[i] = Vector3(middle.x + (p.x - middle.x) * g + (-2.6 * u * u - 0.2 * u) * o,
						p.y + (1.25 * sin(minf(u * 1.25, 1.0) * PI * 0.5) - 0.9 * u * u * u) * o, p.z - 1.5 * u * o)
		c.step(STEP)
		if roundi(time / STEP) % 2 == 0:
			frames.append(c.at.duplicate())
	sheet.pulled = frames.size() - sheet.blown
	sheet.pack(frames)
	var error := ResourceSaver.save(sheet, path)
	print("%s: %s, %d balls, %.2f tall, crate %s, %d + %d pictures, %d KB, %.0f s" % [path.get_file(), error_string(error), balls.size(), tall, size,
			sheet.blown, sheet.pulled, sheet.data.size() / 1024, (Time.get_ticks_msec() - t) / 1000.0])
	thing.queue_free()
	await get_tree().process_frame


## What the cloth lies on: a sphere for every bit of the model, and some to fill it.
func _balls(thing: Node3D, cell: float) -> Array[Vector4]:
	var cells := {}
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or not mi.mesh is ArrayMesh:
			continue
		var skeleton := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
		var bones: Array[Transform3D] = []
		if skeleton:
			for i in mi.skin.get_bind_count():
				var b := mi.skin.get_bind_bone(i)
				if b < 0:
					b = skeleton.find_bone(mi.skin.get_bind_name(i))
				bones.append(skeleton.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		var place := thing.global_transform.affine_inverse() * (skeleton.global_transform if skeleton else mi.global_transform)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in range(0, at.size(), 2):
				var p := at[i]
				if skeleton:
					var of: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
					var much: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
					var per := of.size() / at.size()
					var q := Vector3.ZERO
					for k in per:
						if much[i * per + k] > 0.0:
							q += bones[of[i * per + k]] * p * much[i * per + k]
					p = q
				p = place * p
				var key := Vector3i((p / cell).floor())
				var sum: Vector4 = cells.get(key, Vector4.ZERO)
				cells[key] = sum + Vector4(p.x, p.y, p.z, 1.0)
	var out: Array[Vector4] = []
	var tall := 0.0
	for sum: Vector4 in cells.values():
		var x := sum.x / sum.w
		out.append(Vector4(x, sum.y / sum.w, sum.z / sum.w, cell * 0.78 + (0.02 if absf(x) < 0.55 else 0.08))) # thin things far out would come through
		tall = maxf(tall, out[-1].y + out[-1].w)
	var more: Array[Vector4] = []
	var y := 0.0
	while y < tall:
		var box := AABB()
		var many := 0
		for b in out:
			if absf(b.y - y) < 0.09:
				box = AABB(Vector3(b.x, y, b.z), Vector3.ZERO) if many == 0 else box.expand(Vector3(b.x, y, b.z))
				many += 1
		var r := minf(box.size.x, box.size.z) / 2.0 + 0.05
		if many >= 3 and r > 0.06:
			var c := box.get_center()
			more.append(Vector4(c.x, minf(y, tall - r), c.z, r))
		y += 0.07
	out.append_array(more)
	return out
