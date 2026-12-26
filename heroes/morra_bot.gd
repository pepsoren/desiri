extends RefCounted
## How a bot plays Morra: stands where its kite covers the friends who are most hurt, or the cart, at bow
## range from the enemy and under open sky; leads its bolts; stakes the cart when nobody can see the peg,
## rides up out of a rush, and calls Full cloth when it pays.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Bolt := preload("res://abilities/morra_bolt.gd")
const Above := preload("res://abilities/morra_sky.gd")
const Stake := preload("res://abilities/morra_stake.gd")
const Ride := preload("res://abilities/morra_ride.gd")

const NEAR := 8.0 # metres: nearer than this is too close
const FAR := 15.0 # and this far off they do not matter to where it stands
const THINK := 12 # ticks between ideas
const RIDE_AT := 6.0
const SHOT_FROM := 28.0 # metres: past this nobody is counted as having a clear shot at them
const FACING := 1.1 # radians to each side that somebody is looking

var suits := Vector3(9, 16, 32) # metres to who they shoot at: at least, best, at most


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	if (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain)
	brain.shot_speed = Bolt.SPEED
	if brain.trigger and p.eye().distance_to(brain._target.center()) < Bolt.REACH - 2.0:
		c.buttons |= Command.FIRE
	if p.kit.phase[Kit.TWO] == 2: # riding: stay up and shoot, drifting away from whoever rushed them
		return _away(p, brain)
	var t := Kite.kite(Session.things, p.slot, c.tick)
	if p.kit.can_use(Kit.TWO) and t and Kite.mode(t) == Kite.FULL and not Kite.is_staked(t) and brain.awake() and _rushed(p, brain) \
			and t.pos.y > p.global_position.y + 4.0 and not brain.nav.blocked(p.eye(), t.pos - Vector3(0, 1.2, 0)):
		c.buttons |= Command.ABILITY_2
	return move


func _away(p: Player, brain: RefCounted) -> Vector3:
	var out := Vector3.ZERO
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and brain.knows(q, 150):
			var d := (p.global_position - q.global_position) * Vector3(1, 0, 1)
			if d.length() < 15.0:
				out += d.normalized() / maxf(1.0, d.length())
	return out.normalized() if out.length() > 0.02 else Vector3.ZERO


## An enemy on top of them, and nobody further off with a clear shot at where they would hang: in range,
## looking that way and with nothing between.
func _rushed(p: Player, brain: RefCounted) -> bool:
	var close := false
	var t := Kite.kite(Session.things, p.slot, p._tick)
	var up: Vector3 = Ride.target(p, t) + Vector3(0, 1.4, 0)
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or not (brain.knows(q, 150) or brain._sees(p, q)):
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d <= RIDE_AT and brain._sees(p, q):
			close = true
		elif d > RIDE_AT and d < SHOT_FROM and _looks_at(q, up) and not brain.nav.blocked(q.eye(), up):
			return false
	return close


static func _looks_at(q: Player, at: Vector3) -> bool:
	var to := at - q.global_position
	return absf(angle_difference(q.yaw, atan2(-to.x, -to.z))) < FACING


