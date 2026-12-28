extends "res://abilities/ability.gd"
## Sella's left click, the spore pod: lobbed in an arc. On a person it pops at once; on floor, wall or cart
## it sticks and grows, and once ripe it waits for an enemy to come close. One that goes off by itself is
## the small pop; Harvest (sella_harvest.gd) pops all of hers and is the big one. Off her own mushroom
## one springs and flies on. The server alone decides what a pod meets and who it hurts; the throw, the
## bag and the filling of it are predicted.
##
## A pod is a Thing: `pos` is where it sits on its surface, `extra` which way that surface faces and whether
## it is swelling or rides the cart, `health` whether Harvest has it. How ripe it is comes from `lands`, the
## same on every machine.

const Lob := preload("res://abilities/lob.gd")
const Burst := preload("res://abilities/azza_burst.gd")
const Things := preload("res://abilities/things.gd")
const Ground := preload("res://abilities/ground.gd")
const Kit := preload("res://abilities/kit.gd")
const Wire := preload("res://net/wire.gd")
const Command := preload("res://net/command.gd")
const Cart := preload("res://sim/cart.gd")
const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Pod := preload("res://abilities/sella_pod.gd")

const SPEED := 22.0
const GRAVITY := 14.0
const REACH := 80.0 # metres from the hand: one that gets further is lost
const LEAVES := 8 # ticks from the click to leaving the hand: up past her ear and over
const EVERY := 42 # 0.7 s from one throw to the next
const BAG := 6
const FILL := 84 # 1.4 s to fill the bag again

const DIRECT := 55
const NEAR := 25
const NEAR_WIDE := 1.8
const SMALL := 45 # one that goes off by itself
const SMALL_WIDE := 2.2
const BIG := 90 # one she harvests, however young
const BIG_WIDE := 3.0
const GROW := 180 # 3 s until it minds who comes near
const TRIGGER := 1.6 # metres from a ripe pod to an enemy's body
const SWELL := 27 # 0.45 s
const LIFE := 840 # 14 s
const MOST := 4
const SHARE := 0.4 # of every pod but the biggest, for one person in one popping
const ALL_MOST := 170

const RADIUS := 0.12 # of the thrown one
const BODY := 0.22 # what a shot at a standing one hits
const TALL := 0.36
const BLOOM := 0.1 # metres each step of Wide Bloom adds
const MIDDLE := 0.17 # its middle, off the surface it sits on

const HOP := 11.0 # metres a second up off her mushroom, about 4.3 m
const HOP_KEEPS := 0.5 # of its way forwards
const HOPS := 3 # one thrown straight up does not go on for ever

# Thing.health: a shot takes either
const GROWS := 1
const HARVESTED := 2

# Thing.extra
const SWELLING := 1
const RIDES := 2
# bits 2..7: the yaw of the surface's normal, 8..12: its pitch

# Kit.memory
const SPENT := 0 # pods thrown since the bag was last full
const FILLING := 1 # commands until it is full again, 0 when not filling

# shown(), one byte for all of her
const SHOWN_FILLING := 1


func _init() -> void:
	title = "Spore pod"
	windup = LEAVES
	recover = EVERY - LEAVES
	sound = "sella_toss"
	not_while = [Kit.ULTIMATE]
	needs_view = true
	refusal = ""
	thing_target = true
	thing_radius = BODY
	thing_height = TALL
	thing_view = "res://abilities/sella_view.gd"
	world_look = "res://abilities/sella_world.gd"


# ---- the bag

static func fill_ticks(kit: RefCounted) -> int:
	return maxi(1, FILL - kit.mods.card_ticks("quick_fill"))


static func speed_of(kit: RefCounted) -> float:
	return SPEED * (1.0 + kit.mods.card("far_lob") / 100.0)


## [pods left, pods in full], for the number beside the health.
func ammo(p: Node) -> Array:
	return [0 if p.kit.memory[FILLING] > 0 else maxi(0, BAG - p.kit.memory[SPENT]), BAG]


## How far the filling has got, 0..1, or -1.
func filling(p: Node) -> float:
	return 1.0 - p.kit.memory[FILLING] / float(fill_ticks(p.kit)) if p.kit.memory[FILLING] > 0 else -1.0


