extends Node3D
## A salvage crate, nailed shut. Separate blows with a pry bar: the first tears a plank off where the cursor is, the
## second snaps the other one, the third bursts the iron band, the fourth jams the bar in, and then everything lets go.
## What is in it stands under a tarp, which comes off with one more, or by itself.

signal opened ## the last blow has landed and it comes apart

const Kit := preload("res://ui/crate/kit.gd")
const Bits := preload("res://ui/crate/bits.gd")
const Thing := preload("res://ui/crate/thing.gd")
const Tarp := preload("res://ui/crate/tarp.gd")
const B := 0.17 ## how high its floor is
const PULLS_ITSELF := 1.15 ## seconds under the tarp
enum State { SHUT, HELD, BURST, TARP, SHOW }

var state := State.SHUT
var blows := 0
var want := Vector3.INF ## where the hand is
var size := Vector3.ONE ## width, height, depth
var thing: Thing
var stage: Node ## stage.gd

var _k := 1.0 # a tall one's height by the mock-up's
var _hand := 1.0
var _dice: Kit.Dice
var _paints := {}
var _body := Node3D.new()
var _base: MeshInstance3D
var _walls: Array[Wall] = []
var _front: Wall
var _left: Wall
var _right: Wall
var _lid := Node3D.new()
var _lid_flies: Bits.Flyer
var _battens: Array[Batten] = []
var _bands: Array[Band] = []
var _hasp: MeshInstance3D
var _hasp_flies: Bits.Flyer
var _flying: Array[Bits.Flyer] = []
var _bar := Node3D.new()
var _bar_v := Vector3.ZERO
var _bar_gone := false
var _bar_side := 1.0
var _hold := Vector3(0.9, 1.0, 1.3)
var _spot := Node3D.new()
var _tarp: Tarp
var _bite := {} # where the bar is in the wood: at, side, t, n
var _jammed := false
var _pry := 0.0
var _early := false
var _t := 0.0 # since the state began
var _band_t := 0.0
var _hop := 0.0
var _hop_v := 0.0
var _rx := Kit.Spring.new(260, 9)
var _rz := Kit.Spring.new(200, 8)
var _squash := Kit.Spring.new(420, 14)
var _straw: Array[Transform3D] = []


class Wall:
	var node := Node3D.new()
	var inside := Node3D.new()
	var axis := 0
	var way := 1.0
	var high := 1.0
	var at := 0.0
	var speed := 0.0
	var end := 1.0
	var falls := false
	var fell := false


class Batten:
	var node := Node3D.new()
	var whole: Node3D
	var nails: Node3D
	var halves: Array[MeshInstance3D] = []
	var wide := 1.0
	var gone := false


## An iron band that springs open and curls.
class Band extends MeshInstance3D:
	const PARTS := 14
	var side := 1.0
	var long := 1.0
	var spring := Kit.Spring.new(90, 5)
	var loose := false

	func _init(length: float, which: float, with: Material) -> void:
		side = which
		long = length
		material_override = with
		extra_cull_margin = 2.0
		bend(0.0)

	func bend(k: float) -> void:
		var rings: Array = []
		var x := 0.0
		var z := 0.0
		var a := 0.0
		for i in PARTS + 1:
			var n := Vector3(-sin(a), 0, cos(a)) * 0.012
			var y := 0.045 + 0.0036 * sin(i * 1.7) * k
			var p := Vector3(x, 0, z)
			rings.append([p - Vector3(0, y, 0), p + Vector3(0, y, 0), p + n + Vector3(0, y, 0), p + n - Vector3(0, y, 0)])
			a = k * (0.5 + i * 0.17)
			x += cos(a) * long / PARTS
			z += sin(a) * long / PARTS
		var s := Kit.Shape.new()
		var c := Color("54504e")
		var turn := Vector3(-side, 1, 1)
		for i in PARTS:
			var mid: Vector3 = (rings[i][0] + rings[i][2]) * turn / 2.0
			for j in 4:
				var q := [rings[i][j] * turn, rings[i + 1][j] * turn, rings[i + 1][(j + 1) % 4] * turn, rings[i][(j + 1) % 4] * turn]
				var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
				var out := n.dot(q[0] + q[3] - mid * 2.0) > 0.0
				for v: int in ([0, 1, 3, 1, 2, 3] if out else [0, 3, 1, 1, 3, 2]):
					s.corner(q[v], n if out else -n, c)
		mesh = Kit.mesh([s])


