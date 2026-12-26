extends "res://abilities/ability.gd"
## Holds up a ring that stops shots from outside. Everything about it is in the player's visible state
## (Kit.act), so abilities/aim.gd can judge it at the moment the shooter saw.


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		server.acted.emit({ability = "ring", player = p.id, tick = c.tick})
