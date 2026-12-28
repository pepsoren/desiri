extends RefCounted
## How a bot plays Merjensy: a healer first. Her lamps go to the feet of whoever is hurt, on the side away from the
## enemy and where one light reaches the most friends; with nobody hurt, one goes where the crew stands together and
## the last is kept back. The oldest lamp is brought along as soon as it is worth more elsewhere. She feeds the lamp of
## somebody badly hurt, goes to a hurt friend she cannot reach, and beams enemies the rest of the time. She bursts a
## lamp an enemy stands on unless a friend needs it, and lights everything when several hurt friends stand by her lamps.
## She knows only what she would: what she can see, and whom the lamps show.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Player := preload("res://player/player.gd")

const THINK := 10 # ticks between ideas
const EDGE := 0.7 # metres inside the light a friend has to stand to count: people move
const HURT := 0.85 # share of health below which a friend needs a lamp
const BADLY := 0.65 # below which one alone is worth feeding a lamp for
const COMPANY := 0.3 # what a friend who is not hurt counts for, where a fight is or may come
const NEED := 3.0 # what one counts for who has lost everything
const FIRST := 0.55 # worth from which a lamp from the rack is thrown: two friends together, or one hurt
const LAST := 0.75 # the same for the last one on the rack
const BRING := 0.7 # more than the oldest is worth where it is, for that to be moved
const TOO_NEAR := 3.5 # metres from an enemy: a lamp there is broken at once
const GO_TO := 26.0 # metres to a hurt friend she sets out for
const SHORT := 6.0 # metres short of them she stops

var suits := Vector3(8, 12, 16) # metres to who she beams: at least, best, at most

var _mode := "" # "", "throw", "wait" for the one just thrown to light, "feed", "burst"
var _spot := Vector3.INF
var _lamp: RefCounted
var _until := 0
var _life := -1


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	if p.life != _life:
		_life = p.life
		_done(brain)
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := INF
	if fresh:
		far = target.global_position.distance_to(p.global_position)
	if _mode != "" and c.tick > _until:
		_done(brain)
	if (c.tick + p.slot) % THINK == 0:
		_go_to(p, brain)
		if _mode == "" or _mode == "feed":
			_think(p, c, brain, far)
	match _mode:
		"throw":
			_throw(p, c, brain)
		"wait":
			_wait(p, c, brain)
		"burst":
			_burst(p, c, brain)
		"feed":
			_feed(p, c, brain)
	if _mode == "" and fresh and far <= p.hero.bot_reach + 0.5 and c.tick - brain._seen_since > brain._react and not target.protected:
		var d: Vector3 = target.center() - p.eye()
		if c.look_direction().angle_to(d) < atan(0.55 / maxf(1.0, d.length())) + 0.02:
			c.buttons |= Command.FIRE
	return move


func _done(brain: RefCounted) -> void:
	_mode = ""
	brain.hand_still = false
	brain.hand_aim = Vector3.INF


func _think(p: Player, c: Command, brain: RefCounted, far: float) -> void:
	if not brain.awake():
		return
	var lamps: Lamp = p.hero.abilities[Kit.TWO]
	var lit: Array = lamps.lamps(Session.things, p, c.tick)
	if p.kit.can_use(Kit.ULTIMATE) and _gathered(p, brain, lit):
		c.buttons |= Command.ULTIMATE
		brain.call_big(p.global_position)
		return
	if p.kit.can_use(Kit.TWO):
		var spot := _place(p, brain, c.tick)
		if spot != Vector3.INF:
			_mode = "throw"
			_spot = spot
			_until = c.tick + 60
			return
	if p.kit.can_use(Kit.ONE):
		var overload: RefCounted = p.hero.abilities[Kit.ONE]
		for t: RefCounted in lit:
			var middle: Vector3 = t.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)
			if p.eye().distance_to(middle) > overload.reach or not brain.clear(p.eye(), middle) or _hurt_in(p, t, c.tick, HURT) > 0:
				continue
			for q: Player in Session.players.values():
				if q.crew != p.crew and q.alive and not q.protected and q.global_position.distance_to(t.pos) < 3.0 and _knows(p, brain, q):
					_mode = "burst"
					_lamp = t
					_until = c.tick + 40
					return
	if _mode == "feed":
		return
	# feeding heals more than twice as fast, but she shoots nobody meanwhile
	if far < 5.0:
		return
	var best := 0
	for t: RefCounted in lit:
		if p.eye().distance_to(t.pos) > p.hero.abilities[Kit.WEAPON].feed_reach or not brain.clear(p.eye(), t.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)):
			continue
		var worth := _hurt_in(p, t, c.tick, HURT) + 2 * _hurt_in(p, t, c.tick, BADLY)
		if worth > best and (worth >= 2 or far > p.hero.bot_reach):
			best = worth
			_mode = "feed"
			_lamp = t
			_until = c.tick + 240