func can_start(p: Node, _c: RefCounted) -> bool:
	return p.kit.memory[FILLING] == 0 and p.kit.memory[SPENT] < BAG


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.LAND:
		p.kit.memory[SPENT] += 1


func age(kit: RefCounted) -> void:
	if kit.memory[FILLING] > 0:
		kit.memory[FILLING] -= 1
		if kit.memory[FILLING] == 0:
			kit.memory[SPENT] = 0


## An empty bag fills by itself; with the reload key, any that is not full.
func after_move(p: Node, c: RefCounted) -> void:
	var spent: int = p.kit.memory[SPENT]
	if p.kit.memory[FILLING] == 0 and (spent >= BAG or spent > 0 and c.held(Command.RELOAD) and p.kit.phase[slot] != Phase.WINDUP):
		p.kit.memory[FILLING] = fill_ticks(p.kit)


func on_death(kit: RefCounted) -> void:
	kit.memory[SPENT] = 0
	kit.memory[FILLING] = 0


func shown(kit: RefCounted) -> int:
	return SHOWN_FILLING if kit.memory[FILLING] > 0 else 0


func sounds(was: int, now: int) -> PackedStringArray:
	if now & SHOWN_FILLING and not was & SHOWN_FILLING:
		return PackedStringArray(["sella_fill"])
	if was & SHOWN_FILLING and not now & SHOWN_FILLING:
		return PackedStringArray(["sella_full"])
	return PackedStringArray()


func other_sounds() -> PackedStringArray:
	return ["sella_pod_fly", "sella_pod_stick", "sella_pod_hit", "sella_pod_ripe", "sella_pod_swell",
			"sella_pod_pop", "sella_pod_pop_big", "sella_pod_pop_run", "sella_pod_wither", "sella_pod_break", "sella_bounce", "sella_fill", "sella_full"]


# ---- the throw

class Flying extends Lob.Shot:
	var pod: RefCounted # the ability, this script
	var hops := 0

	func springs(session: Node, a: Vector3, b: Vector3, tick: int) -> Array:
		return Pod.cap(session.things, crew, a, b, tick) if hops < HOPS else [INF, null]

	## From where it met the mushroom it is a new throw of the same pod.
	func spring(server: RefCounted, off: RefCounted, at: Vector3) -> void:
		at.y = maxf(at.y, off.pos.y + Mushroom.TALL)
		var on := Pod.hop(Lob.way_at(direction, speed, gravity, age))
		hops += 1
		var before := age
		from = at
		direction = on.normalized()
		speed = on.length()
		launched += age
		picture += age
		flown += age
		age = 0
		server.tell("sella_pod_hop", [owner, born, from, direction, speed, flown, hops])
		server.acted.emit({ability = "sella_hop", player = by, tick = born, at = at, way = on, age = before, hops = hops})

	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, a: Vector3, b: Vector3) -> void:
		pod.land(server, self, thrower, stop, met, who, a, b)


## Where a pod of `crew`'s on its way a->b comes down on one of its own mushrooms: [metres, mushroom], or
## [INF, null]. The same on every machine.
static func cap(things: RefCounted, crew: int, a: Vector3, b: Vector3, tick: int) -> Array:
	var out := [INF, null]
	for t: RefCounted in things.all:
		if t.crew != crew or not t.ability is Mushroom or t.health <= 0 or not t.stands(tick):
			continue
		var wide: float = Mushroom.HALF + RADIUS
		var foot: Vector3 = t.pos
		var high := a.y - foot.y
		if Vector2(a.x - foot.x, a.z - foot.z).length() < wide and high > 0.0 and high < Mushroom.TALL + (0.05 if b.y > a.y else 0.0):
			continue # it is leaving it
		var d := Shape.cylinder(a, b, foot + Vector3(0, Mushroom.TALL / 2.0, 0), wide, Mushroom.TALL)
		if d >= 0.0 and d < out[0]:
			out = [d, t]
	return out


