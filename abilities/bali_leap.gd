extends "res://abilities/ability.gd"
## His right click: he sinks, then flies the way he looks behind the point of the spear and stops at the first enemy it meets.
## With empty hands it is a flying kick. All of it is his own predicted movement, whom he meets included: both machines
## judge that against the picture he has. The harm is the server's.

const State := preload("res://abilities/bali_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Line := preload("res://abilities/bali_line.gd")
const T := preload("res://sim/tuning.gd")
const Ground := preload("res://abilities/ground.gd")
const Dash := preload("res://abilities/reva_dash.gd")

const WAIT := 8.0
const SPEED := 15.0
const UP := deg_to_rad(25.0)
const FLAT := deg_to_rad(6.0) # aimed no higher than this from the ground, he keeps to it
const DAMAGE := 90
const KICK := 50
const POINT := 2.6 # metres before him
const FOOT := 1.4
const WIDE := 0.6
const SIDES: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const CITY_TOP := MapData.ROOFTOP_H + MapData.COVER_H + 0.1 # in the city nobody stands higher, see MapData
const CHEST := 0.4 # metres under the eye


func _init() -> void:
	title = "Leap thrust"
	attacks = true
	windup = State.SINK
	active = State.FLIES
	wait = seconds(WAIT)
	needs_view = true
	braced = true
	ends_on_death = true
	windup_speed = 0.5
	early = 10
	refusal = "HELD"
	sound = "bali_sink"


func other_sounds() -> PackedStringArray:
	return ["bali_leap", "bali_leap_hit", "bali_flying_kick"]


func face(p: Node) -> Dictionary:
	return {"title": "Flying kick", "icon": "bali-kick"} if State.empty(p.kit) else {}


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.status[Kit.HELD] == 0 and p.kit.memory[State.FLAGS] & State.DROPS == 0


func looking(kit: RefCounted) -> bool:
	return kit.phase[slot] == Phase.WINDUP and kit.left[slot] <= 2 or kit.phase[slot] == Phase.ACTIVE


func predicted(p: Node, c: RefCounted, moment: Moment) -> void:
	var m: PackedInt32Array = p.kit.memory
	match moment:
		Moment.START:
			p.kit.memory[State.FLAGS] = m[State.FLAGS] & ~(State.STAGE | State.HIT | State.LEVEL | State.STOPPED | State.LEAPING | State.FEET | State.AGAIN) | (State.FEET if State.empty(p.kit) else 0)
			p.kit.memory[State.MET] = 0
		Moment.LAND:
			var pitch: float = clampf(c.pitch, 0.0 if p.grounded else -PI / 2, UP)
			var level: bool = p.grounded and pitch < FLAT
			p.kit.memory[State.YAW] = State.pack_yaw(c.yaw)
			p.kit.memory[State.PITCH] = State.pack_pitch(0.0 if level else pitch)
			p.kit.memory[State.FLAGS] |= State.LEAPING | (State.LEVEL if level else 0)
			p.pull_off()
			p.flung = false
		Moment.END:
			var stopped: bool = m[State.FLAGS] & State.STOPPED != 0 or p.kit.status[Kit.HELD] > 0 or p.kit.status[Kit.SILENCE] > 0
			var run: Vector3 = Vector3.ZERO if stopped else State.flat_of(p.kit) * p.hero.speed
			for on: float in [0.25] if p.grounded else [0.25, 0.5, 0.75]: # as far as it may carry him while he comes down
				if run != Vector3.ZERO and shut(p, p.global_position + run * on):
					run = Vector3.ZERO
			p.velocity = Vector3(run.x, minf(p.velocity.y, 0.0), run.z)
			p.kit.memory[State.FLAGS] &= ~(State.LEAPING | State.LEVEL | State.STOPPED)


## Where a leap or a vault may not take him, though no wall stands there. Someone already in such a place can get out.
static func shut(p: Node, at: Vector3) -> bool:
	return Dash._kept_out(p, at) and not Dash._kept_out(p, p.global_position) or _over_roof(p, at) and not _over_roof(p, p.global_position)


## In the city, so high over a roof or a wall top nobody gets onto that he could come down on it.
static func _over_roof(p: Node, at: Vector3) -> bool:
	if MapData.terrain or at.y < CITY_TOP:
		return false
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO] + SIDES:
		var spot := at + off * (T.PLAYER_RADIUS - 0.02)
		if Ground.ray(space, spot + Vector3(0, 1.0, 0), Vector3(spot.x, CITY_TOP, spot.z)):
			return true
	return false