## Seen by her, or shown by a lamp.
func _knows(p: Player, brain: RefCounted, q: Player) -> bool:
	return Session.reveals.shows(p.crew, q.slot) or q.global_position.distance_to(p.global_position) < 30.0 and brain._sees(p, q)


func _friends(p: Player) -> Array:
	return Session.players.values().filter(func(q: Player) -> bool: return q.crew == p.crew and q.alive and q != p and q.kit.under <= 0)


static func _share(q: Player) -> float:
	return float(q.health) / q.max_health()


## How many friends in the light of `t` have less than `below` of their health.
func _hurt_in(p: Player, t: RefCounted, tick: int, below: float) -> int:
	var lamps: Lamp = p.hero.abilities[Kit.TWO]
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	return _friends(p).filter(func(q: Player) -> bool:
		return _share(q) < below and Lamp.reaches(space, Session.things, t.pos, lamps.light, q.global_position, tick)).size()


## Several friends by her lamps have lost a lot, with enemies about.
func _gathered(p: Player, brain: RefCounted, lit: Array) -> bool:
	if lit.is_empty():
		return false
	var lamps: Lamp = p.hero.abilities[Kit.TWO]
	var by_lamp := func(at: Vector3, within: float) -> bool: return lit.any(func(t: RefCounted) -> bool: return t.pos.distance_to(at) < within)
	var enemies := 0
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive:
			enemies += int((q.global_position.distance_to(p.global_position) < 20.0 or by_lamp.call(q.global_position, 20.0)) and _knows(p, brain, q))
	var near := 0
	var hurt := 0
	for q: Player in _friends(p):
		if by_lamp.call(q.global_position, lamps.big_light):
			near += 1
			hurt += int(_share(q) < 0.65)
	if brain.urgent or brain.big(p.global_position):
		return enemies >= 1 and near >= 2 and hurt >= 1
	return enemies >= 1 and hurt >= 2 or enemies >= 2 and near >= 3 and hurt >= 1