## How one flies on that came at the mushroom with `way`.
static func hop(way: Vector3) -> Vector3:
	return Vector3(way.x * HOP_KEEPS, HOP, way.z * HOP_KEEPS)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var shot := Flying.new()
	shot.pod = self
	shot.owner = p.slot
	shot.by = p.id
	shot.crew = p.crew
	shot.from = eye
	shot.direction = c.look_direction()
	shot.speed = speed_of(p.kit)
	shot.gravity = GRAVITY
	shot.radius = RADIUS
	shot.reach = REACH
	shot.damage = DIRECT
	shot.launched = server.now()
	shot.born = c.tick
	shot.behind = server.now() - server.seen_by(p, c)
	shot.picture = server.cart_seen(c)
	shot.news = "sella_pod"
	server.flying.append(shot)
	var others: Array = server.session().players.keys().filter(func(id: int) -> bool: return id != p.id)
	if others:
		server.tell("sella_pod", [p.slot, c.tick, eye, shot.direction, shot.launched, shot.speed], others)
	server.acted.emit({ability = "sella_pod", player = p.id, tick = c.tick, from = eye, way = shot.direction, asked = c.view})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	if moment == Moment.LAND:
		session.told.emit("sella_pod", [p.slot, c.tick, eye, c.look_direction(), c.tick, speed_of(p.kit)])
	return false


## Server: a thrown pod has come to the end of its way. `a`->`b` is the piece of it on which it did.
func land(server: RefCounted, s: RefCounted, by: Node, stop: Vector3, met: String, who: Variant, a: Vector3, b: Vector3) -> void:
	var session: Node = server.session()
	var now: int = server.now()
	var normal := Vector3.UP
	var burst_at := Vector3.INF
	var direct: Object = null
	match met:
		"player", "thing", "bell":
			direct = who
			burst_at = stop
		"screen": # a shield takes the pod itself
			server.hurt_thing(who, DIRECT, by)
			burst_at = stop - (b - a).normalized() * 0.1
		"ring":
			who.kit.earn(DIRECT * who.hero.charge_per_stopped)
			burst_at = stop
		"wall":
			var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
			var on := _surface(space, a, b)
			if on.is_empty(): # a closed door: nothing sticks to one
				met = "door"
				burst_at = stop - (b - a).normalized() * 0.1
			else:
				stop = on.position
				normal = on.normal
				if MapData.kept(stop + normal * 0.1):
					met = "kept"
				else:
					add_pod(server, by, stop + normal * 0.02, normal)
		"cart":
			var time: float = s.picture + s.age
			var from: Vector3 = a
			var hit: Array = session.cart.meet(from, b + (b - a).normalized() * 0.3, time, 0.0)
			if hit[0] >= 0.0:
				stop = from + (b - a).normalized() * hit[0]
				normal = hit[1]
			# where it is on the cart as the thrower saw it is where it is on the cart now
			var back: Transform3D = session.cart.at_time(time).affine_inverse()
			var pose: Transform3D = session.cart.at(now)
			var local: Vector3 = back * (stop + normal * 0.02)
			var side: Vector3 = back.basis * normal
			var t: RefCounted = add_pod(server, by, pose * local, pose.basis * side)
			if t:
				_ride(t, local, side, pose.basis)
				session.things.set_extra(t, t.extra | RIDES, now)
			stop = pose * local
			normal = pose.basis * side
	if burst_at != Vector3.INF:
		var got := Burst.burst(server, by, burst_at, NEAR_WIDE, func(_far: float, hit: bool) -> int: return DIRECT if hit else NEAR,
				direct, now, s.launched - s.behind + s.age, s.picture + s.age, true)
		server.acted.emit({ability = "sella_hit", player = by.id, tick = s.born, at = burst_at, met = met,
				direct = who.id if met == "player" else 0, hit = got.hit, objects = got.objects, stopped = got.stopped})
	server.acted.emit({ability = "sella_pod_end", player = by.id, tick = s.born, met = met if met else "nothing",
			at = stop, age = s.age})
	server.tell("sella_pod_end", [s.owner, s.born, stop, met, normal])


## Where on the world, not on a door, the piece a->b stops: {position, normal}, empty if on a door.
func _surface(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b + (b - a).normalized() * 0.2, Gun.WORLD_LAYER | MapData.ALL_BARRIERS)
	query.hit_from_inside = true
	var hit := space.intersect_ray(query)
	if not hit or hit.collider.collision_layer & Gun.WORLD_LAYER == 0:
		return {}
	var normal: Vector3 = hit.normal
	if normal.length_squared() < 0.5:
		normal = (a - b).normalized()
	return {"position": hit.position, "normal": normal}


# ---- standing pods

