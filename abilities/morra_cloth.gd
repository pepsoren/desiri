extends "res://abilities/ability.gd"
## Full cloth: the kite opens out to a circle of nine metres, takes more shooting and shelters those under
## it. What that does is in morra_kite.gd; this is the key, the wind-up and the eight seconds.

const Kite := preload("res://abilities/morra_kite.gd")


func _init() -> void:
	title = "Full cloth"
	windup = seconds(1.5)
	sound = "sail_crack"
	sound_everywhere = true
	active = seconds(8.0)
	cost = seconds(150.0)
	free_hands = true


func _full(p: Node, tick: int) -> bool:
	var t := Kite.kite(p.things, p.slot, tick)
	return t != null and t.health > 0 and Kite.mode(t) == Kite.FULL


func usable(p: Node) -> bool:
	return _full(p, p._tick)


func can_start(p: Node, c: RefCounted) -> bool:
	return _full(p, c.tick)


func why_not(_p: Node) -> String:
	return "NO SKY"


## Shot down, and it is over.
func over(p: Node, c: RefCounted) -> bool:
	var t := Kite.kite(p.things, p.slot, c.tick)
	return t != null and t.health <= 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var t := Kite.kite(p.things, p.slot, server.now())
	if not t or t.health <= 0: # shot down while she called for it: half is left
		p.kit.charge = cost / 2
		p.kit.phase[slot] = Phase.READY
		p.kit.left[slot] = 0
	else:
		server.acted.emit({ability = "cloth", player = p.id, tick = c.tick})