## Round a thing that stands already.
func _init(around: Thing) -> void:
	thing = around


## Builds it; slow, in any thread, before it is in a tree.
func build(seed: int) -> void:
	thing.prepare_late()
	size = thing.crate
	var tall := thing.form == Thing.Form.TALL
	_k = size.y / 2.16 if tall else 1.0
	_hand = 1.0 if tall else 0.8
	_dice = Kit.Dice.new(seed)
	add_child(_body)
	_spot.position.y = B
	add_child(_spot)
	_make_paints()
	_make_floor()
	_make_walls(tall)
	_make_lid()
	_make_locks()
	_make_bar()
	if thing.sheet:
		_tarp = Tarp.new(thing.sheet, thing.tarp)
		_tarp.hide()
		add_child(_tarp)
	for i in 260:
		var q := Basis.from_euler(Vector3(PI / 2.0 + _dice.roll(-0.25, 0.25), _dice.roll(0, 6.3), 0))
		_straw.append(Transform3D(q, Vector3(_dice.roll(-1, 1) * (size.x / 2.0 - 0.07), B + _dice.roll(0, 0.05), _dice.roll(-1, 1) * (size.z / 2.0 - 0.07))))


func _make_paints() -> void:
	var iron := {"rust": 0.55, "rust_col": Color("7a3f20"), "wear": 0.5, "patches": 0.25, "size": 0.9, "glint": 0.25}
	_paints = {
		"wood": Kit.paint({"grain": 1.0, "wear": 0.55, "patches": 0.2, "size": 0.5, "dirt": 0.5, "dirt_top": 0.5}),
		"iron": Kit.paint(iron), "iron_thin": Kit.paint(iron, 1.5), "nails": Kit.paint(iron, 0.0),
		"tin": Kit.paint({"rust": 0.5, "rust_col": Color("7d4526"), "wear": 0.6, "patches": 0.2, "size": 0.6}, 1.5),
		"band": Kit.paint({"rust": 0.5, "rust_col": Color("7a3f20"), "patches": 0.25, "size": 0.9}, 1.5, true),
		"bar": Kit.paint({"rust": 0.32, "wear": 0.4, "patches": 0.3, "size": 1.4, "glint": 0.6}, 2.0),
	}


## Everything here the light falls on.
func paints() -> Array:
	return _paints.values() + thing.paints + ([_tarp.paint] if _tarp else [])


func _wood() -> String:
	return Kit.WOODS[int(_dice.roll(0, 6))]


func _make_floor() -> void:
	var parts: Array = []
	for x: float in [-1.0, 0.0, 1.0]:
		parts.append(Kit.board(_dice, 0.11, size.z + 0.04, 0.1, "6a5540").put(x * (size.x / 2.0 - 0.08), 0.05, 0, PI / 2.0))
	for i in 7:
		var b := Kit.board(_dice, size.z / 7.0 * 0.95, size.x + 0.03, 0.045, Kit.WOODS[i % 6])
		parts.append(b.put(0, 0.125 + _dice.roll(-0.003, 0.003), (i + 0.5) / 7.0 * size.z - size.z / 2.0, PI / 2.0, 0, PI / 2.0))
	_base = Kit.part(parts, _paints.wood)
	_body.add_child(_base)


