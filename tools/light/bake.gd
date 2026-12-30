extends Node
## How light goes round a map: from the sky, off what the sun hits, and from the lamps, worked out beforehand for a grid of points.
## Writes map/light/<map>.res, which desiri_look/look.gd hands to the shaders. Again whenever a map, its sun or its lamps change:
##   ../../../tools/gate.sh godot --headless --path . res://tools/light/bake.tscn -- --map=city|hill
## What stops light is what throws shadows; its colour comes from the models people see.
const Terrain := preload("res://map/terrain_map.gd")
const Scenery := preload("res://desiri_look/scenery.gd")
const Look := preload("res://desiri_look/look.gd")

const STEP := 0.75 # metres between points
const RAYS := 36 # --rays=24 for a try
const FEW := 20 # where nothing is near
const THREADS := 6
const FAR := 90.0
const HEIGHTS := {"city": Vector2(-0.8, 15.0), "hill": Vector2(-13.0, 17.0), "ring": Vector2(-3.0, 18.0), "valla": Vector2(-3.0, 17.0)}
const SKY_TOP := Vector3(0.175, 0.300, 0.540)
const SKY_LOW := Vector3(0.200, 0.390, 0.560)
const SKY_SUN := Vector3(0.70, 0.52, 0.30) # added round the sun, through the lit cloud
const ALBEDO := 0.95

var tris: TriangleMesh
var origin := Vector3.ZERO
var n := Vector3i.ZERO
var count := 0
var colour := PackedVector3Array() # what stands in this cell, seen from anywhere
var near := PackedByteArray()
var solid := PackedByteArray()
var sunny := PackedFloat32Array()
var lamp := PackedVector3Array()
var light := PackedVector3Array() # the light through each point, all ways together
var way := PackedVector3Array() # where most of it comes from
var dirs := PackedVector3Array()
var few := PackedVector3Array()
var to_sun := Vector3.UP
var sun_light := Vector3.ONE
var lamps: Array = []
var parts: Array = []
var lock := Mutex.new()


func _ready() -> void:
	var which := "city"
	var rays := RAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			which = a.trim_prefix("--map=")
		elif a.begins_with("--rays="):
			rays = int(a.trim_prefix("--rays="))
	MapData.use(which)
	var map: Node3D = load("res://map/map.tscn").instantiate() if which == "city" else Terrain.new()
	if which != "city":
		map.terrain = MapData.ground(which)
	add_child(map)
	if not map.find_child("Blimps", true, false): # a headless run does not dress it by itself
		if which == "city":
			Scenery.dress(map)
		else:
			load("res://map/%s/look.gd" % which).dress(map)
	await get_tree().process_frame
	var t := Time.get_ticks_msec()
	_sun_and_lamps(map)
	var box: Rect2 = map.terrain.box if which != "city" else Rect2(-84, -28, 168, 56)
	var high: Vector2 = HEIGHTS[which]
	origin = Vector3(box.position.x, high.x, box.position.y)
	n = Vector3i((Vector3(box.size.x, high.y - high.x, box.size.y) / STEP).ceil()) + Vector3i.ONE
	count = n.x * n.y * n.z
	_gather(map)
	print("%s: %s points, %d triangles, %d lamps, %d ms" % [which, n, tris.get_faces().size() / 3, lamps.size(), Time.get_ticks_msec() - t])
	dirs = _sphere(rays)
	few = _sphere(FEW)
	light.resize(count)
	way.resize(count)
	for job: Array in [["direct", _direct], ["first bounce", _trace], ["second bounce", _trace]]:
		t = Time.get_ticks_msec()
		_run(job[1])
		if job[1] == _trace:
			for k in count: # under the ground no light gets in at all: as good as solid
				if near[k] and light[k].y < 0.012:
					solid[k] = 1
		_fill()
		print("%s: %d ms" % [job[0], Time.get_ticks_msec() - t])
	_soften()
	_save(which)
	get_tree().quit()


