extends "res://abilities/ability.gd"
## A lump of rubble thrown in an arc. The server alone decides what it meets, see lob.gd; the thrower
## sees their own at once.

const Gun := preload("res://player/gun.gd")
const Lob := preload("res://abilities/lob.gd")

const RADIUS := 0.15

var damage := 0
var speed := 0.0 # metres a second
var gravity := 0.0
var reach := 0.0 # metres from the throw, in a straight line
var spread_deg := 0.0


func _init() -> void:
	needs_view = true
	weapon = true


func direction(p: Node, c: RefCounted) -> Vector3:
	return Gun.spread(c.look_direction(), p.slot, c.tick, spread_deg)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := Lob.Shot.new()
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = eye
	shot.direction = direction(p, c)
	shot.speed = speed
	shot.gravity = gravity
	shot.radius = RADIUS
	shot.reach = reach
	shot.damage = damage
	shot.launched = server.now()
	shot.born = c.tick
	shot.behind = server.now() - server.seen_by(p, c)
	shot.picture = server.cart_seen(c)
	shot.news = "rubble"
	server.flying.append(shot)
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell("rubble", [p.slot, c.tick, eye, shot.direction, shot.launched], others)
	server.acted.emit({ability = "rubble_throw", player = p.id, tick = c.tick, from = eye, way = shot.direction, asked = c.view})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.told.emit("rubble", [p.slot, c.tick, eye, direction(p, c), c.tick])
	return false
