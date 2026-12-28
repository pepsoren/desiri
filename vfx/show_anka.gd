extends Node3D
## What lasts round Anka: the field of her magnet, the scrap that hangs on her hammer, the arcs between, what she does
## to the ground as she runs, and the four and the two seconds she lies there. heroes/anka_look.gd owns it and calls
## follow() once a drawn frame with what abilities/anka_state.gd says. Moments: vfx/book_anka.gd.

const State := preload("res://abilities/anka_state.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const Hammer := preload("res://abilities/anka_hammer.gd")
const Restart := preload("res://abilities/anka_restart.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Act := preload("res://abilities/kit.gd")
const Shape := preload("res://abilities/shape.gd")
const Gun := preload("res://player/gun.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Kit := preload("res://vfx/kit.gd")
const Ink := preload("res://vfx/ink.gd")
const HEAD := 0.70 # metres up the haft, as heroes/anka_body.gd
const FACE := 0.25 # from there to each face of the magnet
const ROUND := 30 # pieces of the arc that runs round the 6 m
const MOST := 30 # pieces a full hammer holds
const FLY := 0.16 # seconds until a piece is on it
const STEP := 1.45 # metres between two heavy steps of a charge
const TURNS := [0.30, 0.80, 1.20, 1.50, 1.74] # seconds at which her heart turns over, see _rises() in heroes/anka_body.gd
const LIMBS := [["head", "chest"], ["chest", "upperarmR"], ["upperarmR", "handR"], ["chest", "handL"], ["upperarmL", "handL"], ["chest", "hips"], ["hips", "shinR"], ["shinR", "footR"], ["hips", "shinL"], ["shinL", "footL"]]

var player: Node
var body: Node3D
var side := Color.WHITE

var _own := false
var _field: MeshInstance3D
var _paint: ShaderMaterial
var _there := 0.0 # how far the field is open
var _hits := [Vector4(0, 0, -99, 0), Vector4(0, 0, -99, 0), Vector4(0, 0, -99, 0), Vector4(0, 0, -99, 0)]
var _hit := 0
var _held: Array[Dictionary] = [] # {which, size, at, turn, born, from, aside}
var _came := Vector3.INF # where the last shot was caught from
var _came_at := -9.0
var _built: Array[Dictionary] = [] # {centre, radius}
var _was := ""
var _was_full := false
var _was_down := 0
var _ran := 0.0
var _feet := Vector3.ZERO
var _way := Vector3.FORWARD
var _slammed := -9.0
var _area: Kit.Piece
var _ring: Array[Vector3] = [] # places along its edge, on the ground
var _last := Vector3.ZERO
var _turned := 0
var _beat := -1
var _fell := 0
var _swept: Array[Dictionary] = [] # scrap on the ground that comes to her
var _rng := RandomNumberGenerator.new()
static var _seats: Array = [] # where on the hammer each piece sits: [place, turn, which, size]


func _ready() -> void:
	name = "ShowAnkaFx"
	_own = player.is_local
	_seat_all()
	if not is_instance_valid(Vfx.stage):
		return
	Session.told.connect(_on_told)
	_paint = Vfx.stage.material("field")
	_paint.set_shader_parameter("own", float(_own))
	_paint.set_shader_parameter("size", Vector2(Magnet.WIDE, Magnet.TALL))
	_paint.set_shader_parameter("hits", _hits)
	var quad := QuadMesh.new()
	quad.size = Vector2(Magnet.WIDE, Magnet.TALL)
	_field = MeshInstance3D.new()
	_field.mesh = quad
	_field.material_override = _paint
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_field.top_level = true
	_field.hide()
	add_child(_field)


func _exit_tree() -> void:
	if _area:
		_area.let_go(Vfx.stage.clock if is_instance_valid(Vfx.stage) else 0.0)
		_area = null


static func _seat_all() -> void:
	if _seats:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in MOST:
		var face := 1.0 if i % 2 == 0 else -1.0
		var layer := i / 10
		var a := i * 2.399
		var r := 0.17 * sqrt(fmod(i * 0.618, 1.0)) + 0.03 * layer
		var at := Vector3(face * (FACE + 0.02 + 0.055 * layer), cos(a) * r, sin(a) * r)
		if i % 5 == 4: # some find no room on the faces
			at = Vector3(face * rng.randf_range(0.03, 0.20), cos(a) * 0.20, sin(a) * 0.20)
		var out := Vector3(face, cos(a) * 0.8, sin(a) * 0.8).normalized()
		var turn := Quaternion(Vector3.UP, out) * Quaternion(Vector3.UP, rng.randf() * TAU) * Quaternion(Vector3.RIGHT, rng.randf_range(-0.7, 0.7))
		_seats.append([at, turn, [Kit.PLATE, Kit.BOLT, Kit.PLATE, Kit.BAR, Kit.SHAVING][i % 5], rng.randf_range(0.17, 0.30)])


func follow(seen: State.Watch, dt: float) -> void:
	if not is_instance_valid(Vfx.stage) or not _paint:
		return
	var feet: Vector3 = player.view.global_position
	var hidden: bool = not _own and seen.down == State.Down.UP and not player.view.visible
	var now := seen.what + str(seen.phase)
	var began := now != _was
	if not hidden:
		_hammer(seen, began)
		_charge(seen, began, feet)
	_magnet(seen, began, hidden, dt)
	_lies(seen, dt)
	if seen.ready and not _own and not hidden:
		_burns()
	_was = now
	_feet = feet


# ---- arcs for one frame

## Drawn twelve times a second, like everything here.
func _drawing() -> int:
	return int(Vfx.stage.clock * 12.0)


func _arc(a: Vector3, b: Vector3, wide: float, jag: float, seed_: int, pieces := 4) -> void:
	_rng.seed = hash(seed_ * 7919 + _drawing())
	var from := a
	var long := a.distance_to(b)
	for i in pieces:
		var f := (i + 1.0) / pieces
		var to := b if i == pieces - 1 else a.lerp(b, f) + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * jag * long
		Vfx.stage.cord(from, to, Vector2(wide * sin(PI * lerpf(0.18, 0.92, float(i) / pieces)), wide * sin(PI * lerpf(0.18, 0.92, f))), Ink.ANKA, 0.75, Kit.NEAR if _own else Kit.SOLID)
		from = to


## Whether arc `n` is there in this drawing: `often` 0..1.
func _flickers(n: int, often: float) -> bool:
	return fmod(absf(sin(n * 12.9898 + _drawing() * 78.233)) * 43758.5453, 1.0) < often


func _wide(at: Vector3) -> float:
	return 1.0 if _own else sqrt(Vfx.stage.far_big(at))


# ---- the hammer

func _hammer(seen: State.Watch, began: bool) -> void:
	if seen.what != "hammer":
		return
	if seen.phase == Phase.WINDUP:
		_look_round()
		if not _own and _flickers(3, 0.35 + 0.4 * seen.wind): # the two faces talk to each other as it goes up
			var h: Transform3D = body.hammer.global_transform
			_arc(h * Vector3(FACE, HEAD + 0.1, 0.05), h * Vector3(-FACE, HEAD + 0.12, 0.05), 0.026, 0.22, 5, 5)
		return
	if not began or seen.phase != Phase.RECOVER or seen.since > 0.12:
		return
	var head: Transform3D = player.head.global_transform
	Vfx.play("anka_swing", head.origin, {"place": head, "turn": seen.side, "side": side, "own": _own})
	_meets(head, seen.side)
	if _own: # her own screen knows at once whom it met
		_struck(99, 99)


## Whom and what the blow met, by what stands before her now: at most so many of each.
func _struck(people: int, things: int) -> void:
	var head: Transform3D = player.head.global_transform
	var eye := head.origin
	var aim := -head.basis.z
	var right := head.basis.x
	var seen: float = Session.client.view_tick if Session.client else float(NetworkTime.tick)
	var near := []
	for q: Node in Session.players.values():
		if q.crew != player.crew and q.is_node_ready() and (q.view.visible or q.is_local) and (q.alive if q.is_local else q.track.alive) and not q.protected:
			var at: Vector3 = q.view.global_position + Vector3(0, minf(q.hero.body_height * 0.62, maxf(0.4, eye.y - q.view.global_position.y)), 0)
			if _within(eye, aim, at, q.hero.body_radius) and _clear(eye, at):
				near.append([eye.distance_to(at), at, q])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for n: Array in near.slice(0, people):
		var to: Vector3 = (n[1] - eye).normalized()
		Vfx.play("anka_hit", n[1] - to * n[2].hero.body_radius, {"way": (to - right * body.told * 0.9).normalized(), "side": Ink.of(n[2]), "own": _own})
	if things <= 0:
		return
	var built := []
	for s: Dictionary in _built:
		if _within(eye, aim, s.centre, s.radius):
			built.append([eye.distance_to(s.centre) - s.radius, s])
	var over: Array = Session.things.screen(player.crew, eye, eye + aim * Hammer.REACH, int(seen), seen)
	if over[1]:
		built.append([float(over[0]), {"centre": eye + aim * float(over[0]), "radius": 0.0}])
	built.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for b: Array in built.slice(0, mini(things, 3)):
		var c: Vector3 = b[1].centre
		Vfx.play("anka_break", c.move_toward(eye, minf(b[1].radius, c.distance_to(eye) * 0.8)), {"way": ((c - eye) * Vector3(1, 0.2, 1)).normalized(), "own": _own})


## What is built near her as the hammer goes up: by the time it is told that she met it, it can be gone.
func _look_round() -> void:
	_built.clear()
	var eye: Vector3 = player.head.global_position
	var seen: float = Session.client.view_tick if Session.client else float(NetworkTime.tick)
	var walls: Array = Session.things.walls(int(seen))
	for t: RefCounted in Session.things.all:
		if t.pos.distance_to(eye) > 9.0:
			continue
		if t in walls:
			_built.append({"centre": t.pos + Vector3(0, clampf(eye.y - t.pos.y, 0.3, t.ability.thing_height), 0), "radius": t.ability.thing_radius})
		elif t.health > 0 and (t.crew != player.crew or t.ability.thing_foe(t) == player.crew):
			var s: Dictionary = t.ability.thing_shape(t, seen)
			if s:
				_built.append({"centre": s.centre, "radius": s.radius})


func _within(eye: Vector3, aim: Vector3, at: Vector3, radius: float) -> bool:
	var far := eye.distance_to(at)
	return far - radius <= Hammer.REACH + 0.3 and (far < radius or aim.angle_to(at - eye) <= deg_to_rad(Hammer.SWEEP / 2.0) + asin(minf(1.0, radius / far)))


func _clear(a: Vector3, b: Vector3) -> bool:
	return _ray(a, b).is_empty()


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Gun.WORLD_LAYER))


## Stone in the way of it: a furrow along the places the head goes through.
func _meets(head: Transform3D, turn: float) -> void:
	var line := []
	var outs := []
	for i in 9:
		var a := deg_to_rad(lerpf(52.0, -52.0, i / 8.0)) * turn
		var hit := _ray(head.origin, head * (Vector3(sin(a), 0, -cos(a)) * Hammer.REACH + Vector3(0, -0.35, 0)))
		if hit:
			if outs and (outs[-1] as Vector3).dot(hit.normal) < 0.8: # round a corner: only the first wall
				break
			line.append(hit.position)
			outs.append(hit.normal)
		elif line:
			break
	if line.is_empty():
		return
	var mid: int = line.size() / 2
	Vfx.play("anka_wall", line[mid], {"way": outs[mid], "line": line, "own": _own})


# ---- the magnet

func _magnet(seen: State.Watch, began: bool, hidden: bool, dt: float) -> void:
	var stage: Node3D = Vfx.stage
	var up := seen.what == "magnet" and not hidden
	var open := up and (seen.phase == Phase.WINDUP and seen.wind > 0.45 or seen.phase == Phase.ACTIVE and not seen.full)
	_there = move_toward(_there, 1.0 if open else 0.0, dt * (9.0 if open else 7.0))
	_field.visible = _there > 0.02 and not Kit.off
	var h: Transform3D = body.hammer.global_transform
	var at: Vector3 = h * Vector3(0, HEAD, 0)
	var front: Vector3 = (-player.head.global_basis.z * Vector3(1, 0, 1)).normalized()
	if _field.visible:
		var feet: Vector3 = player.view.global_position
		_field.global_transform = Transform3D(Basis(front.cross(Vector3.UP), Vector3.UP, -front), feet + front * Magnet.AHEAD + Vector3(0, Magnet.TALL / 2.0, 0))
		var pole := _field.to_local(at)
		_paint.set_shader_parameter("pole", Vector2(pole.x, pole.y))
		_paint.set_shader_parameter("there", _there)
		_paint.set_shader_parameter("load", seen.load)
		_paint.set_shader_parameter("crew", side)
	if up and began and seen.phase == Phase.WINDUP:
		Vfx.play("anka_lift", at, {"own": _own})
	if up and seen.phase == Phase.ACTIVE:
		_gathers(seen, at)
	if seen.full and not _was_full:
		Vfx.play("anka_full", at, {"own": _own})
	_was_full = seen.full
	if seen.blast:
		var eye: Vector3 = player.head.global_position
		var way: Vector3 = -player.head.global_basis.z
		if seen.force > 0.0:
			Vfx.play("anka_blast", at, {"way": way, "eye": eye, "force": seen.force, "side": side, "own": _own})
		else:
			Vfx.play("anka_puff", at, {"way": way, "own": _own})
		_held.clear()
	elif seen.dropped or hidden or not up and _held:
		if seen.dropped and not hidden:
			_drops(at)
		_held.clear()
	if not up:
		return
	_hangs(seen, h, stage)
	_filings(seen, at)


## As many pieces on it as it is full.
func _gathers(seen: State.Watch, at: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	var want := ceili(seen.load * MOST)
	var fresh: bool = stage.clock - _came_at < 0.35
	var first := true
	while _held.size() < want:
		var n := _held.size()
		var from := at + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4))
		from.y = player.view.global_position.y + 0.05
		if first and fresh:
			from = _came
		first = false
		_held.append({"seat": _seats[n], "born": stage.clock + 0.012 * (want - n), "from": from, "aside": Vector3(randf_range(-0.5, 0.5), randf_range(0.0, 0.6), randf_range(-0.5, 0.5)) * (0.4 if _own else 1.0)})


