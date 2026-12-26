extends RefCounted
## How a bot plays Reva: comes by the flank, throws at whoever stands alone or is already busy, dashes out
## when nearly down, runs on Rush when the way is long, and goes unseen to get behind the crew at the cart.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")

const CLOSE := 6.0 # metres: throw, whoever stands by them
const ALONE := 7.0 # metres without a friend of theirs: alone
const LOW := 0.4 # share of health at which it dashes away
const THINK := 15 # ticks between ideas
const LONG_WAY := 18.0 # metres from its place at which it runs on Rush
const BEHIND := 3.0 # metres behind them that it makes for, unseen
const STRIKE := 8.0 # metres: near enough to come out

var suits := Vector3(5, 9, 14) # metres to who they shoot at: at least, best, at most

var _flee := Vector3.ZERO # the way it is turning to dash
var _flee_until := 0
var _holds := false # unseen, and not yet where it wants to be


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	var blade: RefCounted = p.hero.abilities[Kit.WEAPON]
	brain.shot_speed = blade.speed
	var share := float(p.health) / p.hero.health
	var hurt: bool = c.tick - brain._hurt_at < 60
	_holds = false
	if p.kit.unseen():
		return _stalk(p, c, brain, move)
	var target: Player = brain._target
	if brain.trigger and target and p.kit.can_use(Kit.WEAPON) and _worth(p, brain, target):
		c.buttons |= Command.FIRE
	if share < LOW and hurt:
		if p.kit.can_use(Kit.ONE):
			c.buttons |= Command.ABILITY_1
		if p.kit.can_use(Kit.ALT) and c.tick >= _flee_until:
			var way := _out(p, c, brain, move)
			if way != Vector3.ZERO:
				_flee = way
				_flee_until = c.tick + 30
	if c.tick < _flee_until:
		_dash_off(p, c, brain)
	if (c.tick + p.slot) % THINK == 0 and brain.awake():
		if p.kit.can_use(Kit.ONE) and c.tick - brain._last_seen > 90 and move != Vector3.ZERO and brain._flat(p.global_position, brain.goal) > LONG_WAY:
			c.buttons |= Command.ABILITY_1
		if p.kit.can_use(Kit.ULTIMATE) and share > 0.5 and _crowd(p, c, brain):
			c.buttons |= Command.ULTIMATE
			brain.call_big(p.global_position)
	return move


## Asked after everything else: nothing may be thrown while it is still making its way unseen.
func holds_fire(_p: Player) -> bool:
	return _holds


## One who is alone, or already in a fight, or so near that it does not matter.
func _worth(p: Player, brain: RefCounted, q: Player) -> bool:
	var d := p.eye().distance_to(q.center())
	if d > p.hero.abilities[Kit.WEAPON].reach - 0.5:
		return false
	if d < CLOSE or q.health < q.hero.health or q.kit.act() & Kit.ACT_SLOT != 0 or q.next_fire > p._tick:
		return true
	for o: Player in Session.players.values():
		if o != q and o.crew == q.crew and o.alive and brain.knows(o) and o.global_position.distance_to(q.global_position) < ALONE:
			return false
	return true


## Two of them or more round the cart, and it is near enough to get behind them in time.
func _crowd(p: Player, c: Command, brain: RefCounted) -> bool:
	var at: Vector3 = brain.cart_at if brain.cart_at != Vector3.INF else Vector3.ZERO
	var far: float = brain._flat(p.global_position, at)
	if far < 8.0 or far > 45.0:
		return false
	return brain.ken.near(at, 11.0, c.tick, 150) >= (1 if brain.urgent else 2)


## Which way to get out, on the ground: on along the way it is retreating, or back from whoever is nearest.
func _out(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var way := Vector3.ZERO
	if c.tick < brain._retreat_until and move.length_squared() > 0.1:
		way = Vector3(move.x, 0, move.z).normalized()
	else:
		var near := 14.0
		for s: RefCounted in brain.ken.foes(c.tick, 60):
			var d: float = s.at.distance_to(p.global_position)
			if d < near:
				near = d
				way = brain.back_off(p, s.at)
	return way if way != Vector3.ZERO and brain.room_for(p, way, 4.0) else Vector3.ZERO


## Turns round as fast as a hand can flick and dashes.
func _dash_off(p: Player, c: Command, brain: RefCounted) -> void:
	var yaw := atan2(-_flee.x, -_flee.z)
	var step: float = brain.turn_step() * 2.5
	brain._yaw = wrapf(brain._yaw + clampf(wrapf(yaw - brain._yaw, -PI, PI), -step, step), -PI, PI)
	brain._pitch = 0.0
	c.yaw = brain._yaw
	c.pitch = 0.0
	c.buttons &= ~Command.FIRE
	if absf(wrapf(yaw - brain._yaw, -PI, PI)) < 0.25 and p.kit.can_use(Kit.ALT):
		c.buttons |= Command.ALT
		_flee_until = 0


## Unseen: round behind one of them, a support or a damage hero first, and only then the throw.
func _stalk(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var victim: Player = null
	var best := INF
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not brain.knows(q, 240):
			continue
		var s := p.global_position.distance_to(q.global_position) + (0.0 if q.hero.health < 300 else 8.0)
		if brain.cart_at != Vector3.INF:
			s += brain._flat(q.global_position, brain.cart_at) * 0.5
		if s < best:
			best = s
			victim = q
	var ending: bool = p.kit.left[Kit.ULTIMATE] < 120
	if not victim:
		_holds = not ending
		return move
	var forward := Basis(Vector3.UP, victim.yaw) * Vector3.FORWARD
	var to_me := p.global_position - victim.global_position
	to_me.y = 0
	var d := to_me.length()
	var behind: bool = forward.dot(to_me.normalized()) < 0.3 or d < 3.5
	if d < STRIKE and (behind or ending) and brain._sees(p, victim):
		brain._target = victim
		brain._last_seen = c.tick
		brain._last_at = victim.global_position
		if brain.trigger and p.kit.can_use(Kit.WEAPON):
			c.buttons |= Command.FIRE
		return move if d > 4.0 else Vector3.ZERO
	_holds = not ending
	if p.kit.can_use(Kit.ONE) and d > 12.0:
		c.buttons |= Command.ABILITY_1
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var at: Vector3 = victim.global_position - forward.rotated(Vector3.UP, turn) * BEHIND
		if brain.room_for(p, at - p.global_position, minf(2.0, p.global_position.distance_to(at))):
			return brain.onto(p, c.tick, at)
	return brain.onto(p, c.tick, victim.global_position)