func _sun_and_lamps(map: Node3D) -> void:
	for s: DirectionalLight3D in map.find_children("*", "DirectionalLight3D", true, false):
		if s.name == "Sun":
			to_sun = s.global_basis.z
			var c := s.light_color.srgb_to_linear()
			sun_light = Vector3(c.r, c.g, c.b) * s.light_energy
	for l: OmniLight3D in map.find_children("*", "OmniLight3D", true, false):
		if l.is_visible_in_tree() and l.omni_range > 5.0:
			var c := l.light_color.srgb_to_linear()
			lamps.append([l.global_position, Vector3(c.r, c.g, c.b) * l.light_energy, l.omni_range])


func _gather(map: Node3D) -> void:
	var faces := PackedVector3Array()
	var sum := PackedVector3Array()
	var much := PackedFloat32Array()
	sum.resize(count)
	much.resize(count)
	near.resize(count)
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or _moves(mi, map):
			continue
		var at := mi.global_transform
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			for p in mi.mesh.get_faces():
				faces.append(at * p)
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			if arrays.is_empty() or arrays[Mesh.ARRAY_COLOR] == null:
				continue
			var m := mi.get_active_material(s) as ShaderMaterial
			if m == null or m.shader == null or not (m.shader.resource_path.contains("place") or m.shader.resource_path.contains("leaf")):
				continue
			var dye: Variant = m.get_shader_parameter("dye")
			var d := (dye as Color).srgb_to_linear() if dye is Color else Color.WHITE
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in range(0, v.size(), 2):
				var k := _cell(at * v[i])
				if k >= 0:
					sum[k] += Vector3(c[i].r * d.r, c[i].g * d.g, c[i].b * d.b) * 1.6
					much[k] += 1.0
	tris = TriangleMesh.new()
	tris.create_from_faces(faces)
	# big flat stones have corners only: cells between them borrow from round about
	var size := faces.size() / 3
	for i in size: # what throws shadows has bigger triangles still: mark where they run
		var a := faces[i * 3]
		var u := faces[i * 3 + 1] - a
		var w := faces[i * 3 + 2] - a
		var nu := clampi(ceili(u.length() / STEP), 1, 60)
		var nw := clampi(ceili(w.length() / STEP), 1, 60)
		for p in nu + 1:
			for q in nw + 1:
				if float(p) / nu + float(q) / nw <= 1.001:
					var k := _cell(a + u * p / nu + w * q / nw)
					if k >= 0:
						near[k] = 1
	for k in count:
		if much[k] > 0.0:
			sum[k] /= much[k]
			near[k] = 1
	colour = sum
	for turn in 4:
		var was := colour.duplicate()
		var had := much.duplicate()
		for k in count:
			if had[k] > 0.0:
				continue
			var got := Vector3.ZERO
			var w := 0.0
			for o in _round(k):
				if had[o] > 0.0:
					got += was[o]
					w += 1.0
			if w > 0.0:
				colour[k] = got / w
				much[k] = 1.0
	for k in count:
		if much[k] == 0.0:
			colour[k] = Vector3(0.14, 0.14, 0.12)
	for turn in 3:
		var had := near.duplicate()
		for k in count:
			if had[k] == 0:
				for o in _round(k):
					if had[o]:
						near[k] = 1
						break


## The cart, doors, airships and people come and go.
func _moves(node: Node, map: Node3D) -> bool:
	while node and node != map:
		if node.name in ["Blimps", "Sails", "Ruins", "Shafts", "Valley"] or node is StaticBody3D and node in map.get("_doors") or node in map.get_meta("leaves", []):
			return true
		node = node.get_parent()
	return false


func _cell(p: Vector3) -> int:
	var c := Vector3i(((p - origin) / STEP).round())
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= n.x or c.y >= n.y or c.z >= n.z:
		return -1
	return c.x + n.x * (c.y + n.y * c.z)


func _point(k: int) -> Vector3:
	return origin + Vector3(k % n.x, (k / n.x) % n.y, k / (n.x * n.y)) * STEP


