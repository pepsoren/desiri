extends RefCounted
## Where something can be put down. Only the map and the cart count, never people, so the owner's machine
## and the server always find the same spot for the same aim.

const Gun := preload("res://player/gun.gd")
const Cart := preload("res://sim/cart.gd")

const MASK := Gun.WORLD_LAYER | MapData.ALL_BARRIERS
const CART_ROOM := 0.2 # metres kept free between it and the cart, which would crack it
const MARGIN := 0.1 # metres kept free around it
const LEVEL := 0.9 # metres its edge may stand above or below its middle
const TRIES := 6
const DOOR_ROOM := 2.0 # nothing this close to a base or tunnel door: a bell and someone walking past it
const SPAWN_ROOM := 3.0 # or to a place where people appear

static var _zones: Array[AABB] = [] # of the map that was up at `_edition`
static var _edition := -1


## What is in the way of a throw or a blow: walls, and every crew's tunnel doors. With `from_inside` also
## when `from` is within one, as the eye of someone in a doorway can be.
static func ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, from_inside := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, MASK)
	query.hit_from_inside = from_inside
	return space.intersect_ray(query)


## The floor point for a round thing of `radius` and `height` thrown from `eye` along `direction`,
## at most `reach` metres off (flat). Vector3.INF if there is no room for it.
## `cart` as it was at `time` is in the way like a wall, and nothing is put down on it.
static func find(space: PhysicsDirectSpaceState3D, eye: Vector3, direction: Vector3, reach: float, radius: float, height: float, cart: Cart = null, time := 0.0) -> Vector3:
	var flat := Vector2(direction.x, direction.z).length()
	var length := minf(reach / maxf(flat, 0.001), 40.0)
	var hit := ray(space, eye, eye + direction * length, true)
	var at := eye + direction * length
	var room := radius
	var met: Array = cart.meet(eye, hit.position if hit else at, time) if cart else [-1.0]
	if met[0] >= 0.0:
		hit = {position = eye + direction * met[0], normal = met[1]}
		room += CART_ROOM + 0.05
	if hit:
		var out: Vector3 = hit.normal
		at = hit.position + out * 0.05
		if out.y < 0.7: # a wall: in front of it
			at += Vector3(out.x, 0, out.z).normalized() * room
	at = _floor(space, at)
	for i in TRIES:
		if at == Vector3.INF:
			return at
		var push := _crowded(space, at, radius)
		if push == Vector3.ZERO:
			break
		if i == TRIES - 1:
			return Vector3.INF
		var next := at + push
		if ray(space, at + Vector3(0, 0.6, 0), next + Vector3(0, 0.6, 0)):
			return Vector3.INF
		at = _floor(space, next)
	if closed(at) or Vector2(at.x - eye.x, at.z - eye.z).length() > reach + radius:
		return Vector3.INF
	if cart and cart.covers(at, radius + CART_ROOM, height, time):
		return Vector3.INF
	# nothing may stick into it, from its middle up
	var shape := CylinderShape3D.new()
	var low := minf(LEVEL, height / 2.0) # a low thing is checked from its own middle
	shape.radius = radius
	shape.height = height - low
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at + Vector3(0, low + shape.height / 2.0, 0)
	query.collision_mask = MASK
	if space.intersect_shape(query, 1):
		return Vector3.INF
	# and it must be in the open as seen from the thrower, not behind a wall
	if ray(space, eye, at + Vector3(0, 0.6, 0)) and ray(space, eye, at + Vector3(0, height - 0.1, 0)):
		return Vector3.INF
	return at


static func _floor(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var hit := ray(space, at + Vector3(0, 0.02, 0), at + Vector3(0, -12, 0))
	return hit.position if hit and hit.normal.y > 0.7 else Vector3.INF


## Which way to move to get clear of walls and edges, zero if it is fine here.
static func _crowded(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float) -> Vector3:
	var push := Vector3.ZERO
	var need := radius + MARGIN
	for i in 12:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0)
		for y: float in [LEVEL, 1.7]:
			var hit := ray(space, at + Vector3(0, y, 0), at + Vector3(0, y, 0) + way * need)
			if hit and hit.normal.y < 0.7:
				var room: float = need - Vector2(hit.position.x - at.x, hit.position.z - at.z).length() + 0.02
				if room > push.dot(-way):
					push -= way * (room - maxf(0.0, push.dot(-way)))
				break
		var under := ray(space, at + Vector3(0, LEVEL, 0) + way * radius, at + Vector3(0, -LEVEL, 0) + way * radius)
		if not under:
			push -= way * 0.35
	push.y = 0
	return push


## In a tunnel room or too close to a door or a place where people appear: a bell there could shut a crew in.
static func closed(at: Vector3) -> bool:
	if _edition != MapData.edition:
		_edition = MapData.edition
		_find_zones()
	for z in _zones:
		if z.has_point(at):
			return true
	return MapData.room_of(0, at) >= 0 or MapData.room_of(1, at) >= 0


static func _find_zones() -> void:
	_zones.clear()
	for d in MapData.doors() + MapData.barriers():
		_zones.append((d.box as AABB).grow(DOOR_ROOM))
	for crew in 2:
		var spots := Array(MapData.base_spawns(crew))
		for room in 2:
			spots.append_array(Array(MapData.tunnel_spots(crew, room)))
			for d in MapData.room_doors(crew, room):
				spots.append(d.out)
		for p: Vector3 in spots:
			_zones.append(AABB(p, Vector3.ZERO).grow(SPAWN_ROOM))