## Loose boards of every colour, and a plate of tin where one was missing.
func _planks(wide: float, high: float, tin: Array = [], painted := {}) -> Node3D:
	var boards: Array = []
	var out := Node3D.new()
	var x := -wide / 2.0
	var i := 0
	while x < wide / 2.0 - 0.03:
		var bw := minf(_dice.roll(0.15, 0.25), wide / 2.0 - x)
		if wide / 2.0 - x - bw < 0.09:
			bw = wide / 2.0 - x
		var bh := high + _dice.roll(-0.03, 0.012)
		var c: String = painted[i] if painted.has(i) else _wood()
		var b := Kit.board(_dice, bw - _dice.roll(0.006, 0.016), bh, 0.032, c)
		boards.append(b.put(x + bw / 2.0, high / 2.0 + (bh - high) / 2.0 + 0.008, _dice.roll(-0.004, 0.004), 0, 0, _dice.roll(-0.005, 0.005)))
		x += bw
		i += 1
	for y: float in [0.12, high - 0.12]:
		boards.append(Kit.board(_dice, 0.11, wide - 0.06, 0.04, "64503b").put(0, y, -0.038, 0, 0, PI / 2.0))
	out.add_child(Kit.part(boards, _paints.wood))
	if tin:
		var plate: Array = [Kit.board(_dice, tin[2], tin[3], 0.008, tin[4] if tin.size() > 4 else "6f8784").put(tin[0], tin[1], 0.022, 0, 0, _dice.roll(-0.03, 0.03))]
		for a: float in [-1.0, 1.0]:
			for c: float in [-1.0, 1.0]:
				plate.append(Kit.rod(0.011, 0.012, "3a3634", 6).put(tin[0] + a * (tin[2] / 2.0 - 0.025), tin[1] + c * (tin[3] / 2.0 - 0.03), 0.03, PI / 2.0))
		out.add_child(Kit.part(plate, _paints.tin))
	return out


func _wall(inside: Node3D, x: float, z: float, axis: int, way: float) -> Wall:
	var w := Wall.new()
	w.inside = inside
	w.node.position = Vector3(x, B, z)
	w.node.add_child(inside)
	_body.add_child(w.node)
	w.axis = axis
	w.way = way
	w.high = size.y
	w.end = PI / 2.0 + asin(B / size.y) * 0.9
	_walls.append(w)
	return w


func _make_walls(tall: bool) -> void:
	var high := size.y
	_front = _wall(_planks(size.x, high, [0.43, 0.6 * _k, 0.3, 0.44] if tall else [-0.33, minf(0.42, high * 0.4), 0.28, 0.3],
			{1: "5f7f7c", 4: "8a4a38"} if tall else {2: "5f7f7c"}), 0, size.z / 2.0, 0, 1.0)
	var back := _wall(_planks(size.x, high), 0, -size.z / 2.0, 0, -1.0)
	_left = _wall(_planks(size.z - 0.05, high), -size.x / 2.0, 0, 2, 1.0)
	_right = _wall(_planks(size.z - 0.05, high, [0.1, high * 0.55, 0.3, 0.36, "7b6a5c"]), size.x / 2.0, 0, 2, -1.0)
	_left.inside.rotation.y = -PI / 2.0
	_right.inside.rotation.y = PI / 2.0
	back.inside.rotation.y = PI
	for w: Wall in [_left, _right]:
		var posts: Array = []
		for x: float in [-size.z / 2.0 + 0.065, size.z / 2.0 - 0.065]:
			posts.append(Kit.board(_dice, 0.085, high + 0.02, 0.085, "705a42").put(x, high / 2.0, 0))
		var post := Kit.part(posts, _paints.wood)
		post.position.z = -0.05
		w.inside.add_child(post)
		w.inside.add_child(Kit.part([Kit.board(_dice, 0.09, size.z, 0.012, "54504e").put(0, high * 0.5, 0.03, 0, 0, PI / 2.0)], _paints.iron_thin))
	# a door with a round top, put on by whoever packed it
	var door := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.66) * (1.0 if tall else 0.8)
	door.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://ui/crate/stencil.png")
	m.albedo_color = Color("b9ac8c", 0.62)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	door.material_override = m
	door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door.position = Vector3(-0.16 if tall else 0.2, high * (0.66 if tall else 0.55), 0.027)
	_front.inside.add_child(door)
	for i in 4500: # the mock-up threw this often for the stencil: the same crate comes out
		_dice.roll()


func _make_lid() -> void:
	var boards: Array = []
	var x := -size.x / 2.0 - 0.04
	while x < size.x / 2.0:
		var w := minf(_dice.roll(0.17, 0.27), size.x / 2.0 + 0.04 - x)
		boards.append(Kit.board(_dice, w - 0.01, size.z + 0.12, 0.034, _wood()).put(x + w / 2.0, 0, 0))
		x += w
	for y: float in [-1.0, 1.0]:
		boards.append(Kit.board(_dice, 0.1, size.x, 0.035, "64503b").put(0, y * size.z * 0.3, 0.034, 0, 0, PI / 2.0))
	_lid.add_child(Kit.part(boards, _paints.wood))
	_lid.rotation.x = -PI / 2.0
	_lid.position.y = B + size.y + 0.035
	_body.add_child(_lid)
	_lid_flies = Bits.Flyer.new(_lid, Vector3(size.x / 2.0, size.z / 2.0, 0.03))