## The scrap on it: it flies in, sticks and shivers, more as there is more of it.
func _hangs(seen: State.Watch, h: Transform3D, stage: Node3D) -> void:
	var small := 0.46 if _own else 1.0
	var wild := seen.load * seen.load
	var turn := h.basis.get_rotation_quaternion()
	var points: Array[Vector3] = []
	for i in _held.size():
		var it := _held[i]
		var seat: Array = it.seat
		var f := clampf((stage.clock - it.born) / FLY, 0.0, 1.0)
		var place: Vector3 = seat[0]
		if _own:
			place *= Vector3(0.94, 0.9, 0.9)
		_rng.seed = hash(i * 31 + int(stage.clock * 24.0))
		var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (0.003 + 0.013 * wild) * small
		var to: Vector3 = h * (Vector3(0, HEAD, 0) + place + shake)
		var at: Vector3 = to if f >= 1.0 else (it.from as Vector3).lerp(to, f * f) + it.aside * sin(PI * f)
		var spun := Quaternion(Vector3(0.3, 0.8, 0.5).normalized(), (1.0 - f) * 9.0 + shake.x * 12.0)
		stage.stuck(seat[2], at, turn * seat[1] * spun, seat[3] * small, Ink.ANKA_IRON, 0.25 + 0.75 * wild if f >= 1.0 else 0.9)
		if f >= 1.0:
			points.append(to)
	# arcs: across the faces, then from piece to piece, then out into the air and the ground
	var w := (0.006 if _own else 0.024) * _wide(h.origin) * (1.0 + 0.7 * wild)
	var faces := 2 if seen.load < 0.5 else 3
	for i in faces:
		if seen.wind > 0.3 and _flickers(i + 20, 0.55 + 0.35 * seen.load):
			var y := HEAD + 0.13 - 0.13 * i
			_arc(h * Vector3(FACE + 0.02, y, 0.08), h * Vector3(-FACE - 0.02, y + 0.03, 0.08), w, 0.17, 60 + i, 5)
	if points.size() >= 3:
		for i in 1 + roundi(5.0 * seen.load):
			if _flickers(i + 40, 0.65):
				_rng.seed = hash(i * 17 + _drawing())
				var a := points[_rng.randi() % points.size()]
				var b := points[_rng.randi() % points.size()]
				if a.distance_to(b) > 0.12:
					_arc(a, b + (b - h * Vector3(0, HEAD, 0)) * 0.7 * seen.load, w, 0.20, 90 + i, 4)
	if seen.full: # it cannot hold it any more, and nobody can miss that
		var at := h * Vector3(0, HEAD, 0)
		for i in 5 if _own else 9:
			if not _flickers(i + 70, 0.8):
				continue
			_rng.seed = hash(i * 53 + _drawing())
			var a := _rng.randf() * TAU
			var out := Vector3(cos(a), _rng.randf_range(-0.5, 1.0), sin(a)).normalized()
			if _own:
				_arc(at + out * 0.18, at + out * 0.40, w * 1.2, 0.18, 120 + i, 4)
			elif i < 3: # down into the ground
				_arc(at + out * 0.25, Vector3(at.x + cos(a) * 0.9, player.view.global_position.y + 0.04, at.z + sin(a) * 0.9), w * 2.0, 0.10, 120 + i, 6)
			else:
				_arc(at + out * 0.30, at + out * _rng.randf_range(0.9, 1.7), w * 2.0, 0.16, 120 + i, 5)


