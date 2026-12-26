extends RefCounted
## How a bot plays Moda: fires in bursts so as not to overheat, shotguns whoever is close, slams the
## shield down when two or more have him in sight or the cart is being fought over, and roars when his
## friends are round him and the fight is on. It stands in front of the cart when it is put at it.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Minigun := preload("res://abilities/moda_minigun.gd")
const Rally := preload("res://abilities/moda_rally.gd")

const HOT := 0.8 # share of the heat at which it lets go
const COOL := 0.35 # and takes the trigger up again
const SHELL := 7.0 # metres: the shotgun
const WALL_FROM := 6.0 # metres: nearer than this the shield would stand behind them
const WALL_SEEN := 40.0 # metres within which being seen counts
const THINK := 9 # ticks between ideas
const AHEAD := 3.5 # metres in front of the cart it takes its place
const SWAY := 1.6 # metres to each side of it

var suits := Vector3(4, 11, 22) # metres to an enemy: at least, best, at most
var _cooling := false


## After the brain has filled in its own idea of the command. Returns the move.
func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var heat: float = p.kit.memory[Minigun.HEAT] / float(Minigun.full(p.kit))
	_cooling = heat > COOL if _cooling else heat >= HOT
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := target.global_position.distance_to(p.global_position) if fresh else INF
	if _cooling:
		c.buttons &= ~Command.FIRE
	if far <= SHELL and p.kit.can_use(Kit.ALT) and c.tick - brain._seen_since > brain._react:
		c.buttons |= Command.ALT
	brain.post = _post(brain, c.tick + p.slot * 71)
	if (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain, far)
	return move


## In front of the cart, on the way it goes, when its place is by the cart. Never quite still there.
func _post(brain: RefCounted, tick: int) -> Vector3:
	if brain.cart_at == Vector3.INF or brain.road == Vector3.INF or brain._flat(brain.goal, brain.cart_at) > 6.0:
		return Vector3.INF
	var way: Vector3 = (brain.road - brain.cart_at) * Vector3(1, 0, 1)
	if way.length() < 1.0:
		return Vector3.INF
	way = way.normalized()
	return brain.cart_at + way * AHEAD + way.cross(Vector3.UP) * sin(tick * 0.035) * SWAY # on its way, so on floor


func _think(p: Player, c: Command, brain: RefCounted, far: float) -> void:
	if not brain.awake():
		return
	var eyes_on := 0 # who has him in sight
	var near_cart := 0
	var foes_near := 0
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not brain.knows(q, 90):
			continue
		var d := q.global_position.distance_to(p.global_position)
		foes_near += int(d < 20.0)
		if d < WALL_SEEN and brain._sees(p, q):
			eyes_on += int((q.center() - p.center()).normalized().dot(Basis(Vector3.UP, q.yaw) * Vector3.BACK) > 0.5) # looking his way
		if brain.cart_at != Vector3.INF and q.global_position.distance_to(brain.cart_at) < 8.0:
			near_cart += 1
	var friends := Session.players.values().filter(func(q: Player) -> bool:
		return q != p and q.crew == p.crew and q.alive and q.global_position.distance_to(p.global_position) < Rally.REACH - 1.0).size()
	var fighting: bool = foes_near >= 1 and (c.tick - brain._hurt_at < 90 or far < 25.0)
	if p.kit.can_use(Kit.ULTIMATE) and friends >= 3 and fighting:
		c.buttons |= Command.ULTIMATE
		brain.call_big(p.global_position)
		return
	var contested: bool = near_cart >= 1 and brain._flat(p.global_position, brain.cart_at) < 10.0
	if p.kit.can_use(Kit.ONE) and far > WALL_FROM and far < WALL_SEEN and (eyes_on >= 2 or contested):
		c.buttons |= Command.ABILITY_1
