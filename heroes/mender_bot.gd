extends RefCounted
## How a bot plays the new healer: stands back behind his crew and lobs spit at whoever is in front of them, throws
## quills at the friend who has lost the most, leaps off from somebody on top of him or to catch the others up, and
## sends the creature into enemies who stand together where his crew can shoot them. His aim has the brain's errors.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Spit := preload("res://abilities/mender_spit.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Ground := preload("res://abilities/ground.gd")

const NEAR := 10.0 # metres: nearer than this he steps back
const THINK := 10 # ticks between ideas
const LOST := 40 # health gone before a friend is worth a quill
const THROW := 34.0 # metres to the furthest friend he tries for
const ON_HIM := 6.0 # metres: somebody this near is on him
const TOO_CLOSE := 9.0 # and nobody this near may be while he sends the creature
const CROWD := 4.0 # metres round one of them within which the others count as with them
const BEHIND := 22.0 # metres from his place at which he leaps to catch up
const FLIGHT := 12.0 # metres a leap carries, about

var suits := Vector3(10, 15, 22) # metres to who he spits at: at least, best, at most

var _mode := "" # "", "quill", "leap", "fetch"
var _friend: Player
var _spot := Vector3.INF # where the creature is to go
var _way := Vector3.ZERO # of the leap
var _until := 0
var _sent := false # the key has been pressed
var _life := -1


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.ALT | Command.ABILITY_1 | Command.ULTIMATE | Command.RELOAD)
	if p.life != _life:
		_life = p.life
		_done(brain)
	var spit: Spit = p.hero.abilities[Kit.WEAPON]
	brain.shot_speed = spit.speed_of(p)
	brain.shot_gravity = spit.gravity
	if _mode == "" and p.kit.phase[Kit.ONE] != Phase.ACTIVE and (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain, move)
	match _mode:
		"quill":
			_throw(p, c, brain)
		"leap":
			_leap(p, c, brain)
		"fetch":
			_send(p, c, brain)
	if p.kit.phase[Kit.ONE] == Phase.ACTIVE: # the second jump goes the way he looks as they land
		brain.hand_aim = p.eye() + _way * 20.0
	elif _mode == "":
		brain.hand_aim = Vector3.INF
		if brain.trigger and p.eye().distance_to(brain._target.center()) < Spit.REACH - 3.0:
			c.buttons |= Command.FIRE
	var near := _nearest(p, brain)
	if near and not brain.firm and p.global_position.distance_to(near.global_position) < NEAR:
		var back: Vector3 = brain.back_off(p, near.global_position)
		if back != Vector3.ZERO:
			return back
	return move


func _done(brain: RefCounted) -> void:
	_mode = ""
	_friend = null
	_sent = false
	brain.hand_aim = Vector3.INF
	brain.hand_still = false


## The nearest of the other crew he can see, or null.
func _nearest(p: Player, brain: RefCounted) -> Player:
	var best: Player = null
	var far := 30.0
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected:
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d < far and brain._sees(p, q):
			best = q
			far = d
	return best


func _think(p: Player, c: Command, brain: RefCounted, move: Vector3) -> void:
	if not brain.awake():
		return
	var near := _nearest(p, brain)
	if near and p.grounded and p.kit.can_use(Kit.ONE) and p.global_position.distance_to(near.global_position) < ON_HIM:
		var way := _way_off(p, near.global_position)
		if way != Vector3.ZERO:
			_start_leap(way, c)
			return
	if p.kit.can_use(Kit.ULTIMATE):
		var spot := _crowd(p, c, brain)
		if spot != Vector3.INF:
			_mode = "fetch"
			_spot = spot
			_sent = false
			_until = c.tick + 90
			brain.call_big(spot)
			return
	if p.kit.can_use(Kit.ALT):
		_friend = _hurt_friend(p, c.tick, brain)
		if _friend:
			_mode = "quill"
			_sent = false
			_until = c.tick + 75
			return
	# the others are far ahead and nobody is about: leap after them
	if not near and p.grounded and p.kit.can_use(Kit.ONE) and move != Vector3.ZERO and brain._flat(p.global_position, brain.goal) > BEHIND:
		var way := Vector3(move.x, 0, move.z).normalized()
		var to: Vector3 = (brain.goal - p.global_position) * Vector3(1, 0, 1)
		if way.dot(to.normalized()) > 0.8 and _open(p, way, FLIGHT + 1.0):
			_start_leap(way, c)


func _start_leap(way: Vector3, c: Command) -> void:
	_mode = "leap"
	_way = way
	_until = c.tick + 60


## Whether nothing stands in the first `far` metres that way and there is floor where he would come down.
func _open(p: Player, way: Vector3, far: float) -> bool:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var from := p.global_position + Vector3(0, 1.4, 0)
	if Ground.ray(space, from, from + way * far):
		return false
	var end := p.global_position + way * FLIGHT
	var floor_hit := Ground.ray(space, end + Vector3(0, 3.0, 0), end + Vector3(0, -5.0, 0))
	return not floor_hit.is_empty() and not MapData.kept(floor_hit.position)


