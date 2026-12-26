extends RefCounted
## What one crew knows of the other: who was seen or heard where, and when. Every bot adds what it notices, as
## people tell each other. Nothing here comes from anywhere else, so nobody knows what no one could.

const Player := preload("res://player/player.gd")


class Sight:
	var p: Player
	var at := Vector3.ZERO # feet
	var vel := Vector3.ZERO
	var tick := -9999
	var seen := false # heard only: `at` is a guess

var all := {} # slot -> Sight
var hurt := {} # slot -> tick at which one of us last hurt them, as the hit marks say
var aims := {} # slot of a mate -> slot of whom they shoot at
var big_until := -1 # one of us has called an ultimate: a good time for another
var big_at := Vector3.INF


func clear() -> void:
	all.clear()
	hurt.clear()
	aims.clear()
	big_until = -1


func see(q: Player, now: int) -> void:
	var s: Sight = all.get(q.slot)
	if not s:
		s = Sight.new()
		s.p = q
		all[q.slot] = s
	s.at = q.global_position
	s.vel = q.velocity
	s.tick = now
	s.seen = true


## `off`: about how many metres wrong the guess is.
func hear(q: Player, off: Vector3, now: int) -> void:
	var s: Sight = all.get(q.slot)
	if s and now - s.tick < 45:
		return
	if not s:
		s = Sight.new()
		s.p = q
		all[q.slot] = s
	s.at = q.global_position + off
	s.vel = Vector3.ZERO
	s.tick = now
	s.seen = false


## Everyone known of within the last `ticks`. The dead are known to be dead: the board says so.
func foes(now: int, ticks := 150) -> Array[Sight]:
	var out: Array[Sight] = []
	for slot: int in all.keys():
		var s: Sight = all[slot]
		if not is_instance_valid(s.p) or not s.p.alive:
			all.erase(slot)
			hurt.erase(slot)
		elif now - s.tick <= ticks:
			out.append(s)
	return out


func near(at: Vector3, within: float, now: int, ticks := 150) -> int:
	var n := 0
	for s in foes(now, ticks):
		n += int(s.at.distance_to(at) <= within)
	return n


func age(q: Player, now: int) -> int:
	var s: Sight = all.get(q.slot)
	return now - s.tick if s else 99999


## How many mates besides `me` shoot at that one.
func on(slot: int, me: int) -> int:
	var n := 0
	for m: int in aims:
		n += int(m != me and aims[m] == slot)
	return n