## Where the next lamp should go, or Vector3.INF.
func _place(p: Player, brain: RefCounted, tick: int) -> Vector3:
	var lamps: Lamp = p.hero.abilities[Kit.TWO]
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var planted: Array = []
	var oldest: RefCounted = null
	for i in Lamp.COUNT:
		var t: RefCounted = lamps.thing_of(Session.things, p, i)
		if t:
			planted.append(t)
			if Lamp.value(p.kit, i) == 1:
				oldest = t
	var racked := Lamp.count(p.kit, Lamp.RACK)
	if racked == 0 and not oldest:
		return Vector3.INF
	var foes: Array[Vector3] = []
	for s: RefCounted in brain.ken.foes(tick, 150):
		foes.append(s.at)
	# who counts for how much: those another lamp than the one that would be moved already shines on do not
	var stay := planted.filter(func(t: RefCounted) -> bool: return racked > 0 or t != oldest)
	var worth := {}
	var left := 0.0 # what the one that would be moved is worth where it is
	for q: Player in _friends(p) + [p]:
		var lost := 1.0 - _share(q)
		var stakes: bool = brain._flat(q.global_position, brain.goal) < 9.0 or foes.any(func(f: Vector3) -> bool: return f.distance_to(q.global_position) < 26.0)
		var w := (COMPANY if stakes and q != p else 0.0) + (lost * NEED if lost > 1.0 - HURT else 0.0) * (0.5 if q == p else 1.0)
		if w <= 0.0 or stay.any(func(t: RefCounted) -> bool: return Lamp.reaches(space, Session.things, t.pos, lamps.light, q.global_position, tick)):
			continue
		worth[q] = w
		if racked == 0 and Lamp.reaches(space, Session.things, oldest.pos, lamps.light, q.global_position, tick):
			left += w
	if worth.is_empty():
		return Vector3.INF
	var least := FIRST if racked > 1 else LAST if racked == 1 else left + BRING
	var reach: float = lamps.reach + p.kit.mods.card("long_throw")
	var spots: Array = []
	var inside: float = lamps.light - EDGE
	for at in _spots(p, brain, worth.keys(), foes):
		if brain._flat(at, p.global_position) > reach - 0.3:
			continue
		var score := 0.0
		for q: Player in worth:
			if brain._flat(at, _soon(q)) < inside and absf(at.y - q.global_position.y) < Lamp.DOWN:
				score += worth[q]
		for f in foes:
			if f.distance_to(at) < TOO_NEAR:
				score *= 0.4
				break
		if score >= least:
			spots.append([score, at])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var best := Vector3.INF
	var most := least
	for s: Array in spots.slice(0, 6):
		if s[0] <= most and best != Vector3.INF:
			break
		var at := _aim_point(p, s[1], reach)
		if at == Vector3.INF:
			continue
		var score := 0.0
		for q: Player in worth:
			if brain._flat(at, _soon(q)) < inside and Lamp.reaches(space, Session.things, at, lamps.light, _soon(q), tick):
				score += worth[q]
		if foes.any(func(f: Vector3) -> bool: return f.distance_to(at) < TOO_NEAR):
			score *= 0.4
		elif not foes.any(func(f: Vector3) -> bool: return brain.clear(f + Vector3(0, 1.6, 0), at + Vector3(0, Lamp.HEIGHT * 0.7, 0))):
			score *= 1.25 # they cannot shoot it from where they are
		if score >= most:
			most = score
			best = at
	return best


## Where they will be when the lamp lights. Somebody who fights goes to and fro, so only half of it.
static func _soon(q: Player) -> Vector3:
	return q.global_position + Vector3(q.velocity.x, 0, q.velocity.z) * 0.35


