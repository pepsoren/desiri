extends RefCounted
## Shots that take time to arrive (shared; Morra's piece). Where one is follows from its start, its
## direction and its age alone, so every machine agrees. The server alone decides what it hits: the world
## as it is then, people and things as the shooter had seen them, that much later. What a screen shows
## is a second list of the same shots, which only stops them where they visibly stop.

const Gun := preload("res://player/gun.gd")
const Shape := preload("res://abilities/shape.gd")
const Kit := preload("res://abilities/kit.gd")
const Aim := preload("res://abilities/aim.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Look := preload("res://ui/look.gd")

const TICK := 1.0 / 60.0
const BYTES := 32


class Shot:
	var hero := 0 # index
	var slot := 0 # of the ability
	var owner := 0 # slot of the player
	var crew := 0
	var born := 0 # the shooter's command
	var from := Vector3.ZERO
	var direction := Vector3.FORWARD
	var speed := 0.0 # metres per second
	var reach := 0.0 # metres
	var damage := 0 # server only
	var seen := 0.0 # server only: the tick at which the shooter saw everyone else
	var picture := 0.0 # server only: the tick at which the shooter saw the cart
	var age := 0 # server only: ticks already judged
	var node: Node3D # screens only
	var drawn := 0.0 # metres already shown
	var leaves := Vector3.INF # screens only: where the drawn thing it left is, in its own axes, see shot_from_drawn
	var last := 1 << 30 # the age at which its shooter ended it, see end_at()
	var done := -1.0 # age at which the screen stopped it

	func at(ticks: float) -> Vector3:
		return from + direction * minf(speed * ticks * TICK, reach)


static func ability_of(s: Shot) -> RefCounted:
	return preload("res://heroes/list.gd").all()[s.hero].abilities[s.slot]


static func straight(from: Vector3, direction: Vector3, speed: float, ticks: float) -> Vector3:
	return from + direction * speed * ticks * TICK


var all: Array[Shot] = []
var _heard := {} # [owner, born, slot] of shots told to this machine, which hears of each more than once


func clear() -> void:
	for s in all:
		if is_instance_valid(s.node):
			s.node.queue_free()
	all.clear()
	_heard.clear()


## Whoever shot these has left.
func drop(owner: int) -> void:
	for i in range(all.size() - 1, -1, -1):
		if all[i].owner == owner:
			if is_instance_valid(all[i].node):
				all[i].node.queue_free()
			all.remove_at(i)


## The shooter has ended their shot `age` ticks into it.
func end_at(owner: int, slot: int, age: int) -> void:
	for s in all:
		if s.owner == owner and s.slot == slot:
			s.last = mini(s.last, maxi(0, age))


## Gone from the screen: the server has said where it ended.
func take(owner: int, slot: int) -> void:
	for i in range(all.size() - 1, -1, -1):
		if all[i].owner == owner and all[i].slot == slot:
			if is_instance_valid(all[i].node):
				all[i].node.queue_free()
			all.remove_at(i)


func add(s: Shot) -> void:
	if all.size() > 200: # nobody is drawing them
		all = all.filter(func(o: Shot) -> bool: return s.born - o.born < 300)
	all.append(s)


static func make(p: Node, slot: int, c: RefCounted, from: Vector3, direction: Vector3, speed: float, reach: float) -> Shot:
	var s := Shot.new()
	s.hero = p.hero.index
	s.slot = slot
	s.owner = p.slot
	s.crew = p.crew
	s.born = c.tick
	s.from = from
	s.direction = direction.normalized()
	s.speed = speed
	s.reach = reach
	return s


# ---- server

## Takes a shot on the server and tells the others.
func fire(server: RefCounted, p: Node, s: Shot, c: RefCounted, damage: int) -> void:
	s.damage = damage
	s.seen = server.seen_by(p, c)
	s.picture = server.cart_seen(c)
	add(s)
	server.show_flight(p, pack(s))


## Once per tick, after everyone's commands.
func advance(server: RefCounted) -> void:
	var newest: int = server.now() - 1
	for i in range(all.size() - 1, -1, -1):
		var s := all[i]
		var ability := ability_of(s)
		var own := 1 << 30 # how far into it its shooter's own commands have come
		if ability.shot_held:
			var shooter: Node = server.session().by_slot(s.owner)
			own = server.commands_of(shooter) - s.born if shooter else own
		var ended := false
		while not ended and s.age < mini(s.last, own) and s.seen + s.age + 1 <= newest:
			var a := s.at(s.age)
			s.age += 1
			var b := s.at(s.age)
			ended = _judge(server, s, a, b) or s.speed * s.age * TICK >= s.reach
		if not ended and s.age >= s.last: # ended by its shooter, where it has got to
			_cut(server, s)
			ended = true
		if ended:
			all.remove_at(i)


func _cut(server: RefCounted, s: Shot) -> void:
	var shooter: Node = server.session().by_slot(s.owner)
	if not shooter:
		return
	var at := s.at(s.age)
	ability_of(s).shot_ends(server, s, at, Vector3.ZERO, null, "cut", null)
	server.acted.emit({ability = "bolt_end", player = shooter.id, tick = s.born, age = s.age, used = s.seen + s.age,
			victim = 0, stopped = "cut", at = at})


## Whether it is what their weapon shoots: only that can be taken out of the air, see Ability.catches.
static func basic(s: Shot) -> bool:
	return s.slot in [Kit.WEAPON, Kit.MOVE] # MOVE: Korda's Lash


## One tick of flight from a to b. True if it stopped there.
func _judge(server: RefCounted, s: Shot, a: Vector3, b: Vector3) -> bool:
	var session: Node = server.session()
	var shooter: Node = session.by_slot(s.owner)
	if not shooter:
		return true
	var space: PhysicsDirectSpaceState3D = shooter.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(a, b, Gun.WORLD_LAYER | MapData.ALL_BARRIERS)
	query.hit_from_inside = true
	var wall := space.intersect_ray(query)
	var end: Vector3 = wall.position if wall else b
	var seen := s.seen + s.age
	var wide: float = ability_of(s).shot_radius
	var shield := Aim.stop(session, shooter, a, end, s.born + s.age, seen, s.picture + s.age, true, basic(s), wide)
	var nearest: float = shield[0]
	if wide > 0.0: # a wide one also touches what it only brushes
		for t in session.things.targets(s.crew, s.born + s.age):
			var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, s.born + s.age, seen))
			if shape.is_empty():
				continue
			var d := Shape.cylinder(a, end, shape.centre, shape.radius + wide, shape.height + wide * 2.0)
			if d >= 0.0 and d < nearest:
				nearest = d
				shield = [d, "thing", t]
	var victim: Node = null
	for q: Node in session.players.values():
		if q.crew == s.crew or not q.alive or not q.track.sample(seen):
			continue
		if not q.track.alive or q.track.life != q.life:
			continue
		var d := Gun.body_hit(a, end, q.track.pos - Vector3(0, wide, 0), q.hero.body_radius + wide, q.hero.body_height + wide * 2.0)
		if d >= 0.0 and d < nearest:
			nearest = d
			victim = q
	if victim or nearest < INF:
		end = a + s.direction * nearest
	elif not wall and s.speed * s.age * TICK < s.reach:
		return false
	var met: String = "" if victim else (shield[1] if nearest < INF else ("wall" if wall else ""))
	var thing: Object = shield[2] if met in ["bell", "thing", "screen", "ring"] else null # for a ring, whose it is
	var off: Vector3 = wall.normal if met == "wall" and wall.normal != Vector3.ZERO else -s.direction
	if met == "magnet":
		server.caught(shield[2], s.damage, shooter, a)
		ability_of(s).shot_caught(server, s)
	elif not ability_of(s).shot_ends(server, s, end, off, victim, met, thing):
		if victim:
			server.damage(victim, s.damage, shooter.id, false, true)
		elif met == "ring":
			thing.kit.earn(s.damage * thing.hero.charge_per_stopped)
		elif thing:
			server.hurt_thing(thing, s.damage, shooter)
	server.acted.emit({ability = "bolt_end", player = shooter.id, tick = s.born, age = s.age, used = seen,
			victim = victim.id if victim else 0, stopped = met, at = end})
	return true