## Filings come up off the ground round her and hang there.
func _filings(seen: State.Watch, at: Vector3) -> void:
	var up := smoothstep(0.0, 1.0, seen.wind if seen.phase == Phase.WINDUP else 1.0) * (0.0 if seen.phase == Phase.RECOVER else 1.0)
	if up <= 0.0:
		return
	var feet: Vector3 = player.view.global_position
	var t: float = Vfx.stage.clock
	for i in 7 if _own else 12:
		var a := i * 2.399 + t * 0.35
		var r := (1.25 if _own else 0.65) + 0.10 * (i % 4)
		var high := (0.25 + 0.085 * i + 0.05 * sin(t * 2.1 + i)) * up
		var here := Vector3(feet.x, feet.y, feet.z).lerp(Vector3(at.x, feet.y, at.z), 0.75) + Vector3(cos(a) * r, high, sin(a) * r)
		var lean := Quaternion(Vector3(cos(a * 3.0), 0.4, sin(a * 5.0)).normalized(), t * (0.8 + 0.2 * (i % 3)) + i)
		Vfx.stage.stuck(Kit.SHAVING if i % 3 else Kit.BOLT, here, lean, 0.09 if i % 3 else 0.07, Ink.ANKA_IRON, 0.7)


## Broken off: every piece falls from where it hung, and bounces.
func _drops(at: Vector3) -> void:
	var stage: Node3D = Vfx.stage
	var floor_: float = stage.floor_at(at).y
	Vfx.play("anka_drop", at, {"own": _own})
	var h: Transform3D = body.hammer.global_transform
	for it in _held:
		var seat: Array = it.seat
		var from: Vector3 = h * (Vector3(0, HEAD, 0) + seat[0])
		stage.scrap(seat[2], from, Vector3(randf_range(-1, 1), randf_range(-0.2, 1.2), randf_range(-1, 1)) * 1.3, seat[3] * (0.75 if _own else 1.0), randf_range(1.6, 2.6), Ink.ANKA_IRON, floor_)


