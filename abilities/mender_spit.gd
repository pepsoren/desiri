extends "res://abilities/ability.gd"
## His left click: the creature on his shoulder spits. A slow heavy arc that hurts whoever it hits and nobody beside
## them. The server alone decides what it meets, see lob.gd; the thrower sees their own at once.

const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Lob := preload("res://abilities/lob.gd")
const State := preload("res://abilities/mender_state.gd")

const DAMAGE := 70
const SPEED := 34.0
const GRAVITY := 14.0
const RADIUS := 0.16
const REACH := 45.0
const REARS := 8 # ticks
const EVERY := 60

var news := "mender_spit"
var speed := SPEED
var gravity := GRAVITY
var reach := REACH


func _init() -> void:
	title = "Spit"
	windup = REARS
	recover = EVERY - REARS
	needs_view = true
	weapon = true
	world_look = "res://abilities/mender_view.gd"
	sound = "mender_spit" # rearing and spitting in one


func other_sounds() -> PackedStringArray:
	return ["mender_spit_hit", "mender_spit_wall", "mender_idle"]


func _make() -> Lob.Shot:
	var shot := Lob.Shot.new()
	shot.damage = DAMAGE
	shot.radius = RADIUS
	return shot


## Metres a second their gobs leave at, cards and all. Drawings and bots ask this.
func speed_of(p: Node) -> float:
	return speed * (1.0 + p.kit.mods.card("quick_gob") / 100.0)


## Metres wider than plain.
func wider(p: Node) -> float:
	return p.kit.mods.card("fat_gob") / 100.0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := _make()
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = eye
	shot.direction = c.look_direction()
	shot.speed = speed_of(p)
	shot.radius += wider(p)
	shot.gravity = gravity
	shot.reach = reach
	shot.launched = server.now()
	shot.born = c.tick
	shot.behind = server.now() - server.seen_by(p, c)
	shot.picture = server.cart_seen(c)
	shot.news = news
	server.flying.append(shot)
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell(news, [p.slot, c.tick, eye, shot.direction, shot.launched, shot.speed], others)
	server.acted.emit({ability = news + "_out", player = p.id, tick = c.tick, from = eye, way = shot.direction})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.told.emit(news, [p.slot, c.tick, eye, c.look_direction(), c.tick, speed_of(p)])
	return false


func shown(kit: RefCounted) -> int:
	return State.bits(kit) if slot == Kit.WEAPON else 0
