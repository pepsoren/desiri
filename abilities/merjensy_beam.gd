extends "res://abilities/ability.gd"
## Merjensy's beam (left mouse): instant, no spread, no reload. While held it hits every 0.1 s, rewound
## like a shot. Held on one of her own lamps it feeds it instead and does no damage.

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")
const Gun := preload("res://player/gun.gd")
const Aim := preload("res://abilities/aim.gd")
const Shape := preload("res://abilities/shape.gd")
const Things := preload("res://abilities/things.gd")
const Cart := preload("res://sim/cart.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")

const FEED_RADIUS := 0.5 # how near the beam has to pass a lamp to feed it

var reach := 18.0 # metres on enemies
var feed_reach := 30.0
var damage := 9


func _init() -> void:
	every_command = true


## What the beam from `eye` along `direction` meets: {d, what: "lamp" (her own, to feed), "thing" (an
## enemy's), "body", "bell", "ring", "magnet", "cart", "" (nothing or a wall), who}. Lamps are not covered by a ring.
## The server judges others where the shooter saw them, at `seen`; a client by what is on its screen.
func meet(session: Node, p: Node, eye: Vector3, direction: Vector3, tick: int, seen: float, picture: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var end := Gun.wall_point(space, eye, direction)
	if eye.distance_to(end) > feed_reach:
		end = eye + direction * feed_reach
	var shield := Aim.stop(session, p, eye, end, tick, seen, picture, false)
	var body_d := INF
	var body: Node = null
	for q: Node in session.players.values():
		if q.crew == p.crew or not q.alive:
			continue
		var feet: Vector3
		if session.server:
			if not q.track.sample(seen) or not q.track.alive or q.track.life != q.life:
				continue
			feet = q.track.pos
		else:
			if not q.view.visible:
				continue
			feet = q.global_position
		var d := Gun.body_hit(eye, end, feet, q.hero.body_radius, q.hero.body_height)
		if d >= 0.0 and d <= reach and d < body_d:
			body_d = d
			body = q
	var thing := Aim.thing(session, p, eye, end, tick, seen, picture)
	if thing[0] > reach:
		thing = [INF, null]
	var lamp_d := INF
	var lamp: RefCounted = null
	var ability: RefCounted = p.hero.abilities[Kit.TWO]
	for t: RefCounted in ability.lamps(session.things, p, tick):
		var d: float = Things.meets(eye, end, {"centre": t.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0), "radius": FEED_RADIUS, "height": Lamp.HEIGHT + 0.3})
		if d >= 0.0 and d < lamp_d and _open(session, eye, eye + direction * d, tick, picture) and session.things.screen(p.crew, eye, eye + direction * d, tick, picture)[1] == null:
			lamp_d = d
			lamp = t
	if lamp and lamp_d < body_d and lamp_d < thing[0]:
		return {"d": lamp_d, "what": "lamp", "who": lamp}
	if thing[1] and thing[0] < body_d:
		return {"d": thing[0], "what": "thing", "who": thing[1]}
	if body and body_d < shield[0]:
		return {"d": body_d, "what": "body", "who": body}
	if shield[0] < INF:
		return {"d": shield[0], "what": shield[1], "who": shield[2]}
	return {"d": eye.distance_to(end), "what": "", "who": null}


func _open(session: Node, from: Vector3, to: Vector3, tick: int, picture: float) -> bool:
	if session.cart.blocks(from, to, picture) >= 0.0:
		return false
	for t: RefCounted in session.things.walls(tick):
		if Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return true


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.START:
		return
	var seen: float = server.seen_by(p, c)
	var m := meet(server.session(), p, eye, c.look_direction(), maxi(c.tick, server.now() - server.MAX_REWIND), seen, server.cart_seen(c))
	var hit := 0
	match m.what:
		"body":
			hit = m.who.id
			server.damage(m.who, damage, p.id, false, true)
		"thing", "bell", "screen":
			hit = m.who.id
			server.hurt_thing(m.who, damage, p)
		"ring":
			m.who.kit.earn(damage * m.who.hero.charge_per_stopped)
		"magnet":
			server.caught(m.who, damage, p, eye)
	server.acted.emit({ability = "beam", player = p.id, tick = c.tick, asked = c.view, used = seen, what = m.what, hit = hit, d = m.d})


## Feeding is judged on every command, so it starts and ends with the trigger.
func on_command(server: RefCounted, p: Node, c: RefCounted, eye: Vector3) -> void:
	var at: int = p.kit.phase[slot]
	if not c.held(Command.FIRE) or at != Phase.ACTIVE and at != Phase.RECOVER or Lamp.count(p.kit, Lamp.OUT) == 0:
		return
	var m := meet(server.session(), p, eye, c.look_direction(), maxi(c.tick, server.now() - server.MAX_REWIND), server.seen_by(p, c), server.cart_seen(c))
	if m.what == "lamp":
		m.who.mark = server.now() + Lamp.FEED_TAIL


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment != Moment.START:
		return false
	return meet(session, p, eye, c.look_direction(), c.tick, c.view, Cart.picture(c)).what in ["body", "thing", "bell", "screen"]