# ---- the charge

func _charge(seen: State.Watch, began: bool, feet: Vector3) -> void:
	var on: bool = seen.what == "charge"
	if not on:
		if _was == "charge" + str(Phase.ACTIVE):
			_stops(feet)
		return
	var flat: Vector3 = (-player.head.global_basis.z * Vector3(1, 0, 1)).normalized()
	if seen.phase == Phase.WINDUP and began:
		Vfx.play("anka_lower", feet, {"way": flat, "side": side, "own": _own})
	if seen.phase == Phase.RECOVER and began and _was == "charge" + str(Phase.ACTIVE):
		_stops(feet)
	if not _own and seen.phase != Phase.RECOVER: # the light in the cracks of her arm
		for i in 2:
			if _flickers(i + 10, 0.7):
				var a: Vector3 = body.figure.mark("upperarmL").global_position
				var b: Vector3 = body.figure.mark("handL").global_position
				_arc(a + Vector3(0, 0.12, 0), b + Vector3(0, 0.10, 0), 0.030 * _wide(a), 0.20, 200 + i, 5)
	if seen.phase != Phase.ACTIVE:
		return
	_way = seen.way if seen.way != Vector3.ZERO else flat
	if began:
		_ran = STEP
	_ran += minf(1.0, ((feet - _feet) * Vector3(1, 0, 1)).length())
	if _ran >= STEP:
		_ran = 0.0
		var at: Vector3 = Vfx.stage.floor_at(feet)
		Vfx.play("anka_run", at + _way.cross(Vector3.UP) * (0.22 if _drawing() % 2 else -0.22) * (4.0 if _own else 1.0) + (_way * 2.6 if _own else Vector3.ZERO), {"way": _way, "own": _own})
		if seen.carried and is_instance_valid(seen.carried):
			Vfx.play("anka_drag", Vfx.stage.floor_at(seen.carried.view.global_position), {"way": _way})
	# short lines at the fist: what is in front is run down
	var right := _way.cross(Vector3.UP)
	var fist: Vector3 = player.head.global_position + _way * 2.6 + Vector3(0, -0.35, 0) if _own else body.figure.mark("handL").global_position + _way * 0.35
	var far := _wide(fist)
	for i in 7:
		_rng.seed = hash(i * 71 + _drawing())
		var a := lerpf(-0.35, PI + 0.35, _rng.randf()) + (PI if _own else 0.0) # over it for the others, under it for herself
		var r := _rng.randf_range(1.3, 1.9) if _own else _rng.randf_range(0.30, 0.70) * far
		var from := fist + (right * cos(a) + Vector3(0, sin(a), 0)) * r
		Vfx.stage.cord(from, from - _way * _rng.randf_range(0.6, 1.5) * far + (right * cos(a) + Vector3(0, sin(a), 0)) * 0.12, Vector2(0.065, 0.015) * far if not _own else Vector2(0.03, 0.012), Ink.BONE if i % 3 else Ink.ANKA, 0.6, Kit.TORN, 0.0, 0.0, i * 0.17)