## Every pod of this player's she can harvest: not shot, not withering, not harvested already. One that has
## begun to swell by itself is still hers to take.
func pods(things: RefCounted, owner: int, now: int) -> Array:
	return things.all.filter(func(t: RefCounted) -> bool:
		if t.owner != owner or t.ability != self or t.health != GROWS or t.lands > now:
			return false
		return t.gone > now + (1 if t.extra & SWELLING else Things.NOTICE))


## Server: one more, and the oldest withers if that makes too many.
func add_pod(server: RefCounted, by: Node, at: Vector3, normal: Vector3) -> RefCounted:
	var session: Node = server.session()
	var things: RefCounted = session.things
	var now: int = server.now()
	if by.hero.abilities[slot] != self:
		return null
	var mine: Array = things.all.filter(func(t: RefCounted) -> bool:
		return t.owner == by.slot and t.ability == self and t.health > 0 and t.gone > now + Things.NOTICE)
	mine.sort_custom(func(x: RefCounted, y: RefCounted) -> bool: return x.lands < y.lands)
	while mine.size() >= MOST:
		things.crack(mine.pop_front(), now)
	var t: RefCounted = things.add(by, slot, at, now, now, now + LIFE + by.kit.mods.card_ticks("long_life"), GROWS)
	var bloom := clampi(roundi(by.kit.mods.card("wide_bloom") / BLOOM), 0, 7)
	things.set_extra(t, facing(normal) | bloom << 13, now)
	return t


static func facing(normal: Vector3) -> int:
	var n := normal.normalized()
	var yaw := posmod(roundi(atan2(n.x, n.z) / TAU * 64.0), 64)
	var pitch := clampi(roundi((asin(clampf(n.y, -1.0, 1.0)) / PI + 0.5) * 31.0), 0, 31)
	return yaw << 2 | pitch << 8


static func normal_of(extra: int) -> Vector3:
	var yaw := (extra >> 2 & 63) / 64.0 * TAU
	var pitch := ((extra >> 8 & 31) / 31.0 - 0.5) * PI
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


## How ripe it is at `time`, 0 fresh to 1 ripe.
static func grown(t: RefCounted, time: float) -> float:
	return clampf((time - t.lands) / GROW, 0.0, 1.0)


## [damage, metres] of its pop: big if she harvests it, small if it goes off by itself.
## `extra` is the pod's own, which remembers how many steps of Wide Bloom it was planted with.
static func size(big: bool, extra := 0) -> Array:
	return [BIG if big else SMALL, (BIG_WIDE if big else SMALL_WIDE) + (extra >> 13 & 7) * BLOOM]


static func is_big(t: RefCounted) -> bool:
	return t.health == HARVESTED


## Where its middle is at `time`, and which way it faces: [centre, normal]. One on the cart goes where it goes.
static func place(t: RefCounted, time: float) -> Array:
	var normal := normal_of(t.extra)
	var at: Vector3 = t.pos
	var cart: RefCounted = Session.cart
	if t.extra & RIDES and t.ride and cart.is_here():
		var pose: Transform3D = cart.at_time(time)
		if pose.basis.z.dot(t.ride[2].z) < 0.0: # the front has changed ends; the pod has not moved
			pose.basis = Basis(-pose.basis.x, pose.basis.y, -pose.basis.z)
		at = pose * t.ride[0]
		normal = pose.basis * t.ride[1]
	return [at + normal * MIDDLE, normal]


static func _ride(t: RefCounted, local: Vector3, side: Vector3, basis: Basis) -> void:
	t.ride = [local, side, basis]


func thing_heard(t: RefCounted, tick: int) -> void:
	t.ride = []
	var cart: RefCounted = Session.cart
	if t.extra & RIDES and cart.is_here():
		var pose: Transform3D = cart.at(tick)
		_ride(t, pose.affine_inverse() * t.pos, pose.basis.inverse() * normal_of(t.extra), pose.basis)


