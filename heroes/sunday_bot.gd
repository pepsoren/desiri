extends RefCounted
## How a bot plays Sunday: goes for whoever is close, walks at people further off only behind the ring,
## keeps to its way otherwise, drops the bell on a friend in trouble, on itself when nearly down or on
## somebody who cannot run, and tolls when it pays.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Ground := preload("res://abilities/ground.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const CLOSE := 7.0 # metres: go for them whatever happens
const CHARGE := 14.0 # metres: go for them behind the ring
const LEASH := 16.0 # metres from its place it lets itself be drawn away
const SWING := 4.4 # metres
const THINK := 10 # ticks between ideas
const AIMING := 50 # ticks at most to line up the bell

var _spot := Vector3.INF # where the bell shall go
var _until := 0
var _pressed := false


## After the brain has filled in its own idea of the command. Returns the move.
func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	if fresh:
		var to: Vector3 = target.global_position - p.global_position
		var far := to.length()
		if far < SWING + 0.6 and c.tick - brain._seen_since > brain._react:
			c.buttons |= Command.FIRE
		var ringing: bool = p.kit.shield() > 0.0 or p.kit.phase[Kit.ONE] == Phase.WINDUP
		if (c.tick < brain._retreat_until or brain.leaving) and far > 3.0:
			move = brain.onward(p, c.tick)
		elif far < (CHARGE if ringing else CLOSE) and brain._flat(target.global_position, brain.goal) < LEASH:
			move = brain.toward(p, c.tick, target.global_position) if far > 2.6 else brain.circle(p, c.tick, target.global_position)
		else: # too far to hit: no dancing in the open
			move = brain.onward(p, c.tick)
	if _spot != Vector3.INF:
		_throw(p, c, brain)
	elif (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain)
	return move


func _think(p: Player, c: Command, brain: RefCounted) -> void:
	if not brain.awake():
		return
	var enemies := 0 # near enough to hear the bell
	var caller := false # one of them has an ultimate going that silence would spoil
	var shooters := 0
	var near := 0 # worth walking up to behind the ring
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not brain.knows(q, 90):
			continue
		var d := q.global_position.distance_to(p.global_position)
		enemies += int(d < 12.0)
		caller = caller or d < 13.0 and q.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE
		if d >= 4.0 and d < 34.0 and brain._sees(p, q):
			near += int(d < CHARGE)
			shooters += int(d >= 5.0 and q.hero.gun != null or d < 22.0 and d >= 5.0)
	var place: bool = brain._flat(p.global_position, brain.goal) < 7.0
	var need := 2 if place or brain.big(p.global_position) or brain.urgent else 3
	if p.kit.can_use(Kit.ULTIMATE) and (enemies >= need or caller and enemies >= 1 and place) and brain.ken.near(p.global_position, 14.0, c.tick, 40) >= 1:
		c.buttons |= Command.ULTIMATE
		brain.call_big(p.global_position)
	elif p.kit.can_use(Kit.ONE) and shooters >= 1 and (c.tick - brain._hurt_at < 45 or near >= 1 and place and c.tick - brain._seen_since > 30 or shooters >= 2 and _shields_somebody(p)):
		c.buttons |= Command.ABILITY_1
	elif p.kit.can_use(Kit.TWO):
		var at := _bell_for(p, brain, place)
		if at != Vector3.INF and (brain.cart_at == Vector3.INF or brain._flat(at, brain.cart_at) > 3.7): # the cart would crack it
			_spot = at
			_until = c.tick + AIMING
			_pressed = false


## A friend who is hurt stands so close that the ring would cover them too.
func _shields_somebody(p: Player) -> bool:
	return Session.players.values().any(func(q: Player) -> bool:
		return q.crew == p.crew and q != p and q.alive and q.health < q.hero.health * 0.8 and q.global_position.distance_to(p.global_position) < 4.5)


## Itself when nearly down, a friend who is being beaten or who has the lines of a big call drawn through them, somebody
## busy with an ultimate, else an enemy who cannot run, hardly moves, or runs away hurt: then in their way.
func _bell_for(p: Player, brain: RefCounted, place: bool) -> Vector3:
	if p.health < p.hero.health * 0.35 and brain._target and brain._lost > 30.0:
		return p.global_position + p.velocity * 0.3 # four seconds of peace
	for q: Player in Session.players.values():
		if q.crew == p.crew and q != p and q.alive and q.health < q.hero.health * 0.4:
			var d := q.global_position.distance_to(p.global_position)
			var hunted := Session.players.values().any(func(e: Player) -> bool:
				return e.crew != p.crew and e.alive and brain.knows(e, 60) and e.global_position.distance_to(q.global_position) < 16.0)
			if d < 11.0 and hunted and brain._sees(p, q):
				return q.global_position + q.velocity * 0.45
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not q.grounded:
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d > 11.0 or not brain._sees(p, q):
			continue
		if q.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and q.kit.left[Kit.ULTIMATE] > 45:
			return q.global_position # what it calls stays in there with it
		var flat := Vector3(q.velocity.x, 0, q.velocity.z)
		var speed := flat.length()
		var slowed: bool = q.kit.status[Kit.SLOW] > 40
		if slowed or place and d > 4.5 and speed < 3.5:
			return q.global_position + flat * (0.7 if slowed else 0.4)
		if q.health < q.hero.health * 0.45 and speed > 4.0 and d > 4.0 and flat.dot(q.global_position - p.global_position) > 0.0:
			var ahead := q.global_position + flat * 1.0 + flat.normalized() * 1.6
			if ahead.distance_to(p.global_position) < 11.5 and not brain.nav.blocked(q.global_position + Vector3(0, 0.6, 0), ahead + Vector3(0, 0.6, 0)):
				return ahead
	return Vector3.INF


## Turns to the spot, holds the key and lets go once it is lined up.
func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	var d := _spot + Vector3(0, 0.1, 0) - p.eye()
	var yaw := atan2(-d.x, -d.z)
	var pitch := asin(clampf(d.normalized().y, -1, 1))
	var step: float = brain.turn_step()
	brain._yaw = wrapf(brain._yaw + clampf(wrapf(yaw - brain._yaw, -PI, PI), -step, step), -PI, PI)
	brain._pitch += clampf(pitch - brain._pitch, -step, step)
	c.yaw = brain._yaw
	c.pitch = brain._pitch
	c.buttons &= ~Command.FIRE
	var off := absf(wrapf(yaw - brain._yaw, -PI, PI)) + absf(pitch - brain._pitch)
	if off < 0.03 and _pressed or c.tick > _until or not p.kit.can_use(Kit.TWO):
		_spot = Vector3.INF # let go: thrown if it was held and there is room
		return
	c.buttons |= Command.ABILITY_2
	_pressed = true