func _stops(feet: Vector3) -> void:
	if Vfx.stage.clock - _slammed > 0.3:
		Vfx.play("anka_stop", Vfx.stage.floor_at(feet), {"way": _way, "own": _own})


func _on_told(what: String, said: Array) -> void:
	if not what.begins_with("anka_") or said[0] != player.slot or not is_instance_valid(Vfx.stage) or not body.is_node_ready():
		return
	match what:
		"anka_hit":
			if not _own:
				_struck(said[1], said[2])
		"anka_caught":
			_caught(said[2])
		"anka_grab":
			Vfx.play("anka_grab", said[2], {"way": _way, "side": _of(said[1]), "own": _own or _me(said[1])})
		"anka_aside":
			var way: Vector3 = _way.cross(Vector3.UP)
			if (said[2] - player.view.global_position).dot(way) < 0.0:
				way = -way
			var own := _own or _me(said[1])
			Vfx.play("anka_aside", said[2] + _way * (1.6 if _own else 0.3), {"way": way, "side": _of(said[1]), "own": own}) # she is past them at once: before her own eyes it lies ahead
		"anka_slam":
			_slammed = Vfx.stage.clock
			var at: Vector3 = said[2]
			var hit := _ray(at - _way * 0.9, at + _way * 1.8)
			var wall: bool = not hit.is_empty() and absf(hit.normal.y) < 0.6
			Vfx.play("anka_slam", hit.position if wall else at, {"out": hit.normal if wall else -_way, "wall": wall, "with": said[1] >= 0, "side": side, "own": _own or _me(said[1])})
		"anka_restart":
			Vfx.play("anka_restart", Vfx.stage.floor_at(said[1]), {"side": side, "own": _own})
		"anka_rise":
			Vfx.play("anka_rise", said[1], {"side": side, "own": _own, "size": Restart.WIDE})
			_swept.clear()


