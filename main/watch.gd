extends Node3D
## What you see while you are down: a moment where you fell, then over the shoulder of one of your crew who still
## stands, until you are back. The mouse looks round them, attack and the first ability change who it is. The cart is
## one of them, and the only one when nobody else is left. Only what your crew sees anyway is there to be seen.

const Player := preload("res://player/player.gd")
const Binds := preload("res://player/binds.gd")
const Gun := preload("res://player/gun.gd")
const Cart := preload("res://sim/cart.gd")

const WAIT := 1.5 ## Seconds you stay where you fell.
const PLACE := Vector3(0.55, 0.15, 3.3) # from over their head, turned as you look
const BALL := 0.25 # metres it keeps from a wall
const LEFT_ALONE := 1.6 # seconds without a touch of the mouse until it goes behind them again
const LAST_LOOK := 0.6 # seconds it stays with one who falls

var game: Node
var ui: Node # its hud comes after this
var cart: Node3D

var on := false
var at: Player ## Who is watched, null for the cart.
var camera := Camera3D.new()
var fresh := 0.0 ## 1 at the moment the picture changes, fading.

var _down := 0.0
var _yaw := 0.0
var _pitch := -0.15
var _hand := Vector2.ZERO # where the mouse had it a frame ago
var _still := 99.0 # seconds since it moved
var _from := Vector3.ZERO # what it turns about
var _room := 1.0
var _gone := 0.0


func _ready() -> void:
	process_priority = 50 # after everybody has been put where they are drawn
	add_child(camera)


func _process(dt: float) -> void:
	var me: Player = Session.local
	fresh = move_toward(fresh, 0.0, dt / 0.3)
	if not me or me.alive or not _allowed(me):
		_down = 0.0
		_end()
		return
	_down += dt
	if _down < WAIT:
		return
	if not on:
		_begin(me)
	_choose(me, dt)
	_turn(me, dt)
	_put(dt)


func _allowed(me: Player) -> bool:
	if game.practice or not game.state.get("phase", -1) in [RoundRules.Phase.PLAY, RoundRules.Phase.RESULT]:
		return false
	var own := me.look_node()
	return not (own and own.has_method("gets_up") and own.gets_up())


func _begin(me: Player) -> void:
	on = true
	camera.fov = me.camera.fov
	camera.near = 0.05
	camera.far = me.camera.far
	camera.make_current()
	_hand = me.look
	ui.hud.watch = self
	var near := INF
	at = null
	for q in _crew(me):
		var far: float = q.view.global_position.distance_to(me.view.global_position)
		if far < near:
			near = far
			at = q
	_to(at)


func _end() -> void:
	if not on:
		return
	on = false
	at = null
	ui.hud.watch = null
	if Session.local and is_instance_valid(Session.local.camera):
		Session.local.camera.make_current()


## Those of your crew who stand, in the order of their places.
func _crew(me: Player) -> Array[Player]:
	var out: Array[Player] = []
	for q: Player in Session.players.values():
		if q != me and q.crew == me.crew and q.alive and q.track.alive:
			out.append(q)
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.slot < b.slot)
	return out


func _choose(me: Player, dt: float) -> void:
	var crew := _crew(me)
	if at and (not is_instance_valid(at) or not at in crew):
		_gone += dt
		if not is_instance_valid(at) or _gone > LAST_LOOK:
			_to(crew[0] if crew else null)
	var by := 0
	if Session.keyboard and Session.keyboard.enabled:
		by = int(Input.is_action_just_pressed("fire")) - int(Input.is_action_just_pressed(Binds.PLACES[1]))
	if by:
		var all: Array = crew.duplicate()
		all.append(null) # the cart
		_to(all[posmod(all.find(at) + by, all.size())])


func _to(who: Player) -> void:
	at = who
	_gone = 0.0
	_still = 99.0
	fresh = 1.0
	_from = _middle()
	_yaw = _behind()
	_pitch = -0.15
	_room = 1.0


func _middle() -> Vector3:
	if at and is_instance_valid(at):
		return at.view.global_position + Vector3(0, at.hero.body_height + 0.05, 0)
	return cart.global_position + Vector3(0, 2.6, 0)


func _behind() -> float:
	if at and is_instance_valid(at):
		return at.view.rotation.y
	var way := -cart.global_basis.z
	return atan2(-way.x, -way.z)


func _turn(me: Player, dt: float) -> void:
	var by := Vector2(wrapf(me.look.x - _hand.x, -PI, PI), me.look.y - _hand.y)
	_hand = me.look
	if by.length() > 0.0001:
		_still = 0.0
	_still += dt
	_yaw = wrapf(_yaw + by.x, -PI, PI)
	_pitch = clampf(_pitch + by.y, -1.1, 0.6)
	if _still > LEFT_ALONE:
		var pull := 1.0 - exp(-3.2 * dt)
		_yaw = lerp_angle(_yaw, _behind(), pull)
		_pitch = lerpf(_pitch, -0.15, pull)


func _put(dt: float) -> void:
	var middle := _middle()
	_from = middle if _from.distance_to(middle) > 6.0 else _from.lerp(middle, 1.0 - exp(-16.0 * dt))
	var turned := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	var place := turned * (PLACE if at else PLACE * Vector3(0, 1, 1.9))
	var room := _clear(_from, place)
	_room = room if room < _room else move_toward(_room, room, dt * 2.0)
	camera.global_transform = Transform3D(turned, _from + place * _room)


## How much of the way back there is room for.
func _clear(from: Vector3, way: Vector3) -> float:
	var far := way.length()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * (1.0 + BALL / far), Gun.WORLD_LAYER | MapData.ALL_BARRIERS | (Cart.LAYER if at else 0)))
	return clampf((from.distance_to(hit.position) - BALL) / far, 0.08, 1.0) if hit else 1.0