# ---- the wire

static func pack(s: Shot) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BYTES)
	b[0] = s.hero << 4 | s.slot << 1 | s.crew
	b[1] = s.owner
	b.encode_u32(2, s.born)
	for i in 3:
		b.encode_float(6 + i * 4, s.from[i])
		b.encode_float(18 + i * 4, s.direction[i])
	b[30] = roundi(s.speed)
	b[31] = roundi(s.reach)
	return b


## A client hears of somebody else's shot.
func read(b: PackedByteArray) -> void:
	if b.size() != BYTES or b[0] >> 4 >= preload("res://heroes/list.gd").all().size():
		return
	var s := Shot.new()
	s.hero = b[0] >> 4
	s.slot = b[0] >> 1 & 7
	s.crew = b[0] & 1
	s.owner = b[1]
	s.born = b.decode_u32(2)
	s.from = Vector3(b.decode_float(6), b.decode_float(10), b.decode_float(14))
	s.direction = Vector3(b.decode_float(18), b.decode_float(22), b.decode_float(26))
	s.speed = b[30]
	s.reach = b[31]
	var key := [s.owner, s.born, s.slot]
	if _heard.has(key):
		return
	_heard[key] = true
	if _heard.size() > 400:
		for old: Array in _heard.keys().slice(0, 200):
			_heard.erase(old)
	add(s)


