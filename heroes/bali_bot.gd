extends RefCounted
## How a bot plays Bali: comes by the flank and waits there until somebody stands alone, is hurt or is busy, leaps in and
## thrusts at the very edge of his reach. He throws the spear at
## one who has health left, goes at that one with his fists, and pulls it out when it finishes them. His ultimate is for the
## healer behind a wall of people, or for some who stand together. Low, he leaves.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const State := preload("res://abilities/bali_state.gd")
const Stage := State.Stage
const Leap := preload("res://abilities/bali_leap.gd")
const Vault := preload("res://abilities/bali_vault.gd")
const Throw := preload("res://abilities/bali_throw.gd")
const React := preload("res://bots/react.gd")

const ALONE := 7.0 # metres without a friend of theirs: alone
const HURT := 0.65 # share of health
const CLOSE := 6.0 # metres: fights whoever it is
const LEASH := 15.0 # metres from his place he lets himself be drawn away
const EDGE := Vector2(2.6, 3.4) # metres to them that he keeps with the spear
const FISTS := Vector2(1.1, 1.7) # and with his hands
const LEAPS := Vector2(3.9, 10.0) # metres to who he leaps at
const VAULTS := Vector2(6.0, 14.5) # and vaults onto
const THROWS := Vector2(3.0, 13.0)
const LOW := 0.4 # share of health at which he leaves
const THINK := 9 # ticks between ideas
const AIMING := 50 # ticks at most to line something up
const HEALERS := ["merjensy", "morra", "mender"]

var suits := Vector3(0, 3.0, 3.8) # metres to who he fights: at least, best, at most

var _plan := -1 # the slot he is lining up
var _at: Player # for whom
var _until := 0
var _flee := Vector3.ZERO
var _life := -1


func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	brain.hand_aim = Vector3.INF
	if p.life != _life:
		_life = p.life
		_plan = -1
	if _at and (not is_instance_valid(_at) or not _at.alive or brain.lost(_at)):
		_at = null
		if p.kit.phase[State.VAULT] != Phase.ACTIVE:
			_plan = -1
	if p.kit.phase[State.VAULT] in [Phase.WINDUP, Phase.ACTIVE]:
		return _up_there(p, c, brain, move)
	var pinned := _pinned(p, c)
	if pinned and brain._sees(p, pinned): # that one and nobody else
		brain._target = pinned
		brain._last_seen = c.tick
		brain._last_at = pinned.global_position
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var far := target.global_position.distance_to(p.global_position) if fresh else INF
	var share := float(p.health) / p.hero.health
	if p.kit.phase[State.SPEAR] == Phase.ACTIVE:
		_take_back(p, c, pinned, fresh)
	if share < LOW and not pinned and c.tick - brain._hurt_at < 60 and not brain.urgent and p.kit.can_use(Kit.ALT) and _plan != Kit.ALT:
		var out := _out(p, c, brain, move)
		if out != Vector3.ZERO:
			_plan = Kit.ALT
			_flee = out
			_at = null
			_until = c.tick + 25
	if _plan < 0 and (c.tick + p.slot) % THINK == 0 and brain.awake() and c.tick - brain._seen_since > brain._react:
		_think(p, c, brain, target if fresh else null, far, share)
	if _plan >= 0:
		_line_up(p, c, brain)
	elif brain.trigger and far < _reach(p) + target.hero.body_radius:
		c.buttons |= Command.FIRE
	if not fresh:
		return move
	if (c.tick < brain._retreat_until or brain.leaving) and not pinned:
		return brain.onward(p, c.tick)
	if pinned or brain._flat(target.global_position, brain.goal) < LEASH and (far < CLOSE or _worth(p, brain, target)):
		return _fence(p, c, brain, target, far)
	return move


static func _reach(p: Player) -> float:
	return State.FIST_REACH - 0.1 if State.empty(p.kit) else State.THRUST_REACH - 0.2


## Whom his spear is in.
func _pinned(p: Player, c: Command) -> Player:
	if p.kit.phase[State.SPEAR] != Phase.ACTIVE:
		return null
	var t := State.spear_of(p.slot, c.tick)
	if not t or not State.in_person(t):
		return null
	var q: Player = Session.by_slot(t.extra & 255)
	return q if q and q.alive and not Session.server.hidden(p, q) else null