func _round(k: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := k % n.x
	var y := (k / n.x) % n.y
	var z := k / (n.x * n.y)
	if x > 0: out.append(k - 1)
	if x < n.x - 1: out.append(k + 1)
	if y > 0: out.append(k - n.x)
	if y < n.y - 1: out.append(k + n.x)
	if z > 0: out.append(k - n.x * n.y)
	if z < n.z - 1: out.append(k + n.x * n.y)
	return out


func _sphere(many: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in many:
		var y := 1.0 - 2.0 * (i + 0.5) / many
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996323
		out.append(Vector3(cos(a) * r, y, sin(a) * r))
	return out


## Every job gets a slice of the grid and hands back its own answer.
func _run(job: Callable) -> void:
	var slices := n.z
	parts.resize(slices)
	var id := WorkerThreadPool.add_group_task(func(z: int) -> void:
		var got: Array = job.call(z * n.x * n.y, (z + 1) * n.x * n.y)
		lock.lock()
		parts[z] = got
		lock.unlock(), slices, THREADS)
	WorkerThreadPool.wait_for_group_task_completion(id)
	if job == _direct:
		sunny.clear()
		lamp.clear()
		solid.clear()
		for p: Array in parts:
			sunny.append_array(p[0])
			lamp.append_array(p[1])
			solid.append_array(p[2])
	else:
		light.clear()
		way.clear()
		for p: Array in parts:
			light.append_array(p[0])
			way.append_array(p[1])


## Which points are inside something, and what sun and lamps reach each.
func _direct(from: int, to: int) -> Array:
	var s := PackedFloat32Array()
	var l := PackedVector3Array()
	var f := PackedByteArray()
	var look: Array[Vector3] = [Vector3(1, 0.2, 0.1), Vector3(-1, 0.1, 0.2), Vector3(0.1, -0.2, 1), Vector3(0.2, 0.1, -1), Vector3(0.1, 1, 0.1), Vector3(-0.1, -1, 0.1)]
	for k in range(from, to):
		var p := _point(k)
		var inside := 0
		if near[k]:
			for d in look:
				var hit := tris.intersect_ray(p, d.normalized())
				if hit and (hit.normal as Vector3).dot(d) > 0.0:
					inside += 1
		f.append(1 if inside >= 2 else 0)
		var sun := 0.0
		for i in 4:
			var off := Vector3(0.19 if i & 1 else -0.19, 0.1 if i == 0 or i == 3 else -0.1, 0.19 if i & 2 else -0.19)
			if tris.intersect_ray(p + off, to_sun).is_empty():
				sun += 0.25
		s.append(sun)
		var got := Vector3.ZERO
		for q: Array in lamps:
			var d: Vector3 = q[0] - p
			var far := d.length()
			if far > q[2] or far < 0.01:
				continue
			var hit := tris.intersect_ray(p, d / far)
			if hit and p.distance_to(hit.position) < far - 0.35:
				continue
			got += q[1] * pow(maxf(1.0 - pow(far / q[2], 4.0), 0.0), 2.0) / maxf(pow(far, 1.5), 0.6) * 0.8
		l.append(got)
	return [s, l, f]


func _trace(from: int, to: int) -> Array:
	var out := PackedVector3Array()
	var ways := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	# own copies of the names: six threads asking the node for its members wait for each other
	var tris := tris
	var light := light
	var lamp := lamp
	var sunny := sunny
	var colour := colour
	var solid := solid
	var near := near
	var to_sun := to_sun
	var sun_light := sun_light
	var dirs := dirs.duplicate()
	var few := few.duplicate()
	for k in range(from, to):
		if solid[k]:
			out.append(Vector3.ZERO)
			ways.append(Vector3.ZERO)
			continue
		var p := _point(k)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var all := Vector3.ZERO
		var lean := Vector3.ZERO
		var use := dirs if near[k] else few
		for r in use:
			var d := turn * r
			var got: Vector3
			var hit := tris.intersect_ray(p, d)
			if hit.is_empty() or p.distance_to(hit.position) > FAR:
				var up := clampf(d.y * 1.6, 0.0, 1.0)
				got = SKY_LOW.lerp(SKY_TOP, up) + SKY_SUN * pow(maxf(d.dot(to_sun), 0.0), 6.0)
				if d.y < -0.05: # the lake below
					got = SKY_LOW * 0.45
			else:
				var nrm: Vector3 = hit.normal
				var c := _cell(hit.position + nrm * STEP * 0.6)
				if c < 0:
					got = SKY_LOW * 0.4
				elif nrm.dot(d) > 0.0:
					got = light[c] * 0.3
				else:
					var self_ := _cell(hit.position)
					got = colour[self_ if self_ >= 0 else c] * ALBEDO * (sun_light * sunny[c] * maxf(nrm.dot(to_sun), 0.0) + lamp[c] * 0.6 + light[c])
			all += got
			lean += d * (got.x * 0.3 + got.y * 0.6 + got.z * 0.1)
		all /= use.size()
		out.append(all)
		ways.append(lean / use.size() / maxf(all.x * 0.3 + all.y * 0.6 + all.z * 0.1, 0.0001))
	return [out, ways]


## Points inside walls take what is round them, so nothing dark shines through at a surface.
func _fill() -> void:
	if light.size() != count:
		return
	var have := solid.duplicate()
	for turn in 4:
		var was := have.duplicate()
		for k in count:
			if not was[k]:
				continue
			var l := Vector3.ZERO
			var w := Vector3.ZERO
			var s := 0.0
			var many := 0
			for o in _round(k):
				if not was[o]:
					l += light[o]
					w += way[o]
					s += sunny[o]
					many += 1
			if many:
				light[k] = l / many
				way[k] = w / many
				sunny[k] = s / many
				have[k] = 0


func _soften() -> void:
	var l := light.duplicate()
	var w := way.duplicate()
	for k in count:
		if solid[k]:
			continue
		var many := 2.0
		var a := l[k] * 2.0
		var b := w[k] * 2.0
		for o in _round(k):
			if not solid[o]:
				a += l[o]
				b += w[o]
				many += 1.0
		light[k] = a / many
		way[k] = b / many


func _save(which: String) -> void:
	var a: Array[Image] = []
	var b: Array[Image] = []
	var low := INF
	var most := 0.0
	var mean := Vector3.ZERO
	for z in n.z:
		var da := PackedByteArray()
		var db := PackedByteArray()
		for k in range(z * n.x * n.y, (z + 1) * n.x * n.y):
			var c := light[k]
			mean += c / count
			low = minf(low, c.y)
			most = maxf(most, c.y)
			da.append_array([_byte(sqrt(c.x)), _byte(sqrt(c.y)), _byte(sqrt(c.z)), _byte(sunny[k])])
			var w := way[k] * 0.5 + Vector3(0.5, 0.5, 0.5)
			db.append_array([_byte(w.x), _byte(w.y), _byte(w.z), 255])
		a.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGBA8, da))
		b.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGBA8, db))
	var out := Resource.new()
	out.set_script(load("res://map/light/light.gd"))
	out.from = origin - Vector3.ONE * STEP * 0.5
	out.size = Vector3(n) * STEP
	out.points = n
	out.much = _bytes(a)
	out.way = _bytes(b)
	var file := "res://map/light/%s.res" % which
	print("saved %s: %s, green %.3f to %.3f, mean %s" % [file, error_string(ResourceSaver.save(out, file, ResourceSaver.FLAG_COMPRESS)), low, most, mean])


func _bytes(list: Array[Image]) -> PackedByteArray:
	var all := PackedByteArray()
	for i in list:
		all.append_array(i.get_data())
	return all


func _byte(v: float) -> int:
	return clampi(roundi(v * 255.0), 0, 255)