# ---- on screen

## `own`: the tick this machine's player is drawn at, `others`: everyone else's.
func draw(view: Node3D, own: float, others: float) -> void:
	for i in range(all.size() - 1, -1, -1):
		var s := all[i]
		var mine: bool = Session.local != null and Session.local.slot == s.owner
		var age := (own + 1.0 if mine else others) - s.born
		if age < 0.0:
			continue # not there yet on this screen
		if s.done >= 0.0:
			if is_instance_valid(s.node):
				s.node.queue_free()
			all.remove_at(i)
			continue
		var ability := ability_of(s)
		var far := minf(s.speed * minf(age, s.last) * TICK, s.reach)
		if not is_instance_valid(s.node):
			s.node = ability.shot_node(Look.BLUE if Session.local and Session.local.crew == s.crew else Look.foe) if ability else null
			if not s.node:
				all.remove_at(i)
				continue
			view.add_child(s.node)
			view.call("_sound", ability.shot_left, s.from)
			s.node.global_position = s.from
			s.node.global_basis = Basis.looking_at(s.direction, Vector3.RIGHT if absf(s.direction.y) > 0.99 else Vector3.UP)
			_left(s, mine)
		var a := s.from + s.direction * s.drawn
		var b := s.from + s.direction * far
		var stop := _visibly_stopped(s, a, b, own, others)
		s.drawn = far
		s.node.global_position = b if stop == Vector3.INF else stop
		if stop == Vector3.INF: # out of the thrower, not out of the eye
			s.node.global_position += s.node.global_basis * (s.leaves if s.leaves != Vector3.INF else ability.shot_muzzle(mine) as Vector3) * maxf(0.0, 1.0 - far / 9.0)
		if stop != Vector3.INF:
			s.done = age
			s.node.set_meta("stopped", true)
			var side: Color = Look.BLUE if Session.local and Session.local.crew == s.crew else Look.foe
			view.call("stopped", a, stop, s.direction, side)
			if ability.shot_met:
				Vfx.play(ability.shot_met, stop, {"way": s.direction, "side": side, "charge": s.node.get("charge"), "own": mine})
			if ability.shot_met_sound:
				view.call("_sound", ability.shot_met_sound, stop)
		elif far >= s.reach or age >= s.last:
			if far >= s.reach and ability.shot_bursts: # in the air
				Vfx.play(ability.shot_met, b, {"way": s.direction, "side": Look.BLUE if Session.local and Session.local.crew == s.crew else Look.foe, "own": mine})
				view.call("_sound", ability.shot_met_sound, b) # ui/ears_world.gd says the same for heroes' own
			s.node.queue_free()
			all.remove_at(i)


