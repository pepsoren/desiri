extends "res://abilities/ability.gd"
## He plants the old sign and puts his ear to it. Every 0.3 s the server shows his crew where each enemy
## near by is walking, and tells every enemy near by that they are listened for. Still means hidden.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Reveals := preload("res://net/reveals.gd")

const PULSE := 18 # ticks
const SHOWN := 24 # how long one pulse stays on screen
const WALKING := 1.0 # metres a second: faster than this is heard

var reach := 0.0 # metres, flat, on any floor


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.grounded


## The same key again stops it; so does a stagger.
func over(p: Node, c: RefCounted) -> bool:
	return c.held(Command.ABILITY_1) and not p.kit.held >> slot & 1 or p.kit.status[Kit.SILENCE] > 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		server.acted.emit({ability = "listen", player = p.id, tick = c.tick})


func while_active(server: RefCounted, p: Node, c: RefCounted) -> void:
	if (active - p.kit.left[slot]) % PULSE != 0:
		return
	var session: Node = server.session()
	var now: int = server.now()
	var bell = session.things.over(p.global_position, c.tick)
	var heard := []
	for q: Node in session.players.values():
		if q.crew == p.crew or not q.alive or q.kit.under > 0:
			continue
		if Vector2(q.global_position.x - p.global_position.x, q.global_position.z - p.global_position.z).length() > reach + p.kit.mods.card("wide_ear"):
			continue
		session.reveals.tell(q.slot, Reveals.HEARD, SHOWN)
		# nothing goes into or out of a bell or a room that is shut off
		if session.things.over(q.global_position, c.tick) != bell or _shut(q.global_position):
			continue
		if q.grounded and (Vector2(q.velocity.x, q.velocity.z).length() > WALKING or server.landed_at(q) > now - PULSE):
			session.reveals.show(p.crew, q.slot, Reveals.RIPPLE, SHOWN)
			heard.append(q.id)
	server.acted.emit({ability = "pulse", player = p.id, tick = c.tick, heard = heard})


static func _shut(at: Vector3) -> bool:
	return MapData.kept(at)