## Places a lamp may be good at: by each friend who counts, a little behind them, and between two of them.
func _spots(p: Player, brain: RefCounted, who: Array, foes: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Player in who:
		var at := _soon(q)
		var danger := Vector3.INF
		for f in foes:
			if danger == Vector3.INF or f.distance_to(at) < danger.distance_to(at):
				danger = f
		var from := danger if danger != Vector3.INF else p.global_position if q == p else at + (at - p.global_position)
		var back := (at - from) * Vector3(1, 0, 1)
		back = back.normalized() if back.length() > 0.1 else Vector3.RIGHT.rotated(Vector3.UP, q.slot)
		if q != p: # on her own feet she would pick it up again
			out.append(at + back * 0.6)
		for turn: float in [0.0, 0.9, -0.9]:
			out.append(at + back.rotated(Vector3.UP, turn) * 2.2)
		for o: Player in who:
			if o.slot > q.slot and at.distance_to(_soon(o)) < 6.4:
				out.append((at + _soon(o)) / 2.0 + back * 0.4)
	if brain.cart_at != Vector3.INF and brain.road != Vector3.INF: # it rolls on: the light ahead of it lasts longer
		var way: Vector3 = (brain.road - brain.cart_at) * Vector3(1, 0, 1)
		if way.length() > 1.0:
			for side: float in [2.0, -2.0]:
				out.append(brain.cart_at + way.normalized() * 2.5 + way.normalized().cross(Vector3.UP) * side)
	return out


## The floor at `at` if a throw aimed there really ends there, else Vector3.INF.
func _aim_point(p: Player, at: Vector3, reach: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var floor_hit := Lamp.Ground.ray(space, at + Vector3(0, 1.5, 0), at + Vector3(0, -4.0, 0))
	if not floor_hit:
		return Vector3.INF
	var spot: Vector3 = floor_hit.position
	var eye := p.eye()
	var lands := Lamp.landing(space, eye, (spot + Vector3(0, 0.05, 0) - eye).normalized(), reach, Session.cart, p._tick - 1.0)
	return spot if lands != Vector3.INF and lands.distance_to(spot) < 1.2 else Vector3.INF


## Someone badly hurt whom she can neither reach with a lamp nor heal by one: nearer to them.
func _go_to(p: Player, brain: RefCounted) -> void:
	brain.post = Vector3.INF
	if _share(p) < 0.4 or not (p.kit.can_use(Kit.TWO) or p.kit.left[Kit.TWO] < 90):
		return
	var lamps: Lamp = p.hero.abilities[Kit.TWO]
	var lit: Array = lamps.lamps(Session.things, p, p._tick)
	var best: Player = null
	var low := 0.6
	for q: Player in _friends(p):
		var d := q.global_position.distance_to(p.global_position)
		if _share(q) >= low or d > GO_TO or brain._flat(q.global_position, brain.goal) > GO_TO:
			continue
		if d < lamps.reach and brain.clear(p.eye(), q.global_position + Vector3(0, 0.3, 0)):
			continue # from here
		if lit.any(func(t: RefCounted) -> bool: return t.pos.distance_to(q.global_position) < lamps.light):
			continue
		low = _share(q)
		best = q
	if not best:
		return
	var to := (p.global_position - best.global_position) * Vector3(1, 0, 1)
	var at: Vector3 = best.global_position + to.normalized() * SHORT
	brain.post = brain.nav.sound(at if brain.clear(at + Vector3(0, 1.8, 0), best.center()) else best.global_position)


func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	if not p.kit.can_use(Kit.TWO):
		_done(brain)
		return
	brain.hand_aim = _spot + Vector3(0, 0.05, 0)
	if brain.hand_on(0.05):
		c.buttons |= Command.ABILITY_2
		_done(brain)
		# somebody badly hurt there, and nobody on her: she keeps her eyes on it, to feed it as soon as it is lit
		var near: bool = brain._target and brain._flat(brain._last_at, p.global_position) < 5.0
		if not near and _friends(p).any(func(q: Player) -> bool: return _share(q) < BADLY and q.global_position.distance_to(_spot) < 3.5):
			_mode = "wait"
			_until = c.tick + 50


func _wait(p: Player, c: Command, brain: RefCounted) -> void:
	brain.hand_aim = _spot + Vector3(0, Lamp.HEIGHT / 2.0, 0)
	brain.hand_still = true
	for t: RefCounted in p.hero.abilities[Kit.TWO].lamps(Session.things, p, c.tick):
		if t.pos.distance_to(_spot) < 1.5:
			_mode = "feed"
			_lamp = t
			_until = c.tick + 240
			return


func _burst(p: Player, c: Command, brain: RefCounted) -> void:
	if not p.kit.can_use(Kit.ONE) or _lamp.health <= 0 or c.tick >= _lamp.gone:
		_done(brain)
		return
	brain.hand_aim = _lamp.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)
	if brain.hand_on(deg_to_rad(3)):
		c.buttons |= Command.ABILITY_1
		_done(brain)


## Holds the beam on the lamp until nobody in its light needs it.
func _feed(p: Player, c: Command, brain: RefCounted) -> void:
	var middle: Vector3 = _lamp.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)
	if _lamp.health <= 0 or c.tick >= _lamp.gone \
			or c.tick % 6 == 0 and (_hurt_in(p, _lamp, c.tick, 0.95) == 0 or not brain.clear(p.eye(), middle)) \
			or brain._target and c.tick - brain._last_seen < 12 and brain._flat(brain._last_at, p.global_position) < 5.0:
		_done(brain)
		return
	brain.hand_aim = middle
	brain.hand_still = true
	if brain.hand_on(atan(0.45 / maxf(1.0, p.eye().distance_to(middle)))):
		c.buttons |= Command.FIRE