## What holds it shut.
func _make_locks() -> void:
	for i in 2:
		var b := Batten.new()
		b.wide = size.x + 0.14
		var c: String = ["a88a60", "9c7c55"][i]
		b.whole = Kit.part([Kit.board(_dice, 0.145, b.wide, 0.036, c)], _paints.wood)
		var nails: Array = []
		for s: float in [-1.0, 1.0]:
			for k in 2:
				nails.append(Kit.rod(0.012, 0.012, "35302e", 7).put(0.028 if k else -0.028, s * (b.wide / 2.0 - 0.075 - k * 0.05), 0.024, PI / 2.0))
		b.nails = Kit.part(nails, _paints.nails)
		for s in 2: # the same board in two, each about its own middle
			b.halves.append(Kit.part([Kit.board(_dice, 0.145, b.wide / 2.0, 0.036, c, [0.0, 0.09] if s == 0 else [0.09, 0.0])], _paints.wood))
		b.node.add_child(b.whole)
		b.node.add_child(b.nails)
		b.node.rotation.z = PI / 2.0 + (-0.018 if i else 0.022)
		b.node.position = Vector3(0, B + size.y * (0.15 if i else 0.85), size.z / 2.0 + 0.036)
		_body.add_child(b.node)
		_battens.append(b)
	for s: float in [-1.0, 1.0]:
		var band := Band.new(size.x / 2.0, s, _paints.band)
		band.position = Vector3(s * size.x / 2.0, B + size.y * 0.5, size.z / 2.0 + 0.022)
		_body.add_child(band)
		_bands.append(band)
	_hasp = Kit.part([Kit.board(_dice, 0.2, 0.22, 0.02, "4d4a4a"), Kit.rod(0.05, 0.05, "6a625a", 12).put(0, 0, 0.025, PI / 2.0),
			Kit.rod(0.022, 0.07, "8d8378", 8).put(0, 0, 0.04, PI / 2.0)], _paints.iron)
	_hasp.position = Vector3(0, B + size.y * 0.5, size.z / 2.0 + 0.046)
	_body.add_child(_hasp)
	_hasp_flies = Bits.Flyer.new(_hasp, Vector3(0.1, 0.11, 0.03))


func _make_bar() -> void:
	var bend := PackedVector3Array([Vector3.ZERO, Vector3(0, 0.02, 0.06), Vector3(0, 0.07, 0.115), Vector3(0, 0.17, 0.14), Vector3(0, 0.5, 0.135), Vector3(0, 0.98, 0.13)])
	_bar.add_child(Kit.part([Kit.tube(bend, 0.023, "3f5a66", 40, 8), Kit.board(_dice, 0.07, 0.13, 0.016, "8b9392").put(0, 0.012, 0.035, -1.15),
			Kit.rod(0.032, 0.24, "8d6b4c", 9).put(0, 0.78, 0.132), Kit.rod(0.026, 0.05, "8b9392", 8).put(0, 0.965, 0.13)], _paints.bar))
	add_child(_bar)


## On the stage with what is in it.
func enter(on: Node) -> void:
	stage = on
	thing.settle()
	stage.small = 1.0 if thing.form == Thing.Form.TALL else 0.62
	thing.reparent(_spot, false)
	for t in _straw:
		stage.straw.add(t.origin, Vector3.ZERO, {"lies": t.basis.get_rotation_quaternion()})
	stage.sun(0.0)
	_look(0, 99.0)


