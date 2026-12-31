extends "res://vfx/kit.gd"
## Plays moments by name. One per game, made by abilities/things_view.gd.

const Feel := preload("res://ui/feel.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Gun := preload("res://player/gun.gd")

const BOOKS := ["people", "sunday", "ines", "merjensy", "koshen", "morra", "moda", "reva", "azza", "sella", "korda", "anka", "mender", "bali", "lejen"]
const LISTED := 60 # how many recent moments tests can read back
const ENDLESS := ["lejen_shade", "beam_touch", "step", "cart_rolls", "cart_ember", "blade_whirl", "dash_ghost", "rush_air", "dash_air", "rush_wisp", "azza_trail", "azza_light_trail", "azza_frost_mist", "azza_ember", "azza_black_windup",
		"sella_trail", "sella_breath", "sella_seed_windup", "sella_seed_drift", "sella_spore", "korda_rewind", "anka_run", "anka_drag", "mender_pulse", "mender_trail", "mender_paw", "mender_drip",
		"bali_wake", "bali_rise", "bali_gather", "bali_stuck", "lejen_dust", "lejen_glint"] # these come many times a second and are not listed

signal played(moment: String, at: Vector3, more: Dictionary) ## For sounds.

var recent: Array[String] = []
var _book := {} # moment -> Callable
var _keep := [] # the books
var _jolt := 0.0


func _ready() -> void:
	super()
	Vfx.stage = self
	for title: String in BOOKS:
		var book: RefCounted = load("res://vfx/book_%s.gd" % title).new()
		book.on = self
		_keep.append(book)
		for moment: String in book.MOMENTS:
			_book[moment] = Callable(book, moment)


func _exit_tree() -> void:
	if Vfx.stage == self:
		Vfx.stage = null


## Draws `moment` at `at`. `more` says what it needs: way, side (crew colour), size, own (one's own eyes), ...
func play(moment: String, at: Vector3, more := {}) -> void:
	if off:
		return
	played.emit(moment, at, more)
	if moment not in ENDLESS:
		recent.append(moment)
		if recent.size() > LISTED:
			recent.pop_front()
	if _book.has(moment):
		_book[moment].call(at, more)
	else:
		push_warning("no such moment: " + moment)


func knows(moment: String) -> bool:
	return _book.has(moment)


func moments() -> Array:
	return _book.keys()


# ---- groups of pieces that many moments share

## How much larger a blow is drawn far off, so that it can still be read there.
func far_big(at: Vector3) -> float:
	return clampf(at.distance_to(eye()) / 13.0, 1.0, 2.2)


## A light close to one's own eyes would bleach the hands.
func flash(at: Vector3, color: Color, energy: float, far: float, life: float) -> void:
	if not Vfx.reduced and not Feel.calm and Vfx.share > 0.5:
		super(at, color, energy * clampf((at.distance_to(eye()) - 0.8) / 5.0, 0.0, 1.0), far, life)


## The view jolts for something heavy near by; aiming is not moved.
func jolt(at: Vector3, strength: float, far := 12.0) -> void:
	if not Vfx.reduced:
		_jolt = maxf(_jolt, strength * clampf(1.0 - at.distance_to(eye()) / far, 0.0, 1.0))


func _process(dt: float) -> void:
	super(dt)
	if _jolt > 0.0 and Session.local:
		_jolt = move_toward(_jolt, 0.0, dt * maxf(0.12, _jolt * 7.0))
		var c: Camera3D = Session.local.camera
		c.h_offset = sin(clock * 61.0) * 0.05 * _jolt * Feel.shake
		c.v_offset = sin(clock * 73.0 + 1.0) * 0.07 * _jolt * Feel.shake


func eye() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3.ZERO


## Where a shot of `p` leaves the gun that is drawn.
func muzzle(p: Node, from: Vector3, to: Vector3) -> Vector3:
	var look: Node = p.look_node()
	if look and look.has_method("muzzle") and look.is_node_ready():
		return look.muzzle()
	var body: Variant = look.get("_body") if look else null
	if body is Node and body.has_method("muzzle") and body.is_node_ready():
		return body.muzzle()
	if p.is_local:
		return p.camera.global_transform * Vector3(0.2, -0.17, -1.0)
	return from + (to - from).normalized() * 0.9 - Vector3(0, 0.2, 0)


## Where the `many` guns of `p` leave theirs, `at` being the usual place: his look says it (muzzles()), or else they are
## to both sides of that one.
func muzzles(p: Node, at: Vector3, many: int, own := false) -> Array[Vector3]:
	var look: Node = p.look_node()
	if look and look.has_method("muzzles") and look.is_node_ready():
		var said: Array[Vector3] = look.muzzles()
		if said.size() >= many:
			return said
	var turn: Basis = p.camera.global_basis if own else p.view.global_basis
	var out: Array[Vector3] = []
	for i in many:
		var aside := i - (many - 1) / 2.0
		out.append(at + turn.x * aside * (0.24 if own else 0.42) - turn.y * absf(aside) * (0.02 if own else 0.12))
	return out


## The floor below `at`, or `at` itself lowered by `else_`.
func floor_at(at: Vector3, deep := 4.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, deep, 0), Gun.WORLD_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else at


static func around(way: Vector3, wide: float) -> Vector3:
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	return (way + off * wide).normalized()


## Smoke rolling out: lumps with a lit and a dark side.
func puffs(at: Vector3, n: int, wide: float, size: float, life: float, color: Color, out := 1.5, up := 0.6) -> void:
	n = Vfx.some(n)
	for i in n:
		var a := (i + randf() * 0.7) * TAU / n
		var way := Vector3(cos(a), 0, sin(a))
		var s := size * randf_range(0.7, 1.2)
		bit(PUFF + i % 2, at + way * wide * randf_range(0.5, 1.0) + Vector3(0, s * 0.3, 0), way * out * randf_range(0.6, 1.2) + Vector3(0, up * randf_range(0.5, 1.2), 0),
				Vector2(s * 0.45, s), life * randf_range(0.75, 1.1), color, 0.0, {drag = 2.6, spin = 0.5})


## Hard slivers thrown from a point, along `way` or all round when it is zero.
func slivers(at: Vector3, way: Vector3, n: int, speed: float, size: float, life: float, color: Color, heat := 0.6, wide := 0.6, pull := 6.0) -> void:
	for i in Vfx.some(n):
		var v := around(way, wide if way != Vector3.ZERO else 1.0) * speed * randf_range(0.45, 1.1)
		bit(NEEDLE, at + v * 0.02, v, Vector2(size, size * 0.35), life * randf_range(0.6, 1.1), color, heat, {lie = ALONG, long = 4.5, drag = 5.0, pull = pull})


## Stones thrown up from the floor.
func rubble(at: Vector3, n: int, size: float, speed: float, color: Color, floor_y: float, wide := 0.6, more := {}) -> void:
	for i in Vfx.some(n):
		var way := around(more.get("way", Vector3.UP), wide)
		chunk(at + way * size, way * speed * randf_range(0.5, 1.15), size * randf_range(0.5, 1.25), randf_range(0.9, 1.6), color, floor_y, more)


## A short hard star, then nothing: the moment of a hit.
func pop(at: Vector3, size: float, color: Color, life := 0.12, cell := BURST) -> void:
	size *= far_big(at)
	bit(cell, at, Vector3.ZERO, Vector2(size * 0.55, size), life, color, 1.0)


## A hoop on the ground running outward to `radius`.
func hoop(at: Vector3, radius: float, life: float, tint: Color, crew := Color(1, 1, 1, 0), late := 0.0) -> void:
	mark(SOUND, at, radius, life, {tint = tint, crew = crew}, func(p: Piece, f: float) -> void:
		p.put("fill", 1.0 - (1.0 - f) ** 2.4), late)


## A sheet standing round `at` that grows from `from` to `to` metres (x: wide, y: high).
func blast(form: String, at: Vector3, from: Vector2, to: Vector2, life: float, set_: Dictionary, late := 0.0) -> void:
	sheet(form, Transform3D(Basis.IDENTITY, at), life, set_, func(p: Piece, f: float) -> void:
		var s := from.lerp(to, 1.0 - (1.0 - f) ** 2.6)
		p.at(Transform3D(Basis.from_scale(Vector3(s.x, s.y, s.x)), at)), late)