## The flash at the gun that is drawn, where this shot leaves it.
func _left(s: Shot, mine: bool) -> void:
	var p: Node = Session.by_slot(s.owner)
	if not p or not is_instance_valid(Vfx.stage):
		return
	var look: Node = p.look_node()
	var body: Variant = look.get("_body") if look else null
	var charge: float = body.charge if body is Node and "charge" in body else 0.0
	s.node.set("charge", charge)
	var at: Vector3 = Vfx.stage.muzzle(p, s.from, s.from + s.direction)
	if ability_of(s).shot_from_drawn and at.distance_to(s.from) < 2.5: # out of the very thing it is seen to leave
		s.leaves = s.node.global_basis.inverse() * (at - s.from)
	Vfx.play(ability_of(s).shot_left, at, {"way": s.direction, "own": mine, "charge": charge})


## Where between a and b the screen shows something in the way, INF if nothing.
func _visibly_stopped(s: Shot, a: Vector3, b: Vector3, own: float, others: float) -> Vector3:
	if a.distance_squared_to(b) < 0.000001 or not Session.local:
		return Vector3.INF
	var space := Session.local.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(a, b, Gun.WORLD_LAYER | MapData.ALL_BARRIERS)
	query.hit_from_inside = true
	var wall := space.intersect_ray(query)
	var nearest: float = a.distance_to(wall.position) if wall else INF
	var taken := Vector3.INF # where the magnet that takes it is
	var mine := Session.local.slot == s.owner
	var cart: float = Session.cart.blocks(a, b, own)
	if cart >= 0.0 and cart < nearest:
		nearest = cart
	for t in Session.things.walls(int(own)):
		var d := Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0 and d < nearest:
			nearest = d
	var wide: float = ability_of(s).shot_radius
	var screen: float = Session.things.screen(s.crew, a, b, int(own), own)[0]
	if screen < nearest:
		nearest = screen
	for t in Session.things.all:
		if t.ability.thing_target and t.ability.thing_foe(t) == s.crew and t.health > 0 and t.stands(int(own)):
			var shape: Dictionary = t.ability.thing_shape(t, t.ability.thing_seen(t, int(own) + 1, others))
			if not shape.is_empty():
				var d := Shape.cylinder(a, b, shape.centre, shape.radius + wide, shape.height + wide * 2.0)
				if d >= 0.0 and d < nearest:
					nearest = d
	for q: Node in Session.players.values():
		if q.crew == s.crew or not q.view.visible or not q.alive:
			continue
		var feet: Vector3 = q.view.global_position
		if q.hero.shield > 0.0 and (q.kit.act() if q.is_local else q.track.act) & Kit.ACT_SHIELD:
			var d := Shape.enter_ball(a, b, feet + Vector3(0, 1.0, 0), q.hero.shield)
			if d >= 0.0 and d < nearest and not Aim.lets_by(Session, s.crew, a, b, feet + Vector3(0, 1.0, 0), q.hero.shield, int(own), others):
				nearest = d
		var d := Gun.body_hit(a, b, feet - Vector3(0, wide, 0), q.hero.body_radius + wide, q.hero.body_height + wide * 2.0)
		if d >= 0.0 and d < nearest and not (mine and q.is_local):
			nearest = d
	if basic(s):
		var met := Aim.drawn_magnet(s.crew, a, b, wide)
		if met[0] < nearest:
			nearest = met[0]
			taken = met[1]
	return taken if taken != Vector3.INF else a + s.direction * nearest if nearest < INF else Vector3.INF
