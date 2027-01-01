extends "res://abilities/ability.gd"
## Sella's right click: every pod of hers swells for 0.45 s and pops, the big one, however young it is. What
## that does is in sella_pod.gd. A pod under a bell is shut off from her, unless she is under it too.

const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Pod := preload("res://abilities/sella_pod.gd")


func _init() -> void:
	title = "Harvest"
	attacks = true
	recover = 12
	wait = seconds(8.0)
	sound = "sella_harvest"
	sound_at_once = true
	refusal = "NO PODS"
	not_while = [Kit.ULTIMATE]


## The pods it would pop at `tick`.
func reach(p: Node, tick: int) -> Array:
	var pods: Ability = p.hero.abilities[Kit.WEAPON]
	var things: RefCounted = p.things
	var under: RefCounted = things.over(p.global_position, tick)
	return pods.pods(things, p.slot, tick).filter(func(t: RefCounted) -> bool:
		return things.over(Pod.place(t, tick)[0], tick) in [null, under])


func can_start(p: Node, c: RefCounted) -> bool:
	return not reach(p, c.tick).is_empty()


func usable(p: Node) -> bool:
	return not reach(p, p._tick).is_empty()


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.START:
		return
	var now: int = server.now()
	var due := reach(p, now)
	for t: RefCounted in due:
		p.hero.abilities[Kit.WEAPON].swell(p.things, t, now, true)
	server.acted.emit({ability = "harvest", player = p.id, tick = c.tick, pods = due.size()})