const VIEWS := { ## form -> [from, at] when it is shut, as it bursts, under the tarp, and at the end
	Thing.Form.TALL: [[Vector3(2.5, 1.72, 6.7), Vector3(0.06, 1.15, 0)], [Vector3(1.5, 1.4, 7.5), Vector3(0, 1.1, 0)],
			[Vector3(0.5, 1.3, 6.1), Vector3(0, 1.14, 0)], [Vector3(-0.25, 1.28, 4.95), Vector3(0, 1.13, 0)]],
	Thing.Form.SMALL: [[Vector3(1.75, 1.4, 4.6), Vector3(0.06, 0.7, 0)], [Vector3(1.05, 1.0, 5.3), Vector3(0, 0.62, 0)],
			[Vector3(0.5, 0.95, 4.2), Vector3(0, 0.66, 0)], [Vector3(-0.2, 0.78, 3.1), Vector3(0, 0.6, 0)]],
	Thing.Form.LONG: [[Vector3(2.2, 1.6, 5.6), Vector3(0.06, 0.6, 0)], [Vector3(1.3, 1.15, 6.3), Vector3(0, 0.56, 0)],
			[Vector3(0.5, 1.1, 5.1), Vector3(0, 0.56, 0)], [Vector3(-0.25, 1.0, 4.0), Vector3(0, 0.6, 0)]],
}


func _look(which: int, rate: float, shift := 0.0) -> void:
	var v: Array = VIEWS[thing.form][which]
	stage.look(v[0] * _k, v[1] * Vector3(1, _k, 1), rate, shift)


# ---- the hand

## Where the eye points: `from` and `way` of a line into the stage.
func point(from: Vector3, way: Vector3) -> void:
	var z := size.z / 2.0 + 0.42
	var p := from + way * ((z - from.z) / way.z)
	want = Vector3(clampf(p.x, -1.9, 1.9), clampf(p.y, 0.25, 2.9), z)


## False if there is nothing to do with it now.
func press() -> bool:
	match state:
		State.SHUT: _blow()
		State.HELD: _early = true
		State.TARP: pull()
		State.SHOW: stage.skip()
		_: return false
	return true


func _blow() -> void:
	blows += 1
	var n := blows
	var aim := want if want.is_finite() else Vector3(0.5, B + size.y * 0.85, 0)
	var side := -1.0 if aim.x < 0.0 else 1.0
	var front := size.z / 2.0
	var at := Vector3.ZERO
	stage.sound.emit("blow%d" % n)
	match n:
		1, 2:
			var b := _nearest(aim.y)
			at = Vector3(side * size.x * (0.43 if n == 1 else 0.1), b.node.position.y, front + 0.05)
			_tear(b, side, n)
		3:
			at = Vector3(0, B + size.y * 0.5, front + 0.06)
			for i in 2:
				_bands[i].loose = true
				_bands[i].spring.hit(9.0 + i * 2.0)
			_hasp_flies.go(Vector3(side * 1.1, 2.6, 2.9), Vector3(9, 3, side * 12.0))
			_hop_v = 1.15 if thing.form == Thing.Form.TALL else 1.0
			stage.clock.tween(0.14, func(u: float) -> void: _front.at = 0.05 * u, Kit.out)
		4:
			at = Vector3(side * size.x * 0.28, B + size.y - 0.03, front + 0.03)
			_jammed = true
			state = State.HELD
			_t = 0.0
			thing.show()
			if _tarp:
				_tarp.show()
	_bite = {"at": at, "side": side, "t": 0.0, "n": n}
	var k: float = [0.0, 1.0, 1.6, 2.5, 1.7][n]
	_rx.hit(-0.55 * k)
	_rz.hit(-side * 0.42 * k * (0.5 if n == 3 else 1.0))
	_squash.hit(-0.5 * k)
	stage.kick(k * 0.62, side)
	for i in 5 + n * 5:
		stage.chips.add(at + Vector3(randf_range(-0.12, 0.12), randf_range(-0.06, 0.06), 0.03),
				Vector3(randf_range(-2, 2) * (0.6 + n * 0.25) + side * 0.5, randf_range(0.2, 3.1), randf_range(0.6, 3.2) * (0.6 + n * 0.2)), {"size": randf_range(0.5, 1.0 + n * 0.22)})
	for i in 4 + n * 2:
		stage.puffs.add(at + Vector3(randf_range(-0.1, 0.1), randf_range(-0.08, 0.08), 0.06), Vector3(randf_range(-1.2, 1.2), randf_range(-0.1, 0.8), randf_range(0.3, 1.3)),
				{"size": 0.05 + n * 0.014, "grow": 0.34 + n * 0.06, "life": 0.75, "alpha": 0.75})
	for i in 5 + n * 5: # dust out of every crack
		var from := Vector3((-1.0 if randf() < 0.5 else 1.0) * size.x / 2.0, B + randf_range(0, size.y), front)
		if randf() < 0.6:
			from = Vector3(randf_range(-0.5, 0.5) * size.x, B + size.y + 0.02, front + 0.05)
		stage.puffs.add(from, Vector3(randf_range(-0.15, 0.15), randf_range(-0.5, 0.05), randf_range(0.05, 0.5)),
				{"size": 0.035 + randf_range(0, 0.03), "grow": 0.2, "life": 1.1, "buoy": -0.5, "alpha": 0.55})
	for i in n * 5:
		stage.straw.add(Vector3(randf_range(-0.5, 0.5) * size.x, B + randf_range(0, 0.3), front + 0.05), Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.3), randf_range(0.3, 1.4)),
				{"g": 5.0, "drag": 2.0, "spin": 9.0})


