extends SceneTree
## Closes the fingers of Bali's own hands round the shaft for every slant it lies across the palm at, on the skin as it is
## drawn: each finger touches it, none goes through it, the thumbs lie along it to the blade. Writes heroes/bali_own_grips.gd.
## With "look" it only says how those fit.  One hand each: tests/motion/bali_own_grips.sh [look]

const SLANTS := [-0.40, -0.10, 0.20, 0.45, 0.66]
const LONG := 2.15

var arms: RefCounted
var rig: RefCounted
var skins := [] # per finger: [[point, [[bone, weight], ...]], ...]
var shaft := [] # distance of its faces from its middle, near the hands


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var world := Node3D.new()
	root.add_child(world)
	var b: RefCounted = load("res://tests/motion/bali_own_puppet.gd").new(world, hero)
	b.step()
	arms = b.body.arms
	rig = arms.rig
	var args := OS.get_cmdline_user_args()
	var i := args[0].to_int()
	var radius := _radius(b.body.spear)
	_points(b.body.figure, i)
	var clip: Array = arms.fingers_of(i, "grip_rear" if i == 0 else "grip_lead")
	var out := []
	var Was: GDScript = load("res://heroes/bali_own_grips.gd") if ResourceLoader.exists("res://heroes/bali_own_grips.gd") else null
	for s: float in SLANTS:
		var line := "%s lies %5.2f " % ["RL"[i], s]
		var made := []
		for f in 5:
			var base := clip.slice(f * 3, f * 3 + 3)
			var its: Array
			if args.size() > 2:
				its = [0.0, (Was.HELD[i][SLANTS.find(s)] as Array).slice(f * 3, f * 3 + 3).map(func(q: Array) -> Quaternion: return Quaternion(q[0], q[1], q[2], q[3]))]
			else:
				its = _close(i, f, base, s, radius) if f < 4 else _thumb(i, base, s, radius)
			made += its[1]
			var fit := _fit(i, f, its[1], s, radius)
			line += " | %s in %.1f gap %.1f %.1f%s" % ["index middle ring little thumb".split(" ")[f], fit[0] * 1000.0, fit[1] * 1000.0, fit[2] * 1000.0, "" if f < 4 else " along %.2f" % fit[3]]
		print(line)
		out.append(made.map(func(q: Quaternion) -> Array: return [snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)]))
	if args.size() == 2:
		var file := FileAccess.open(args[1], FileAccess.WRITE)
		file.store_string(JSON.stringify(out))
		file.close()
	print("RESULT hand %d, shaft %.1f mm" % [i, radius * 1000.0])
	quit()


## Half its thickness where his hands are.
func _radius(spear: Node3D) -> float:
	var most := 0.0
	for mi: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
		var to: Transform3D = spear.global_transform.affine_inverse() * mi.global_transform
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var q := to * v
			if q.y > 0.25 and q.y < 0.95:
				most = maxf(most, Vector2(q.x, q.z).length())
	return most * 0.95 # an octagon


func _points(figure: Node3D, i: int) -> void:
	var of := {}
	for f in 5:
		skins.append([])
		for part in 3:
			of[arms._joints[i][f * 3 + part]] = f
	var hand: int = arms._hands[i]
	for mi: MeshInstance3D in figure.skeleton.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin or mi.name == &"Leg":
			continue
		var bone_of := []
		for n in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(n)
			bone_of.append(bone if bone >= 0 else figure.skeleton.find_bone(mi.skin.get_bind_name(n)))
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / at.size()
			for v in at.size():
				var its := []
				var most := 0.3
				var finger := -1
				for k in per:
					var w := weights[v * per + k]
					if w < 0.02:
						continue
					var bone: int = bone_of[bones[v * per + k]]
					its.append([bone, w])
					if of.has(bone) and w > most:
						most = w
						finger = of[bone]
				if finger >= 0:
					skins[finger].append([at[v], its])
	for f in 5: # enough of them
		var all: Array = skins[f]
		if all.size() > 170:
			skins[f] = range(170).map(func(n: int) -> Array: return all[n * all.size() / 170])
	assert(hand > 0)


## Where the shaft is, in the axes of the model as it stands: [a point of it, its way].
func _line(i: int, lies: float) -> Array:
	var st: Basis = arms.haft._stands[i]
	var seat: Vector2 = arms.haft.seat[i]
	return [rig.home[arms._hands[i]] + st.x * seat.x + st.y * seat.y, -st.z * cos(lies) + st.x * sin(lies)]


