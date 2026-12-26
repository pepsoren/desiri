extends RefCounted
## What lasts round Morra: the ground her kite heals, the air under it, the line singing, the ride.
## heroes/morra_look.gd says how the kite is every frame.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Kit := preload("res://vfx/kit.gd")

var side := Color.WHITE
var _circle: Kit.Piece
var _cast: Kit.Piece
var _size := 0.0
var _next := 0.0
var _hum := 0.0
var _was := -1
var _health := -1
var _ult := false
var _hauls := 0
var _riding := false


func drop() -> void:
	if is_instance_valid(Vfx.stage):
		for p: Kit.Piece in [_circle, _cast]:
			if p:
				p.let_go(Vfx.stage.clock)
	_circle = null
	_cast = null


## The kite: where, how (abilities/morra_kite.gd), with `floor_` below it; `radius` it heals, 0 none.
func kite(at: Vector3, floor_: Vector3, how: Dictionary, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage:
		return
	var more := {"side": side, "own": how.own}
	if _was >= 0 and how.mode != _was:
		if how.mode == how.DOWN:
			Vfx.play("kite_down", at, more)
		elif how.mode == how.FOLDED:
			Vfx.play("kite_folds", at, more)
		elif _was in [how.DOWN, how.FOLDED]:
			Vfx.play("kite_open", at, more)
	if _health >= 0 and how.health < _health and how.mode != how.DOWN and how.ult == _ult:
		Vfx.play("kite_hit", at + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.3, 0.3)), more)
	if how.ult and not _ult and _was >= 0:
		more.size = how.radius
		more.top = at
		Vfx.play("cloth", floor_, more)
	if _ult and not how.ult and how.mode != how.DOWN:
		Vfx.play("cloth_over", at, more)
	_was = how.mode
	_health = how.health
	_ult = how.ult
	var radius: float = how.radius
	if radius <= 0.0:
		if _circle:
			_circle.let_go(stage.clock, 0.2)
			_circle = null
		return
	if _circle == null:
		_circle = stage.mark(Kit.GOOD, floor_, radius, 0.0, {"tint": Ink.MORRA, "crew": side})
		_size = radius * 0.3
	_size = lerpf(_size, radius, minf(1.0, dt * 9.0))
	_circle.at(Kit.flat(floor_, _size))
	_circle.put("radius", _size)
	# the good air comes down in curls and falls as light
	_next -= dt
	if _next <= 0.0 and at.distance_to(Vfx.stage.eye()) < 45.0:
		_next = 0.10 if how.ult else 0.17
		var a := randf() * TAU
		var r := sqrt(randf()) * radius * 0.9
		var high := maxf(1.0, at.y - floor_.y)
		var from := floor_ + Vector3(cos(a) * r, high * randf_range(0.3, 0.8), sin(a) * r)
		stage.bit(Kit.DROP, from, Vector3(0, -1.3, 0), Vector2(0.03, 0.08), 0.9, Ink.MORRA, 0.9, {"lie": Kit.ALONG, "long": 2.2})
		if randf() < 0.30:
			stage.bit(Kit.CURL, floor_ + Vector3(cos(a), 0, sin(a)) * radius * 0.8 + Vector3(0, 0.25, 0), Vector3(-sin(a), 0.15, cos(a)) * 2.2, Vector2(0.3, 0.7), 0.7, Ink.CLOTH, 0.15, {"spin": 0.9})


## Full cloth on its way: 0..1, below 0 not.
func call_cloth(share: float, at: Vector3, floor_: Vector3, reach: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage:
		return
	if share < 0.0:
		_hauls = 0
		if _cast:
			_cast.let_go(stage.clock, 0.2)
			_cast = null
		return
	if _cast == null:
		_cast = stage.mark(Kit.AREA, floor_, reach, 0.0, {"tint": Ink.MORRA, "crew": side})
	_cast.at(Kit.flat(floor_, reach))
	_cast.put("fill", share)
	if int(share * 6.0) >= _hauls:
		_hauls += 1
		Vfx.play("cloth_wind", floor_, {"side": side, "top": at, "share": share})


## A pulse runs up the line to the kite now and then: it gathers. charge 0..1
func line(from: Vector3, to: Vector3, charge: float, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage or charge <= 0.02:
		return
	_hum = fmod(_hum + dt * (0.7 + 1.6 * charge), 1.0)
	var p := to.lerp(from, _hum) # it comes down to her
	stage.still(Kit.STAR, p, minf(0.13 + 0.12 * charge, p.distance_to(Vfx.stage.eye()) * 0.06), Ink.MORRA, 1.0, fmod(stage.clock * 1.5, 1.0))


## Wind past her on the way up and while she hangs there.
func ride(at: Vector3, moving: bool, own: bool, dt: float) -> void:
	var stage: Kit = Vfx.stage
	if not stage:
		return
	if randf() < dt * (34.0 if moving else 9.0):
		var a := randf() * TAU
		var r := randf_range(1.5, 2.2) if own else randf_range(0.4, 0.9)
		var p := at + Vector3(cos(a) * r, randf_range(0.2, 2.2), sin(a) * r)
		if moving:
			stage.strip(p + Vector3(0, 1.4, 0), p - Vector3(0, 1.6, 0), Vector2(0.02, 0.12), 0.3, Ink.CLOTH if randf() < 0.6 else Ink.MORRA, 0.4)
		else:
			stage.bit(Kit.CURL, p, Vector3(-sin(a), 0.1, cos(a)) * 1.5, Vector2(0.2, 0.45), 0.6, Ink.CLOTH, 0.2, {"spin": 1.0})