func _nearest(y: float) -> Batten:
	var best: Batten
	for b in _battens:
		if not b.gone and (not best or absf(b.node.position.y - y) < absf(best.node.position.y - y)):
			best = b
	best.gone = true
	return best


func _tear(b: Batten, side: float, n: int) -> void:
	if n == 1:
		var f := Bits.Flyer.new(b.node, Vector3(0.07, b.wide / 2.0, 0.02))
		f.go(Vector3(side * 0.9, 2.5, 2.5), Vector3(-3.5, side * 2.5, side * 6.5))
		f.ground = 0.012
		_flying.append(f)
		return
	b.node.hide()
	for i in 2: # along the board is to the left: the half with the lower end lies right
		var way := 1.0 if i == 0 else -1.0
		var half := b.halves[i]
		var turn := Node3D.new()
		turn.position = b.node.position + Vector3(way * b.wide / 4.0, 0, 0)
		turn.rotation.z = PI / 2.0
		turn.add_child(half)
		_body.add_child(turn)
		var f := Bits.Flyer.new(turn, Vector3(0.07, b.wide / 4.0, 0.02))
		f.go(Vector3(way * 2.5, 2.2 + randf_range(0, 0.7), 2.0), Vector3(randf_range(-5, 5), way * 5.0, -way * 9.0))
		f.ground = 0.012
		_flying.append(f)


func _burst() -> void:
	state = State.BURST
	stage.sound.emit("burst")
	_jammed = false
	_bar_gone = true
	_bar_v = Vector3(-3.8, 3.2, 1.2)
	stage.kick(1.5, -1.0)
	_front.speed = 5.2
	_left.speed = 4.0
	_right.speed = 4.3
	_walls[1].speed = 3.2
	for w in _walls:
		w.falls = true
	_lid_flies.go(Vector3(0.9, 3.5, -5.2), Vector3(-6.5, 0.7, 1.2))
	if _tarp:
		_tarp.blow()
	stage.clock.tween(0.35, stage.sun, Kit.out)
	for i in 46:
		var a := randf_range(0, TAU)
		stage.chips.add(Vector3(cos(a) * size.x / 2.0, B + randf_range(0.1, 1) * size.y, sin(a) * size.z / 2.0),
				Vector3(cos(a) * randf_range(1, 4), randf_range(0.5, 4), absf(sin(a)) * randf_range(1, 4.6)), {"size": randf_range(0.5, 1.25)})
	for i in 90:
		stage.straw.add(Vector3(randf_range(-0.5, 0.5) * size.x, B + randf_range(0.05, 0.9), randf_range(-0.3, 0.5) * size.z), Vector3(randf_range(-2, 2), randf_range(1, 3.6), randf_range(-0.4, 2.8)),
				{"g": 4.2, "drag": 1.6, "spin": 10.0})
	for i in 26:
		stage.puffs.add(Vector3(randf_range(-0.55, 0.55) * size.x, B + randf_range(0.1, 1) * size.y, size.z / 2.0), Vector3(randf_range(-1.6, 1.6), randf_range(-0.2, 0.9), randf_range(0.6, 2.6)),
				{"size": 0.12, "grow": 0.55, "life": 1.0, "alpha": 0.7, "colour": Bits.PALE})
	_look(1, 6.0)
	stage.clock.after(0.42, _look.bind(2, 1.5))
	opened.emit()