## [how deep it goes in, how far its middle and its end are off it, how far it points along the shaft]
func _fit(i: int, f: int, turns: Array, lies: float, radius: float) -> Array:
	var line := _line(i, lies)
	var hand: int = arms._hands[i]
	var bones: Array = arms._joints[i].slice(f * 3, f * 3 + 3)
	var bent := {}
	var at := {}
	var over := Quaternion.IDENTITY
	var from: Vector3 = rig.home[hand]
	var up: int = hand
	for n in 3:
		var bone: int = bones[n]
		at[bone] = from + over * ((rig.home[bone] as Vector3) - (rig.home[up] as Vector3))
		over = over * (turns[n] as Quaternion)
		bent[bone] = over
		from = at[bone]
		up = bone
	var deep := 0.0
	var gaps := [0.05, 0.05]
	for q: Array in skins[f]:
		var p := Vector3.ZERO
		var sum := 0.0
		var end := 0.0
		for w: Array in q[1]:
			var b: int = w[0]
			p += ((at[b] + (bent[b] as Quaternion) * ((q[0] as Vector3) - (rig.home[b] as Vector3))) if bent.has(b) else (q[0] as Vector3)) * float(w[1])
			sum += w[1]
			if b == bones[2]:
				end += w[1]
		p /= sum
		var off: Vector3 = p - line[0]
		var d := (off - (line[1] as Vector3) * off.dot(line[1])).length() - radius
		deep = maxf(deep, -d)
		var which := 1 if end > 0.5 else 0
		gaps[which] = minf(gaps[which], maxf(d, 0.0))
	var last: Vector3 = (rig.home[bones[2]] - rig.home[bones[1]]).normalized()
	return [deep, gaps[0], gaps[1], (over * last).dot(line[1])]


func _worth(fit: Array) -> float:
	return pow(fit[0] / 0.0012, 2.0) + pow(fit[1] / 0.004, 2.0) * 0.6 + pow(fit[2] / 0.003, 2.0)


func _close(i: int, f: int, base: Array, lies: float, radius: float) -> Array:
	var axis: Vector3 = _axis(base[1])
	var best := [INF, base]
	for pass_ in 2:
		var around: Array = best[2] if pass_ else [0.0, 0.0, 0.0]
		var wide := 1.0 if pass_ == 0 else 0.22
		for a in range(-4, 5):
			for m in range(-4, 5):
				for e in range(-1, 2):
					var by := [around[0] + a * 11.0 * wide, around[1] + m * 11.0 * wide, around[2] + e * 14.0 * wide]
					var turns := [Quaternion(axis, deg_to_rad(by[0])) * base[0], Quaternion(axis, deg_to_rad(by[1])) * base[1], Quaternion(axis, deg_to_rad(by[2])) * base[2]]
					if 2.0 * acos(clampf((turns[2] as Quaternion).w, -1, 1)) > 1.3 or (turns[2] as Quaternion).get_axis().dot(axis) < 0.0:
						continue
					var worth: float = _worth(_fit(i, f, turns, lies, radius)) + (by[0] * by[0] + by[1] * by[1] + by[2] * by[2]) / 1600.0
					if worth < best[0]:
						best = [worth, turns, by]
	return best


func _axis(q: Quaternion) -> Vector3:
	return q.get_axis() if q.w > 0.0 else -q.get_axis()


func _thumb(i: int, base: Array, lies: float, radius: float) -> Array:
	var st: Basis = arms.haft._stands[i]
	var best := [INF, base]
	for pass_ in 2:
		var around: Array = best[2] if pass_ else [0.0, 0.0, 0.0]
		var wide := 1.0 if pass_ == 0 else 0.25
		for a in range(-4, 5):
			for m in range(-4, 5):
				for e in range(-2, 3):
					var by := [around[0] + a * 11.0 * wide, around[1] + m * 11.0 * wide, around[2] + e * 14.0 * wide]
					var bends := _axis(base[2])
					var turns := [Quaternion(st.y, deg_to_rad(by[0])) * Quaternion(st.x, deg_to_rad(by[1])) * base[0], Quaternion(bends, deg_to_rad(by[2] * 0.6)) * base[1], Quaternion(bends, deg_to_rad(by[2])) * base[2]]
					var fit := _fit(i, 4, turns, lies, radius)
					var worth: float = _worth(fit) + (by[0] * by[0] + by[1] * by[1] + by[2] * by[2]) / 2200.0 + pow(maxf(0.0, 0.80 - fit[3]) / 0.25, 2.0) * 1.5
					if worth < best[0]:
						best = [worth, turns, by]
	return best
