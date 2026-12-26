extends RefCounted
## What a bot does as Ines: stands 12 to 30 m off and stops to shoot, steps sideways until a line from a
## hanging shot to herself crosses an enemy and then Recalls, Reels away from blades and fists, and calls
## everything in from behind cover, walking out to where the lines cross two of them.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Gun := preload("res://player/gun.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Reel := preload("res://abilities/ines_reel.gd")
const Ground := preload("res://abilities/ground.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const NEAR := 12.0 # metres: nobody may be nearer than this when she calls everything in
const MELEE := 5.0 # metres: a fighter without a gun this near is run from
const THINK := 6 # ticks between ideas
const SETTLE := 10 # ticks before a shot that she stands still
const AIMING := 45 # ticks at most to line up the Reel
const EMBERS := 8 # embers before the ultimate is worth it
const MEMORY := 90 # ticks an enemy out of sight is still reckoned with

var suits := Vector3(12, 21, 40) # metres to who she shoots at: at least, best, at most

var _known := {} # player slot -> [Player, position, tick]
var _side := 0 # which way to step to line a shot up, -1, 0 or 1
var _reel_at := Vector3.INF
var _reel_until := 0
var _pressed := false
var _view := Vector2.ZERO # yaw and pitch while lining up a Reel
var _spot := Vector3.INF # where she walks while calling everything in


## After the brain has filled in its own idea of the command. Returns the move.
func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	if (c.tick + p.slot) % THINK == 0:
		_remember(p, c.tick, brain)
	for slot: int in _known.keys():
		if not is_instance_valid(_known[slot][0]): # they left
			_known.erase(slot)
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	if fresh and c.tick >= brain._retreat_until:
		var to := target.global_position - p.global_position
		var far := Vector2(to.x, to.z).length()
		if c.buttons & Command.FIRE and p.next_fire - c.tick <= SETTLE and far < 45.0:
			move = Vector3.ZERO # no spread while standing
	if _reel_at != Vector3.INF:
		return _reel(p, c, brain, move)
	var winding_recall: bool = p.kit.phase[Kit.ONE] == Phase.WINDUP
	var winding_all: bool = p.kit.phase[Kit.ULTIMATE] == Phase.WINDUP
	if winding_all and _spot != Vector3.INF: # called from cover, now out to where the lines cross
		var to := _spot - p.global_position
		to.y = 0
		return to.normalized() if to.length() > 0.4 else Vector3.ZERO
	if winding_recall or winding_all:
		return _line_up(p, c, winding_all, move)
	_spot = Vector3.INF
	if (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain)
	if _side and (not fresh or p.next_fire - c.tick > SETTLE):
		var ahead := Basis(Vector3.UP, c.yaw) * Vector3.RIGHT
		if brain.room_for(p, ahead * float(_side)):
			move = ahead * float(_side)
	return move


func _remember(p: Player, now: int, brain: RefCounted) -> void:
	var forward := Basis(Vector3.UP, brain._yaw) * Vector3.FORWARD
	for q: Player in brain.others.call():
		if q.crew == p.crew or not q.alive or q.protected:
			_known.erase(q.slot)
			continue
		var to := q.global_position - p.global_position
		var d := to.length()
		var ahead: bool = forward.angle_to(Vector3(to.x, 0, to.z).normalized()) < deg_to_rad(Tuning.BOT_VIEW_HALF_DEG)
		if q.kit.under == 0 and d < Tuning.BOT_SIGHT_RANGE and (ahead or d < 8.0 or _known.has(q.slot)) and brain._sees(p, q):
			_known[q.slot] = [q, q.global_position, now]
	for slot: int in _known.keys():
		if now - _known[slot][2] > MEMORY or not is_instance_valid(_known[slot][0]) or not _known[slot][0].alive:
			_known.erase(slot)


func _think(p: Player, c: Command, brain: RefCounted) -> void:
	_side = 0
	if not brain.awake():
		return
	var near: Player = null # someone who fights with their hands and is too close
	for e: Array in _known.values():
		var q: Player = e[0]
		var d := q.global_position.distance_to(p.global_position)
		if c.tick - e[2] < 20 and (not q.hero.gun and d < MELEE or d < 11.0 and p.health < p.hero.health * 0.4 and c.tick - brain._hurt_at < 40):
			near = q
	if near and p.kit.can_use(Kit.TWO):
		var at := _reel_spot(p, c.tick, near)
		if at != Vector3.INF:
			_reel_at = at
			_reel_until = c.tick + AIMING
			_pressed = false
			_view = Vector2(brain._yaw, brain._pitch)
			return
	elif p.kit.can_use(Kit.TWO) and _chases(p, c, brain):
		return
	var marks := Shots.marks(p, c.tick)
	if p.kit.can_use(Kit.ULTIMATE) and marks.size() >= (EMBERS - 3 if brain.big(p.global_position) or brain.urgent else EMBERS) and _known.size() >= 2 and _covered(p, brain):
		var spot := _call_spot(p, marks, brain)
		if spot != Vector3.INF:
			_spot = spot
			c.buttons |= Command.ULTIMATE
			brain.call_big(p.global_position)
			return
	var shots := marks.filter(func(s: Dictionary) -> bool: return s.hanging)
	if shots.size() < 2 or not p.kit.can_use(Kit.ONE) or _known.is_empty():
		return
	if _crossed(p, shots, p.global_position, 0.8) > 0:
		c.buttons |= Command.ABILITY_1
	else:
		var right := Basis(Vector3.UP, c.yaw) * Vector3.RIGHT
		for way: int in [1, -1]:
			for far: float in [1.5, 3.0]:
				if not _side and _crossed(p, shots, p.global_position + right * way * far, 1.0) > 0:
					_side = way


## How many enemies the lines from these marks to her would pass through if she stood with her feet at `at`.
func _crossed(p: Player, marks: Array, at: Vector3, width: float) -> int:
	var chest := at + Vector3(0, Shots.CHEST, 0)
	var met := {}
	for s: Dictionary in marks:
		var length := -1.0
		for slot: int in _known:
			if met.has(slot):
				continue
			var q: Player = _known[slot][0]
			var d := Gun.body_hit(s.at, chest, _known[slot][1], q.hero.body_radius * width, q.hero.body_height)
			if d < 0.0:
				continue
			if length < 0.0:
				length = Shots.path(p, s.at, chest)
			if d < length:
				met[slot] = true
	return met.size()


## Keeps stepping while the lines are drawn: that is the aiming.
func _line_up(p: Player, c: Command, all: bool, move: Vector3) -> Vector3:
	var marks := Shots.marks(p, c.tick)
	if not all:
		marks = marks.filter(func(s: Dictionary) -> bool: return s.hanging)
	var right := Basis(Vector3.UP, c.yaw) * Vector3.RIGHT
	var best := _crossed(p, marks, p.global_position, 0.8)
	var out := Vector3.ZERO
	for way: int in [1, -1]:
		for far: float in [0.6, 1.4]:
			var n := _crossed(p, marks, p.global_position + right * way * far, 0.8)
			if n > best:
				best = n
				out = right * way
	return out if best > 0 else move * 0.3


## Somebody nearly down has just gone round a corner: to a shot that hangs where she would see them again.
func _chases(p: Player, c: Command, brain: RefCounted) -> bool:
	var gone: int = c.tick - brain._last_seen
	var q: Player = brain._target
	if gone < 15 or gone > 80 or not q or not q.alive or q.health > 70 or p.health < p.hero.health / 2 or brain.firm:
		return false
	for s: Dictionary in Shots.hanging(p, c.tick):
		var far: float = s.at.distance_to(brain._last_at)
		if far < 5.0 or far > 16.0 or p.eye().distance_to(s.at) > Reel.REACH - 0.5 or not Reel.sees(p, p.eye(), s.at, c.tick):
			continue
		if not brain.nav.blocked(s.at, brain._last_at + brain._their_way * 0.4 + Vector3(0, 1.2, 0)):
			_reel_at = s.at
			_reel_until = c.tick + AIMING
			_pressed = false
			_view = Vector2(brain._yaw, brain._pitch)
			return true
	return false


## The farthest and highest hanging shot she can Reel to, or INF.
func _reel_spot(p: Player, tick: int, from: Player) -> Vector3:
	var eye := p.eye()
	var best := Vector3.INF
	var score := 6.0 # no use going nowhere
	for s: Dictionary in Shots.hanging(p, tick):
		if eye.distance_to(s.at) > Reel.REACH - 0.5 or not Reel.sees(p, eye, s.at, tick):
			continue
		var value: float = from.global_position.distance_to(s.at) + 2.0 * (s.at.y - p.global_position.y)
		if value > score:
			best = s.at
			score = value
	return best


## Turns to the shot and presses the key once it is under the crosshair.
func _reel(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var d := _reel_at - p.eye()
	var yaw := atan2(-d.x, -d.z)
	var pitch := asin(clampf(d.normalized().y, -1, 1))
	var step: float = brain.turn_step()
	# from where it had turned to itself: the brain pulls back toward the enemy every tick
	_view.x = wrapf(_view.x + clampf(wrapf(yaw - _view.x, -PI, PI), -step, step), -PI, PI)
	_view.y = clampf(_view.y + clampf(pitch - _view.y, -step, step), -1.5, 1.5)
	brain._yaw = _view.x
	brain._pitch = _view.y
	c.yaw = brain._yaw
	c.pitch = brain._pitch
	c.buttons &= ~Command.FIRE
	if _pressed or c.tick > _reel_until or not p.kit.can_use(Kit.TWO):
		_reel_at = Vector3.INF
		return move
	if c.look_direction().angle_to(d) < 0.03:
		c.buttons |= Command.ABILITY_2
		_pressed = true
	return move


## Behind cover: at most one of the enemies she knows of has a line to her head, and none is close.
func _covered(p: Player, brain: RefCounted) -> bool:
	var head := p.global_position + Vector3(0, p.hero.eye, 0)
	var seeing := 0
	for e: Array in _known.values():
		if not brain.nav.blocked(e[1] + Vector3(0, 1.6, 0), head):
			seeing += 1 if e[1].distance_to(p.global_position) > NEAR else 2
	return seeing <= 1


## A place she can walk to during the wind-up from which the lines cross two enemies. INF if none.
func _call_spot(p: Player, marks: Array, brain: RefCounted) -> Vector3:
	var best := Vector3.INF
	var score := 1
	var space := p.get_world_3d().direct_space_state
	for i in 17:
		var at := p.global_position
		if i:
			var turn := TAU * (i - 1) / 8.0
			at += Vector3(cos(turn), 0, sin(turn)) * (2.5 if i <= 8 else 4.5)
			var floor_hit := Ground.ray(space, at + Vector3(0, 1.5, 0), at - Vector3(0, 1.5, 0))
			if not floor_hit or brain.nav.blocked(p.global_position + Vector3(0, 0.6, 0), floor_hit.position + Vector3(0, 0.6, 0)):
				continue
			at = floor_hit.position
		var n := _crossed(p, marks, at, 1.0)
		if n > score:
			best = at
			score = n
	return best