## A way to leap off from somebody, INF none: straight away from them if there is room, else to a side of that.
func _way_off(p: Player, from: Vector3) -> Vector3:
	var away := (p.global_position - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var way := away.rotated(Vector3.UP, turn)
		if _open(p, way, 8.0):
			return way
	return Vector3.ZERO


## The one who has lost the most health, in sight and with no quill of his in them; null if nobody is worth it.
func _hurt_friend(p: Player, tick: int, brain: RefCounted) -> Player:
	var has: Array = Quill.in_friends(p, tick).map(func(t: RefCounted) -> int: return t.extra)
	var best: Player = null
	var lost := LOST - 1
	for q: Player in Session.players.values():
		if q.crew != p.crew or q == p or not q.alive or q.slot in has or q.kit.under > 0:
			continue
		var gone := q.max_health() - q.health
		if gone > lost and q.global_position.distance_to(p.global_position) < THROW and brain.clear(p.eye(), q.center()):
			best = q
			lost = gone
	return best


## Turns to the friend, leading them, and throws once the view is there.
func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	var quill: Quill = p.hero.abilities[Kit.ALT]
	var phase: int = p.kit.phase[Kit.ALT]
	if not is_instance_valid(_friend) or not _friend.alive or c.tick > _until or _sent and phase != Phase.WINDUP \
			or not _sent and not p.kit.can_use(Kit.ALT):
		_done(brain)
		return
	var at := _friend.center()
	var flight := p.eye().distance_to(at) / quill.speed
	at += Vector3(_friend.velocity.x, 0, _friend.velocity.z) * flight * 0.8
	at.y += 0.5 * quill.gravity * flight * flight
	brain.hand_aim = at
	brain.hand_still = true
	if not _sent and p.kit.phase[Kit.WEAPON] != Phase.WINDUP and brain.hand_on(deg_to_rad(1.2)):
		c.buttons |= Command.ALT
		_sent = true


func _leap(p: Player, c: Command, brain: RefCounted) -> void:
	if p.kit.phase[Kit.ONE] == Phase.ACTIVE or c.tick > _until or not p.kit.can_use(Kit.ONE):
		_done(brain)
		return
	brain.hand_aim = p.eye() + _way * 20.0
	if brain.hand_on(deg_to_rad(8.0)):
		c.buttons |= Command.ABILITY_1


## Where two or more of them stand together, that his crew can shoot them or that the point or the cart is theirs for;
## INF if nowhere, or with somebody too close to him.
func _crowd(p: Player, c: Command, brain: RefCounted) -> Vector3:
	var fetch: Fetch = p.hero.abilities[Kit.ULTIMATE]
	var seen: Array[Player] = []
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected:
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d < TOO_CLOSE and brain._sees(p, q):
			return Vector3.INF
		if d < Fetch.REACH + 2.0 and brain._sees(p, q):
			seen.append(q)
	var best := Vector3.INF
	var score := 0
	for q in seen:
		var middle := Vector3.ZERO
		var n := 0
		for o in seen:
			if o.global_position.distance_to(q.global_position) < CROWD:
				middle += o.global_position
				n += 1
		if n < 2 or n <= score:
			continue
		middle /= n
		var at_stake: bool = MapData.on_point(middle) or brain.cart_at != Vector3.INF and brain._flat(middle, brain.cart_at) < 8.0
		var shooters := Session.players.values().any(func(f: Player) -> bool:
			return f.crew == p.crew and f != p and f.alive and f.global_position.distance_to(middle) < 30.0 \
					and brain.clear(f.eye(), middle + Vector3(0, 1.0, 0)))
		if not at_stake and not shooters:
			continue
		var found := fetch.plan(p, atan2(p.global_position.x - middle.x, p.global_position.z - middle.z),
				atan2(middle.y - p.eye().y, Vector2(middle.x - p.eye().x, middle.z - p.eye().z).length()), Session.things)
		if found.ok and Vector2(found.at.x - middle.x, found.at.z - middle.z).length() < 2.5:
			best = found.at
			score = n
	return best


## Holds the key while he turns to the spot, and lets go once the circle is on it.
func _send(p: Player, c: Command, brain: RefCounted) -> void:
	if not p.kit.can_use(Kit.ULTIMATE):
		_done(brain)
		return
	var fetch: Fetch = p.hero.abilities[Kit.ULTIMATE]
	brain.hand_aim = _spot
	var found := fetch.plan(p, brain._yaw, brain._pitch, Session.things)
	var there: bool = found.ok and Vector2(found.at.x - _spot.x, found.at.z - _spot.z).length() < 1.8
	if _sent and (there and brain.hand_on(deg_to_rad(3.0)) or c.tick > _until):
		_done(brain) # let go
		return
	c.buttons |= Command.ULTIMATE
	_sent = true