func _of(slot: int) -> Color:
	var q: Node = Session.by_slot(slot)
	return Ink.of(q) if q else side


func _me(slot: int) -> bool:
	return Session.local != null and Session.local.slot == slot


## One more shot in it, from somebody who stood at `from`.
func _caught(from: Vector3) -> void:
	var at: Vector3 = body.muzzle()
	var way := (from - at).normalized()
	var aside := (way.cross(Vector3.UP).normalized() * randf_range(-1, 1) + Vector3(0, randf_range(-0.5, 1.0), 0)).normalized()
	var starts := at + way * minf(1.9, from.distance_to(at) * 0.5) + aside * (0.35 if _own else 0.6)
	_came = starts
	_came_at = Vfx.stage.clock
	Vfx.play("anka_hook", at, {"from": starts, "aside": aside * (0.12 if _own else 0.35), "own": _own})
	var spot := _field.to_local(at + way * 0.4 + aside * 0.7)
	_hits[_hit] = Vector4(spot.x, spot.y, Vfx.stage.clock, 0)
	_hit = (_hit + 1) % 4
	_paint.set_shader_parameter("hits", _hits)


# ---- down, and up again

func _lies(seen: State.Watch, dt: float) -> void:
	var stage: Node3D = Vfx.stage
	var feet: Vector3 = player.view.global_position
	if seen.down != _was_down:
		if _was_down == State.Down.UP:
			_fell = 0
		_beat = -1
		if seen.down == State.Down.RISING:
			_turned = 0
			_swept.clear()
			for i in Vfx.some(18):
				var a := i * 2.399
				_swept.append({"which": i % 4, "size": randf_range(0.14, 0.30), "at": Vector3(cos(a), 0, sin(a)) * randf_range(2.2, 5.6), "turn": Quaternion(Vector3(randf(), 1, randf()).normalized(), randf() * TAU), "late": randf() * 0.9})
		_was_down = seen.down
	if seen.down != State.Down.RISING and _area:
		_area.let_go(stage.clock, 0.12)
		_area = null
	if seen.down == State.Down.UP:
		return
	if not _own: # knees first, then all of her: see _falls() in heroes/anka_body.gd
		var t: float = body._fallen
		if _fell == 0 and t > 0.44 or _fell == 1 and t > 0.98:
			_fell += 1
			Vfx.play("anka_falls", stage.floor_at(feet), {"size": 0.35 if _fell == 1 else 1.0})
	match seen.down:
		State.Down.CAN:
			var n := int(seen.down_since / 0.9)
			var into := fmod(seen.down_since, 0.9)
			var beat := n * 2 + int(into >= 0.22)
			if beat != _beat:
				_beat = beat
				Vfx.play("anka_beat", _heart(), {"size": 1.0 if into < 0.22 else 0.7, "own": _own, "right": player.head.global_basis.x})
		State.Down.RISING:
			_comes_back(seen, stage.floor_at(feet), dt)


