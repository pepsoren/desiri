extends "res://abilities/ability.gd"
## Holds up a ring that stops shots from outside. Everything about it is in the player's visible state
## (Kit.act), so abilities/aim.gd can judge it at the moment the shooter saw. Part of what it stops heals its owner.

const Deeds := preload("res://abilities/deeds.gd")

const MENDS := 0.5 # of the damage it stops
const MOST := 80 # health, for one ring


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		p.kit.ring_gave = 0.0
		server.acted.emit({ability = "ring", player = p.id, tick = c.tick})


## A shot can still be stopped by one that has just gone down: its shooter saw it up.
func serve(server: RefCounted, p: Node) -> void:
	if p.kit.ringed <= 0.0:
		return
	var due: float = minf(MOST - p.kit.ring_gave, p.kit.ringed / maxf(0.001, p.hero.charge_per_stopped) * MENDS)
	p.kit.ringed = 0.0
	p.kit.ring_gave += due
	Deeds.mend(server, p, due)
