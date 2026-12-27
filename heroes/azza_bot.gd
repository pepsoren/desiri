extends RefCounted
## How a bot plays Azza: stays behind her front line, leads her fireballs, lays frost where the cart is fought
## over, on whoever runs at her or in a narrow way, drains when she is hurt, and sends Blackfire into two or
## more together, bursting it as it passes them.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Fireball := preload("res://abilities/azza_fireball.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")

const BEHIND := 12.0 # metres behind her front line
const FIGHT := 30.0 # metres between her front and theirs that count as a fight
const CHASER := 9.0 # metres: somebody coming for her
const NARROW := 2.5 # metres to each side: a doorway or an alley
const LEAD := 0.5 # share of the flight it leads by: they strafe
const HURT := 0.65 # share of health below which she drains
const TOGETHER := 5.0 # metres between two who are close together
const THINK := 9 # ticks between ideas
const CAST := 19.0 # metres: further off, they have walked away before the orb is there
const AIMING := 50 # ticks at most to line up the frost

var suits := Vector3(12, 18, 25) # metres to who they shoot at: at least, best, at most

var _spot := Vector3.INF # where the frost shall go
var _until := 0
var _pressed := false
var _call := Vector3.INF # where Blackfire is meant to go
var _whom: Player # and who it was called at, if anybody
var _turning := Vector2.INF # her own yaw and pitch while she lines up a spot: the brain would pull it to its target
var _from := Vector3.ZERO # where her orb left from, and which way it went
var _way := Vector3.ZERO
var _worth := 0.0 # the most the orb would have done, so far


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	var draining: bool = p.kit.phase[Kit.ONE] == Phase.WINDUP or p.kit.can_use(Kit.ONE) and p.health < p.hero.health * HURT \
			and brain._target != null and brain._target.global_position.distance_to(p.global_position) <= Drain.REACH - 4.0
	var target: Player = brain._target
	brain.shot_speed = (Drain.SPEED if draining else Fireball.SPEED) / LEAD
	if brain.trigger and target and p.eye().distance_to(target.center()) < Fireball.REACH - 1.0:
		c.buttons |= Command.FIRE
		if draining and p.kit.can_use(Kit.ONE) and brain.awake():
			c.buttons |= Command.ABILITY_1
	if (c.tick + p.slot) % THINK == 0:
		_post(p, brain)
	if p.kit.phase[Kit.ULTIMATE] != Phase.WINDUP and _spot == Vector3.INF:
		_turning = Vector2.INF
	match p.kit.phase[Kit.ULTIMATE]:
		Phase.WINDUP:
			if _call != Vector3.INF:
				var at := _call
				if is_instance_valid(_whom) and _whom.alive and brain.knows(_whom, 60): # where they will be by then
					var time: float = p.kit.left[Kit.ULTIMATE] / 60.0 + p.eye().distance_to(_whom.center()) / Blackfire.SPEED
					at = _whom.global_position + Vector3(0, 0.9, 0) + (_whom.velocity * Vector3(1, 0, 1) * time * 0.2).limit_length(3.0)
				_line_up(p, c, brain, at)
			c.buttons &= ~Command.FIRE
			_from = p.eye()
			_way = c.look_direction()
			_worth = 0.0
		Phase.ACTIVE:
			_burst(p, c, brain)
		_:
			if _spot != Vector3.INF:
				_throw(p, c, brain)
			elif (c.tick + p.slot) % THINK == 0 and brain.awake():
				_think(p, c, brain)
	return move


## Behind whoever of her crew stands furthest forward, as seen from the other crew.
func _post(p: Player, brain: RefCounted) -> void:
	brain.post = Vector3.INF
	if brain.crew_job in brain.HAULERS:
		return
	var foes: Array = brain.ken.foes(p._tick, 150)
	var front := Vector3.INF
	var theirs := Vector3.ZERO
	var near := FIGHT
	for q: Player in Session.players.values():
		if q.crew != p.crew or q == p or not q.alive:
			continue
		for s: RefCounted in foes:
			var d: float = q.global_position.distance_to(s.at)
			if d < near:
				near = d
				front = q.global_position
				theirs = s.at
	if front == Vector3.INF:
		return
	var back := (front - theirs) * Vector3(1, 0, 1)
	if back.length() < 0.5:
		return
	back = back.normalized()
	for far: float in [BEHIND, BEHIND * 0.7, BEHIND * 0.4]:
		var want: Vector3 = front + back * far
		var at: Vector3 = brain.nav.sound(want)
		if brain._flat(at, want) < 2.5 and brain._flat(at, brain.goal) < 24.0:
			brain.post = at
			return


func _think(p: Player, c: Command, brain: RefCounted) -> void:
	var foes: Array[Player] = []
	var closest := INF
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not (brain.knows(q, 90) or brain._sees(p, q)):
			continue
		foes.append(q)
		closest = minf(closest, q.global_position.distance_to(p.global_position))
	if p.kit.can_use(Kit.ULTIMATE) and p.health > p.hero.health * 0.35 and closest > 6.0:
		var at := _for_blackfire(p, brain, foes)
		if at != Vector3.INF:
			_whom = null
			for q in foes:
				if q.global_position.distance_to(at) < 2.5 and (not _whom or q.global_position.distance_to(at) < _whom.global_position.distance_to(at)):
					_whom = q
			c.buttons |= Command.ULTIMATE
			c.buttons &= ~Command.FIRE
			_call = at
			brain.call_big(at)
			return
	if p.kit.can_use(Kit.ALT):
		var at := _for_frost(p, brain, foes)
		if at != Vector3.INF and Frost.aim(p, (at + Vector3(0, 0.05, 0) - p.eye()).normalized(), c.tick) != Vector3.INF:
			_spot = at
			_until = c.tick + AIMING
			_pressed = false


