extends RefCounted
## How a bot plays Sella: before the fight it lays pods by doorways, round the cart and near the point, then
## stands back and lobs at whoever comes. It harvests when a pod has an enemy in reach, slings the big pod at who
## it fights, two together first of all, and opens the seed head over two or more in the open.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Pod := preload("res://abilities/sella_pod.gd")
const Sling := preload("res://abilities/sella_sling.gd")
const Ground := preload("res://abilities/ground.gd")
const Things := preload("res://abilities/things.gd")

const RANGE := 24.0 # metres it throws at people from
const CHASED := 7.0 # metres
const PLANT_EVERY := 75 # ticks between ideas of where to put one
const PLANT_FAR := 14.0 # metres
const WANTS := 3 # pods it likes to have standing before a fight
const THINK := 9
const QUIET := 90 # ticks without seeing anyone before it goes back to planting
const AIMING := 45 # ticks at most to line a throw up
const SLINGS := Vector2(5, 20) # metres to who it slings the big one at

var suits := Vector3(8, 14, 22) # metres to who they throw at: at least, best, at most

var _plant := Vector3.INF # where the next pod shall go
var _until := 0
var _turning := Vector2.INF
var _at: Player = null # who the sling is meant for, while it is whirled
var _round := false # it is being whirled
var _seen_at := -10000 # tick an enemy was last near


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.ALT | Command.RELOAD)
	var target: Player = brain._target
	var near: bool = target != null and brain.knows(target, 30) and target.global_position.distance_to(p.global_position) < RANGE
	if near:
		_seen_at = c.tick
	brain.shot_speed = Pod.SPEED * 1.4
	if p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE:
		return _floating(p, c, brain, move)
	if p.kit.phase[Kit.ONE] == Phase.WINDUP:
		_whirl(p, c, brain)
		return move
	if _round:
		_round = false
		_turning = Vector2.INF
	if p.kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		return move
	if near and brain.trigger:
		_plant = Vector3.INF
		_turning = Vector2.INF
		c.buttons |= Command.FIRE
		c.pitch = _lob(p.eye().distance_to(target.center()), c.pitch)
	elif _plant != Vector3.INF:
		_throw(p, c, brain)
	elif (c.tick + p.slot) % PLANT_EVERY < 1 and c.tick - _seen_at > QUIET and brain.awake():
		_pick(p, c, brain)
	if _plant == Vector3.INF and p.kit.memory[Pod.SPENT] > 2 and c.tick - _seen_at > QUIET:
		c.buttons |= Command.RELOAD
	if (c.tick + p.slot) % THINK == 0 and brain.awake():
		_think(p, c, brain)
	return move


## A lob has to be aimed over what it shall hit: how much higher than `pitch` at `far` metres.
static func _lob(far: float, pitch: float) -> float:
	var time := far / Pod.SPEED
	return clampf(pitch + atan2(0.5 * Pod.GRAVITY * time * time, maxf(far, 1.0)), -1.5, 1.5)


static func _mine(p: Player) -> Array:
	return Session.things.all.filter(func(t: RefCounted) -> bool:
		return t.owner == p.slot and t.ability is Pod and t.health > 0 and t.gone > p._tick + Things.NOTICE)


func _enemies(p: Player, brain: RefCounted, ticks := 45) -> Array:
	return Session.players.values().filter(func(q: Player) -> bool:
		return q.crew != p.crew and q.alive and not q.protected and (brain.knows(q, ticks) or brain._sees(p, q)))


func _think(p: Player, c: Command, brain: RefCounted) -> void:
	var foes := _enemies(p, brain)
	if p.kit.can_use(Kit.ALT) and _worth(p, foes):
		c.buttons |= Command.ALT
		return
	var closest: Player = null
	for q: Player in foes:
		if not closest or q.global_position.distance_to(p.global_position) < closest.global_position.distance_to(p.global_position):
			closest = q
	if p.kit.can_use(Kit.ULTIMATE) and p.health > p.hero.health * 0.5 and _in_the_open(p, brain, foes) \
			and (not closest or closest.global_position.distance_to(p.global_position) > 6.0):
		c.buttons |= Command.ULTIMATE
		return
	if p.kit.can_use(Kit.ONE) and p.kit.phase[Kit.WEAPON] == Phase.READY:
		_at = _to_sling_at(p, brain, foes)
		if _at:
			c.buttons |= Command.ABILITY_1
			_plant = Vector3.INF
			_turning = Vector2.INF


## Who the big pod shall go to: somebody it sees, neither too near nor too far, best with a friend beside them.
func _to_sling_at(p: Player, brain: RefCounted, foes: Array) -> Player:
	var best: Player = null
	var score := -INF
	for q: Player in foes:
		var far := q.global_position.distance_to(p.global_position)
		if far < SLINGS.x or far > SLINGS.y or not q.grounded or not brain.clear(p.eye(), q.center()):
			continue
		var beside := foes.filter(func(o: Player) -> bool: return o != q and o.global_position.distance_to(q.global_position) < 3.5).size()
		var worth := beside * 10.0 - absf(far - 12.0)
		if worth > score:
			score = worth
			best = q
	return best


