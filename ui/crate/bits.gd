extends RefCounted
## What flies when a crate is broken: dust, splinters, straw, and single boards and lids.

const Kit := preload("res://ui/crate/kit.gd")
const DUST := Color("a58a63")
const PALE := Color("c7b08a")


## Painted puffs in two tones with a ragged edge. They come apart instead of fading.
class Puffs extends MultiMeshInstance3D:
	const MOST := 420
	const EACH := 20 # numbers per puff in the buffer: where and how big, colour, and what the shader wants

	class Puff:
		var at: Vector3
		var v: Vector3
		var size: float
		var grow: float
		var age := 0.0
		var life: float
		var drag: float
		var buoy: float
		var turn: float
		var spin: float
		var seed: float
		var colour: Color

	var _list: Array[Puff] = []
	var _out := PackedFloat32Array()

	func _init() -> void:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = q
		multimesh.instance_count = MOST
		multimesh.visible_instance_count = 0
		custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 30, 40))
		cast_shadow = SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/crate/puff.gdshader")
		m.set_shader_parameter("noise_tex", Kit.NOISE)
		m.render_priority = 8
		material_override = m
		_out.resize(MOST * EACH)

	## `o`: size, grow, life, drag, buoy, colour, alpha.
	func add(where: Vector3, v: Vector3, o := {}) -> void:
		if _list.size() >= MOST:
			_list.pop_front()
		var p := Puff.new()
		p.at = where
		p.v = v
		p.size = o.get("size", 0.2)
		p.grow = o.get("grow", 0.5)
		p.life = o.get("life", 1.2) * randf_range(0.75, 1.25)
		p.drag = o.get("drag", 2.5)
		p.buoy = o.get("buoy", 0.0)
		p.turn = randf_range(0.0, TAU)
		p.spin = randf_range(-0.5, 0.5)
		p.seed = randf_range(0.0, 9.0)
		p.colour = o.get("colour", DUST)
		p.colour.a = o.get("alpha", 0.8)
		_list.append(p)

	func step(dt: float) -> void:
		if _list.is_empty():
			return
		var left: Array[Puff] = []
		for p in _list:
			p.age += dt
			if p.age >= p.life:
				continue
			p.v *= exp(-p.drag * dt)
			p.v.y += p.buoy * dt
			p.at += p.v * dt
			p.at.y = maxf(0.02, p.at.y)
			p.size += p.grow * dt * exp(-p.age * 1.1)
			p.turn += p.spin * dt
			left.append(p)
		_list = left

	## The far ones first.
	func show_from(eye: Vector3) -> void:
		multimesh.visible_instance_count = _list.size()
		if _list.is_empty():
			return
		var order := PackedInt64Array()
		for i in _list.size():
			order.append(-int(_list[i].at.distance_squared_to(eye) * 4096.0) * 512 + i)
		order.sort()
		var k := 0
		for key in order:
			var p := _list[posmod(key, 512)]
			_out[k] = p.size
			_out[k + 3] = p.at.x
			_out[k + 5] = p.size
			_out[k + 7] = p.at.y
			_out[k + 10] = p.size
			_out[k + 11] = p.at.z
			_out[k + 12] = p.colour.r
			_out[k + 13] = p.colour.g
			_out[k + 14] = p.colour.b
			_out[k + 15] = p.colour.a
			_out[k + 16] = p.age / p.life
			_out[k + 17] = p.turn
			_out[k + 18] = p.seed
			k += EACH
		multimesh.buffer = _out

	func clear() -> void:
		_list.clear()
		multimesh.visible_instance_count = 0


