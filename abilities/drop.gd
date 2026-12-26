extends "res://abilities/ability.gd"
## Throws a bell onto a spot. The spot is found from the aim alone, on both sides. The server counts the
## wind-up from when it hears of the throw, so a slow connection never takes warning away from others.

const Ground := preload("res://abilities/ground.gd")

var reach := 0.0
var health := 0


func can_start(p: Node, c: RefCounted) -> bool:
	p.kit.spot = Ground.find(p.get_world_3d().direct_space_state, p.eye(), c.look_direction(), reach, thing_radius, thing_height, p.cart, c.tick - 1.0)
	if p.kit.spot != Vector3.INF and taken(p.things, p.kit.spot, thing_radius, c.tick):
		p.kit.spot = Vector3.INF
	return p.kit.spot != Vector3.INF


## Something a bell cannot be dropped on is under it (a kite peg).
static func taken(things: RefCounted, at: Vector3, radius: float, tick: int) -> bool:
	for t in things.all:
		if t.ability.no_bell and t.health > 0 and tick < t.gone and absf(at.y - t.pos.y) < 2.0 \
				and Vector2(at.x - t.pos.x, at.z - t.pos.z).length() < radius + t.ability.thing_radius:
			return true
	return false


## Until the bell is back: it can be broken early. `gone` is always known in time.
func over(p: Node, c: RefCounted) -> bool:
	for t in p.things.all:
		if t.owner == p.slot and t.slot == slot and t.lands <= c.tick and t.gone > c.tick - 30:
			return c.tick >= t.gone
	return false


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var t = p.things.add(p, slot, p.kit.spot, now, now + windup, now + windup + active, health + p.kit.mods.sturdy())
			server.acted.emit({ability = "drop", player = p.id, tick = c.tick, at = t.pos, lands = t.lands})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


## Warm Bell, a card: the crew heals under it.
func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var owner: Node = server.session().by_slot(t.owner)
	if not owner or not t.stands(server.now()) or owner.kit.mods.card("warm_bell") <= 0.0:
		return
	for q: Node in server.session().players.values():
		if q.crew == t.crew and q.alive and server.session().things.over(q.global_position, server.now()) == t:
			server.healing.offer(q, owner.kit.mods.card("warm_bell"), owner)