## Whirling it, it keeps to the ground before their feet, where they will be as it gets there.
func _whirl(p: Player, c: Command, brain: RefCounted) -> void:
	_round = true
	if not _at or not is_instance_valid(_at) or not _at.alive:
		return
	var time: float = p.kit.left[Kit.ONE] / 60.0 + _at.global_position.distance_to(p.eye()) / Sling.SPEED
	var to := _at.global_position + _at.velocity * Vector3(1, 0, 1) * minf(time, 1.0) * 0.8 + Vector3(0, 0.3, 0)
	_line_up(p, c, brain, _aim_at(p.eye(), to, Sling.speed_of(p.kit)))


## Whether Harvest would reach somebody with a pod that is worth it.
func _worth(p: Player, foes: Array) -> bool:
	for t: RefCounted in _mine(p):
		if Pod.is_big(t):
			continue
		var wide: float = Pod.size(true, t.extra)[1]
		var centre: Vector3 = Pod.place(t, p._tick)[0]
		for q: Player in foes:
			if q.center().distance_to(centre) < wide - 0.4:
				return true
	return false


## Two or more where the sky is over them, or over her.
func _in_the_open(p: Player, brain: RefCounted, foes: Array) -> bool:
	var there := foes.filter(func(q: Player) -> bool:
		return q.global_position.distance_to(p.global_position) < 22.0 and brain.clear(p.eye() + Vector3(0, 2.0, 0), q.center()))
	if there.size() < 2:
		return false
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	return not Ground.ray(space, p.global_position + Vector3(0, 1.0, 0), p.global_position + Vector3(0, 5.0, 0))


## Somewhere worth a pod: round the cart, or round where it is to stand, a narrow way first.
func _pick(p: Player, c: Command, brain: RefCounted) -> void:
	if _mine(p).size() >= WANTS or p.kit.memory[Pod.FILLING] > 0:
		return
	var middle: Vector3 = brain.cart_at if brain.cart_at != Vector3.INF and brain._flat(brain.cart_at, p.global_position) < PLANT_FAR else brain.goal
	if brain._flat(middle, p.global_position) > PLANT_FAR:
		return
	var best := Vector3.INF
	var score := -INF
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var mine := _mine(p)
	for i in 10:
		var a: float = brain.rng.randf() * TAU
		var far: float = brain.rng.randf_range(2.0, 6.0)
		var over := middle + Vector3(cos(a) * far, 1.2, sin(a) * far)
		var floor_hit := Ground.ray(space, over, over + Vector3(0, -4.0, 0))
		if not floor_hit or floor_hit.normal.y < 0.7 or MapData.kept(floor_hit.position):
			continue
		var at: Vector3 = floor_hit.position
		if at.distance_to(p.eye()) > PLANT_FAR or at.distance_to(p.global_position) < 3.0 or not brain.clear(p.eye(), at + Vector3(0, 0.4, 0)):
			continue
		if mine.any(func(t: RefCounted) -> bool: return t.pos.distance_to(at) < 2.2):
			continue
		var side := Vector3(-sin(a), 0, cos(a)) * 2.5
		var chest := at + Vector3(0, 1.0, 0)
		var narrow := int(brain.nav.blocked(chest, chest + side)) + int(brain.nav.blocked(chest, chest - side))
		var worth: float = narrow * 3.0 - absf(far - 3.5)
		if worth > score:
			score = worth
			best = at
	if best != Vector3.INF:
		_plant = best
		_until = c.tick + AIMING
		_turning = Vector2.INF


## Turns to the throw that lands on the spot and lets one go once it is lined up.
func _throw(p: Player, c: Command, brain: RefCounted) -> void:
	var off := _line_up(p, c, brain, _aim_at(p.eye(), _plant))
	if off < 0.02 and p.kit.can_use(Kit.WEAPON):
		c.buttons |= Command.FIRE
		_plant = Vector3.INF
	elif c.tick > _until or off > 4.0:
		_plant = Vector3.INF
		_turning = Vector2.INF


## A point to look at so that a pod thrown from `from` comes down at `to`, the lower of the two arcs.
static func _aim_at(from: Vector3, to: Vector3, speed := Pod.SPEED) -> Vector3:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var up := to.y - from.y
	var v2 := speed * speed
	var under := v2 * v2 - Pod.GRAVITY * (Pod.GRAVITY * flat * flat + 2.0 * up * v2)
	if flat < 0.1 or under < 0.0:
		return to
	var rise := (v2 - sqrt(under)) / (Pod.GRAVITY * flat) # tangent of the angle it leaves at
	return Vector3(to.x, from.y + rise * flat, to.z)


## Turns toward `at` at the pace a bot can, whatever else it has its eye on. Returns how far off it still is.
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


## Under the seed head: looks at whoever is below, keeps over them but not on top of them.
func _floating(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var best: Player = null
	for q: Player in _enemies(p, brain, 90):
		if not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
			best = q
	if not best:
		return move
	_line_up(p, c, brain, best.global_position + Vector3(0, 0.6, 0) + best.velocity * Vector3(0.6, 0, 0.6))
	var to := (best.global_position - p.global_position) * Vector3(1, 0, 1)
	if to.length() > 11.0:
		return to.normalized()
	if to.length() < 6.0:
		return -to.normalized()
	return to.normalized().rotated(Vector3.UP, PI / 2)