func _think(p: Player, c: Command, brain: RefCounted) -> void:
	var t := Kite.kite(Session.things, p.slot, c.tick)
	var home: Vector3 = brain.goal
	var friends: Array = Session.players.values().filter(func(q: Player) -> bool: return q.crew == p.crew and q.alive and q != p)
	var enemies: Array = Session.players.values().filter(func(q: Player) -> bool: return q.crew != p.crew and q.alive and (brain.knows(q, 150) or q.global_position.distance_to(p.global_position) < 34.0 and brain._sees(p, q)))
	var with := friends.filter(func(q: Player) -> bool: return brain._flat(q.global_position, home) < 15.0)
	brain.post = _best_post(p, brain, with, enemies) if brain._flat(p.global_position, home) < 18.0 else Vector3.INF
	if not brain.awake():
		return
	if not t or t.health <= 0:
		return
	if p.kit.can_use(Kit.ULTIMATE) and Kite.mode(t) == Kite.FULL:
		var near := 0
		var hurt := 0
		for q: Player in friends + [p]: # they are one of those it shelters
			if q.global_position.distance_to(p.global_position) <= Kite.ULT_CIRCLE:
				near += 1
				hurt += int(q.health < q.hero.health * 0.6)
		var now_or_never: bool = brain.urgent or brain.big(p.global_position)
		if near >= 3 and hurt >= 2 or now_or_never and near >= 2 and hurt >= 1 and not enemies.is_empty():
			c.buttons |= Command.ULTIMATE
			brain.call_big(p.global_position)
			return
	if p.kit.can_use(Kit.ONE) and brain.cart_at != Vector3.INF and Session.cart.is_here() and not Kite.is_staked(t):
		var cart: Vector3 = Session.cart.at(p._tick).origin
		var deck := cart + Vector3(0, Tuning.CART_BED.y + 0.9, 0)
		var company: bool = brain.crew_job in brain.HAULERS and brain._flat(p.global_position, cart) < 14.0 and brain.ken.near(cart, 20.0, c.tick, 90) == 0
		var escorting: bool = brain._flat(p.global_position, cart) < 3.0 and (company or friends.any(func(q: Player) -> bool: return brain._flat(q.global_position, cart) < 4.0))
		if company and not escorting and not brain.firm: # up to it, to plant the peg while it is quiet
			brain.post = Session.cart.outside(cart + (p.global_position - cart) * Vector3(1, 0, 1) * 0.1, 0.55, c.tick)
		if escorting and not enemies.any(func(q: Player) -> bool: return q.global_position.distance_to(cart) < 40.0 and not brain.nav.blocked(q.eye(), deck)):
			c.buttons |= Command.ABILITY_1


## Over whoever needs it most, with the cart counting for something, at bow range and in the open.
func _best_post(p: Player, brain: RefCounted, friends: Array, enemies: Array) -> Vector3:
	var places: Array[Vector3] = []
	for q: Player in friends:
		places.append(q.global_position)
	var cart: Vector3 = brain.cart_at
	if cart != Vector3.INF and brain._flat(cart, brain.goal) < 12.0:
		places.append(cart)
	var best := Vector3.INF
	var score := 0.0
	var ready: bool = p.kit.can_use(Kit.ULTIMATE) # then the more of them in the wide circle the better
	var circle := Kite.ULT_CIRCLE if ready else Kite.CIRCLE
	for at in places:
		var worth := 0.0
		for q: Player in friends:
			if q.global_position.distance_to(at) < circle:
				worth += (1.5 if ready else 0.4) + 3.0 * (1.0 - float(q.health) / q.hero.health)
		if cart != Vector3.INF and at.distance_to(cart) < 5.0:
			worth += 1.2
		if Above.clear_above(at.x, at.z, Above.floor_below(at.x, at.z, at.y + 0.3)) < Kite.FULL_CLEAR:
			worth *= 0.35 # its circle is small or gone under a roof
		for q: Player in enemies:
			var d := q.global_position.distance_to(at)
			if d < NEAR:
				worth *= 0.4
		worth -= p.global_position.distance_to(at) * 0.04
		if worth > score:
			score = worth
			best = at
	if best == Vector3.INF:
		return best
	# not on top of them: a step back toward home, out of the thick of it, while still covering them
	var away := Vector3.ZERO
	for q: Player in enemies:
		var d := best - q.global_position
		if d.length() < FAR:
			away += d.normalized() * (FAR - d.length()) / FAR
	away.y = 0
	if away.length() > 0.1:
		var back := best + away.normalized() * 2.5
		if not Above.blocked(best + Vector3(0, 0.6, 0), back + Vector3(0, 0.6, 0)):
			best = back
	return best