func over(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[State.FLAGS] & State.STOPPED != 0 or p.kit.status[Kit.HELD] > 0 or p.kit.status[Kit.SILENCE] > 0


func steers(p: Node, c: RefCounted) -> bool:
	var way := State.way_of(p.kit)
	if _meets(p, c, way):
		p.velocity = Vector3.ZERO
		return true
	if shut(p, p.global_position + way * SPEED / TICKS) or not p.dash_along(c, way, SPEED, p.kit.memory[State.FLAGS] & State.LEVEL != 0):
		p.kit.memory[State.FLAGS] |= State.STOPPED
	return true


## Whether the point is in somebody, or in a wall of the other crew's.
func _meets(p: Node, c: RefCounted, way: Vector3) -> bool:
	var from: Vector3 = p.global_position + Vector3(0, p.hero.eye - CHEST, 0)
	var far := FOOT if p.kit.memory[State.FLAGS] & State.FEET else POINT
	var m := Line.first(Session, p, c, from, from + way * far, WIDE, State.view_of(p, c), false)
	if m.met == "player":
		p.kit.memory[State.MET] = m.who.slot + 1
	elif m.met in ["bell", "screen"] and m.who.crew != p.crew:
		p.kit.memory[State.MET] = State.BUILT | m.who.id
	else:
		return false
	p.kit.memory[State.FLAGS] |= State.STOPPED | State.HIT
	return true


## On the very command the point met something: the next one ends the leap.
func while_active(server: RefCounted, p: Node, c: RefCounted) -> void:
	if p.kit.memory[State.FLAGS] & State.HIT == 0:
		return
	var kick: bool = p.kit.memory[State.FLAGS] & State.FEET != 0
	var met: int = p.kit.memory[State.MET]
	var way := State.way_of(p.kit)
	var at: Vector3 = p.global_position + Vector3(0, p.hero.eye - CHEST, 0) + way * (FOOT if kick else POINT)
	var victim := -1
	if met & State.BUILT:
		for t: RefCounted in server.session().things.all:
			if t.id == met & 255 and t.stands(c.tick):
				server.hurt_thing(t, KICK if kick else DAMAGE, p)
				break
	else:
		var q: Node = server.session().by_slot(met - 1)
		if q:
			victim = q.slot
			at = Vector3(q.track.pos.x, at.y, q.track.pos.z) if q.track.sample(server.seen_by(p, c)) else at
			server.damage(q, KICK if kick else DAMAGE, p.id)
			if kick:
				Line.push(q, way)
			if p.kit.mods.card("swift_feet") > 0 and not q.alive:
				p.kit.memory[State.FLAGS] |= State.AGAIN
	server.tell("bali_leap", [p.slot, victim, at, kick])
	server.acted.emit({ability = "leap_hit", player = p.id, tick = c.tick, hit = [server.session().by_slot(victim).id] if victim >= 0 else [], kick = kick})


## A leap that felled somebody is soon ready again, with the card for it.
func age(kit: RefCounted) -> void:
	if kit.memory[State.FLAGS] & State.AGAIN and kit.phase[slot] == Phase.WAITING:
		kit.memory[State.FLAGS] &= ~State.AGAIN
		kit.left[slot] = maxi(1, kit.left[slot] - kit.mods.card_ticks("swift_feet"))


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	if moment == Moment.LAND:
		server.acted.emit({ability = "leap", player = p.id, tick = c.tick, way = State.way_of(p.kit)})
