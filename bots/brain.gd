extends RefCounted
## One bot. The crew says where to be; this walks there, looks around, fights and keeps itself alive.
## It sees only what a player could: enemies in front of it with nothing in the way. It hears what is near, knows
## what its crew has told it (bots/ken.gd), and presses the same buttons as anybody.

const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Nav := preload("res://bots/nav.gd")
const React := preload("res://bots/react.gd")
const Cart := preload("res://sim/cart.gd")
const Level := preload("res://bots/level.gd")
const Ken := preload("res://bots/ken.gd")
const Shape := preload("res://abilities/shape.gd")
const Kit := preload("res://abilities/kit.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const Hand := preload("res://bots/hand.gd")
const Gaze := preload("res://bots/gaze.gd")

const TICKS := 60
const LOOK_EVERY := 6 # ticks between looking for enemies
const BESIDE_CART := 0.75 # metres its middle keeps from the side of the cart when walking round it
const COVER_REACH := 6.5 # metres from the cart within which a hauler steps behind it
const CLOSE := 3.5 # metres: nearer than this, a protected bot shoots anyway
const HAULERS := ["escort", "ahead", "behind"]
const HEAR_STEPS := 13.0 # metres
const HEAR_FIGHT := 30.0
const PLACES := 14 # places looked at when choosing where to fight from
const UP := 1.12 # radians: nobody looks straight up after somebody who jumps over them, they turn round under them
const OUT_OF_SIGHT := 32 # ticks it goes on aiming where they were
const FINE := 0.026 # radians: about as near as an ability has to be lined up
const AHEAD := 0.43 # share of `judge` that goes into how far ahead of somebody it aims a slow shot
const MIDST := 0.35 # share of the way ahead of somebody at which it aims a slow shot when they keep turning: near the middle of it
const STILL_HAND := 0.3 # share of its aiming error left on something that stands still
const WELL := 0.75 # share of health with which it comes back

# Set by the crew
var goal := Vector3.ZERO
var radius := 0.8 # close enough to the goal
var via := Vector3.INF # a stop on the way there, cleared once reached
var vias: Array[Vector3] = [] # the stops after it
var order := "" # what it was last sent to do, forgotten when it dies
var holding := false # standing about on purpose once at the goal
var crew_job := "" # for tests and logs
var cart_at := Vector3.INF
var road := Vector3.INF # a spot on the way the cart is going
var leash := 3.0 # metres from the goal it may go while it fights
var roam := 0.0 # metres round the goal in which it shifts about while nothing happens
var eyes: Array[Vector3] = [] # what to keep an eye on while it holds a place
var firm := false # it must not leave its place: nobody else is there
var urgent := false # now or never: no falling back
var leaving := false # they are too many here: to the others, not into a duel
var level: RefCounted = Level.of(Level.USUAL)
var ken: RefCounted = Ken.new() # shared by its crew

var nav: Nav
var others: Callable # -> Array of players
var rng := RandomNumberGenerator.new()

const SHIMMER_SEEN := 0.6 # share of the shimmer's distance at which a bot makes out someone unseen

var _me: Player
var trigger := false # it would shoot now, with whatever it holds
var shot_speed := 0.0 # metres a second of what it shoots, 0 for at once
var shot_gravity := 0.0 # and how fast that falls: it then aims over them
var hand_aim := Vector3.INF # its hero is aiming something else at this spot: the eyes go there, the trigger rests
var hand_still := false # and that spot does not move, or is a friend it knows the ways of: the hand comes to rest on it

var post := Vector3.INF # where its hero would rather stand than at the goal, set by the hero

var _hero: RefCounted # plays the hero's abilities, null for the basic gun
var _hero_for := -1
var _melee := false
var _suits := Vector3(8, 15, 30) # metres to an enemy: at least, best, at most

# How this one is, a little different for each
var _made := false
var _beat := 32 # ticks of a sidestep
var _bold := 0.0 # -1 to 1
var _slow := 1.0 # times the reaction
var _shaky := 1.0 # times the error

var _path := PackedVector3Array()
var _path_to := Vector3.INF
var _leaps := false # it has to jump to get to the next stop
var _dest := Vector3.ZERO # where _walk is heading
var _path_at := -1000
var _life := -1
var _yaw := 0.0 # where the hand has the view: only _turn_to changes them
var _pitch := 0.0
var _hand := Hand.new()
var _eye_was := Vector3.INF
var _glances := Gaze.new()
var hurt_from := Vector3.INF # where whoever hurt it last stood

var _target: Player
var _seen_since := -1
var _last_seen := -1000
var _last_at := Vector3.ZERO
var _high := false # only their head shows
var _react := 0
var _error := Vector2.ZERO
var _error_goal := Vector2.ZERO
var _error_until := 0
var _off := 0.0 # share by which it misreads how far they will get just now: below 0 it aims behind them
var _off_goal := 0.0
var _off_until := 0
var _follows := 0.0 # 0 to 1: how well it has got used to how they move
var _dodges := 0.0 # 0 to 1: how much they turn this way and that
var _their_way := Vector3.ZERO
var _burst_until := 0
var _pause_until := 0
var _health := Tuning.HEALTH
var _hurt_at := -1000
var _lost := 0.0 # health lost of late
var _retreat_until := -1000
var _retreat_to := Vector3.ZERO
var _retreat_rest := -1000
var _duck_until := -1000 # out of sight for a moment
var _duck_at := Vector3.ZERO
var _duck_rest := -1000

var _spot := Vector3.INF # where it fights from
var _spot_until := 0
var _strafe := 1.0
var _strafe_until := 0
var _still_until := 0
var _shift := Vector3.INF # where it stands about
var _shift_until := 0
var _hunt_until := -1000
var _check_at := 0
var _check_from := Vector3.ZERO
var _wanted := 0 # ticks of the last check in which it tried to move
var _rest_at := Vector3.INF
var _rest_since := 0
var _unstick_until := 0
var _unstick_dir := Vector3.ZERO
var _stuck_count := 0
var _jump_until := 0
var _watch := Vector3.INF # somewhere worth looking at while nobody is in sight
var _watch_until := -1
var _now := 0
var _round_way := 0 # which way round the cart: 1 or -1, 0 when it is not in the way


func think(p: Player, c: Command) -> void:
	_me = p
	if not is_instance_valid(_target): # they left
		_target = null
	var now := c.tick
	_now = now
	if not _made:
		_make()
	if p.life != _life:
		_fresh(p, now)
	if _hero_for != p.hero.index:
		_take_hero(p)
	if p.health < _health:
		_hurt_at = now
		var by: Node = Session.players.get(Session.server.hurt_by(p)) if Session.server else null
		hurt_from = by.global_position if by else Vector3.INF
		_lost += _health - p.health
	_lost = maxf(0.0, _lost - p.hero.health * 0.3 / TICKS)
	_health = p.health
	trigger = false
	if not p.alive or p.kit.under > 0: # below ground there is nothing to do but wait
		_check_at = now + TICKS
		_check_from = p.global_position
		c.yaw = _yaw
		c.pitch = _pitch
		if not p.alive and _hero and _hero.has_method("down"): # one that can do something about it
			_hero.down(p, c, self)
		return
	if (now + p.slot) % LOOK_EVERY == 0:
		_look(p, now)
		_listen(p, now)
		leaving = _too_many(p, now)
		_consider_retreat(p, now)

	var move := onward(p, now)
	var way := move
	var shooting := _aim(p, now, move)
	if p.protected and _target and p.global_position.distance_to(_target.global_position) > CLOSE:
		shooting = false # shooting would end the protection: use it to get somewhere first
	if not _melee and _target and now - _last_seen < TICKS and now >= _retreat_until and now >= _duck_until and not _wants_cover(p, now) \
			and not _adrift(p.global_position):
		move = _fight_step(p, now, move)
	if now < _unstick_until:
		move = _unstick_dir
	if shooting and Session.cart.blocks(p.eye(), _target.center() + Vector3(0, 0.15, 0), now) >= 0.0 and Session.cart.blocks(p.eye(), _target.eye(), now) >= 0.0:
		shooting = false # gone behind the cart since the last look
	trigger = shooting and not React.ring_between(p, _target) and not (awake() and React.magnet_between(p, _target))

	c.yaw = _yaw
	c.pitch = _pitch
	if trigger and p.hero.gun:
		c.buttons |= Command.FIRE
	elif p.hero.gun and p.ammo < p.hero.gun.mag * 2 / 5 + 1 and p.ammo < p.hero.gun.mag and now - _last_seen > TICKS:
		c.buttons |= Command.RELOAD
	if _hero:
		move = _hero.step(p, c, self, move)
	move = React.step(p, c, self, move)
	if _hero and _hero.has_method("holds_fire") and _hero.holds_fire(p):
		c.buttons &= ~Command.FIRE
	if move == Vector3.ZERO and way != Vector3.ZERO and (_adrift(p.global_position) or MapData.terrain and _penned(p)):
		move = way
	if p.kit.rooted(): # standing on purpose
		_check_at = now + TICKS
		_check_from = p.global_position
		_wanted = 0
	if not Session.things.over(p.global_position, now):
		_check_stuck(p, now, move)
		_restless(p, now)
	if move.length_squared() > 0.01:
		var local := Basis(Vector3.UP, -_yaw) * Vector3(move.x, 0, move.z).normalized()
		c.set_direction(Vector2(local.x, local.z))
	if now < _jump_until:
		c.buttons |= Command.JUMP


func _make() -> void:
	_made = true
	_beat = rng.randi_range(26, 42)
	_bold = rng.randf_range(-1.0, 1.0)
	_slow = rng.randf_range(0.88, 1.15)
	_shaky = rng.randf_range(0.88, 1.15)
	_hand.rng = rng
	_glances.rng = rng


func _take_hero(p: Player) -> void:
	_hero_for = p.hero.index
	_hero = load(p.hero.bot).new() if p.hero.bot else null
	_melee = not p.hero.gun and p.hero.bot_reach < 6.0
	var suits: Variant = _hero.get("suits") if _hero else null
	_suits = suits if suits is Vector3 else Vector3(8, 15, 30)
	shot_speed = 0.0
	shot_gravity = 0.0
	hand_aim = Vector3.INF
	post = Vector3.INF
	_spot = Vector3.INF


func _fresh(p: Player, now: int) -> void:
	_life = p.life
	_health = p.health
	_yaw = p.yaw
	_pitch = 0.0
	_hand.reset(_yaw)
	_eye_was = Vector3.INF
	_glances.fresh()
	hurt_from = Vector3.INF
	_path = PackedVector3Array()
	_path_to = Vector3.INF
	_target = null
	_retreat_until = -1000
	_duck_until = -1000
	_hunt_until = -1000
	_hurt_at = -1000
	_lost = 0.0
	_spot = Vector3.INF
	_shift = Vector3.INF
	post = Vector3.INF
	hand_aim = Vector3.INF
	_last_seen = -1000
	order = ""
	via = Vector3.INF
	vias.clear()
	_check_from = p.global_position
	_check_at = now + TICKS
	_wanted = 0
	_stuck_count = 0


## Another map: whatever it had in mind was somewhere else.
func new_ground(to: Nav) -> void:
	nav = to
	_life = -1
	goal = Vector3.ZERO
	eyes = []
	road = Vector3.INF
	cart_at = Vector3.INF


## The crew gives it a job: by which stops to go there is said once, and again after it has died.
func send(what: String, stops: Array[Vector3] = []) -> void:
	if what == order:
		return
	order = what
	vias = stops.duplicate()
	via = vias.pop_front() if vias else Vector3.INF
	_shift = Vector3.INF
	_spot = Vector3.INF


# ---- asked by the heroes

## Whether it is paying attention to what its abilities could do right now. Comes and goes, by level.
func awake() -> bool:
	if crew_job == "": # one without a crew, as in tests, misses nothing
		return true
	return hash(Vector2i(_now / 150, _hero_for * 97 + int(rng.seed & 0xFFFF))) % 100 < int(level.wits * 100.0)


## Below ground, or unseen: nothing about them can be known now.
func lost(q: Player) -> bool:
	return q.kit.under > 0 or _me != null and Session.server != null and Session.server.hidden(_me, q, SHIMMER_SEEN)


## Seen by somebody of its crew or heard, not long ago.
func knows(q: Player, ticks := 60) -> bool:
	return ken.age(q, _now) <= ticks and not (_me != null and Session.server != null and Session.server.hidden(_me, q, SHIMMER_SEEN))


## An ultimate of this crew has just been called near here.
func big(at: Vector3) -> bool:
	return _now < ken.big_until and ken.big_at.distance_to(at) < 26.0


func call_big(at: Vector3) -> void:
	ken.big_until = _now + 270
	ken.big_at = at


## One tick of the hand toward that yaw and pitch. Whoever asks last in a tick is the one it goes by.
## `width`: how big what it is after looks, radians.
func _turn_to(now: int, yaw: float, pitch: float, width: float, how := Hand.AIM) -> void:
	_hand.pace = level.pace * _slow
	_hand.care = level.care * _shaky
	if pitch > UP + 0.15: # nearly over its head: where to turn is anybody's guess yet
		yaw = _yaw
	_hand.move(now, Vector2(yaw, clampf(pitch, -1.5, UP)), width, how)
	_yaw = _hand.at.x
	_pitch = _hand.at.y


## Whether there is room and floor for a step that way.
func room_for(p: Player, way: Vector3, far := 1.0) -> bool:
	var at := p.global_position
	var next := at + way.normalized() * far
	if MapData.terrain: # floor that slopes
		return MapData.terrain.straight(at, next) and not Session.cart.covers(next, 0.45, 1.6, _now)
	return not nav.blocked(at + Nav.KNEE, next + Nav.KNEE) and nav.blocked(next + Nav.KNEE, next + Vector3(0, -1.0, 0), Nav.WORLD) \
			and not Session.cart.covers(next, 0.45, 1.6, _now)


## A step back from somebody too close, to one side of straight back if there is no room. Zero if there is none.
func back_off(p: Player, from: Vector3) -> Vector3:
	var away := p.global_position - from
	away.y = 0
	away = away.normalized()
	for turn: float in [0.5 * _strafe, -0.5 * _strafe, 1.2 * _strafe, -1.2 * _strafe]:
		var way := away.rotated(Vector3.UP, turn)
		if room_for(p, way, 1.4):
			return way
	return Vector3.ZERO


## Where it stands when nothing happens: its hero's choice, else the crew's.
func _base() -> Vector3:
	return post if post != Vector3.INF and not firm else goal


## Off balance for a while, or in something that holds: good to hit.
static func stuck_now(q: Player) -> bool:
	return q.kit.status[Kit.HELD] > 0 or q.kit.status[Kit.SLOW] > 0 or q.kit.rooted()


# ---- seeing and hearing

func _sees(p: Player, q: Player) -> bool:
	if Session.server and Session.server.hidden(p, q, SHIMMER_SEEN):
		return false
	var eye := p.eye()
	return clear(eye, q.center()) or clear(eye, q.eye())


## Neither the map nor the cart nor a bell in between.
func clear(from: Vector3, to: Vector3) -> bool:
	if Session.cart.blocks(from, to, _now) >= 0.0 or nav.blocked(from, to):
		return false
	for t in walls(_now):
		if Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
			return false
	return true


static var _walls: Array = []
static var _walls_at := -1


## The bells that stand, looked up once a tick for everybody.
static func walls(now: int) -> Array:
	if _walls_at != now:
		_walls_at = now
		_walls = Session.things.walls(now) if Session.things.all else []
	return _walls


func _look(p: Player, now: int) -> void:
	var forward := Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var alert := now - _hurt_at < TICKS * 3 / 2
	var best: Player = null
	var score := INF
	var best_high := false
	for q: Player in others.call():
		if q.crew == p.crew or not q.alive or lost(q):
			continue
		var to := q.global_position - p.global_position
		var d := to.length()
		if d > Tuning.BOT_SIGHT_RANGE:
			continue
		var flat := Vector3(to.x, 0, to.z).normalized()
		if q != _target and not alert and d > 5.0 and rad_to_deg(forward.angle_to(flat)) > level.sight:
			continue
		var eye := p.eye()
		var high := false
		if not clear(eye, q.center()):
			if not clear(eye, q.eye()):
				continue
			high = true
		ken.see(q, now)
		var s := _wish(p, q, d, now)
		if s < score:
			best = q
			score = s
			best_high = high
	if not best:
		if now - _last_seen > TICKS:
			ken.aims.erase(p.slot)
		return
	if best != _target or now - _last_seen > TICKS:
		_seen_since = now
		_react = int(level.reaction * _slow * rng.randf_range(0.85, 1.25) * TICKS)
		if ken.age(best, now - 30) < 60: # expected
			_react = _react * 3 / 4
		_error = Vector2.RIGHT.rotated(rng.randf() * TAU) * level.wander * _shaky * rng.randf_range(0.8, 1.5)
		_follows = 0.0
		_dodges = 0.0
		_their_way = best.velocity
		if best != _target:
			_spot = Vector3.INF
	_target = best
	_high = best_high
	_last_seen = now
	_last_at = best.global_position
	ken.aims[p.slot] = best.slot


## How much it would rather shoot at that one, less is more: in metres.
func _wish(p: Player, q: Player, d: float, now: int) -> float:
	var s := d * (1.8 if _melee else 1.0)
	if q == _target:
		s -= 7.0
	if q.protected:
		s += 25.0
	if _melee:
		if q.hero.health < 300: # not into the other front line if there is somebody softer
			s -= 3.0
	if now - ken.hurt.get(q.slot, -9999) < 240:
		s -= 14.0 * level.team * (1.0 - float(q.health) / q.hero.health)
	match ken.on(q.slot, p.slot):
		0: pass
		1: s -= 6.0 * level.team
		2: s -= 2.0 * level.team
		_: s += 9.0 * level.team
	if firm and _flat(q.global_position, goal) < 6.0: # here for the same thing
		s -= 6.0
	if stuck_now(q):
		s -= 5.0
	if q.kit.phase[Kit.ULTIMATE] == Phase.WINDUP and d < 32.0: # it can still be stopped
		s -= 15.0 * level.wits
	if not _melee and React.ring_between(p, q):
		s += 14.0
	elif not _melee and (React.screen_between(p, q) or React.magnet_between(p, q)):
		s += 10.0
	return s


## Steps near by and fighting further off tell roughly where somebody is.
func _listen(p: Player, now: int) -> void:
	for q: Player in others.call():
		if q.crew == p.crew or not q.alive or lost(q) or ken.age(q, now) < 45:
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d > HEAR_FIGHT * level.hearing:
			continue
		var loud: bool = q.next_fire > now or q.kit.act() & 7 != 0
		var steps: bool = d < HEAR_STEPS * level.hearing and q.grounded and Vector2(q.velocity.x, q.velocity.z).length() > 2.0 \
				and not q.kit.quiet(q.kit.shown())
		if loud or steps:
			var off := d * 0.13
			ken.hear(q, Vector3(rng.randf_range(-off, off), 0, rng.randf_range(-off, off)), now)


# ---- aiming

## Turns the view and says whether to hold the trigger. It aims at where they were a moment ago, carried on the way
## they went then: whoever changes direction is missed until it has caught up.
func _aim(p: Player, now: int, move: Vector3) -> bool:
	if _target and (not is_instance_valid(_target) or not _target.alive or lost(_target) or now - _last_seen > TICKS * 3 / 2):
		if is_instance_valid(_target) and _target.alive and now - _last_seen < TICKS * 2:
			_consider_hunt(p, now)
		_target = null
		ken.aims.erase(p.slot)
	if now >= _error_until:
		_error_until = now + rng.randi_range(12, 30)
		var angle := rng.randf() * TAU
		_error_goal = Vector2(cos(angle), sin(angle) * 0.6) * rng.randf_range(0.2, 1.0)
	var off_now: float = level.wander * _shaky * lerpf(1.0, level.steady, _follows)
	if hand_aim != Vector3.INF and hand_still:
		off_now *= STILL_HAND
	_error = _error_goal * off_now

	var want_yaw := _yaw
	var want_pitch := 0.0
	var fresh := _target != null and now - _last_seen <= LOOK_EVERY
	var width := 0.0
	var how := Hand.LOOK
	if _target and now - _last_seen > OUT_OF_SIGHT and hand_aim == Vector3.INF: # gone behind something: eyes, not aim, on where they may show
		var look := _glances.want(self, p, now, move)
		want_yaw = look.x
		want_pitch = look.y
	elif _target:
		var at := _last_at + Vector3(0, 1.1, 0)
		if fresh:
			at = _guess(p, now)
		var d := at - p.eye()
		want_yaw = atan2(-d.x, -d.z) + deg_to_rad(_error.x)
		want_pitch = asin(clampf(d.normalized().y, -1, 1)) + deg_to_rad(_error.y)
		width = rad_to_deg(atan2(0.6, d.length()))
		how = Hand.AIM
		if p.is_reloading(): # nothing to hit with: near them is good enough
			want_yaw += deg_to_rad(_error_goal.x * 3.5)
			want_pitch += deg_to_rad(_error_goal.y * 2.5)
			width *= 2.2
	elif now <= _watch_until:
		var w := _watch - p.eye()
		want_yaw = atan2(-w.x, -w.z)
		want_pitch = asin(clampf(w.normalized().y, -1, 1))
	else:
		var look := _glances.want(self, p, now, move)
		want_yaw = look.x
		want_pitch = look.y
	if hand_aim != Vector3.INF:
		var h := hand_aim - p.eye()
		want_yaw = atan2(-h.x, -h.z) + deg_to_rad(_error.x)
		want_pitch = asin(clampf(h.normalized().y, -1, 1)) + deg_to_rad(_error.y)
		how = Hand.AIM
	if how == Hand.AIM:
		_hand.along(now, _by_own_steps(p, hand_aim if hand_aim != Vector3.INF else _last_at + Vector3(0, 1.1, 0)))
	_eye_was = p.eye()
	_turn_to(now, want_yaw, want_pitch, deg_to_rad(4.0) if how == Hand.LOOK else deg_to_rad(width) if hand_aim == Vector3.INF else FINE, how)

	if not fresh or now - _seen_since < _react or hand_aim != Vector3.INF:
		return false
	var off := rad_to_deg(Vector2(wrapf(want_yaw - _yaw, -PI, PI), want_pitch - _pitch).length())
	if off > maxf(3.0, width * 1.5):
		return false
	if not p.hero.gun or p.hero.gun.fire_ticks >= 30: # one shot at a time, or a beam: no bursts
		return true
	if now < _pause_until:
		return false
	if now >= _burst_until:
		if _burst_until > 0 and now - _burst_until < 2:
			_pause_until = now + int(rng.randf_range(Tuning.BOT_BURST_PAUSE.x, Tuning.BOT_BURST_PAUSE.y) * TICKS)
			return false
		_burst_until = now + int(rng.randf_range(Tuning.BOT_BURST.x, Tuning.BOT_BURST.y) * TICKS)
	return true


## Where it believes the middle of its target to be, and where its shot has to go for that. It misjudges how far
## they get in that time, so the slower the shot and the further off they are, the more it misses.
func _guess(p: Player, now: int) -> Vector3:
	if now >= _off_until: # nobody reads a runner twice the same
		_off_until = now + rng.randi_range(25, 60)
		_off_goal = clampf(rng.randfn(0.0, level.judge * _shaky), -0.9, 0.9)
	_off = lerpf(_off, _off_goal, 0.12)
	var behind: float = level.lag * _slow * TICKS
	var was := _target.global_position
	var way := _target.velocity
	if _target.track.sample(now - 1.0 - behind) and _target.track.alive and _target.track.life == _target.life:
		var then: Vector3 = _target.track.pos
		if _target.track.sample(now - 5.0 - behind):
			way = (then - _target.track.pos) * TICKS / 4.0
			if way.length() > 25.0:
				way = Vector3.ZERO
			was = then + way * behind / TICKS * (1.0 + _off)
	var turned := Vector2(way.x - _their_way.x, way.z - _their_way.z).length()
	if turned > 3.0: # they do something else now
		_follows = maxf(0.0, _follows - turned * 0.045)
		_dodges = minf(1.0, _dodges + turned * 0.035)
		_their_way = way
	_follows = minf(1.0, _follows + 1.0 / (level.settle * TICKS))
	_dodges = maxf(0.0, _dodges - 0.4 / TICKS)
	var at := was + Vector3(0, 1.45 if _high else 1.05, 0)
	if shot_speed > 0.0:
		at += Vector3(way.x, 0, way.z) * (p.eye().distance_to(at) / shot_speed) * (1.0 + _off * AHEAD) * lerpf(1.0, MIDST, _dodges)
		var flight := Vector2(at.x - p.eye().x, at.z - p.eye().z).length() / shot_speed
		at.y += 0.5 * shot_gravity * flight * flight
	return at


## How far `at` went across its view since the last tick because it moved itself: yaw and pitch.
func _by_own_steps(p: Player, at: Vector3) -> Vector2:
	var was := at - _eye_was
	var is_ := at - p.eye()
	if _eye_was == Vector3.INF or was.length() < 1.5 or is_.length() < 1.5:
		return Vector2.ZERO
	return Vector2(wrapf(atan2(-is_.x, -is_.z) - atan2(-was.x, -was.z), -PI, PI), asin(clampf(is_.normalized().y, -1, 1)) - asin(clampf(was.normalized().y, -1, 1)))


## Whether the view has come to `hand_aim`, errors and all, within `within` radians.
func hand_on(within: float) -> bool:
	if hand_aim == Vector3.INF or _me == null:
		return false
	var h := hand_aim - _me.eye()
	var dy := wrapf(atan2(-h.x, -h.z) + deg_to_rad(_error.x) - _yaw, -PI, PI)
	var dp := asin(clampf(h.normalized().y, -1, 1)) + deg_to_rad(_error.y) - _pitch
	return Vector2(dy, dp).length() <= within


## Keeps the view on `at` while there is nobody to aim at.
func face(p: Player, c: Command, at: Vector3) -> void:
	_watch = at
	_watch_until = c.tick + 2
	if _target:
		return
	turn(p, c, at - p.eye(), deg_to_rad(4.0), Hand.LOOK)


## Turns toward a direction, whatever else it has its eye on; returns how far off it still is, radians.
func turn(_p: Player, c: Command, way: Vector3, width := FINE, how := Hand.AIM) -> float:
	var want_yaw := atan2(-way.x, -way.z)
	var want_pitch := minf(asin(clampf(way.normalized().y, -1, 1)), UP)
	_turn_to(c.tick, want_yaw, want_pitch, width, how)
	c.yaw = _yaw
	c.pitch = _pitch
	return absf(wrapf(want_yaw - _yaw, -PI, PI)) + absf(want_pitch - _pitch)


# ---- staying alive

## The crew is gathering elsewhere and those round here are two more than us: no place to stay.
func _too_many(p: Player, now: int) -> bool:
	if crew_job != "gather" or urgent or level.team <= 0.5 or _flat(p.global_position, goal) < 7.0:
		return false
	var foes: int = ken.near(p.global_position, 20.0, now, 180)
	if foes < 2:
		return false
	var us := 0
	for q: Player in others.call():
		us += int(q.crew == p.crew and q.alive and q.global_position.distance_to(p.global_position) < 12.0)
	return foes >= us + (1 if leaving else 2)


## Out of the fight when nearly down, to where it heals; out of sight for a moment after a beating or to reload.
func _consider_retreat(p: Player, now: int) -> void:
	var share := float(p.health) / p.hero.health
	if now < _retreat_until:
		if share > WELL or urgent:
			_retreat_until = -1000
		elif _target and now - _last_seen < 12 and _flat(p.global_position, _retreat_to) < 1.5 and _flat(_last_at, p.global_position) < 9.0:
			_retreat_until = -1000 # found: fight
			_retreat_rest = now + TICKS * 3
		return
	if now - _hurt_at > TICKS or ken.foes(now, 90).is_empty():
		return
	var nerve: float = level.nerve - _bold * 0.08
	if share < nerve and now >= _retreat_rest and not urgent:
		# not if one more hit does it
		if _target and _target.health < p.health / 2 and _flat(_last_at, p.global_position) < _suits.y:
			return
		_retreat_to = nav.sound(_haven(p, now))
		_retreat_until = now + TICKS * 10
		_retreat_rest = now + TICKS * 14
		_path_to = Vector3.INF
		return
	if now < _duck_rest or not _target or _melee and (urgent or _flat(_last_at, p.global_position) < 13.0 or p.kit.shield() > 0.0):
		return
	if p.is_reloading() or _lost > p.hero.health * 0.3:
		var at := _hide(p, now, 4.0 if firm else 6.5)
		_duck_rest = now + TICKS * 2
		if at != Vector3.INF:
			_duck_at = at
			_duck_until = now + rng.randi_range(55, 95)
			_duck_rest = _duck_until + TICKS * 3
			_lost = 0.0
			_spot = Vector3.INF
			_path_to = Vector3.INF


## Where to get well: in the light of a lamp or under the kite if that is near and not among them, else out of
## sight, else away.
func _haven(p: Player, now: int) -> Vector3:
	var best := Vector3.INF
	var far := 20.0
	var foes: Array = ken.foes(now, 150)
	for t in Session.things.all:
		if t.crew != p.crew or not t.ability.thing_target or t.health <= 0 or not t.stands(now):
			continue
		var at: Vector3 = t.pos
		if t.ability is Kite:
			if Kite.circle(t) <= 0.0:
				continue
			at.y = p.global_position.y
		elif not t.ability is Lamp:
			continue
		var d := _flat(at, p.global_position)
		if d > far or absf(at.y - p.global_position.y) > 3.5 or foes.any(func(s: Ken.Sight) -> bool: return _flat(s.at, at) < 7.0):
			continue
		far = d
		best = at
	if best != Vector3.INF:
		return Session.cart.outside(best, 0.6, now)
	best = _hide(p, now, 11.0)
	if best != Vector3.INF:
		return best
	return nav.away(p.global_position, _last_at, -72.0 if p.crew == 0 else 72.0)


## The nearest place none of those it knows of can see, or INF.
func _hide(p: Player, now: int, reach: float) -> Vector3:
	var at := p.global_position
	var foes: Array = ken.foes(now, 120)
	foes.sort_custom(func(a: Ken.Sight, b: Ken.Sight) -> bool: return a.at.distance_squared_to(at) < b.at.distance_squared_to(at))
	foes = foes.slice(0, 3)
	var near := []
	for i in nav.around(at, reach):
		var s := nav.stands[i]
		if absf(s.y - at.y) < 1.6:
			near.append([s.distance_to(at) + (0.0 if foes.is_empty() else maxf(0.0, 6.0 - s.distance_to(foes[0].at))), s])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var tries := 0
	for n: Array in near:
		var s: Vector3 = n[1]
		if s.distance_to(at) < 1.0:
			continue
		tries += 1
		if tries > 26:
			break
		if foes.any(func(f: Ken.Sight) -> bool: return _open(f.at + Vector3(0, 1.6, 0), s + Vector3(0, 1.1, 0))):
			continue
		if Session.cart.covers(s, 0.5, 1.6, now) or not nav.walkable(at, s):
			continue
		return s
	return Vector3.INF


## As clear(), without the bells: they come and go.
func _open(from: Vector3, to: Vector3) -> bool:
	return Session.cart.blocks(from, to, _now) < 0.0 and not nav.blocked(from, to)


## They are gone round a corner: after them, if that is not far from its place and it is well enough.
func _consider_hunt(p: Player, now: int) -> void:
	if firm or p.health < p.hero.health / 2 or now < _retreat_until or _flat(_last_at, goal) > leash + 5.0 or nav.stands.is_empty():
		return
	if ken.near(_last_at, 12.0, now) > 1 or rng.randf() > 0.55 + _bold * 0.3:
		return
	_hunt_until = now + TICKS * 3


# ---- moving

## The direction to walk this tick, zero when there.
func _walk(p: Player, now: int) -> Vector3:
	var at := p.global_position
	if via != Vector3.INF and _flat(at, via) < 3.0:
		via = vias.pop_front() if vias else Vector3.INF
	var to := _base()
	var close := radius
	if _wants_cover(p, now):
		to = _behind_cart(at, _last_at, now)
		close = 0.4
	elif now < _retreat_until:
		to = _retreat_to
		close = 1.0
		if _flat(at, to) < 2.6 and absf(at.y - to.y) < 1.5: # getting well, but on its feet
			to = _hidden_step(p, now)
			close = 0.4
	elif now < _duck_until:
		to = _duck_at
		close = 0.5
	elif now < _hunt_until and not _target:
		to = _last_at
		close = 1.5
		if _flat(at, to) < 2.0:
			_hunt_until = -1000
	elif via != Vector3.INF:
		to = via
	elif roam > 0.0 and holding and _flat(at, to) < maxf(radius, roam) + 1.5 and absf(at.y - to.y) < 1.5:
		to = _shifting(p, now)
		close = 0.4
	return _go(p, now, to, close)


## Toward `to`, by the way there.
func _go(p: Player, now: int, to: Vector3, close: float) -> Vector3:
	var at := p.global_position
	to = nav.sound(to)
	_dest = to
	if _flat(at, to) <= close and absf(at.y - to.y) < 1.5:
		_path = PackedVector3Array()
		_path_to = Vector3.INF
		return Vector3.ZERO
	var age := now - _path_at
	if MapData.terrain and not p.grounded and _path:
		pass # over an edge: where it will land it does not know yet
	elif (_path.is_empty() or _path_to.distance_to(to) > 2.0 and age > 10 or age > TICKS * 3 / 2) and nav.may_think(now):
		var from := at
		if _aboard(at, now):
			from = Session.cart.outside(at, BESIDE_CART, now) # aboard: from the ground beside it
		_path = nav.path(from, to, p.crew)
		_path_to = to
		_path_at = now
		_leaps = false
	while _path.size() > 1 and _flat(at, _path[0]) < 0.7 and absf(at.y - _path[0].y) < 1.6 \
			and (not MapData.terrain or p.grounded and _path[0].y < at.y + 0.5): # not from under a ledge
		_leaps = nav.jumps(_path[0], _path[1])
		_path.remove_at(0)
	while MapData.terrain and _path.size() > 1 and Session.cart.is_here() and Session.cart.covers(_path[0], 0.5, 1.6, now):
		_path.remove_at(0) # the cart stands on it: on to the one behind
	if _leaps and _path and p.grounded and at.y < _path[0].y - 0.3: # again, if it did not get up there
		_jump_until = now + 2
	if _path.is_empty():
		return Vector3.ZERO
	var next := _path[0]
	if _path.size() == 1 and _path_to.distance_to(to) <= 2.0:
		next = to # follow a goal that drifts, like the side of a moving cart
	var d := next - at
	d.y = 0
	if _path.size() == 1 and d.length() < 0.25:
		return Vector3.ZERO
	return d.normalized()


## Nowhere to step to: there only its way leads out.
func _penned(p: Player) -> bool:
	return not [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT].any(func(d: Vector3) -> bool: return room_for(p, d, 0.8))


## On top of the cart, on the hill: ways start from the ground beside it.
func _aboard(at: Vector3, now: int) -> bool:
	return MapData.terrain != null and Session.cart.is_here() and Session.cart.covers(at + Vector3(0, -0.2, 0), 0.3, 1.0, now)


## On the cart, a rock or a steep bank, on the hill: it knows no floor there to step about on, so first get off.
func _adrift(at: Vector3) -> bool:
	return MapData.terrain != null and MapData.terrain.cell_near(at) < 0


## A step to another place near where it gets well that they cannot see into either.
func _hidden_step(p: Player, now: int) -> Vector3:
	if _shift == Vector3.INF or _flat(_shift, _retreat_to) > 2.6:
		_shift_until = 0
	if now >= _shift_until:
		_shift_until = now + rng.randi_range(55, 100)
		_shift = _retreat_to
		var foes: Array = ken.foes(now, 150).slice(0, 3)
		for i in 6:
			var s: Vector3 = Session.cart.outside(_retreat_to + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(0.9, 2.2), 0.55, now)
			if _flat(s, p.global_position) < 1.0 or not nav.walkable(p.global_position, s):
				continue
			if foes.any(func(f: Ken.Sight) -> bool: return _open(f.at + Vector3(0, 1.6, 0), s + Vector3(0, 1.1, 0))):
				continue
			_shift = s
			break
	return _shift


## Hand to hand: round them, one way and then the other, never planted.
func circle(p: Player, now: int, foe: Vector3) -> Vector3:
	_beat_step(p, now, foe)
	var to := foe - p.global_position
	var side := Vector3(-to.z, 0, to.x).normalized() * _strafe
	if not room_for(p, side, 0.9):
		_strafe = -_strafe
		side = -side
	return side if room_for(p, side, 0.9) else Vector3.ZERO


## While it holds a place and nothing happens: a step this way or that, as people do.
func _shifting(p: Player, now: int) -> Vector3:
	var base := _base()
	if _shift == Vector3.INF or _flat(_shift, base) > roam + 0.8:
		_shift_until = 0
	if now >= _shift_until:
		_shift_until = now + rng.randi_range(60, 125)
		_shift = base
		for i in 5:
			var off := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * roam * rng.randf_range(0.4, 1.0)
			var to: Vector3 = Session.cart.outside(base + off, 0.55, now)
			if _flat(to, p.global_position) > 0.9 and nav.walkable(p.global_position, to):
				_shift = to
				break
	return _shift


## A hauler who is hurt or has to reload keeps the cart between itself and whoever it is fighting. It stays near
## enough to keep it rolling.
func _wants_cover(p: Player, now: int) -> bool:
	return Session.cart.is_here() and crew_job in HAULERS and not _melee and now - _last_seen < TICKS * 3 \
			and (now < _retreat_until or now < _duck_until or p.is_reloading()) and _flat(p.global_position, Session.cart.at(now).origin) < COVER_REACH \
			and _flat(_last_at, Session.cart.at(now).origin) > 4.0


## The floor beside the cart on the side away from `danger`, or where it stands if there is no room.
func _behind_cart(at: Vector3, danger: Vector3, now: int) -> Vector3:
	var middle: Vector3 = Session.cart.at(now).origin
	var away := middle - danger
	away.y = 0
	var spot: Vector3 = Session.cart.outside(middle + away.normalized() * 1.0, BESIDE_CART, now)
	return at if nav.blocked(middle + Vector3(0, 0.9, 0), spot + Vector3(0, 0.9, 0)) else spot


## To a place of its hero's own choosing, by the way there.
func onto(p: Player, now: int, to: Vector3) -> Vector3:
	return _round_cart(p, now, _go(p, now, to, 0.6))


## Straight at somebody, round the cart if need be.
func toward(p: Player, now: int, to: Vector3) -> Vector3:
	var d := to - p.global_position
	return _round_cart(p, now, Vector3(d.x, 0, d.z).normalized(), to)


## The way to its goal, round the cart if need be.
func onward(p: Player, now: int) -> Vector3:
	return _round_cart(p, now, _walk(p, now))


## Turns the way to go so that it leads round the cart, if that is in between, and off it, if on top of it.
func _round_cart(p: Player, now: int, move: Vector3, to := Vector3.INF) -> Vector3:
	var at := p.global_position
	if move == Vector3.ZERO and not Session.cart.covers(at + Vector3(0, -0.2, 0), 0.1, 1.0, now) and not _aboard(at, now) or not Session.cart.is_here():
		return move
	var pose := Session.cart.at(now)
	if absf(at.y - pose.origin.y) > 3.0 or _flat(at, pose.origin) > 9.0:
		_round_way = 0
		return move
	var back := pose.affine_inverse()
	var here := back * at
	var half := Vector2(Tuning.CART_BED.x, Tuning.CART_BED.z) / 2
	var me := Vector2(here.x, here.z)
	if absf(me.x) < half.x + 0.3 and absf(me.y) < half.y + 0.3: # on it, or let through
		if move != Vector3.ZERO and here.y < 0.6: # on top the load may stand in the way: down by the nearest side, whatever the way
			return move
		var out: Vector3 = Session.cart.outside(at, BESIDE_CART, now) - at
		return Vector3(out.x, 0, out.z).normalized()
	var next: Vector3 = to if to != Vector3.INF else _path[0] if _path else at + move * 3.0
	if to == Vector3.INF and _path.size() <= 1 and _path_to != Vector3.INF: # the goal itself: straight to it, but never into the cart
		next = Session.cart.outside(_dest, 0.55, now)
	var there3 := back * next
	var there := Vector2(there3.x, there3.z)
	if (there - me).length() > 12.0:
		there = me + (there - me).normalized() * 12.0
	var tight := half + Vector2.ONE * 0.42
	if MapData.terrain and absf(me.x) < tight.x and absf(me.y) < tight.y: # up against it: as from a hand's breadth away
		if tight.x - absf(me.x) < tight.y - absf(me.y):
			me.x = signf(me.x) * (tight.x + 0.01)
		else:
			me.y = signf(me.y) * (tight.y + 0.01)
	if not _crosses(me, there, tight):
		_round_way = 0
		return move
	var best := []
	for way: int in [1, -1]:
		var found := _way_round(me, there, half, way, pose)
		found[0] -= 0.7 if way == _round_way else 0.0 # do not turn back without a reason
		if not best or found[0] < best[0]:
			best = found
			best.append(way)
	_round_way = best[2]
	var d := pose * Vector3(best[1].x, 0, best[1].y) - at
	d.y = 0
	return d.normalized()


## The shortest way round it by its corners, going one way: [metres, the first corner to walk to].
func _way_round(me: Vector2, there: Vector2, half: Vector2, way: int, pose: Transform3D) -> Array:
	var out := half + Vector2.ONE * BESIDE_CART
	var corners := [Vector2(out.x, out.y), Vector2(out.x, -out.y), Vector2(-out.x, -out.y), Vector2(-out.x, out.y)]
	var tight := half + Vector2.ONE * 0.42
	var best := [INF, there]
	for first in 4:
		if _crosses(me, corners[first], tight) or me.distance_to(corners[first]) < 0.3:
			continue
		var length := me.distance_to(corners[first]) + _no_room(corners[first], pose)
		if nav.blocked(pose * Vector3(me.x, 0.6, me.y), pose * Vector3(corners[first].x, 0.6, corners[first].y)): # low cover, say
			length += 50.0
		var at := first
		for i in 3:
			if not _crosses(corners[at], there, tight):
				break
			var next := posmod(at + way, 4)
			length += (corners[at] as Vector2).distance_to(corners[next]) + _no_room(corners[next], pose)
			at = next
		length += (corners[at] as Vector2).distance_to(there)
		if length < best[0]:
			best = [length, corners[first]]
	return best


## 100 if there is a wall where they would walk round that corner.
func _no_room(corner: Vector2, pose: Transform3D) -> float:
	var from := pose * Vector3(corner.x * 0.5, 0.6, corner.y * 0.5)
	return 100.0 if nav.blocked(from, pose * Vector3(corner.x * 1.12, 0.6, corner.y * 1.12)) else 0.0


## True if the straight line from a to b passes through the rectangle round the middle.
static func _crosses(a: Vector2, b: Vector2, half: Vector2) -> bool:
	var enter := 0.0
	var leave := 1.0
	var d := b - a
	for i in 2:
		if absf(d[i]) < 0.0001:
			if absf(a[i]) > half[i]:
				return false
			continue
		var t0 := (-half[i] - a[i]) / d[i]
		var t1 := (half[i] - a[i]) / d[i]
		enter = maxf(enter, minf(t0, t1))
		leave = minf(leave, maxf(t0, t1))
	return enter < leave


## From where to fight, and how to move there: out of the sight of the rest of them, near something to step behind,
## at the distance that suits the hero, not on top of a friend.
func _fight_step(p: Player, now: int, move: Vector3) -> Vector3:
	var at := p.global_position
	var base := _base()
	var far := _flat(at, base)
	if leaving and move != Vector3.ZERO: # shoots back, but walks
		_beat_step(p, now, at + move)
		return (move + Vector3(-move.z, 0, move.x) * _strafe * 0.3).normalized()
	if not firm and now - _last_seen < 20 and _flat(_last_at, at) < _suits.x * 0.7:
		_beat_step(p, now, at)
		var back := back_off(p, _last_at)
		if back != Vector3.ZERO:
			return back
	if nav.stands.is_empty() or via != Vector3.INF or far > leash + 4.0: # on its way: shoot while walking
		_beat_step(p, now, at + move)
		if move == Vector3.ZERO:
			return _sway(p, now, base, radius + 1.8)
		var to := _target.global_position - at
		var side := Vector3(-to.z, 0, to.x).normalized() * _strafe
		return (move + side * 0.55).normalized() if far > 4.0 else (move * 0.6 + side).normalized()
	if now >= _spot_until or _spot == Vector3.INF:
		_spot_until = now + rng.randi_range(65, 110)
		_spot = _choose_spot(p, now)
	if _flat(at, _spot) > 1.3:
		var there := toward(p, now, _spot)
		if there != Vector3.ZERO:
			return there
	_beat_step(p, now, _spot)
	return _sway(p, now, _spot, 1.9)


## A step to one side and then to the other, always about as long: somebody who watches can tell when it turns.
func _beat_step(p: Player, now: int, _around: Vector3) -> void:
	if now < _strafe_until:
		return
	_strafe = -_strafe
	_strafe_until = now + _beat + rng.randi_range(-3, 4)
	_still_until = now + 6
	if rng.randf() < 0.06 and p.grounded:
		_jump_until = now + 2


func _sway(p: Player, now: int, around: Vector3, wide: float) -> Vector3:
	if now < _still_until or not _target:
		return Vector3.ZERO
	var at := p.global_position
	var to := _target.global_position - at
	var side := Vector3(-to.z, 0, to.x).normalized() * _strafe
	var next := at + side * 0.7
	var shut := not MapData.terrain.straight(at, next) if MapData.terrain else nav.blocked(at + Nav.KNEE, next + Nav.KNEE) \
			or not nav.blocked(next + Nav.KNEE, next + Vector3(0, -1.0, 0), Nav.WORLD)
	if _flat(next, around) > wide and _flat(next, around) > _flat(at, around) or shut: # a wall, or an edge
		if now < _strafe_until - 8:
			_strafe_until = now + 8
		return Vector3.ZERO
	return side


func _choose_spot(p: Player, now: int) -> Vector3:
	var at := p.global_position
	var foe := _target.global_position
	var rest := []
	for s in ken.foes(now, 120):
		if s.p != _target and s.at.distance_to(at) < 34.0 and rest.size() < 2:
			rest.append(s.at + Vector3(0, 1.5, 0))
	var mates: Array[Vector3] = []
	for q: Player in others.call():
		if q.crew == p.crew and q != p and q.alive and q.global_position.distance_squared_to(at) < 100.0:
			mates.append(q.global_position)
	var ids := nav.around(at, 7.0)
	var found := []
	for k in mini(PLACES, ids.size()):
		var i := ids[k] if ids.size() <= PLACES else ids[rng.randi_range(0, ids.size() - 1)]
		var s := nav.stands[i]
		if absf(s.y - at.y) > 1.2 or Session.cart.covers(s, 0.5, 1.7, now):
			continue
		found.append([_worth(p, s, foe, rest, mates) + nav.cover(i) * 1.8, s])
	found.append([_worth(p, at, foe, rest, mates) + 0.8, at])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in found.slice(0, 4):
		if f[1] == at or nav.walkable(at, f[1]):
			return f[1]
	return at


func _worth(p: Player, s: Vector3, foe: Vector3, rest: Array, mates: Array[Vector3]) -> float:
	var d := _flat(s, foe)
	var out := -absf(d - _suits.y) * 0.13 - maxf(0.0, _suits.x - d) * 0.8 - maxf(0.0, d - _suits.z)
	out -= _flat(s, p.global_position) * 0.12
	out -= maxf(0.0, _flat(s, _base()) - (leash if post == Vector3.INF or firm else 3.0)) * 0.9
	out += clampf(s.y - foe.y, -3.0, 3.0) * 0.5
	if not _open(s + Vector3(0, p.hero.eye, 0), foe + Vector3(0, 1.4, 0)):
		out -= 6.0
	elif not _open(foe + Vector3(0, 1.6, 0), s + Vector3(0, 0.75, 0)):
		out += 2.4 # only its head shows
	for q: Vector3 in rest:
		if _open(s + Vector3(0, 1.2, 0), q):
			out -= 1.5
	for m in mates:
		if m.distance_to(s) < 2.4:
			out -= 1.6
	return out


## Nobody stands like a post: after a good second in one place with nobody in sight, a few steps to somewhere near.
func _restless(p: Player, now: int) -> void:
	var fights := now - _last_seen < 30
	if p.global_position.distance_to(_rest_at) > 0.6 or crew_job in ["vote", "over"] or fights and _melee and _flat(_last_at, p.global_position) < 5.0:
		_rest_at = p.global_position
		_rest_since = now
	elif now - _rest_since > (95 if fights else 70) + p.slot % 4 * 8 and now >= _unstick_until:
		_rest_since = now
		for i in 12:
			var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			var small := i >= 6 # on a narrow place half a step will do
			if room_for(p, way, 0.8 if small else 1.7):
				_unstick_dir = way
				_unstick_until = now + (6 if small else rng.randi_range(12, 20))
				_path = PackedVector3Array()
				break


func _check_stuck(p: Player, now: int, move: Vector3) -> void:
	if move.length_squared() > 0.01:
		_wanted += 1
	if now < _check_at:
		return
	var gone := p.global_position.distance_to(_check_from)
	if _wanted > TICKS * 2 / 3 and gone < 0.8 and now >= _unstick_until:
		_stuck_count += 1
		var side := Vector3(-move.z, 0, move.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		_unstick_dir = (side - move * 0.4).normalized() if _stuck_count < 3 else Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		_unstick_until = now + 25
		_jump_until = now + 3
		_path = PackedVector3Array()
		_spot = Vector3.INF
		_shift = Vector3.INF
	elif gone >= 0.8:
		_stuck_count = 0
	_check_from = p.global_position
	_check_at = now + TICKS
	_wanted = 0


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
