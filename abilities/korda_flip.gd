extends "res://abilities/ability.gd"
## Korda's right click: turn the tape over. The reels stop dead, then the other side plays. Turning to the far
## side shoves back whoever is close; turning to the first ends every slow on them and gives a little health
## on top. The side is predicted, so it changes on their own screen at once, and it moves them nowhere.

const State := preload("res://abilities/korda_state.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")

const WINDUP_TICKS := 12 # 0.2 s
const WAIT := 6.0 # seconds
const REACH := 4.0 # metres to an enemy it shoves
const PUSH := 2.5
const PUSH_SPEED := 12.0


func _init() -> void:
	title = "Flip"
	windup = WINDUP_TICKS
	wait = seconds(WAIT)
	not_while = [Kit.ULTIMATE]
	sound = "korda_flip_wind"


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment != Moment.LAND:
		return
	p.kit.memory[State.SIDE] = 0 if State.far(p.kit) else 1
	State.wind(p.kit) # the side that was not playing has wound itself back
	if not State.far(p.kit): # one still being given comes back with the next command
		p.kit.status[Kit.SLOW] = 0
		p.kit.worn[Kit.SLOW] = 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var pushed := []
	if State.far(p.kit):
		for q: Node in server.session().players.values():
			if _reaches(server, p, q, eye):
				var off: Vector3 = (q.global_position - p.global_position) * Vector3(1, 0, 1)
				if off.length() > 0.01: # as far as walls allow; nothing moves someone who is held
					q.pull(q.global_position + off.normalized() * PUSH, PUSH_SPEED)
					pushed.append(q.id)
	else:
		Marks.guard(server, p)
	server.acted.emit({ability = "flip", player = p.id, tick = c.tick, far = State.far(p.kit), pushed = pushed})


## An enemy close by that they can see: not one who is dead, gone under or cannot be harmed, hidden, behind
## a wall or the cart, or on the other side of a bell.
func _reaches(server: RefCounted, p: Node, q: Node, eye: Vector3) -> bool:
	if q.crew == p.crew or not q.alive or q.protected or q.kit.under > 0:
		return false
	if q.global_position.distance_to(p.global_position) > REACH or server.hidden(p, q):
		return false
	var chest: Vector3 = q.global_position + Vector3(0, q.hero.body_height * 0.6, 0)
	var now: int = server.now()
	if p.things.over(q.global_position, now) != p.things.over(p.global_position, now):
		return false
	return not Ground.ray(p.get_world_3d().direct_space_state, eye, chest) and server.session().cart.blocks(eye, chest, now) < 0.0


## The other side plays: heard at them, with the shove in it on the far side.
func sounds(was: int, now: int) -> PackedStringArray:
	if now & State.SHOWN_FAR and not was & State.SHOWN_FAR:
		return ["korda_flip_far"]
	if was & State.SHOWN_FAR and not now & State.SHOWN_FAR:
		return ["korda_flip_first"]
	return []


## Both sides' flips are on the one key.
func other_sounds() -> PackedStringArray:
	return ["korda_flip_far", "korda_flip_first"]
