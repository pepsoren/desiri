extends "res://abilities/ability.gd"
## Reel (E). Pulls her to the hanging shot under her crosshair and uses it up. The pull itself is the
## player's (Player.pull); this picks the shot, on both machines alike.

const Shots := preload("res://abilities/ines_shots.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")

const REACH := 20.0 # metres from her eye, and what Long Reel adds
const AIM := 0.05235988 # radians, 3 degrees
const MIDDLE := 0.9 # metres: in the open her middle goes to the shot, near a floor her feet stay over it

var speed := 18.0
# At the end she swings on past the shot, the way she looks: a hop, not a second flight.
const SWING := 7.0 # metres a second along her look
const LIFT := 4.5 # and up, less when she looks down
const LIFT_MOST := 7.5


func _init() -> void:
	title = "Reel"
	windup = seconds(0.35)
	active = seconds(2.0) # while she flies; the pull ends it
	wait = seconds(10.0)
	free_hands = true
	refusal = "NO SHOT"
	sound = "ines_reel"


## The shot it would go to when looking `direction`: {at, born} or {}.
static func pick(p: Node, tick: int, direction: Vector3) -> Dictionary:
	var eye: Vector3 = p.eye()
	var best := {}
	var off := AIM + 0.00001
	for s: Dictionary in Shots.hanging(p, tick):
		var to: Vector3 = s.at - eye
		var angle := direction.angle_to(to)
		if to.length() <= REACH + p.kit.mods.card("long_reel") and angle < off and sees(p, eye, s.at, tick):
			best = s
			off = angle
	return best


## No wall, door or bell and not the cart between.
static func sees(p: Node, eye: Vector3, at: Vector3, tick: int) -> bool:
	if Ground.ray(p.get_world_3d().direct_space_state, eye, at) or p.cart and p.cart.blocks(eye, at, tick - 1.0) >= 0.0:
		return false
	for t in p.things.walls(tick):
		if Shape.cross_bell(eye, at, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return true


## Where her feet go for a shot at `at`.
static func feet(p: Node, at: Vector3) -> Vector3:
	var floor_hit := Ground.ray(p.get_world_3d().direct_space_state, at, at - Vector3(0, MIDDLE + 0.02, 0))
	var down: float = MIDDLE if not floor_hit else clampf(at.y - floor_hit.position.y - 0.02, 0.0, MIDDLE)
	return at - Vector3(0, down, 0)


func can_start(p: Node, c: RefCounted) -> bool:
	if p._is_held():
		return false
	var s := pick(p, c.tick, c.look_direction())
	if not s:
		return false
	var m := Shots.memo(p)
	m.reel = s.born
	m.reel_to = feet(p, s.at)
	return true


func over(p: Node, _c: RefCounted) -> bool:
	return not p.pulled()


func on_step(p: Node, c: RefCounted, moment: Moment) -> void:
	match moment:
		Moment.START:
			p.pull_to = Shots.memo(p).reel_to
			p.pull_speed = 0.0
		Moment.LAND:
			p.pull(p.pull_to, speed)
			Shots.used(p, c.tick, [Shots.memo(p).reel])
			p.ammo = mini(p.hero.gun.mag, p.ammo + int(p.kit.mods.card("loaded_reel")))
		Moment.BREAK:
			p.pull_off()
		Moment.END:
			p.pull_off()
			if not p._is_held():
				var way: Vector3 = c.look_direction() * SWING
				p.fling(Vector3(way.x, clampf(way.y * 0.5 + LIFT, 3.2, LIFT_MOST), way.z))


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	for t in Shots.live(p, c.tick):
		if t.lands == Shots.memo(p).reel:
			t.extra &= ~Shots.HANGING
			t.changed = server.now()
			server.acted.emit({ability = "reel", player = p.id, tick = c.tick, at = t.pos})
