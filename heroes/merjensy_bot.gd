extends RefCounted
## How a bot plays Merjensy: beams whoever is in reach and keeps off them, puts lamps where the squad
## fights (the point, the road ahead of the cart, side doors) and keeps the last one for a flank, feeds a
## hurt friend's lamp, bursts a lamp somebody stands on, and lights everything when her crew is gathered
## in a fight. It knows only what she would: what it can see, and whom the lamps show.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Player := preload("res://player/player.gd")

const THINK := 10 # ticks between ideas
const FEED_BELOW := 0.6 # of a friend's health
const FEED_UNTIL := 0.9
const SPREAD := 7.0 # metres between two lamps in one place
# the hall's side doors, seen from either crew
const SIDE_DOORS := [Vector3(-13.6, 0, -11.4), Vector3(-13.6, 0, 11.4), Vector3(13.6, 0, -11.4), Vector3(13.6, 0, 11.4)]

var suits := Vector3(8, 12, 16) # metres to who she beams: at least, best, at most

var _mode := "" # "", "throw", "feed", "burst"
var _spot := Vector3.INF
var _lamp: RefCounted
var _friend: Player
var _until := 0


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := INF
	if fresh:
		var to: Vector3 = target.global_position - p.global_position
		far = to.length()
	if _mode != "" and c.tick > _until:
		_mode = ""
	if _mode == "" and (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain, far)
	match _mode:
		"throw":
			_throw(p, c, brain)
		"burst":
			_burst(p, c, brain)
		"feed":
			if not _feed(p, c, brain, far):
				_mode = ""
	if _mode == "" and fresh and far <= p.hero.bot_reach + 0.5 and c.tick - brain._seen_since > brain._react and not target.protected:
		var d: Vector3 = target.center() - p.eye()
		if c.look_direction().angle_to(d) < atan(0.55 / maxf(1.0, d.length())) + 0.02:
			c.buttons |= Command.FIRE
	return move


func _think(p: Player, c: Command, brain: RefCounted, far: float) -> void:
	if not brain.awake():
		return
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	var lit: Array = lamps.lamps(Session.things, p, c.tick)
	if p.kit.can_use(Kit.ULTIMATE) and _gathered(p, brain, lit):
		c.buttons |= Command.ULTIMATE
		brain.call_big(p.global_position)
		return
	if p.kit.can_use(Kit.ONE):
		var overload: RefCounted = p.hero.abilities[Kit.ONE]
		for t: RefCounted in lit:
			var middle: Vector3 = t.pos + Vector3(0, 0.35, 0)
			if p.eye().distance_to(middle) > overload.reach or brain.nav.blocked(p.eye(), middle):
				continue
			for q: Player in Session.players.values():
				if q.crew != p.crew and q.alive and not q.protected and q.global_position.distance_to(t.pos) < 3.0 and _knows(p, brain, q):
					_mode = "burst"
					_lamp = t
					_until = c.tick + 40
					return
	if far > 8.0:
		for q: Player in Session.players.values():
			if q.crew != p.crew or not q.alive or q.health >= q.hero.health * FEED_BELOW:
				continue
			var t := _lamp_over(p, lit, q, c.tick)
			if t and p.eye().distance_to(t.pos) <= p.hero.abilities[Kit.WEAPON].feed_reach and not brain.nav.blocked(p.eye(), t.pos + Vector3(0, 0.35, 0)):
				_mode = "feed"
				_lamp = t
				_friend = q
				_until = c.tick + 240
				return
	if p.kit.can_use(Kit.TWO):
		var spot := _place(p, brain, c.tick)
		if spot != Vector3.INF:
			_mode = "throw"
			_spot = spot
			_until = c.tick + 60


## Seen by it, or shown by a lamp.
func _knows(p: Player, brain: RefCounted, q: Player) -> bool:
	return Session.reveals.shows(p.crew, q.slot) or q.global_position.distance_to(p.global_position) < 30.0 and brain._sees(p, q)


## The lit lamp of hers whose light `q` is in, or null.
func _lamp_over(p: Player, lit: Array, q: Player, tick: int) -> RefCounted:
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	for t: RefCounted in lit:
		if Lamp.reaches(p.get_world_3d().direct_space_state, Session.things, t.pos, lamps.light, q.global_position, tick):
			return t
	return null


## A fight going on around her or her lamps, with three friends by them.
func _gathered(p: Player, brain: RefCounted, lit: Array) -> bool:
	if lit.is_empty():
		return false
	var by_lamp := func(at: Vector3, within: float) -> bool: return lit.any(func(t: RefCounted) -> bool: return t.pos.distance_to(at) < within)
	var enemies := 0
	var friends := 0
	for q: Player in Session.players.values():
		if not q.alive or q == p:
			continue
		if q.crew != p.crew:
			var at: Vector3 = q.global_position
			enemies += int((at.distance_to(p.global_position) < 20.0 or by_lamp.call(at, 20.0)) and _knows(p, brain, q))
		else:
			friends += int(by_lamp.call(q.global_position, 10.0))
	if brain.urgent or brain.big(p.global_position):
		return enemies >= 1 and friends >= 2
	return enemies >= 2 and friends >= 2 or enemies >= 1 and friends >= 3


