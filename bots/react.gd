extends RefCounted
## What every bot does about abilities: steps out of an enemy marker and, when hurt, into one of its own, breaks the bell it is caught in or a
## friend is caught in, holds its fire at a ring, and shoots what the other crew has put down. Nothing here knows more than a player would see.

const Command := preload("res://net/command.gd")
const Things := preload("res://abilities/things.gd")
const Shape := preload("res://abilities/shape.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Recall := preload("res://abilities/ines_recall.gd")
const Bore := preload("res://abilities/ines_bore.gd")
const Toll := preload("res://abilities/toll.gd")
const Charge := preload("res://abilities/anka_charge.gd")
const Restart := preload("res://abilities/anka_restart.gd")
const Throw := preload("res://abilities/bali_throw.gd")
const Aim := preload("res://abilities/aim.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const NOTICE := 15 # ticks before a bot notices a marker, a little more for some
const BUSY := 12 # and this much more in the middle of a fight
const HELP := 16.0 # metres within which a bot helps a friend out
const BOTHER := 18.0 # but not while an enemy is nearer than this


const FOCUS := 30.0 # metres: what an ultimate hangs on is shot at in the middle of a fight too

static var _things: Array = []
static var _things_at := -1
static var _calls: Array = [] # [player, what] of everyone winding up something worth running from
static var _calls_at := -1
static var _of := 0 # the server they are of: another match counts its ticks anew


## Everything that lies about, without the hanging shots: there are dozens of those. Once a tick for everybody.
static func _about(tick: int) -> Array:
	_anew()
	if _things_at != tick:
		_things_at = tick
		_things = Session.things.all.filter(func(t: Things.Thing) -> bool: return not t.ability is Recall)
	return _things


static func _anew() -> void:
	var now: int = Session.server.get_instance_id() if Session.server else 0
	if now != _of:
		_of = now
		_things_at = -1
		_calls_at = -1


static func _called(tick: int) -> Array:
	_anew()
	if _calls_at != tick:
		_calls_at = tick
		_calls = []
		for q: Player in Session.players.values():
			if not q.alive:
				if q.kit.rises():
					_calls.append([q, Kit.ULTIMATE, q.hero.abilities[Kit.ULTIMATE]])
				continue
			for slot: int in [Kit.ONE, Kit.ULTIMATE]:
				if q.kit.phase[slot] == Phase.WINDUP or q.kit.phase[slot] == Phase.ACTIVE and (q.hero.abilities[slot] is Bore or q.hero.abilities[slot] is Charge):
					var a: RefCounted = q.hero.abilities[slot]
					if a is Recall or a is Bore or a is Toll or a is Charge or a is Throw and q.kit.phase[slot] == Phase.WINDUP:
						_calls.append([q, slot, a])
	return _calls


## Changes the move and the command after the brain has filled them in. Returns the move.
static func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var tick := c.tick
	if _called(tick):
		move = _warned(p, c, brain, move)
	var things := _about(tick)
	if things.is_empty():
		return move
	var slow: float = brain.level.notice
	for t: Things.Thing in things: # what each ability asks of those who see its things
		move = t.ability.bot_react(p, c, brain, t, move)
	var caught: Things.Thing = Session.things.over(p.global_position, tick)
	for t: Things.Thing in things:
		if not t.ability.thing_solid or tick >= t.gone:
			continue
		if tick < t.lands:
			var notice := int((NOTICE + p.slot % 4 * 5) * slow)
			if t.crew != p.crew and tick - t.born > notice:
				if brain._target == null or tick - t.born > notice + int(BUSY * slow):
					move = _leave(p, t, move)
			elif t.crew == p.crew and p.health < p.hero.health / 2 and p.global_position.distance_to(t.pos) < 4.5: # shelter
				var to := t.pos - p.global_position
				move = Vector3(to.x, 0, to.z).normalized() if Vector2(to.x, to.z).length() > 0.3 else Vector3.ZERO
			continue
		if t.crew != p.crew and t != caught and not caught and not brain._target:
			var to: Vector3 = t.pos + Vector3(0, 1.4, 0) - p.eye()
			if to.length() < HELP and _holds_friend(p, t, tick) and brain.clear(p.eye(), t.pos + Vector3(0, 1.4, 0)):
				_shoot(p, c, brain, t.pos + Vector3(0, 1.4, 0))
	if caught:
		var fight: bool = brain._target != null and Session.things.over(brain._target.global_position, tick) == caught
		var well: bool = p.health > p.hero.health * 3 / 4 and brain.ken.near(p.global_position, 14.0, tick) == 0
		if not fight and (caught.crew != p.crew or well): # nothing to shelter from: out of our own too
			_shoot(p, c, brain, p.eye() + Basis(Vector3.UP, brain._yaw) * Vector3(0, -0.2, -3))
		elif not fight:
			c.buttons &= ~Command.FIRE # safe: leave it standing
		return _pace(p, brain, caught, tick)
	return _break(p, c, brain, move)


## Somebody of the other crew calls something: off the lines that are drawn through where it stands, and out of
## earshot of the big bell if that can still be done. Those who stand by shoot at them, see Brain._wish.
static func _warned(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	for call: Array in _called(c.tick):
		var q: Player = call[0]
		var going: bool = q.kit.phase[call[1]] == Phase.ACTIVE
		if q.crew == p.crew or not going and q.kit.phase[call[1]] != Phase.WINDUP:
			continue
		var gone: int = call[2].windup if going else call[2].windup - q.kit.left[call[1]]
		if gone < int((10 + p.slot % 4 * 4) * brain.level.notice) or p.protected:
			continue
		if call[2] is Toll:
			var off := p.global_position - q.global_position
			off.y = 0
			var left: float = q.kit.left[call[1]] / 60.0 * 6.0
			if off.length() + left > call[2].reach + 0.5 and off.length() < call[2].reach + 1.0 and not brain.firm:
				var out := p.global_position + off.normalized() * 2.0
				if not brain.nav.blocked(p.global_position + Vector3(0, 0.6, 0), out + Vector3(0, 0.6, 0)):
					move = off.normalized()
			continue
		if call[2] is Restart: # she stands up again with a blast: not next to that
			var off := (p.global_position - q.global_position) * Vector3(1, 0, 1)
			if off.length() < Restart.WIDE + 0.6 and not brain.firm:
				var way := off.normalized() if off.length() > 0.05 else Vector3.RIGHT
				if brain.room_for(p, way, 1.2):
					move = way
			continue
		if call[2] is Charge:
			if q.global_position.distance_to(p.global_position) < Charge.METRES + 1.0:
				move = _off_the_line(p, brain, q, move)
			continue
		if call[2] is Throw:
			if q.global_position.distance_to(p.global_position) < Throw.State.THROW_REACH:
				move = _off_the_line(p, brain, q, move)
			continue
		if call[2] is Bore:
			move = _off_the_line(p, brain, q, move)
			continue
		if q.global_position.distance_to(p.global_position) > 60.0:
			continue
		var chest := q.global_position + Vector3(0, Shots.CHEST, 0)
		var mine := p.global_position + Vector3(0, 1.0, 0)
		var side := Vector3.ZERO
		var near := 1.0
		for t: Things.Thing in Shots.live(q, c.tick):
			if not t.extra & Shots.RECALL:
				continue
			var on := Geometry3D.get_closest_point_to_segment(mine, t.pos, chest)
			var off := mine - on
			var far := off.length()
			if far < near and on.distance_to(chest) > 0.5:
				near = far
				var line := chest - t.pos
				var across := Vector3(-line.z, 0, line.x).normalized()
				side = across if across.dot(off) >= 0.0 else -across
		if side != Vector3.ZERO:
			var at := p.global_position + Vector3(0, 0.6, 0)
			if brain.nav.blocked(at, at + side * 0.9):
				side = -side
			move = side
	return move


## She has her rifle on them, or nearly: sideways, and on to the same side while she follows.
static func _off_the_line(p: Player, brain: RefCounted, q: Player, move: Vector3) -> Vector3:
	var way := Basis.from_euler(Vector3(q.pitch, q.yaw, 0)) * Vector3.FORWARD
	var to := p.global_position + Vector3(0, 1.0, 0) - q.eye()
	var along := to.dot(way)
	if along < 0.0 or (to - way * along).length() > 1.6 or brain.nav.blocked(q.eye(), p.global_position + Vector3(0, 1.4, 0)):
		return move
	var side := way.cross(Vector3.UP).normalized() * (1.0 if (p.slot + q.slot) % 2 else -1.0)
	var at := p.global_position + Vector3(0, 0.6, 0)
	return -side if brain.nav.blocked(at, at + side * 1.2) else side


## What the other crew has put down that can be shot: steps out of one that is about to burst, and with
## nobody close to fight shoots the nearest it can see. What an ultimate hangs on goes before people for one of the
## crew who has a gun.
static func _break(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var best := {}
	var far: float = p.hero.bot_reach
	var busy: bool = brain._target != null and c.tick - brain._last_seen < 30 and p.global_position.distance_to(brain._target.global_position) < BOTHER
	var big := {}
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and q.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE:
			big[q.slot] = true
	var top := false
	var walk := Vector3.INF
	for t: Things.Thing in Session.things.targets(p.crew, c.tick):
		var danger: float = t.ability.thing_danger(t)
		if danger > 0.0 and p.global_position.distance_to(t.pos) < danger + 0.6 and c.tick - t.changed > int(NOTICE * brain.level.notice):
			var off := p.global_position - t.pos
			off.y = 0
			return off.normalized() if off.length() > 0.05 else Vector3.RIGHT
		var first: bool = big.has(t.owner) and p.hero.gun != null and brain.awake() and (brain._target == null or p.global_position.distance_to(brain._target.global_position) > 7.0)
		first = first or brain.awake() and t.ability.bot_first(t, p, brain)
		if busy and not first or top and not first:
			continue
		var shape: Dictionary = t.ability.thing_shape(t, c.tick - 1)
		if shape.is_empty():
			continue
		var d: float = p.eye().distance_to(shape.centre)
		if brain._melee and not brain._target and d < 11.0 and d > far and absf(t.pos.y - p.global_position.y) < 0.6 and not brain.firm and not brain.nav.blocked(p.eye(), shape.centre):
			walk = t.pos
		if (d < far or first and not top and d < FOCUS) and not brain.nav.blocked(p.eye(), shape.centre) and Session.cart.blocks(p.eye(), shape.centre, c.tick) < 0.0:
			best = shape
			far = d
			top = top or first
	if best:
		c.buttons &= ~Command.FIRE
		_shoot(p, c, brain, best.centre, atan2(best.radius, maxf(1.0, far)))
	elif walk != Vector3.INF:
		return brain.toward(p, c.tick, walk)
	return move


## To and fro in the little room there is under a bell.
static func _pace(p: Player, brain: RefCounted, bell: Things.Thing, tick: int) -> Vector3:
	brain._beat_step(p, tick, bell.pos)
	var way: Vector3 = Basis(Vector3.UP, brain._yaw) * Vector3.RIGHT * brain._strafe
	var off := p.global_position + way * 0.5 - bell.pos
	return way if Vector2(off.x, off.z).length() < bell.ability.thing_radius - p.hero.body_radius - 0.2 else Vector3.ZERO


## Straight out, unless already clear of it.
static func _leave(p: Player, t: Things.Thing, move: Vector3) -> Vector3:
	var off := p.global_position - t.pos
	if absf(off.y) > 2.5:
		return move
	off.y = 0
	var clear: float = t.ability.thing_radius + 0.7
	if off.length() >= clear:
		var next := off + move * 0.5
		return move if next.length() >= clear else Vector3.ZERO
	return off.normalized() if off.length() > 0.05 else Vector3.RIGHT


static func _holds_friend(p: Player, t: Things.Thing, tick: int) -> bool:
	for q: Player in Session.players.values():
		if q.crew == p.crew and q != p and q.alive and Session.things.over(q.global_position, tick) == t:
			return true
	return false


static func _shoot(p: Player, c: Command, brain: RefCounted, at: Vector3, close := 0.15) -> void:
	var d: Vector3 = at - p.eye()
	var step: float = brain.turn_step()
	brain._yaw = wrapf(brain._yaw + clampf(wrapf(atan2(-d.x, -d.z) - brain._yaw, -PI, PI), -step, step), -PI, PI)
	brain._pitch = clampf(brain._pitch + clampf(asin(clampf(d.normalized().y, -1, 1)) - brain._pitch, -step, step), -1.5, 1.5)
	c.yaw = brain._yaw
	c.pitch = brain._pitch
	var off := Vector2(wrapf(atan2(-d.x, -d.z) - brain._yaw, -PI, PI), asin(clampf(d.normalized().y, -1, 1)) - brain._pitch)
	if off.length() < close if close < 0.15 else absf(off.x) < close:
		c.buttons |= Command.FIRE


## True if a ring stands between this bot and its target.
## A screen of theirs stands in the way: somebody else is better to shoot at, though shooting wears it down.
static func screen_between(p: Player, target: Player) -> bool:
	return Session.things.screen(p.crew, p.eye(), target.center(), p._tick, p._tick - 1.0)[1] != null


## The hammer would take the shot out of the air.
static func magnet_between(p: Player, target: Player) -> bool:
	return p.hero.bot_reach >= 6.0 and Aim.magnet(Session, p.crew, p.eye(), target.center(), p._tick - 1.0)[1] != null


static func ring_between(p: Player, target: Player) -> bool:
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.hero.shield > 0.0 and q.kit.shield() > 0.0:
			if Shape.enter_ball(p.eye(), target.center(), q.global_position + Vector3(0, 1, 0), q.hero.shield) >= 0.0:
				return true
	return false
