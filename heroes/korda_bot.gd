extends RefCounted
## How a bot plays Korda: on the first side it pricks from a distance to tie people and throws the Loop at the
## cart or the point when two of its crew are there; when somebody comes close or it is badly hurt it flips
## over, shoves them off and lashes; hurt below half, slowed or left alone it turns back. Playback goes at
## whoever it can reach before they get away, and the last reel comes down on two or more.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const State := preload("res://abilities/korda_state.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const Playback := preload("res://abilities/korda_playback.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Ground := preload("res://abilities/ground.gd")

const CLOSE := 13.0 # metres: somebody this near turns them over
const LOW := 80 # health: as does this
const AWAY := 18.0 # nobody nearer than this turns them back
const BIG := 12.0 # metres the last reel is worth it at
const QUIET := 120 # ticks without seeing anyone before it winds back and turns back
const THINK := 9
const AIMING := 30 # ticks at most to line the machine up

var suits := Vector3(16, 20, 30) # metres to who it shoots: at least, best, at most

var _cap := 0 # tick the Loop's key has been held since, 0 for not
var _spot := Vector3.INF
var _turning := Vector2.INF
var _seen_at := -10000


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.ALT | Command.RELOAD)
	var far := State.far(p.kit)
	suits = Vector3(1.5, 6, 14) if far else Vector3(16, 20, 30)
	var target: Player = brain._target
	var seen: bool = target != null and brain.knows(target, 30)
	var apart: float = target.global_position.distance_to(p.global_position) if seen else INF
	if seen and apart < 30.0:
		_seen_at = c.tick
	brain.shot_speed = Tape.LASH_SPEED if far else Tape.SPEED
	if _cap > 0:
		_throw(p, c, brain)
		return move
	if brain.trigger and apart < (Tape.LASH_REACH if far else Tape.REACH):
		c.buttons |= Command.FIRE
	elif c.tick - _seen_at > QUIET and p.kit.memory[State.SPENT] > 2:
		c.buttons |= Command.RELOAD
	if (c.tick + p.slot) % THINK == 0 and brain.awake():
		_think(p, c, brain, far, target if seen else null, apart)
	# on the far side it wants to be near, but not into a crowd when it is hurt
	if far and seen and apart > 8.0 and apart < 22.0 and p.health > p.hero.health * 0.55 and not brain.firm:
		return brain.toward(p, c.tick, target.global_position)
	return move


func _think(p: Player, c: Command, brain: RefCounted, far: bool, target: Player, apart: float) -> void:
	var foes := _enemies(p, brain)
	var close := foes.filter(func(q: Player) -> bool: return q.global_position.distance_to(p.global_position) < CLOSE)
	if p.kit.can_use(Kit.ULTIMATE):
		if foes.filter(func(q: Player) -> bool: return q.global_position.distance_to(p.global_position) < BIG).size() >= 2:
			c.buttons |= Command.ULTIMATE
			return
	if p.kit.can_use(Kit.ALT) and p.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE:
		var flips: bool
		if far:
			flips = p.health < p.hero.health * 0.5 or p.kit.status[Kit.SLOW] > 0 \
					or foes.all(func(q: Player) -> bool: return q.global_position.distance_to(p.global_position) > AWAY)
		else:
			flips = close.size() > 0 or p.health < LOW
		if flips:
			c.buttons |= Command.ALT
			return
	if far:
		if target and apart < Playback.REACH and brain.trigger and p.kit.can_use(Kit.TWO) \
				and not Playback.marked(Session.things, target, c.tick):
			c.buttons |= Command.ABILITY_2
		return
	if p.kit.can_use(Kit.ONE) and not foes.is_empty():
		var at := _worth(p, brain, foes, close)
		if at != Vector3.INF:
			_spot = at
			_cap = c.tick
			_turning = Vector2.INF


func _enemies(p: Player, brain: RefCounted) -> Array:
	return Session.players.values().filter(func(q: Player) -> bool:
		return q.crew != p.crew and q.alive and not q.protected and (brain.knows(q, 45) or brain._sees(p, q)) \
				and q.global_position.distance_to(p.global_position) < 26.0)


## Where the Loop would do most: at the cart or the point when two of its crew are there, towards whoever is
## coming, so that they walk into it while the crew still stands in it.
func _worth(p: Player, brain: RefCounted, foes: Array, _close: Array) -> Vector3:
	var post: Vector3 = brain.cart_at if brain.cart_at != Vector3.INF else brain.goal
	var friends := Session.players.values().filter(func(q: Player) -> bool:
		return q != p and q.crew == p.crew and q.alive and brain._flat(q.global_position, post) < 7.0)
	if friends.size() < 2:
		return Vector3.INF
	var middle := Vector3.ZERO
	for q: Player in friends:
		middle += q.global_position
	middle /= friends.size()
	if middle.distance_to(p.global_position) > Loop.REACH + 2.0:
		return Vector3.INF
	var near: Player = foes[0]
	for q: Player in foes:
		if q.global_position.distance_to(middle) < near.global_position.distance_to(middle):
			near = q
	if near.global_position.distance_to(middle) > 14.0: # nobody coming: keep it for when they are
		return Vector3.INF
	return middle + ((near.global_position - middle) * Vector3(1, 0, 1)).limit_length(5.0)


## Holds Q over the spot and lets go.
func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	var off := _line_up(p, c, brain, _spot + Vector3(0, 0.05, 0))
	if off < 0.06 and c.tick - _cap > 3 or c.tick - _cap > AIMING or not p.kit.can_use(Kit.ONE):
		_cap = 0
		_turning = Vector2.INF
		return
	c.buttons |= Command.ABILITY_1


## Turns toward `at` at the pace a bot can. Returns how far off it still is.
func _line_up(p: Player, c: Command, brain: RefCounted, at: Vector3) -> float:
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
