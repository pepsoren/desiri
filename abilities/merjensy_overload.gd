extends "res://abilities/ability.gd"
## Overload (Q): the lamp nearest her crosshair flickers and whines, then bursts and is lost. Shooting it
## first defuses it. It hurts enemies and what is theirs, and needs a clear line from the lamp.

const Kit := preload("res://abilities/kit.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")

var reach := 30.0
var aim_deg := 5.0
var burst := 4.0 # metres
var damage := 90



## The lit lamp of hers nearest to where she looks, in sight, or null.
func pick(p: Node, eye: Vector3, direction: Vector3, tick: int) -> RefCounted:
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var best: RefCounted = null
	var angle := deg_to_rad(aim_deg)
	for t: RefCounted in lamps.lamps(p.things, p, tick):
		var middle: Vector3 = t.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)
		var to := middle - eye
		var a := direction.angle_to(to)
		if a <= angle and to.length() <= reach and Lamp.clear(space, p.things, eye, middle, tick):
			angle = a
			best = t
	return best


func can_start(p: Node, c: RefCounted) -> bool:
	var t := pick(p, p.eye(), c.look_direction(), c.tick)
	if not t:
		return false
	p.kit.memory[Lamp.TARGET] = (t.extra & 3) + 1
	return true


func why_not(_p: Node) -> String:
	return "NO LAMP"


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.START:
		server.acted.emit({ability = "overload", player = p.id, tick = c.tick, index = p.kit.memory[Lamp.TARGET] - 1})
	if moment != Moment.LAND:
		return
	var session: Node = server.session()
	var things: RefCounted = session.things
	var now: int = server.now()
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	var t: RefCounted = lamps.thing_of(things, p, p.kit.memory[Lamp.TARGET] - 1) if p.kit.memory[Lamp.TARGET] else null
	if not t or not lamps.lit(things, t, now): # broken, moved, picked up or put out under a bell
		server.acted.emit({ability = "burst", player = p.id, tick = c.tick, defused = true, hit = []})
		return
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var hit := []
	for q: Node in session.players.values():
		if q.crew != p.crew and q.alive and Lamp.reaches(space, things, t.pos, burst, q.global_position, now):
			hit.append(q.id)
			server.damage(q, damage, p.id, true)
	var objects := []
	for other: RefCounted in things.targets(p.crew, now) + things.walls(now):
		if other.crew == p.crew and other.ability.thing_foe(other) != p.crew or other.health <= 0:
			continue
		var shape: Dictionary = other.ability.thing_shape(other, now)
		if shape.is_empty():
			continue
		var from: Vector3 = t.pos + Vector3(0, Lamp.EYE, 0)
		var centre: Vector3 = shape.centre
		var to: Vector3 = centre
		to.y = clampf(from.y, centre.y - shape.height / 2.0 + 0.1, centre.y + shape.height / 2.0 - 0.1)
		var flat := Vector2(centre.x - t.pos.x, centre.z - t.pos.z).length()
		if flat - shape.radius > burst or absf(other.pos.y - t.pos.y) > Lamp.UP:
			continue
		to = to.move_toward(from, shape.radius + 0.02) # the line ends at its surface
		if Lamp.Ground.ray(space, from, to) or session.cart.blocks(from, to, now) >= 0.0:
			continue
		objects.append(other.id)
		server.hurt_thing(other, damage, p)
	things.set_extra(t, t.extra | Lamp.BURST, now)
	t.health = 0
	things.crack(t, now)
	t.changed = now
	server.acted.emit({ability = "burst", player = p.id, tick = c.tick, defused = false, hit = hit, objects = objects, at = t.pos})
