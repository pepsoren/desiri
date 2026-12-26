extends "res://abilities/ability.gd"
## Every light (X, ultimate): for a while her planted lamps shine further and heal more (see
## merjensy_lamp.gd), and her crew sees enemies through walls near any of them and near her.

const Kit := preload("res://abilities/kit.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")

var sight := 18.0 # metres, from her and from each planted lamp
var tail := 30 # ticks an enemy stays outlined after leaving


func serve(server: RefCounted, p: Node) -> void:
	if p.kit.phase[slot] != Phase.ACTIVE or not p.alive:
		return
	var session: Node = server.session()
	var things: RefCounted = session.things
	var now: int = server.now()
	var lamps: Array = p.hero.abilities[Kit.TWO].lamps(things, p, now)
	for q: Node in session.players.values():
		if q.crew == p.crew or not q.alive or MapData.in_own_room(q.crew, q.global_position) or MapData.at_base(q.global_position, Lamp.BASE_X):
			continue # behind a barrier: nothing gets in
		var under: RefCounted = things.over(q.global_position, now)
		var seen: bool = q.global_position.distance_to(p.global_position) <= sight and things.over(p.global_position, now) == under
		for t: RefCounted in lamps:
			seen = seen or under == null and q.global_position.distance_to(t.pos) <= sight
		if seen:
			session.reveals.show(p.crew, q.slot, session.reveals.OUTLINE, tail)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND or moment == Moment.START or moment == Moment.END:
		server.acted.emit({ability = ["light_windup", "light", "light_over"][[Moment.START, Moment.LAND, Moment.END].find(moment)], player = p.id, tick = c.tick})


## Dying ends it.
func on_death(kit: RefCounted) -> void:
	if kit.phase[slot] == Phase.ACTIVE:
		kit.phase[slot] = Phase.READY
		kit.left[slot] = 0


func shown(kit: RefCounted) -> int:
	return 16 if kit.phase[slot] == Phase.ACTIVE else 0
