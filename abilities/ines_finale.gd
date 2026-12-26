extends "res://abilities/ability.gd"
## Everything at once (X). Every miss since she last died, up to sixteen, flies to where she stands when
## the wind-up ends.

const Shots := preload("res://abilities/ines_shots.gd")

var speed := 30.0 # metres a second
var damage := 30
var most := 5 # hits on one person: not enough to kill a healthy one


func _init() -> void:
	title = "Return"
	windup = seconds(1.5)
	cost = seconds(150)
	windup_speed = 0.5
	windup_holds_fire = true
	needs_view = true
	refusal = "" # without one miss behind her there is nothing to call
	sound = "none"


func can_start(p: Node, c: RefCounted) -> bool:
	return not Shots.marks(p, c.tick).is_empty()


func badge(p: Node) -> int:
	var n := Shots.marks(p, p._tick).size()
	return n if n else -1


func on_step(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment != Moment.LAND:
		return
	var all := Shots.marks(p, c.tick)
	Shots.memo(p).flown = all.map(func(s: Dictionary) -> Vector3: return s.at)
	Shots.used(p, c.tick, all.map(func(s: Dictionary) -> int: return s.born), true)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var now: int = server.now()
	var all := Shots.live(p, c.tick).slice(-Shots.MOST_EMBERS)
	var from := []
	for t in all:
		from.append(t.pos)
		t.gone = now
		t.changed = now
	Shots.volley(server, p, c, from, speed, damage, most, slot)
	server.acted.emit({ability = "finale", player = p.id, tick = c.tick, shots = from.size()})


func on_client(_session: Node, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> bool:
	if moment == Moment.LAND:
		Shots.show_volley(p, c.tick, speed)
	return false
