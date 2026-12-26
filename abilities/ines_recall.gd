extends "res://abilities/ability.gd"
## Recall (Q). Lines run from every hanging shot to her chest and follow her through the wind-up; at its
## end they lock and the shots fly along them, through enemies, until something solid stops them.

const Shots := preload("res://abilities/ines_shots.gd")

var speed := 40.0 # metres a second
var damage := 40
var most := 3 # hits on one person


func _init() -> void:
	title = "Recall"
	windup = seconds(0.6)
	wait = seconds(8.0)
	needs_view = true
	refusal = "" # with nothing hanging it does nothing, and says nothing
	sound = "none" # her own drawing plays it, from her and from every shot


func can_start(p: Node, c: RefCounted) -> bool:
	var shots := Shots.hanging(p, c.tick)
	if shots.is_empty():
		return false
	Shots.memo(p).recall = shots.map(func(s: Dictionary) -> int: return s.born)
	return true


func on_step(p: Node, c: RefCounted, moment: Moment) -> void:
	var m := Shots.memo(p)
	if moment == Moment.LAND:
		m.flown = Shots.marks(p, c.tick).filter(func(s: Dictionary) -> bool: return s.born in m.recall).map(func(s: Dictionary) -> Vector3: return s.at)
		Shots.used(p, c.tick, m.recall)
	elif moment == Moment.BREAK:
		m.recall = []


func badge(p: Node) -> int:
	var n := Shots.hanging(p, p._tick).size()
	return n if n else -1


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			for t in Shots.live(p, c.tick):
				if t.lands in Shots.memo(p).recall:
					t.extra |= Shots.RECALL
					t.changed = now
		Moment.LAND:
			var from := []
			for t in Shots.live(p, c.tick):
				if t.extra & Shots.RECALL:
					from.append(t.pos)
					t.extra &= ~(Shots.HANGING | Shots.RECALL) # gone, but the miss is still remembered
					t.changed = now
			Shots.volley(server, p, c, from, speed, damage, most, slot)
			server.acted.emit({ability = "recall", player = p.id, tick = c.tick, shots = from.size()})
		Moment.BREAK:
			for t in Shots.live(p, c.tick):
				if t.extra & Shots.RECALL:
					t.extra &= ~Shots.RECALL
					t.changed = now


func on_client(_session: Node, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> bool:
	if moment == Moment.LAND:
		Shots.show_volley(p, c.tick, speed)
	return false
