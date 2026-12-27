extends "res://abilities/ability.gd"
## Reva's dash (right click): 8 m the way he looks, along the ground, or with up to 30 degrees of up or down
## from the air. It is his own predicted movement: walls, doors, fences, bells and the cart stop it, people
## and their rings do not. Catching the blade on the way takes time off the wait.

const Kit := preload("res://abilities/kit.gd")

const METRES := 8.0
const TICKS_LONG := 13 # 0.22 s
const TILT := deg_to_rad(30.0)
const CUT := 150 # commands off the wait for a catch

# Kit.memory words, after the blade's
const YAW := 13
const PITCH := 14
const FLAGS := 15
const GROUND := 1 # it started on the ground, and keeps to it
const CAUGHT := 2
const STOPPED := 4
const WALL := 8 # by something that stands there, not by where a dash may not go
const HALF := 32768
const SHOWN := 4 # reva_blade.gd DASHING
const BUMPED := 64 # reva_blade.gd BUMPED
const TOLD := 120 # it is said that he ran into something until this is left of the wait: gone before the next dash
const BACK := 4.0 # metres a second he comes off a wall with, on the ground: a hand's breadth, no more
const HIDDEN := 16 # reva_blade.gd HIDDEN
const CITY := Vector2(81.6, 25.1) # metres from the middle that a body may be, inside its walls


func _init() -> void:
	title = "Dash"
	active = TICKS_LONG
	wait = seconds(7.0)
	free_hands = true
	refusal = "HELD"
	early = 12
	sound = "reva_dash"


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] == 0


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		var on_ground: bool = p.grounded
		p.kit.memory[FLAGS] = GROUND if on_ground else 0
		p.kit.memory[YAW] = roundi(c.yaw * 65536.0 / TAU) & 0xFFFF
		p.kit.memory[PITCH] = roundi((0.0 if on_ground else clampf(c.pitch, -TILT, TILT)) * 65536.0 / PI) + HALF
		p.pull_off()
		p.flung = false
	elif moment == Moment.END:
		# out of it at a run, never at the speed of the dash, and never carried on upward
		var run: Vector3 = _flat(p.kit) * (0.0 if p.kit.memory[FLAGS] & STOPPED else p.hero.speed)
		if _kept_out(p, p.global_position + run * 0.25) and not _kept_out(p, p.global_position):
			run = Vector3.ZERO
		if p.kit.memory[FLAGS] & WALL and p.grounded:
			run = -_flat(p.kit) * BACK
			if _kept_out(p, p.global_position + run * 0.1):
				run = Vector3.ZERO
		p.velocity = Vector3(run.x, minf(p.velocity.y, 0.0), run.z)
		if p.kit.memory[FLAGS] & CAUGHT and p.kit.phase[slot] == Phase.WAITING:
			p.kit.left[slot] = maxi(1, p.kit.left[slot] - CUT - p.kit.mods.card_ticks("clean_catch"))


static func _flat(kit: RefCounted) -> Vector3:
	return Basis(Vector3.UP, kit.memory[YAW] * TAU / 65536.0) * Vector3.FORWARD


func steers(p: Node, c: RefCounted) -> bool:
	var flags: int = p.kit.memory[FLAGS]
	if flags & STOPPED:
		p.velocity = Vector3.ZERO
		return true
	var hug := flags & GROUND != 0
	var pitch: float = (p.kit.memory[PITCH] - HALF) * PI / 65536.0
	var way := _flat(p.kit)
	if not hug:
		way = way * cos(pitch) + Vector3.UP * sin(pitch)
	var speed := METRES / TICKS_LONG * TICKS
	if _kept_out(p, p.global_position + way * speed / TICKS) and not _kept_out(p, p.global_position):
		p.kit.memory[FLAGS] |= STOPPED
	elif not p.dash_along(c, way, speed, hug):
		p.kit.memory[FLAGS] |= STOPPED | WALL
	return true


## Where a dash ends before it gets there, though no wall stands in the way: the other crew's spawn and
## tunnel rooms, in the city the top of the wall round it, and on open ground anywhere with no floor below
## that one can walk to (off the edge, over a ledge there is no way back from).
static func _kept_out(p: Node, at: Vector3) -> bool:
	if MapData.base_of(at) == 1 - p.crew or MapData.room_of(p.crew, at + Vector3(0, 0.1, 0)) >= 0:
		return true
	if not MapData.terrain:
		return absf(at.x) > CITY.x or absf(at.z) > CITY.y
	var floor_at: float = MapData.terrain.floor_below(at + Vector3(0, 0.6, 0), 30.0)
	if floor_at == -INF:
		return true
	var under := Vector3(at.x, floor_at, at.z)
	if MapData.room_of(p.crew, under + Vector3(0, 0.1, 0)) >= 0: # it would drop them into one
		return true
	for off: Vector3 in [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
		if MapData.terrain.trodden(under + off):
			return false
	return true


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[FLAGS] & STOPPED != 0 or p.kit.status[Kit.HELD] > 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.START:
		server.acted.emit({ability = "dash", player = p.id, tick = c.tick})


func shown(kit: RefCounted) -> int:
	var out := SHOWN if kit.phase[slot] == Phase.ACTIVE else 0
	if kit.memory[FLAGS] & WALL and (out or kit.phase[slot] == Phase.WAITING and kit.left[slot] > TOLD):
		out |= BUMPED
	return out


func sounds(was: int, now: int) -> PackedStringArray:
	var out := PackedStringArray()
	if now & HIDDEN:
		return out
	if now & SHOWN and not was & SHOWN:
		out.append(sound)
	if now & BUMPED and not was & BUMPED:
		out.append("reva_bump")
	return out
