extends "res://abilities/ability.gd"
## Moda's ultimate (E): he roars, and he and the friends who can hear him get health on top of full, and
## run, attack and reload faster for a while. One Thing per friend: `extra` says who (slot, and which of
## their lives), `health` is what is left of the extra health.

const Player := preload("res://player/player.gd")

const REACH := 15.0 # metres
const EXTRA := 75 # health
const FASTER := 0.2 # running, attacks and reloads
const LASTS := 480 # ticks, 8 s


func _init() -> void:
	title = "Rally"
	windup = seconds(1.2)
	cost = seconds(150)
	windup_holds_fire = true
	sound = "moda_rally_roar"
	thing_view = "res://abilities/moda_view.gd"


static func who(p: Node) -> int:
	return p.slot | p.life << 8


## The Thing that rallies `p` at `tick`, or null.
static func on(things: RefCounted, p: Node, tick: int) -> RefCounted:
	for t in things.all:
		if t.extra == who(p) and t.ability.get_script() == preload("res://abilities/moda_rally.gd") and t.stands(tick) and t.crew == p.crew:
			return t
	return null


## Those it would reach: him, and friends within REACH that no bell is between. Walls do not matter.
static func hearers(p: Node, tick: int) -> Array:
	var things: RefCounted = p.things
	var shut: RefCounted = things.over(p.global_position, tick)
	var room := MapData.room_of(p.crew, p.global_position)
	return Session.players.values().filter(func(q: Player) -> bool:
		if q == p:
			return true
		if q.crew != p.crew or not q.alive or q.global_position.distance_to(p.global_position) > REACH:
			return false
		var theirs := MapData.room_of(q.crew, q.global_position)
		return things.over(q.global_position, tick) == shut and (theirs < 0 or theirs == room))


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var now: int = server.now()
	var lands: int = now + p.things.notice
	var reached := []
	for q: Node in hearers(p, c.tick):
		for had: RefCounted in p.things.all: # a second one replaces the first: never twice the health
			if had.ability == self and had.extra == who(q):
				p.things.crack(had, now) # gone as the new one lands
		var t = p.things.add(p, slot, q.global_position, now, lands, lands + LASTS + p.kit.mods.card_ticks("long_roar"), EXTRA + roundi(p.kit.mods.card("thick_skin")))
		t.extra = who(q)
		reached.append(q.id)
	server.acted.emit({ability = "rally", player = p.id, tick = c.tick, reached = reached})


func touch(t: RefCounted, p: Node, c: RefCounted, _last: int) -> void:
	if t.crew == p.crew and t.extra == who(p) and t.stands(c.tick):
		p.kit.hurry = maxf(p.kit.hurry, FASTER)
		p.kit.quick = maxf(p.kit.quick, FASTER)


func soaks(server: RefCounted, t: RefCounted, p: Node, amount: float) -> float:
	if t.crew != p.crew or t.extra != who(p) or t.health <= 0 or amount <= 0.0:
		return 0.0
	var took := mini(t.health, ceili(amount))
	t.health -= took # not Things.hurt(): with none left it goes on making them fast
	t.changed = server.now()
	return minf(amount, took)


func extra_health(t: RefCounted, p: Node, tick: int) -> int:
	return t.health if t.crew == p.crew and t.extra == who(p) and t.stands(tick) else 0