func _land(w: Wall) -> void:
	var front := w == _front
	if front:
		stage.sound.emit("slam")
		stage.kick(2.6, 1.0)
		stage.clock.after(0.28, func() -> void:
			if state == State.BURST:
				state = State.TARP
				_t = 0.0)
	else:
		stage.kick(0.5, -1.0 if w == _left else 1.0)
	for i in 46 if front else 16:
		var p := Vector3(randf_range(-0.6, 0.6), 0.05, -size.z / 2.0 - size.y)
		var sx := -1.0 if w == _left else (1.0 if w == _right else 0.0)
		var v := Vector3(sx * randf_range(0.2, 1.6), randf_range(0.1, 0.7), randf_range(-0.5, 1))
		if front:
			var e := randf_range(-1, 1)
			p = Vector3(e * size.x * 0.55, 0.05, size.z / 2.0 + randf_range(0.2, 1) * size.y)
			v = Vector3(signf(e) * randf_range(0.3, 2.4) * absf(e) + randf_range(-0.5, 0.5), randf_range(0.1, 0.75), randf_range(0.2, 2.6))
		elif sx:
			p = Vector3(sx * (size.x / 2.0 + randf_range(0.3, 1) * size.y), 0.05, randf_range(-0.5, 0.5) * size.z)
		stage.puffs.add(p, v, {"size": 0.13, "grow": 0.62 if front else 0.5, "life": 1.5 if front else 1.25, "alpha": 0.72, "drag": 1.9})


func pull() -> void:
	if state != State.TARP:
		return
	state = State.SHOW
	if _tarp:
		stage.sound.emit("tarp")
		_tarp.pull()
	stage.kick(0.9, -1.0)
	for i in 26:
		stage.puffs.add(Vector3(randf_range(-0.5, 0.5) * size.x * 0.8, B + randf_range(0.2, 1) * thing.tall, randf_range(-0.1, 0.3)), Vector3(randf_range(-1.6, 0.3), randf_range(-0.1, 0.9), randf_range(-0.2, 0.8)),
				{"size": 0.07, "grow": 0.4, "life": 0.9, "alpha": 0.5, "colour": Bits.PALE})
	thing.wake(stage, 0.18)
	stage.clock.tween(1.2, func(u: float) -> void: stage.shafts = lerpf(0.8, 0.38, u))
	stage.clock.after(0.16, stage.kick.bind(-0.5, 1.0))
	stage.clock.after(0.12, _look.bind(3, 2.6, -0.2))
	stage.finish(0.72)


# ---- time

func step(dt: float) -> void:
	_t += dt
	thing.step(dt)
	if state == State.HELD:
		_lean()
	elif state == State.TARP and _t > PULLS_ITSELF:
		pull()
	_jump(dt)
	if state == State.SHUT or state == State.HELD:
		var a := _squash.step(dt) * 0.02
		_body.scale = Vector3(1.0 - a * 0.6, 1.0 + a, 1.0 - a * 0.6)
		_body.rotation.x = _rx.step(dt) * 0.09
		_body.rotation.z = _rz.step(dt) * 0.09
		_body.position.y = _hop
	else:
		_body.rotation = Vector3(Kit.damp(_body.rotation.x, 0, 20, dt), 0, Kit.damp(_body.rotation.z, 0, 20, dt))
		_body.position = Vector3.ZERO
		_body.scale = Vector3.ONE
	for w in _walls:
		if w.falls:
			w.speed += 1.5 * 9.8 / w.high * sin(w.at) * dt
			w.at += w.speed * dt
			if w.at > w.end:
				w.at = w.end
				if not w.fell:
					w.fell = true
					_land(w)
				w.speed *= -0.16
				if absf(w.speed) < 0.25:
					w.falls = false
		w.node.rotation[w.axis] = w.at * w.way
	_spring_bands(dt)
	for f in _flying:
		f.step(dt)
	_hasp_flies.step(dt)
	_lid_flies.step(dt)
	if _tarp:
		_tarp.step(dt)
	_move_bar(dt)