## Splinters or straw: thrown, bounce, lie still. Always the same number of them, the oldest is thrown again.
class Chips extends MultiMeshInstance3D:
	class Chip:
		var at: Vector3
		var v: Vector3
		var q: Quaternion
		var w: Vector3
		var size: Vector3
		var g: float
		var drag: float
		var moves := true

	var scale_by := 1.0
	var _list: Array[Chip] = []
	var _flying: Array[int] = []
	var _next := 0

	func _init(shape: Mesh, with: Material, most: int) -> void:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = shape
		multimesh.instance_count = most
		multimesh.visible_instance_count = 0
		custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 30, 40))
		material_override = with

	## `o`: size, g, drag, spin; or `lies`: how it lies there from the start.
	func add(where: Vector3, v: Vector3, o := {}) -> void:
		var i := _next % multimesh.instance_count
		_next += 1
		var c := Chip.new()
		c.at = where
		c.v = v
		c.w = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * o.get("spin", 16.0)
		c.size = Vector3(1.0, randf_range(0.7, 1.6), 1.0) * o.get("size", 1.0) * scale_by * randf_range(0.6, 1.3)
		c.g = o.get("g", 9.8)
		c.drag = o.get("drag", 0.2)
		c.q = o.get("lies", Quaternion.from_euler(Vector3(randf_range(0, 6), randf_range(0, 6), randf_range(0, 6))))
		if i < _list.size():
			_list[i] = c
		else:
			_list.append(c)
		multimesh.visible_instance_count = _list.size()
		if o.has("lies"):
			c.moves = false
			_show(i, c)
		elif not i in _flying:
			_flying.append(i)

	func _show(i: int, c: Chip) -> void:
		multimesh.set_instance_transform(i, Transform3D(Basis(c.q) * Basis.from_scale(c.size), c.at))

	func step(dt: float) -> void:
		if _flying.is_empty():
			return
		var left: Array[int] = []
		for i in _flying:
			var c := _list[i]
			c.v.y -= c.g * dt
			c.v *= exp(-c.drag * dt)
			c.at += c.v * dt
			var l := c.w.length()
			if l > 0.01:
				c.q = Quaternion(c.w / l, l * dt) * c.q
			if c.at.y < 0.012:
				c.at.y = 0.012
				if c.v.y < -0.9:
					c.v *= Vector3(0.6, -0.28, 0.6)
					c.w *= 0.5
				else: # lies down flat
					c.moves = false
					var up := c.q * Vector3.UP
					var flat := Vector3(up.x, up.y * 0.05, up.z).normalized()
					if flat != Vector3.ZERO:
						c.q = (Quaternion(up, flat) * c.q).normalized()
			_show(i, c)
			if c.moves:
				left.append(i)
		_flying = left

	func clear() -> void:
		_list.clear()
		_flying.clear()
		_next = 0
		multimesh.visible_instance_count = 0


## One thing that flies: a board, a lid. Its corners touch the floor and it tips over them until it lies flat.
class Flyer:
	var of: Node3D
	var half: Vector3
	var on := false
	var ground := 0.005
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	var _t := 0.0

	func _init(what: Node3D, half_size: Vector3) -> void:
		of = what
		half = half_size

	func go(with: Vector3, spin: Vector3) -> void:
		v = with
		w = spin
		on = true
		_t = 0.0

	func step(dt: float) -> void:
		if not on:
			return
		_t += dt
		v.y -= 9.8 * dt
		of.position += v * dt
		var l := w.length()
		var q := of.quaternion
		if l > 0.001:
			q = (Quaternion(w / l, l * dt) * q).normalized()
		var low := 9.0
		for i in 8:
			low = minf(low, (q * Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)).y)
		if of.position.y + low < ground:
			of.position.y = ground - low
			var fell := v.y
			v = Vector3(v.x * 0.72, -fell * 0.22 if fell < -0.8 else 0.0, v.z * 0.72)
			var n := q * Vector3.BACK
			if n.y < 0.0:
				n = -n
			var tip := n.cross(Vector3.UP)
			w = w * 0.62 + tip * 3.2
			if tip.length() < 0.05 and absf(fell) < 1.0:
				q = (Quaternion(n, Vector3.UP) * q).normalized()
				on = false
		of.quaternion = q
		if _t > 4.0:
			on = false