func _heart() -> Vector3:
	if not _own:
		return body.heart()
	var at: Vector3 = player.head.global_transform * Vector3(0, -0.70, -1.0)
	at.y = maxf(at.y, player.view.global_position.y + 0.14) # her eyes may be on the ground themselves
	return at


## Two seconds to walk away in.
func _comes_back(seen: State.Watch, feet: Vector3, _dt: float) -> void:
	var stage: Node3D = Vfx.stage
	var t := seen.down_since
	var f := clampf(t / (State.RESTART / 60.0), 0.0, 1.0)
	if _area == null:
		_area = stage.mark(Kit.AREA, feet, Restart.WIDE, 0.0, {"tint": Ink.ANKA_IRON, "crew": side, "fill": -1.0})
		_ring.clear()
		for i in ROUND + 1:
			var a := i * TAU / ROUND
			_ring.append(stage.floor_at(feet + Vector3(sin(a), 0.6, cos(a)) * Vector3(Restart.WIDE, 1, Restart.WIDE)) + Vector3(0, 0.06, 0))
	_area.at(Kit.flat(feet, Restart.WIDE))
	for i in ceili(f * ROUND): # it runs once round the edge of what it will reach: closed, she stands
		_rng.seed = hash(i * 29 + _drawing())
		var stray := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.5), _rng.randf_range(-1, 1)) * 0.10
		var head_ := i >= floori(f * ROUND) - 1
		var thick := 0.055 * _wide(_ring[i]) * (1.8 if head_ else 1.0)
		stage.cord(_ring[i] if i == 0 else _last, _ring[i + 1] + stray, Vector2(thick, thick), Ink.ANKA, 0.75, Kit.SOLID)
		_last = _ring[i + 1] + stray
	if _turned < TURNS.size() and t >= TURNS[_turned]:
		_turned += 1
		Vfx.play("anka_turns", feet, {"size": _turned / float(TURNS.size()), "own": _own})
	var wide := 0.030 * _wide(feet) * (0.8 + 0.6 * f)
	if not _own: # over her body, faster and faster
		for i in LIMBS.size():
			if _flickers(i + 300, 0.25 + 0.65 * f):
				var a: Vector3 = body.figure.mark(LIMBS[i][0]).global_position
				var b: Vector3 = body.figure.mark(LIMBS[i][1]).global_position
				_rng.seed = hash(i * 91 + _drawing())
				var off := Vector3(_rng.randf_range(-1, 1), 0.6, _rng.randf_range(-1, 1)).normalized() * 0.17
				_arc(a + off, b + off * 0.8, wide, 0.16, 300 + i, 4)
	var head: Vector3 = body.muzzle()
	var heart := _heart()
	for i in 4 if _own else 0: # low in her own view
		if _flickers(i + 340, 0.3 + 0.6 * f):
			var way: Vector3 = player.head.global_basis.x * (1.0 if i % 2 else -1.0)
			_arc(heart + way * 0.05, heart + way * (0.6 + 0.5 * f) + Vector3(0, 0.03 * i, 0), 0.010 + 0.006 * f, 0.10, 340 + i, 6)
	for i in 0 if _own else 3: # and to the hammer that lies by her
		if _flickers(i + 330, 0.35 + 0.6 * f):
			_arc(heart, head, wide * 1.3, 0.13, 330 + i, 7)
	# scrap comes over the ground to her, faster at the end
	for i in _swept.size():
		var it := _swept[i]
		var k := clampf((f * 1.25 - it.late * 0.25), 0.0, 1.0)
		k = k * k * 0.82
		var from: Vector3 = it.at
		_rng.seed = hash(i * 13 + int(stage.clock * 24.0))
		var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.6), _rng.randf_range(-1, 1)) * 0.03 * f
		var at := feet + from * (1.0 - k) + Vector3(0, 0.06 + 0.5 * k * k, 0) + shake
		stage.stuck(it.which, at, it.turn * Quaternion(Vector3.UP, k * 6.0 + shake.x * 8.0), it.size * minf(1.0, f * 8.0), Ink.ANKA_IRON, 0.3 + 0.7 * f)
		if i < 5 and not _own and _flickers(i + 350, 0.5 * f):
			_arc(at, heart, wide * 0.8, 0.10, 350 + i, 6)


## She could get up again if she fell now: the light in her chest jumps out of its ring.
func _burns() -> void:
	var at: Vector3 = body.heart()
	if at.distance_to(Vfx.stage.eye()) > 30.0:
		return
	var axes: Basis = body.figure.mark("chest").global_basis.orthonormalized()
	var far := clampf(at.distance_to(Vfx.stage.eye()) / 6.5, 1.0, 3.0) # grows sooner than the rest: it has to be read at 15 m
	for i in 5:
		if _flickers(i + 400, 0.6):
			_rng.seed = hash(i * 37 + _drawing())
			var a := _rng.randf() * TAU
			var out := axes * Vector3(cos(a), sin(a), -0.40)
			_arc(at + out * 0.05, at + out * _rng.randf_range(0.24, 0.38) * far, 0.026 * far, 0.18, 400 + i, 3)