## Where the next lamp should go, or Vector3.INF.
func _place(p: Player, brain: RefCounted, tick: int) -> Vector3:
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	var planted := []
	for i in Lamp.COUNT:
		var t: RefCounted = lamps.thing_of(Session.things, p, i)
		if t:
			planted.append(t.pos)
	var racked := Lamp.count(p.kit, Lamp.RACK)
	var here := p.global_position
	var covered := func(at: Vector3, within: float) -> bool:
		return planted.any(func(l: Vector3) -> bool: return Vector2(l.x - at.x, l.z - at.z).length() < within and absf(l.y - at.y) < 2.0)
	if racked == 0:
		# all out: the oldest is brought along once the fight has moved
		if planted.is_empty() or Lamp.count(p.kit, Lamp.OUT) == 0:
			return Vector3.INF
		if here.distance_to(brain.goal) < 10.0 and not covered.call(brain.goal, 11.0) and planted.all(func(l: Vector3) -> bool: return l.distance_to(here) > 14.0):
			return _aim_point(p, brain.goal)
		return Vector3.INF
	var last := racked == 1 and planted.size() >= 2
	var wishes: Array = []
	if not last:
		if here.distance_to(brain.goal) < 13.0 and not covered.call(brain.goal, SPREAD):
			var side: Vector3 = (brain.goal - here).cross(Vector3.UP)
			side.y = 0
			wishes.append(brain.goal + side.normalized() * 1.2)
		if brain.road != Vector3.INF and here.distance_to(brain.road) < 13.0 and not covered.call(brain.road, SPREAD):
			wishes.append(brain.road)
		if planted.is_empty() and brain.cart_at != Vector3.INF and here.distance_to(brain.cart_at) < 9.0:
			# nothing out yet and the fight is here
			wishes.append(here + (brain.cart_at - here) * 0.5)
	var doors: Array = SIDE_DOORS.duplicate() if not MapData.terrain else MapData.terrain.tactics.doors + MapData.terrain.tactics.doors.map(MapData.rotate_point)
	for home in 2:
		for room in 2:
			for d: Dictionary in MapData.room_doors(home, room):
				doors.append(d.out)
	for door: Vector3 in doors:
		if here.distance_to(door) < 11.0 and not covered.call(door, 9.0):
			wishes.append(door)
	for wish: Vector3 in wishes:
		var at := _aim_point(p, wish)
		if at != Vector3.INF:
			return at
	return Vector3.INF


## `at` if a throw aimed there really ends there, else Vector3.INF.
func _aim_point(p: Player, at: Vector3) -> Vector3:
	var lamps: RefCounted = p.hero.abilities[Kit.TWO]
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var floor_hit := Lamp.Ground.ray(space, at + Vector3(0, 1.5, 0), at + Vector3(0, -4.0, 0))
	if not floor_hit:
		return Vector3.INF
	var spot: Vector3 = floor_hit.position
	var eye := p.eye()
	var lands := Lamp.landing(space, eye, (spot + Vector3(0, 0.05, 0) - eye).normalized(), lamps.reach, Session.cart, p._tick - 1.0)
	return spot if lands != Vector3.INF and lands.distance_to(spot) < 2.0 else Vector3.INF


## Turns toward `at`. True once it is within `within` radians.
func _turn(p: Player, c: Command, brain: RefCounted, at: Vector3, within: float) -> bool:
	var d := at - p.eye()
	var yaw := atan2(-d.x, -d.z)
	var pitch := asin(clampf(d.normalized().y, -1, 1))
	var step: float = brain.turn_step()
	brain._yaw = wrapf(brain._yaw + clampf(wrapf(yaw - brain._yaw, -PI, PI), -step, step), -PI, PI)
	brain._pitch = clampf(brain._pitch + clampf(pitch - brain._pitch, -step, step), -1.5, 1.5)
	c.yaw = brain._yaw
	c.pitch = brain._pitch
	return c.look_direction().angle_to(d) < within


func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	if not p.kit.can_use(Kit.TWO):
		_mode = ""
		return
	if _turn(p, c, brain, _spot + Vector3(0, 0.05, 0), 0.04):
		c.buttons |= Command.ABILITY_2
		_mode = ""


func _burst(p: Player, c: Command, brain: RefCounted) -> void:
	if not p.kit.can_use(Kit.ONE) or _lamp.health <= 0 or c.tick >= _lamp.gone:
		_mode = ""
		return
	if _turn(p, c, brain, _lamp.pos + Vector3(0, 0.35, 0), deg_to_rad(3)):
		c.buttons |= Command.ABILITY_1
		_mode = ""


## Holds the beam on the lamp. False when there is no more point.
func _feed(p: Player, c: Command, brain: RefCounted, far: float) -> bool:
	if far <= 8.0 or not is_instance_valid(_friend) or not _friend.alive or _friend.health >= _friend.hero.health * FEED_UNTIL \
			or _lamp.health <= 0 or c.tick >= _lamp.gone or _friend.global_position.distance_to(_lamp.pos) > 4.5:
		return false
	if _turn(p, c, brain, _lamp.pos + Vector3(0, 0.35, 0), 0.015):
		c.buttons |= Command.FIRE
	return true