## The cart carries what is stuck to it; one that it drives into sticks to the side it was met with.
func on_cart(t: RefCounted, cart: Transform3D, _space: PhysicsDirectSpaceState3D) -> bool:
	if t.health <= 0:
		return false
	if not t.extra & RIDES:
		var on: Array = place(t, 0.0)
		var local: Vector3 = cart.affine_inverse() * on[0]
		var face := _face(local)
		if face.is_empty():
			return false
		_ride(t, face[0], face[1], cart.basis)
		t.extra |= RIDES
	elif not t.ride:
		return false
	elif cart.basis.z.dot(t.ride[2].z) < 0.0:
		t.ride = [t.ride[0] * Vector3(-1, 1, -1), t.ride[1] * Vector3(-1, 1, -1), cart.basis]
	else:
		t.ride[2] = cart.basis
	var side: Vector3 = cart.basis * t.ride[1]
	var pos := Wire.round_pos(cart * t.ride[0])
	var extra: int = facing(side) | t.extra & (SWELLING | RIDES | 7 << 13)
	if pos == t.pos and extra == t.extra:
		return false
	t.pos = pos
	t.extra = extra
	return true


## Where on the cart's sides a point inside it, in its own frame, ends up: [place, normal], empty if it is
## clear of it.
static func _face(local: Vector3) -> Array:
	for box: Array in Cart.BOXES:
		var half: Vector3 = box[1] + Vector3(MIDDLE, MIDDLE, MIDDLE)
		var off: Vector3 = local - box[0]
		if absf(off.x) < half.x and absf(off.y) < half.y and absf(off.z) < half.z:
			var out := Vector3(signf(off.x), 0, 0) if half.x - absf(off.x) < half.z - absf(off.z) else Vector3(0, 0, signf(off.z))
			var at := local
			if out.x != 0.0:
				at.x = box[0].x + out.x * box[1].x
			else:
				at.z = box[0].z + out.z * box[1].z
			return [at + out * 0.02, out]
	return []


func thing_seen(t: RefCounted, tick: int, seen: float) -> float:
	return tick - 1.5 if t.extra & RIDES else seen


func thing_shape(t: RefCounted, tick: float) -> Dictionary:
	if t.health <= 0:
		return {}
	return {"centre": place(t, tick)[0], "radius": BODY, "height": TALL}


func thing_danger(t: RefCounted) -> float:
	if t.health <= 0:
		return 0.0
	if t.extra & SWELLING:
		return size(is_big(t), t.extra)[1] + 0.3
	return TRIGGER + 0.9 if grown(t, NetworkTime.tick) >= 1.0 else 0.0


# ---- popping

## Server, once a tick: hers that have finished swelling pop together, then ripe ones look for enemies.
func serve(server: RefCounted, p: Node) -> void:
	var session: Node = server.session()
	var things: RefCounted = session.things
	var now: int = server.now()
	var due: Array = []
	var waiting: Array = []
	for t: RefCounted in things.all:
		if t.owner != p.slot or t.ability != self or t.health <= 0 or not t.stands(now):
			continue
		if t.extra & SWELLING:
			if now >= t.gone - 1 and t.mark != 1:
				t.mark = 1
				due.append(t)
		elif t.gone > now + Things.NOTICE and grown(t, now) >= 1.0:
			waiting.append(t)
	if due:
		_pop(server, p, due)
	for t: RefCounted in waiting:
		if _near(server, p, t, now):
			swell(things, t, now)
			server.acted.emit({ability = "sella_trigger", player = p.id, at = t.pos, thing = t.id, tick = now})


## Server: it swells, and pops when it has. The big one always gives the whole warning.
func swell(things: RefCounted, t: RefCounted, now: int, big := false) -> void:
	t.gone = now + SWELL
	t.changed = now
	if big:
		t.health = HARVESTED
	things.set_extra(t, t.extra | SWELLING, now)


func _near(server: RefCounted, p: Node, t: RefCounted, now: int) -> bool:
	var session: Node = server.session()
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var centre: Vector3 = place(t, now)[0]
	for q: Node in session.players.values():
		if q.crew == t.crew or not q.alive or q.is_safe(now):
			continue
		if Burst.to_body(centre, q.global_position, q.hero.body_radius, q.hero.body_height) > TRIGGER:
			continue
		for point: Vector3 in Burst.points(q.global_position, q.hero.body_height):
			if Burst.between(session, space, t.crew, centre, point, now, now, now, null, false)[0] == "":
				return true
	return false


## The biggest in full and SHARE of every other, at most ALL_MOST.
static func together(amounts: Array) -> int:
	amounts.sort()
	var best: float = amounts.pop_back()
	var rest := 0.0
	for a: float in amounts:
		rest += a
	return mini(ALL_MOST, roundi(best + rest * SHARE))