## The bar is in and somebody leans on it: it creaks, and gives.
func _lean() -> void:
	var u := clampf(_t / 0.36, 0.0, 1.0)
	var live := _t < 0.37
	_front.at = lerpf(0.05, 0.15, Kit.out(u))
	_pry = u * 0.5
	_body.position.x = randf_range(-0.0045, 0.0045) * u if live else 0.0
	_left.at = 0.035 * u
	_right.at = 0.035 * u
	_lid.position.y = B + size.y + 0.035 + 0.03 * u
	if live and randf() < 0.7:
		stage.puffs.add(Vector3(randf_range(-0.5, 0.5) * size.x, B + size.y, size.z / 2.0 + 0.05), Vector3(0, -0.3, 0.2), {"size": 0.03, "grow": 0.16, "life": 0.8, "buoy": -0.8, "alpha": 0.6})
	if _t > 0.49 or (_early and _t > 0.2):
		_burst()


func _jump(dt: float) -> void:
	if _hop_v == 0.0 and _hop <= 0.0:
		return
	_hop_v -= 9.8 * dt
	_hop += _hop_v * dt
	if _hop > 0.0:
		return
	_hop = 0.0
	if _hop_v < -0.5:
		stage.kick(1.2, 0.0)
		for i in 18:
			var a := randf_range(0, TAU)
			stage.puffs.add(Vector3(cos(a) * size.x * 0.55, 0.04, sin(a) * size.z * 0.6), Vector3(cos(a) * 1.3, randf_range(0.05, 0.4), sin(a) * 1.3), {"size": 0.07, "grow": 0.42, "life": 1.0, "alpha": 0.6})
	_hop_v = 0.0


func _spring_bands(dt: float) -> void:
	if blows < 3 or _band_t > 2.5:
		return
	_band_t += dt
	for b in _bands:
		b.bend(clampf(1.0 - exp(-_band_t * 14.0) + b.spring.step(dt) * 0.3, 0.0, 2.2))
		if state > State.HELD and b.get_parent() == _body: # it hangs on the side wall, and goes with it
			b.reparent((_left if b.side < 0.0 else _right).node)


## It follows the hand, bites, levers, comes back.
func _move_bar(dt: float) -> void:
	if not _bar.visible:
		return
	if _bar_gone:
		_bar_v.y -= 9.8 * dt
		_bar.position += _bar_v * dt
		_bar.rotate_object_local(Vector3.RIGHT, dt * 9.0)
		_bar.visible = _bar.position.y > -0.3 and _bar.position.z < 5.5
		return
	var to := want if want.is_finite() else Vector3(0.95, 1.25, size.z / 2.0 + 0.42)
	var was := _hold
	var lean := 0.0
	if _bite:
		_bite.t += dt
		var t: float = _bite.t
		if _jammed:
			_hold = _bite.at
			lean = -0.15 + _pry
		elif t < 0.13:
			_hold = _bite.at
			lean = Kit.out(clampf(t / 0.11, 0.0, 1.0)) * (0.55 + _bite.n * 0.1)
		else:
			_hold = _hold.lerp(to, 1.0 - exp(-11.0 * dt))
			lean = 0.5 * exp(-(t - 0.13) * 9.0)
	else:
		_hold = _hold.lerp(to, 1.0 - exp(-16.0 * dt))
	_bar_v = (_hold - was) / maxf(dt, 0.001)
	var side: float = _bite.side if _bite else (-1.0 if _hold.x < 0.0 else 1.0)
	_bar_side = Kit.damp(_bar_side, side, 14.0, dt)
	var way := Vector3(_bar_side * 0.80, -0.52 + lean * 0.6, 0.50 - lean * 0.2).normalized()
	var third := (Vector3.BACK - way * way.z).normalized()
	var turn := Basis(way.cross(third), way, third)
	turn = turn * Basis(Vector3.RIGHT, clampf(-_bar_v.y * 0.03, -0.3, 0.3)) * Basis(Vector3.BACK, clampf(-_bar_v.x * 0.04, -0.35, 0.35))
	var idle := 0.0 if _bite else sin(stage.clock.now * 1.7) * 0.012
	_bar.transform = Transform3D(turn.scaled(Vector3.ONE * _hand), _hold + Vector3(0, idle, 0))
	if _bite and _bite.t > 0.6 and not _jammed:
		_bite = {}
