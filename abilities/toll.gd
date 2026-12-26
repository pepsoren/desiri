extends "res://abilities/ability.gd"
## A wave of sound that slows and silences every enemy it reaches, through walls. It is announced a
## moment before it counts, and each player is checked on their own command for that tick: whoever is out
## of reach by then on their own screen is out of it, and nobody is pulled back.

const Kit := preload("res://abilities/kit.gd")


var reach := 0.0
var travel := 12 # ticks from the stroke to the stagger. Not under Things.NOTICE, or it arrives as a correction
var stagger := 0 # ticks
var slow_to := 100 # percent of normal speed


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var now: int = server.now()
	var t = p.things.add(p, slot, p.global_position + Vector3(0, 1, 0), now, now + travel, now + travel + 20)
	server.acted.emit({ability = "toll", player = p.id, tick = c.tick, at = t.pos, lands = t.lands})


func touch(thing: RefCounted, p: Node, c: RefCounted, last: int) -> void:
	if p.crew == thing.crew or thing.gone < thing.lands or c.tick < thing.lands or last >= thing.lands or c.tick > thing.lands + 30:
		return
	if p.is_safe(c.tick): # just back, or in their own open tunnel room
		return
	if (p.global_position + Vector3(0, 1, 0)).distance_to(thing.pos) <= reach:
		p.kit.affect(Kit.SLOW, stagger, slow_to)
		p.kit.affect(Kit.SILENCE, stagger)