## Near enough to hit them and no nearer, always on the move.
func _fence(p: Player, c: Command, brain: RefCounted, q: Player, far: float) -> Vector3:
	var keep := FISTS if State.empty(p.kit) else EDGE
	if far > keep.y or not brain._sees(p, q):
		return brain.toward(p, c.tick, q.global_position)
	if far < keep.x:
		var back: Vector3 = brain.back_off(p, q.global_position)
		if back != Vector3.ZERO:
			return back
	return brain.circle(p, c.tick, q.global_position)


## One he can take: alone, hurt, or with their hands full; or his own crew is at them already.
func _worth(p: Player, brain: RefCounted, q: Player) -> bool:
	if q.protected or brain.firm or brain.urgent:
		return not q.protected
	if q.health < q.hero.health * HURT or brain.stuck_now(q) or _alone(q, brain):
		return true
	return _friends(p, q.global_position, 9.0) > 0 and _friends(q, q.global_position, ALONE) < 3


static func _alone(q: Player, brain: RefCounted) -> bool:
	return not Session.players.values().any(func(o: Player) -> bool:
		return o != q and o.crew == q.crew and o.alive and brain.knows(o, 120) and o.global_position.distance_to(q.global_position) < ALONE)


static func _friends(p: Player, at: Vector3, within: float) -> int:
	var n := 0
	for o: Player in Session.players.values():
		n += int(o != p and o.crew == p.crew and o.alive and o.global_position.distance_to(at) < within)
	return n


func _think(p: Player, c: Command, brain: RefCounted, target: Player, far: float, share: float) -> void:
	if c.tick < brain._retreat_until or brain.leaving:
		return
	if target and not target.protected:
		if p.kit.can_use(State.SPEAR) and p.grounded and share > 0.45 and far > THROWS.x and far < THROWS.y and _deserves(p, brain, target) \
				and brain.clear(p.eye(), target.center()) and not React.ring_between(p, target) and not React.screen_between(p, target):
			_start(State.SPEAR, target, c)
			return
		if p.kit.can_use(Kit.ALT) and far > LEAPS.x and far < LEAPS.y and (share > LOW or target.health <= Leap.DAMAGE) \
				and _worth(p, brain, target) and _straight(p, brain, target) and not React.screen_between(p, target):
			_start(Kit.ALT, target, c)
			return
	if p.kit.can_use(State.VAULT) and share > 0.55 and p.grounded and p.hero.abilities[State.VAULT].can_start(p, c):
		var q := _under_the_dive(p, brain)
		if q:
			_start(State.VAULT, q, c)


func _start(slot: int, q: Player, c: Command) -> void:
	_plan = slot
	_at = q
	_flee = Vector3.ZERO
	_until = c.tick + AIMING


## With enough health left that he will be at them for a while, and not in the middle of their friends.
func _deserves(p: Player, _brain: RefCounted, q: Player) -> bool:
	return q.health >= 90 and _friends(q, q.global_position, ALONE) <= _friends(p, p.global_position, 12.0) + 1


## The leap goes along the floor: nothing to run into, and no step down in between.
func _straight(p: Player, brain: RefCounted, q: Player) -> bool:
	return absf(q.global_position.y - p.global_position.y) < 1.2 and not brain.nav.blocked(p.global_position + Vector3(0, 0.6, 0), q.global_position + Vector3(0, 0.6, 0)) \
			and brain.clear(p.eye(), q.center())


## A healer or somebody soft behind others, or anybody who stands still, that he could see from up there.
func _under_the_dive(p: Player, brain: RefCounted) -> Player:
	var best: Player = null
	var most := 0.0
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not q.grounded or q.kit.under > 0 or not brain.knows(q, 45) or brain._flat(q.global_position, brain.goal) > LEASH + 5.0:
			continue
		var to := q.global_position - p.global_position
		var flat := Vector2(to.x, to.z).length()
		if flat < VAULTS.x or flat > VAULTS.y or to.y > 2.5 or to.y < -6.0:
			continue
		var top := p.global_position + Vector3(to.x, 0, to.z).normalized() * 3.0 + Vector3(0, Vault.HIGH, 0)
		if Session.things.over(q.global_position, p._tick) or not brain.clear(top, q.center()) or brain.nav.blocked(p.eye(), top):
			continue
		if _friends(q, q.global_position, 6.0) > _friends(p, q.global_position, 14.0) + 1:
			continue # nobody would come after him
		var worth := 0.0
		if q.hero.health < 300 and _in_the_way(p, q):
			worth = 3.0 if q.hero.key in HEALERS else 2.0
		if brain.stuck_now(q) or Vector2(q.velocity.x, q.velocity.z).length() < 1.0:
			worth += 1.5
		if q.health >= 110: # it is his ultimate: not for one who falls to a leap
			worth += 1.0 if q.health <= Vault.HARM else 0.5
		worth += 0.75 * _friends(q, q.global_position, Vault.NEAR)
		if worth > most:
			most = worth
			best = q
	return best if most >= 2.5 else null


