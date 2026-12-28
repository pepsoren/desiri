extends RefCounted
## How a bot plays Anka: goes for whoever is close and swings, lifts the magnet while she is still being shot at from
## further off and walks in behind it, lets go when it is full or somebody is right there. The charge is for somebody
## with a wall behind them, somebody nearly dead or a healer alone. Down with a full heart she gets up again if there is
## anybody or anything there to get up for.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const State := preload("res://abilities/anka_state.gd")
const Magnet := preload("res://abilities/anka_magnet.gd")
const Charge := preload("res://abilities/anka_charge.gd")
const Restart := preload("res://abilities/anka_restart.gd")
const Ground := preload("res://abilities/ground.gd")

const CLOSE := 9.0 # metres: goes for them whatever happens
const BEHIND := 16.0 # metres: goes for them behind the magnet
const LEASH := 16.0 # metres from her place she lets herself be drawn away
const SWING := 3.5 # metres
const SEEN := 25.0 # metres within which being looked at counts
const NEAR := 8.0 # metres: somebody this near gets the scrap
const RUNS := 9.0 # metres at most to who she charges at
const THINK := 8 # ticks between ideas
const WORTH := 10.0 # metres round her within which there has to be something to get up for
const HEALERS := ["merjensy", "morra"]

var suits := Vector3(0, 2.5, 4) # metres to who she fights: at least, best, at most

var _up := false # the magnet's key is down
var _shooters := 0
var _seen_at := -1000 # tick somebody last looked at her from further off
var _run_until := -1
var _down_at := -1
var _life := -1


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.ALT | Command.RELOAD)
	_down_at = -1
	if p.life != _life:
		_life = p.life
		_up = false
		_run_until = -1
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := target.global_position.distance_to(p.global_position) if fresh else INF
	if (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain, target if fresh else null, far)
	if _up:
		_hold(p, c, far)
	elif c.tick < _run_until and p.kit.can_use(Kit.ONE):
		if fresh and _faces(brain, p, target) and _free_way(p, target, c.tick):
			c.buttons |= Command.ABILITY_1
	elif fresh and far < SWING + target.hero.body_radius and c.tick - brain._seen_since > brain._react:
		c.buttons |= Command.FIRE
	if not fresh:
		return move
	if (c.tick < brain._retreat_until or brain.leaving) and far > 3.0:
		return brain.onward(p, c.tick)
	if far < (BEHIND if _up else CLOSE) and brain._flat(target.global_position, brain.goal) < LEASH:
		return brain.toward(p, c.tick, target.global_position) if far > 2.4 else brain.circle(p, c.tick, target.global_position)
	return brain.onward(p, c.tick)


## The magnet stays up while it is of use.
func _hold(p: Player, c: Command, far: float) -> void:
	var phase: int = p.kit.phase[Kit.ALT]
	if phase == Phase.ACTIVE:
		var part := State.load_of(p.kit)
		if part >= 1.0 or far < NEAR and part > 0.25 or far < SWING + 1.0 or c.tick - _seen_at > 45:
			_up = false
			return
	elif phase != Phase.WINDUP and not p.kit.can_use(Kit.ALT):
		_up = false
		return
	c.buttons |= Command.ALT


func _think(p: Player, c: Command, brain: RefCounted, target: Player, far: float) -> void:
	_shooters = 0
	var strong := false
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not brain.knows(q, 60):
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d > SEEN or d < 4.0 or q.hero.key == "merjensy" or q.hero.bot_reach < 6.0 and not q.hero.gun or not brain._sees(p, q):
			continue
		var way := (q.center() - p.center()).normalized()
		if way.dot(Basis(Vector3.UP, q.yaw) * Vector3.BACK) > 0.8 and way.dot(Basis(Vector3.UP, brain._yaw) * Vector3.FORWARD) > 0.4:
			_shooters += 1
			strong = strong or d < 20.0
	if _shooters:
		_seen_at = c.tick
	if not brain.awake() or _up:
		return
	if p.kit.can_use(Kit.ALT) and far > 5.0 and (_shooters >= 2 or strong and c.tick - brain._hurt_at < 60):
		_up = true
		return
	if target and p.kit.can_use(Kit.ONE) and far > 1.8 and far < RUNS and not target.protected and _worth(p, brain, target, far):
		_run_until = c.tick + 24


## Somebody to charge at: a wall behind them, nearly dead, or a healer with nobody by them.
func _worth(p: Player, brain: RefCounted, q: Player, far: float) -> bool:
	if absf(q.global_position.y - p.global_position.y) > 1.2 or Session.things.over(q.global_position, p._tick):
		return false
	if not _free_way(p, q, p._tick):
		return false
	if q.health <= Charge.DAMAGE and q.health > 0:
		return true
	var way := ((q.global_position - p.global_position) * Vector3(1, 0, 1)).normalized()
	var from := q.global_position + Vector3(0, Charge.CHEST, 0)
	var wall := Ground.ray(p.get_world_3d().direct_space_state, from, from + way * maxf(0.5, Charge.METRES - far - 1.0))
	if wall and wall.normal.y < 0.7:
		return true
	if brain.firm or not q.hero.key in HEALERS:
		return false
	return not Session.players.values().any(func(m: Player) -> bool:
		return m != q and m.crew == q.crew and m.alive and m.global_position.distance_to(q.global_position) < 7.0)


## Nothing between the two that would stop her before she is there: she looks over many a thing she cannot run through.
func _free_way(p: Player, q: Player, tick: int) -> bool:
	var to: Vector3 = (q.global_position - p.global_position) * Vector3(1, 0, 1)
	return Charge.ahead(p, p.global_position, to.normalized(), maxf(0.1, to.length() - 0.5), tick)[0] == ""


## She cannot turn once she runs: first in line with them, a little ahead of where they go.
func _faces(brain: RefCounted, p: Player, q: Player) -> bool:
	var to: Vector3 = q.global_position + q.velocity * 0.35 - p.global_position
	return absf(wrapf(atan2(-to.x, -to.z) - brain._yaw, -PI, PI)) < atan2(0.7, maxf(1.0, to.length()))


## Dead, and asked every command: see Brain.think().
func down(p: Player, c: Command, brain: RefCounted) -> void:
	_up = false
	if not Restart.can_press(p.kit):
		return
	if _down_at < 0:
		_down_at = c.tick
	if c.tick - _down_at < 30 + p.slot * 7 % 40: # nobody presses at once
		return
	var here := p.global_position
	var foe := Session.players.values().any(func(q: Player) -> bool:
		return q.crew != p.crew and q.alive and q.global_position.distance_to(here) < WORTH and not Session.server.hidden(p, q))
	var cart: bool = Session.cart.is_here() and brain._flat(Session.cart.at(c.tick).origin, here) < WORTH
	if foe or cart or brain.urgent or MapData.on_point(here) or brain._flat(here, brain.goal) < WORTH:
		c.buttons |= Command.ULTIMATE
