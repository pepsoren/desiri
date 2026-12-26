extends RefCounted
## The gun's rules: pure functions shared by the shooter's instant guess and the server's verdict.

const T := preload("res://sim/tuning.gd")
const WORLD_LAYER := 1
const RANGE := 100.0
const TICKS := 60
const FIRE_TICKS := int(TICKS / T.GUN_SHOTS_PER_SECOND)
const RELOAD_TICKS := int(TICKS * T.GUN_RELOAD)


## One hero's gun. The defaults are the basic one.
class Spec:
	var damage := T.GUN_DAMAGE
	var fire_ticks := FIRE_TICKS
	var mag := T.GUN_MAG
	var reload_ticks := RELOAD_TICKS
	var spread_deg := T.GUN_SPREAD_DEG
	var full_range := T.GUN_FULL_RANGE
	var falloff_range := T.GUN_FALLOFF_RANGE
	var min_scale := T.GUN_MIN_DAMAGE_SCALE
	var max_range := RANGE


## Same player and tick, same spread, so the shooter's tracer matches the server's shot.
static func spread(direction: Vector3, slot: int, tick: int, degrees := T.GUN_SPREAD_DEG) -> Vector3:
	var h := hash(Vector2i(slot, tick))
	var off := deg_to_rad(degrees) * sqrt((h & 0xFFFF) / 65535.0)
	var side := direction.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 0.0001 else side.normalized()
	return direction.rotated(side.rotated(direction, ((h >> 16) & 0xFFFF) / 65536.0 * TAU), off).normalized()


static func damage_at(distance: float, gun: Spec = null) -> int:
	gun = gun if gun else Spec.new()
	var f := clampf(inverse_lerp(gun.full_range, gun.falloff_range, distance), 0, 1)
	return roundi(gun.damage * lerpf(1.0, gun.min_scale, f))


## Where the world stops the shot: walls, and every tunnel door from either side.
static func wall_point(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, reach := RANGE) -> Vector3:
	var to := from + direction * reach
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER | MapData.ALL_BARRIERS)
	query.hit_from_inside = true # an eye in the thickness of a door shoots nothing
	var hit := space.intersect_ray(query)
	return hit.position if hit else to


## Metres along from->to at which it passes a body standing at `feet`, or -1. `to` is already cut off
## at the wall, so a body behind the wall is never touched.
static func body_hit(from: Vector3, to: Vector3, feet: Vector3, radius := T.PLAYER_RADIUS, height := T.PLAYER_HEIGHT) -> float:
	var near := Geometry3D.get_closest_points_between_segments(from, to, feet + Vector3(0, radius, 0), feet + Vector3(0, height - radius, 0))
	if near[0].distance_squared_to(near[1]) > radius * radius:
		return -1.0
	return from.distance_to(near[0])
