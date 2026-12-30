extends RefCounted
## How a bot plays Koshen: claws whoever is close, throws rubble on the way in, plants the sign when
## nobody is in sight near a fight and walks at what it hears, digs in behind somebody looking away or
## digs home when nearly down, and drops the floor on a crowd or on somebody busy.

const Command := preload("res://net/command.gd")
const Kit := preload("res://abilities/kit.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Player := preload("res://player/player.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const CLOSE := 9.0 # metres: walk at them
const LEASH := 14.0 # metres from its place it lets itself be drawn away
const SWING := 2.7
const LOB_NEAR := 3.5
const LOB_FAR := 22.0
const THINK := 15 # ticks between ideas
const AIMING := 75 # ticks at most to line something up
const BEHIND := 4.0 # metres behind them to come out
const LOW := 80 # health at which it digs home
const FRONT := 300 # heroes with this much health or more are the front line
const LISTENED := 108 # ticks of listening left when it has heard enough, if it has heard anything
const UNSEEN := 75 # ticks without sight of anyone before it listens

var _aim := Vector3.INF # where the hole or the cave-in shall go
var _aim_slot := -1
var _until := 0
var _pressed := false
var _use := false # it dug to go through itself
var _used_life := -1
var _heard := Vector3.INF # the last thing its crew's ear picked up
var _heard_until := 0


## After the brain has filled in its own idea of the command. Returns the move.
func step(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	c.buttons &= ~(Command.FIRE | Command.RELOAD)
	if _used_life != p.life:
		_used_life = p.life
		_aim = Vector3.INF
		_use = false
		_heard = Vector3.INF
	var target: Player = brain._target
	var fresh: bool = target != null and target.alive and c.tick - brain._last_seen < 30
	var listening: bool = p.kit.phase[Kit.ONE] == Phase.WINDUP or p.kit.phase[Kit.ONE] == Phase.ACTIVE
	if listening:
		_note_heard(p, c)
		# done with it as soon as somebody shows
		if fresh and p.global_position.distance_to(target.global_position) < 12.0 and p.kit.phase[Kit.ONE] == Phase.ACTIVE and c.tick % 2 == 0:
			c.buttons |= Command.ABILITY_1
		elif _heard != Vector3.INF and c.tick < _heard_until and p.kit.phase[Kit.ONE] == Phase.ACTIVE and p.kit.left[Kit.ONE] < LISTENED and c.tick % 2 == 0:
			c.buttons |= Command.ABILITY_1 # heard enough
		brain._watch_until = -1
		return Vector3.ZERO
	if fresh:
		var to: Vector3 = target.global_position - p.global_position
		var far := to.length()
		var seen_long: bool = c.tick - brain._seen_since > brain._react
		if far < SWING and seen_long:
			c.buttons |= Command.FIRE
		if (c.tick < brain._retreat_until or brain.leaving) and far > 3.0:
			move = brain.onward(p, c.tick)
		elif far < CLOSE and brain._flat(target.global_position, brain.goal) < LEASH:
			move = brain.toward(p, c.tick, target.global_position) if far > 1.8 else brain.circle(p, c.tick, target.global_position)
		elif far < LOB_FAR:
			move = brain.onward(p, c.tick) # no dancing in the open: lob while getting on
		# keeps to the arc until it has left the hand
		var throwing: bool = p.kit.phase[Kit.ALT] == Phase.WINDUP
		if throwing or far > LOB_NEAR and far < LOB_FAR and seen_long and _aim == Vector3.INF and p.kit.can_use(Kit.ALT) and brain._sees(p, target):
			_lob(p, c, brain, target)
	elif _heard != Vector3.INF and c.tick < _heard_until:
		# walk at what was heard, if it is not far from the job
		if brain._flat(_heard, brain.goal) < LEASH and brain._flat(_heard, p.global_position) > 1.5:
			move = brain.onto(p, c.tick, _heard)
	if _use and c.tick > _until + 240: # no way in after all
		_use = false
	if _use:
		move = _go_through(p, c, brain, move)
	if _aim != Vector3.INF:
		_place(p, c, brain)
	elif (c.tick + p.slot) % THINK == 0:
		_think(p, c, brain, fresh)
	return move


## A bot knows what its own crew was shown, no more: the spots of the last pulse.
func _note_heard(p: Player, c: Command) -> void:
	var best := INF
	for spot: Array in Session.reveals.said(p.crew, c.tick):
		var d: float = p.global_position.distance_to(spot[0])
		if d < best:
			best = d
			_heard = spot[0]
			_heard_until = c.tick + 150


## The pitch that carries a lump of rubble to `at`: the low arc, or NAN if it will not reach.
static func lob_pitch(eye: Vector3, at: Vector3, speed: float, gravity: float) -> float:
	var flat := Vector2(at.x - eye.x, at.z - eye.z).length()
	var up := at.y - eye.y
	var v2 := speed * speed
	var root := v2 * v2 - gravity * (gravity * flat * flat + 2.0 * up * v2)
	if root < 0.0 or flat < 0.01:
		return NAN
	return atan((v2 - sqrt(root)) / (gravity * flat))


static func _way(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


func _lob(p: Player, c: Command, brain: RefCounted, target: Player) -> void:
	var rubble = p.hero.abilities[Kit.ALT]
	var at := target.global_position + Vector3(0, 1.0, 0)
	var waiting: int = p.kit.left[Kit.ALT] if p.kit.phase[Kit.ALT] == Phase.WINDUP else rubble.windup
	var flight: float = p.eye().distance_to(at) / rubble.speed + waiting / 60.0
	at += Vector3(target.velocity.x, 0, target.velocity.z) * flight * 0.6 * (1.0 + brain._off * brain.AHEAD)
	var pitch := lob_pitch(p.eye(), at, rubble.speed, rubble.gravity)
	if is_nan(pitch):
		return
	var d := at - p.eye()
	# nobody's aim is perfect: the same error as with a gun
	var off: float = brain.turn(p, c, _way(atan2(-d.x, -d.z) + deg_to_rad(brain._error.x * 0.6), pitch + deg_to_rad(brain._error.y * 0.6)))
	if off < 0.1 and p.kit.can_use(Kit.ALT):
		c.buttons |= Command.ALT


func _think(p: Player, c: Command, brain: RefCounted, fresh: bool) -> void:
	if not brain.awake():
		return
	if p.kit.can_use(Kit.ULTIMATE):
		var at := _cave_for(p, brain)
		if at != Vector3.INF:
			_start(Kit.ULTIMATE, at, c)
			brain.call_big(at)
			return
	if p.kit.can_use(Kit.TWO) and p.grounded:
		if p.health < LOW and c.tick - brain._hurt_at < 120:
			var home := _way_home(p, c)
			if home != Vector3.INF:
				_start(Kit.TWO, home, c)
				_use = true
				return
		elif p.health > p.hero.health * 0.6:
			var behind := _behind_somebody(p, c, brain)
			if behind != Vector3.INF:
				_start(Kit.TWO, behind, c)
				_use = true
				return
	if p.kit.can_use(Kit.ONE) and p.grounded and not fresh and c.tick - brain._last_seen > UNSEEN and _near_a_fight(p, brain):
		c.buttons |= Command.ABILITY_1


func _start(slot: int, at: Vector3, c: Command) -> void:
	_aim = at
	_aim_slot = slot
	_until = c.tick + AIMING
	_pressed = false


func _near_a_fight(p: Player, brain: RefCounted) -> bool:
	if brain._flat(p.global_position, brain.goal) > 20.0:
		return false
	if brain.ken.near(p.global_position, 26.0, brain._now, 400) > 0:
		return true
	for q: Player in Session.players.values():
		if q.crew == p.crew and q != p and q.alive and q.health < q.hero.health \
				and q.global_position.distance_to(p.global_position) < 18.0:
			return true
	return false


## Two or more enemies close together on the point or round the cart that it can see, or one who is busy.
func _cave_for(p: Player, brain: RefCounted) -> Vector3:
	var cave = p.hero.abilities[Kit.ULTIMATE]
	var seen: Array[Player] = []
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and not q.protected and q.grounded and q.kit.under == 0 \
				and q.global_position.distance_to(p.global_position) < cave.reach - 1.0 and brain._sees(p, q):
			seen.append(q)
	for q in seen:
		var crowd := Vector3.ZERO
		var n := 0
		for o in seen:
			if cave.inside(o.global_position, q.global_position) and o.global_position.distance_to(q.global_position) < cave.radius * 0.8:
				crowd += o.global_position
				n += 1
		var at_stake: bool = brain.cart_at != Vector3.INF and brain._flat(q.global_position, brain.cart_at) < 8.0 \
				or brain._flat(q.global_position, Vector3.ZERO) < MapData.POINT_HALF + 3.0
		if at_stake and (n >= 2 or brain.urgent) or n >= 3 or n >= 2 and brain.big(q.global_position):
			return crowd / n
		var busy: bool = q.kit.rooted() or q.kit.shield() > 0.0 or q.kit.status[Kit.SLOW] > 60
		if busy and at_stake:
			return q.global_position
	return Vector3.INF


## A spot behind a support or damage hero who is looking the other way.
func _behind_somebody(p: Player, c: Command, brain: RefCounted) -> Vector3:
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or q.protected or not q.grounded or q.kit.under > 0 or q.hero.health >= FRONT:
			continue
		var d: float = q.global_position.distance_to(p.global_position)
		if d < 7.0 or d > 18.0 or brain._flat(q.global_position, brain.goal) > 24.0:
			continue
		var forward := Basis(Vector3.UP, q.yaw) * Vector3.FORWARD
		var to_me := p.global_position - q.global_position
		to_me.y = 0
		if forward.dot(to_me.normalized()) > 0.2 or not _sees_or_heard(p, q, brain):
			continue
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var at: Vector3 = q.global_position - forward.rotated(Vector3.UP, turn) * BEHIND
			if _can_dig_to(p, c, at):
				return at
	return Vector3.INF


func _sees_or_heard(p: Player, q: Player, brain: RefCounted) -> bool:
	return brain._sees(p, q) or _heard != Vector3.INF and _heard.distance_to(q.global_position) < 3.0


func _way_home(p: Player, c: Command) -> Vector3:
	var home := MapData.homeward(p.crew, p.global_position)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		for far: float in [13.0, 9.0]:
			var at := p.global_position + home.rotated(Vector3.UP, turn) * far
			if _can_dig_to(p, c, at):
				return at
	return Vector3.INF


func _can_dig_to(p: Player, _c: Command, at: Vector3) -> bool:
	var to := at - p.global_position
	var far := Vector2(to.x, to.z).length()
	if far < Dig.NEAREST or far > Dig.FARTHEST:
		return false
	var look := Dig.look_at(p, at)
	var found := Dig.plan(p, look.yaw, look.pitch, Session.things)
	return found.ok and (MapData.terrain == null or found.exit.distance_to(at) < 2.5)


## Turns to the spot, holds the key and lets go once it is lined up.
func _place(p: Player, c: Command, brain: RefCounted) -> void:
	var button := Command.ULTIMATE if _aim_slot == Kit.ULTIMATE else Command.ABILITY_2
	var way: Vector3
	if _aim_slot == Kit.ULTIMATE:
		way = _aim - p.eye()
	else:
		var look := Dig.look_at(p, _aim)
		way = _way(look.yaw, look.pitch)
	var off: float = brain.turn(p, c, way)
	c.buttons &= ~(Command.FIRE | Command.ALT)
	if off < 0.03 and _pressed or c.tick > _until or not p.kit.can_use(_aim_slot):
		if _aim_slot == Kit.TWO and not (off < 0.03 and _pressed):
			_use = false
		_aim = Vector3.INF # let go: done if it was held and the ground will do
		return
	c.buttons |= button
	_pressed = true


## Its own entrance opens under its feet: a hop takes it down.
func _go_through(p: Player, c: Command, brain: RefCounted, move: Vector3) -> Vector3:
	var ends: Array = Dig.ends(Session.things, p.slot, Kit.TWO, c.tick)
	if ends.is_empty():
		if p.kit.phase[Kit.TWO] != Phase.WINDUP and _aim == Vector3.INF:
			_use = false
		return move
	for t in ends:
		if t.extra != Dig.ENTRANCE or not t.stands(c.tick):
			continue
		var to: Vector3 = t.pos - p.global_position
		to.y = 0
		if p.kit.hole_rest > 0: # came out: done
			_use = false
			return move
		if to.length() > 0.45:
			return to.normalized()
		if p.grounded:
			c.buttons |= Command.JUMP
		return Vector3.ZERO
	return move
