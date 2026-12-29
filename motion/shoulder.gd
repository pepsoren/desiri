extends RefCounted
## The player's own view steps out of their eyes and stands behind their left shoulder, so that they see
## themself do it; then it goes back in. What they aim at stays under the crosshair: the view is turned to
## where the line from their eyes ends. Only what is seen changes, shots are judged from the eyes as ever.

const Gun := preload("res://player/gun.gd")

const PLACE := Vector3(-1.12, 0.26, 1.85) # from the eyes, turned as they look
const OUT := 0.26 # seconds
const BACK := 0.20
const BALL := 0.22 # metres it keeps from a wall
const NEAREST := 3.5 # metres: the line is taken to end no nearer, or the view would squint

var stands := PLACE ## Where, for whoever wants it elsewhere: set it once.
var level := 0.0 ## How little of their looking up and down it goes along with: 0 all of it, 1 none. For whoever looks far up or down out there.
var back := BACK ## Seconds it takes to go in again.
var out := 0.0 ## 0 in their eyes, 1 all the way behind them.

var _reach := 1.0 # how much of the way there is room for
var _far := 20.0


## Every frame. True while it is out of their eyes.
func step(p: Node, want: bool, dt: float) -> bool:
	if not want and out <= 0.0:
		return false
	var camera: Camera3D = p.camera
	if out <= 0.0:
		_far = _end(p)
		_reach = 1.0
	out = move_toward(out, 1.0 if want else 0.0, dt / (OUT if want else back))
	if out <= 0.0:
		leave(camera)
		return false
	var k := out * out * (3.0 - 2.0 * out)
	var place := Basis(Vector3.RIGHT, -p.head.rotation.x * level) * stands * k
	# room: at once when something is in the way, slowly when it is gone
	var room := _room(p, place)
	_reach = room if room < _reach else move_toward(_reach, room, dt * 2.5)
	camera.position = place * _reach
	var far := _end(p)
	_far = exp(lerpf(log(_far), log(far), 1.0 - exp(-14.0 * dt)))
	var way := Vector3(0, 0, -_far) - camera.position
	camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
	camera.rotation.y = atan2(-way.x, -way.z)
	return true


static func leave(camera: Camera3D) -> void:
	camera.position = Vector3.ZERO
	camera.rotation.x = 0.0
	camera.rotation.y = 0.0


## How far off what they aim at is: the first enemy the line passes through, else the world.
func _end(p: Node) -> float:
	var eye: Vector3 = p.head.global_position
	var way: Vector3 = -p.head.global_basis.z
	var to := Gun.wall_point(p.get_world_3d().direct_space_state, eye, way, 90.0)
	var far := eye.distance_to(to)
	var cart: float = Session.cart.blocks(eye, to, p._tick) if Session.cart and Session.cart.is_here() else -1.0
	if cart > 0.0:
		far = cart
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and q.view.visible:
			var d := Gun.body_hit(eye, to, q.view.global_position, q.hero.body_radius, q.hero.body_height)
			if d >= 0.0:
				far = minf(far, d)
	return maxf(far, NEAREST)


## The share of the way to `place` that is free, sideways and up first, then back.
func _room(p: Node, place: Vector3) -> float:
	if place.length() < 0.01:
		return 1.0
	var from: Vector3 = p.head.global_position
	var to: Vector3 = p.head.global_basis.orthonormalized() * place
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = BALL
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = to
	q.collision_mask = Gun.WORLD_LAYER | MapData.ALL_BARRIERS
	var free: PackedFloat32Array = p.get_world_3d().direct_space_state.cast_motion(q)
	var share := free[0] if free else 1.0
	if Session.cart and Session.cart.is_here(): # no wall of the world's: it says itself what it stops
		var cart: float = Session.cart.blocks(from, from + to.normalized() * (to.length() + BALL), p._tick)
		if cart >= 0.0:
			share = minf(share, maxf(0.0, cart - BALL) / to.length())
	return share