## Somebody else of theirs stands between.
static func _in_the_way(p: Player, q: Player) -> bool:
	return Session.players.values().any(func(o: Player) -> bool:
		if o == q or o.crew != q.crew or not o.alive:
			return false
		var on := Geometry3D.get_closest_point_to_segment(o.global_position, p.global_position, q.global_position)
		return on.distance_to(o.global_position) < 2.5 and on.distance_to(q.global_position) > 2.0)


## Looks where it has to go, and presses once the hand is there.
func _line_up(p: Player, c: Command, brain: RefCounted) -> void:
	var winding: bool = p.kit.phase[_plan] == Phase.WINDUP
	if not winding and (c.tick > _until or not p.kit.can_use(_plan)) or _flee == Vector3.ZERO and not _at:
		_plan = -1
		return
	var soon: float = p.kit.left[_plan] / 60.0 if winding else p.hero.abilities[_plan].windup / 60.0
	if _flee != Vector3.ZERO:
		brain.hand_aim = p.eye() + _flee * 5.0
	else:
		var to := _at.center() - p.eye()
		var rate := {Kit.ALT: Leap.SPEED, State.SPEAR: State.THROW_SPEED}.get(_plan, 14.0) as float
		var gap := maxf(0.0, to.length() - (Leap.POINT if _plan == Kit.ALT else 0.0))
		brain.hand_aim = _at.center() + Vector3(_at.velocity.x, 0, _at.velocity.z) * (soon + gap / rate) * (1.0 + brain._off * brain.AHEAD)
	if not winding and brain.hand_on(0.2 if _plan == State.VAULT or _flee != Vector3.ZERO else 0.07):
		c.buttons |= Kit.BUTTONS[_plan]


## In the vault: on over them, looks down at whom he wants and dives when the place is right.
func _up_there(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var stage := State.stage(p.kit)
	if p.kit.phase[State.VAULT] == Phase.ACTIVE and stage in [Stage.DIVE, Stage.STUCK]:
		_plan = -1
		if _at:
			brain.hand_aim = _at.center()
		return Vector3.ZERO
	if not _at: # gone: whoever else he sees
		_at = brain._target
	if not _at:
		return move
	var feet := _at.global_position
	var way := Vector3(_at.velocity.x, 0, _at.velocity.z)
	var down := feet + Vector3(0, 0.3, 0) + way * (State.dive_ticks(p.global_position.distance_to(feet)) / 60.0 + 0.05)
	brain.hand_aim = down
	if p.kit.phase[State.VAULT] == Phase.ACTIVE and p.global_position.y - Vault._base(p.kit) > Vault.LEAST_HIGH + 0.3 and brain.hand_on(0.08) and c.tick % 2:
		var to: Dictionary = p.hero.abilities[State.VAULT].plan(p, c.yaw, c.pitch)
		if to.ok and to.at.distance_to(down) < 1.4:
			c.buttons |= Kit.BUTTONS[State.VAULT]
	var over := feet - p.global_position
	over.y = 0
	return over.normalized() if over.length() > 3.0 else Vector3.ZERO


## Out with it when that finishes them, or when it would come out by itself in a moment. From a wall only with time to spare.
func _take_back(p: Player, c: Command, pinned: Player, fresh: bool) -> void:
	if p.kit.held >> State.SPEAR & 1:
		return
	var finishes := pinned != null and pinned.health <= Throw.OUT * (1.0 + Throw.MORE)
	if (finishes or pinned and p.kit.left[State.SPEAR] < 40 or not pinned and not fresh) and p.hero.abilities[State.SPEAR].usable_now(p):
		c.buttons |= Kit.BUTTONS[State.SPEAR]


## The way out: on along his retreat, or back from whoever is nearest, with room to land.
func _out(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var way := Vector3.ZERO
	var near := 9.0
	for s: RefCounted in brain.ken.foes(c.tick, 60):
		var d: float = s.at.distance_to(p.global_position)
		if d < near:
			near = d
			way = brain.back_off(p, s.at)
	if way != Vector3.ZERO and c.tick < brain._retreat_until and move.length_squared() > 0.1 and move.normalized().dot(way) > 0.0:
		way = Vector3(move.x, 0, move.z).normalized()
	return way if way != Vector3.ZERO and brain.room_for(p, way, 5.0) else Vector3.ZERO