## Two or more close together, or the cart while both crews are at it. In sight and not at arm's length.
func _for_blackfire(p: Player, brain: RefCounted, foes: Array[Player]) -> Vector3:
	var best := Vector3.INF
	var most := 1
	for q in foes:
		var group: Array = foes.filter(func(o: Player) -> bool: return o.global_position.distance_to(q.global_position) < TOGETHER)
		if group.size() > most:
			var sum := Vector3.ZERO
			for o: Player in group:
				sum += o.global_position
			var at: Vector3 = sum / group.size() + Vector3(0, 0.9, 0)
			if _open(p, brain, at):
				most = group.size()
				best = at
	if best != Vector3.INF or brain.cart_at == Vector3.INF:
		return best
	var theirs := foes.filter(func(q: Player) -> bool: return q.global_position.distance_to(brain.cart_at) < 6.0)
	if theirs.is_empty() or not Session.players.values().any(func(q: Player) -> bool:
			return q.crew == p.crew and q != p and q.alive and q.global_position.distance_to(brain.cart_at) < 8.0):
		return best
	var at: Vector3 = (theirs[0] as Player).global_position + Vector3(0, 0.9, 0)
	return at if _open(p, brain, at) else Vector3.INF


static func _open(p: Player, brain: RefCounted, at: Vector3) -> bool:
	var d := at.distance_to(p.eye())
	return d > 8.0 and d < CAST and brain.clear(p.eye(), at)


## On a chaser, on the cart while they are at it, or on somebody in a narrow way.
func _for_frost(p: Player, brain: RefCounted, foes: Array[Player]) -> Vector3:
	var reach := Frost.THROW - 1.0
	for q in foes:
		var to := p.global_position - q.global_position
		if to.length() < CHASER and (q.velocity.dot(to) > 0.0 or to.length() < 5.0) and brain._sees(p, q):
			return q.global_position + q.velocity * Vector3(0.5, 0, 0.5)
	if brain.cart_at != Vector3.INF and brain._flat(p.global_position, brain.cart_at) < reach:
		var sum := Vector3.ZERO
		var there := 0
		for q in foes:
			if q.global_position.distance_to(brain.cart_at) < 6.0:
				sum += q.global_position
				there += 1
		if there > 0:
			return sum / there
	for q in foes:
		if not q.grounded or q.global_position.distance_to(p.global_position) > reach or not brain._sees(p, q):
			continue
		var ahead := (q.global_position - p.global_position) * Vector3(1, 0, 1)
		var side := ahead.normalized().rotated(Vector3.UP, PI / 2) * NARROW
		var chest := q.global_position + Vector3(0, 1.0, 0)
		if brain.nav.blocked(chest, chest + side) and brain.nav.blocked(chest, chest - side):
			return q.global_position + q.velocity * Vector3(0.7, 0, 0.7)
	return Vector3.INF


## Turns to the spot, holds the key and lets go once it is lined up.
func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	var off := _line_up(p, c, brain, _spot + Vector3(0, 0.05, 0))
	if off < 0.03 and _pressed or c.tick > _until or not p.kit.can_use(Kit.ALT):
		_spot = Vector3.INF # let go: thrown if it was held and there is room
		_turning = Vector2.INF
		return
	c.buttons |= Command.ALT
	_pressed = true


## Turns toward `at` at the pace a bot can, whatever else it has its eye on. Returns how far off it still is.
func _line_up(p: Player, c: Command, brain: RefCounted, at: Vector3) -> float:
	c.buttons &= ~Command.FIRE
	if _turning == Vector2.INF:
		_turning = Vector2(c.yaw, c.pitch)
	var way := (at - p.eye()).normalized()
	var want := Vector2(atan2(-way.x, -way.z), asin(clampf(way.y, -1, 1)))
	var step: float = brain.turn_step()
	_turning.x = wrapf(_turning.x + clampf(wrapf(want.x - _turning.x, -PI, PI), -step, step), -PI, PI)
	_turning.y = clampf(_turning.y + clampf(want.y - _turning.y, -step, step), -1.5, 1.5)
	brain._yaw = _turning.x
	brain._pitch = _turning.y
	c.yaw = _turning.x
	c.pitch = _turning.y
	return absf(wrapf(want.x - _turning.x, -PI, PI)) + absf(want.y - _turning.y)


## E again once the orb is past the best it will do.
func _burst(p: Player, c: Command, brain: RefCounted) -> void:
	var age: int = (c.tick - p.kit.memory[Blackfire.BORN]) & 0xFFFF
	var at := _from + _way * Blackfire.SPEED * age / 60.0
	var worth := 0.0
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not brain.knows(q, 90):
			continue
		var far := q.center().distance_to(at)
		if far < Blackfire.BURST - 1.5 and not brain.nav.blocked(at, q.center()):
			worth += Blackfire.damage_at(far)
	if worth < _worth - 4.0 and _worth > 0.0 and not p.kit.held >> Kit.ULTIMATE & 1:
		c.buttons |= Command.ULTIMATE
		return
	c.buttons &= ~Command.ULTIMATE
	_worth = maxf(_worth, worth)