## Who and what a splash of `by`'s at `centre`, `wide` metres round, gets to at `now`. Walls, the cart, bells,
## shields and rings stand in its way, as they do for Azza's. `direct` is reached whatever stands round it.
## {people, things: the other crew's, screens and rings: those that kept it off someone}
static func reached(server: RefCounted, by: Node, centre: Vector3, wide: float, now: int, direct: Object = null, basic := false) -> Dictionary:
	var session: Node = server.session()
	var space: PhysicsDirectSpaceState3D = by.get_world_3d().direct_space_state
	var out := {"people": [], "things": [], "screens": [], "rings": [], "magnets": []}
	for q: Node in session.players.values():
		if q.crew == by.crew or not q.alive or q.kit.under > 0:
			continue
		var feet: Vector3 = q.global_position
		if q != direct and Burst.to_body(centre, feet, q.hero.body_radius, q.hero.body_height) > wide:
			continue
		var kept := ["", null]
		if q != direct:
			for point: Vector3 in Burst.points(feet, q.hero.body_height):
				kept = Burst.between(session, space, by.crew, centre, point, now, now, now, null, true, basic)
				if kept[0] == "":
					break
		if kept[0] == "":
			out.people.append(q)
		elif kept[0] == "screen" and not out.screens.has(kept[1]):
			out.screens.append(kept[1])
		elif kept[0] == "ring" and not out.rings.has(kept[1]):
			out.rings.append(kept[1])
		elif kept[0] == "magnet" and not out.magnets.has(kept[1]):
			out.magnets.append(kept[1])
	for t: RefCounted in session.things.targets(by.crew, now) + session.things.walls(now):
		if t.crew == by.crew and t.ability.thing_foe(t) != by.crew or t.health <= 0: # own walls, not what is theirs to shoot
			continue
		var shape: Dictionary = t.ability.thing_shape(t, now)
		if shape.is_empty() or t != direct and Burst.to_shape(centre, shape) > wide:
			continue
		if t == direct or Burst.between(session, space, by.crew, centre, Burst.surface(centre, shape), now, now, now, t)[0] == "":
			out.things.append(t)
	return out


## Every pod in `due` at once: what each reaches is added up per person before anyone is hurt.
func _pop(server: RefCounted, p: Node, due: Array) -> void:
	var now: int = server.now()
	var amounts := {"people": {}, "things": {}, "screens": {}, "rings": {}, "magnets": {}} # who or what -> [damage of each pod]
	for pod: RefCounted in due:
		var centre: Vector3 = place(pod, now)[0]
		var worth: Array = size(is_big(pod), pod.extra)
		var got := reached(server, p, centre, worth[1], now, null, not is_big(pod)) # big: Harvest did it
		for kind: String in got:
			for one: Object in got[kind]:
				amounts[kind].get_or_add(one, []).append(worth[0])
		server.acted.emit({ability = "sella_pop", player = p.id, tick = now, at = centre, wide = worth[1], damage = worth[0], big = is_big(pod)})
	var hit := {}
	for q: Node in amounts.people:
		var amount := together(amounts.people[q])
		hit[q.id] = amount
		server.damage(q, amount, p.id, true)
	for kind: String in ["things", "screens"]:
		for t: RefCounted in amounts[kind]:
			server.hurt_thing(t, together(amounts[kind][t]), p)
	for q: Node in amounts.magnets:
		server.caught(q, together(amounts.magnets[q]), p, place(due[0], now)[0])
	for q: Node in amounts.rings:
		q.kit.earn(together(amounts.rings[q]) * q.hero.charge_per_stopped)
	if hit:
		server.acted.emit({ability = "sella_popped", player = p.id, tick = now, hit = hit})


# ---- bots

## Away from an enemy's ripe one.
func bot_react(p: Node, c: RefCounted, brain: RefCounted, t: RefCounted, move: Vector3) -> Vector3:
	if t.ability != self or p.crew == t.crew or brain.firm or t.health <= 0 or not t.extra & SWELLING:
		return move
	var away: Vector3 = (p.global_position - t.pos) * Vector3(1, 0, 1)
	if away.length() > thing_danger(t) or c.tick - (t.gone - SWELL) < int(8 * brain.level.notice):
		return move
	return away.normalized()
