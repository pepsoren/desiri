extends "res://tests/net/net_test.gd"
## Ines over a bad connection: the server or one scripted client, started by ines.py. Both crews have
## one, a gunner runs beside each, and a Sunday on the server rings, drops bells and tolls among them.
## Every process writes down what it knew and did; ines.py compares them.

const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Ability := preload("res://abilities/ability.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Reel := preload("res://abilities/ines_reel.gd")
const Phase := Ability.Phase
const Moment := Ability.Moment

const START := {
	ines = Vector3(0, 0.05, 20), rival = Vector3(2, 0.05, 6), runner = Vector3(-1, 0.05, 13), runner2 = Vector3(-7, 0.05, 20),
}

var ines_index := -1

# client
var command: Command
var fired := {} # own command tick -> true, for every shot
var blasts := {} # own command tick -> true, for every blast of the ultimate
var hung := {} # own command tick -> where this machine hung that shot
var did := {recall = {}, reel = {}, bore = {}} # command tick -> shots it sent, 1 for a blast, or where the pull ended
var hits := [] # [victim, amount] as the server told this machine
var others := {} # owner slot -> {born: [where, ever hanging]}
var reel_ends := {} # command tick of the reel -> where the pull left her
var _reeling := -1
var _aim_for := 0 # ticks left lining up a Reel
var _reel_at := Vector3.ZERO
var _lands := 0 # most hanging at once

# server
var acts: Array = []
var server_marks := {} # owner id -> {born: [where, shots still hanging]}
var hurts := [] # [victim, amount, tick]
var most_hanging := 0
var most_marks := 0
var after_death := 0 # marks of somebody dead


func _ready() -> void:
	ines_index = Heroes.find("ines")
	if "--fast" in OS.get_cmdline_user_args(): # less waiting, more to compare. The same on every machine
		var h: RefCounted = Heroes.all()[ines_index]
		h.abilities[Kit.ONE].wait = 90
		h.abilities[Kit.TWO].wait = 90
		h.abilities[Kit.ULTIMATE].cost = 900
		h.charge = 900
		h.charge_per_damage = 0.0 # nobody can foresee these
		var s: RefCounted = Heroes.all()[1]
		s.abilities[Kit.ONE].wait = 240
		s.abilities[Kit.TWO].wait = 200
	super._ready()
	if Session.client:
		Session.player_added.connect(func(p: Node) -> void:
			if p.is_local:
				p.did.connect(_on_did.bind(p))
				p.hit_landed.connect(func(v: int, d: int) -> void:
					if measuring:
						hits.append([v, d])))
		get_tree().create_timer(float(args.warm)).timeout.connect(func() -> void:
			Session.client.kit_fixes = 0)


# ---- server

func _start_server() -> void:
	super._start_server()
	var place: Callable = Session.spawn_point
	Session.spawn_point = func(p: Node) -> Transform3D:
		var out: Transform3D = place.call(p)
		out.origin = START.get(roles[p.id], Vector3(14, 0.05, 8))
		return out
	Session.player_added.connect(func(p: Node) -> void:
		p.hurt.connect(func(amount: int) -> void:
			if measuring:
				hurts.append([p.id, amount, NetworkTime.tick]))
		(func() -> void: Session.set_hero(p, {ines = ines_index, rival = ines_index, sunday = 1}.get(roles.get(p.id, ""), 0))).call_deferred())
	Session.server.acted.connect(func(i: Dictionary) -> void:
		if measuring and i.ability in did:
			acts.append(i))


## Stands off to one side of the lane: a Ring now and then, a bell on whoever of crew 0 is nearest, and a
## Toll every few seconds.
func _sunday(b: Node, c: Command) -> void:
	var enemy: Node = null
	for q: Node in Session.players.values():
		if q.crew != b.crew and q.alive and (not enemy or q.global_position.distance_to(b.global_position) < enemy.global_position.distance_to(b.global_position)):
			enemy = q
	if not enemy or not measuring and c.tick % 400 > 0:
		return
	c.aim_at(b.eye(), enemy.global_position)
	var turn: int = c.tick % 600
	if turn < 5 or turn >= 300 and turn < 305:
		c.buttons |= Command.ABILITY_1
	elif turn >= 150 and turn < 156:
		c.buttons |= Command.ABILITY_2
	elif turn >= 420 and turn < 425 and args.has("toll"):
		b.kit.charge = b.hero.charge
		c.buttons |= Command.ULTIMATE


func _on_judged(i: Dictionary) -> void:
	if measuring:
		judged.get_or_add(i.shooter, {})[i.tick] = i.victim


func _watch_server() -> void:
	if measuring and not roles.has(-2) and roles.size() >= 4: # only now: the clients' roles go by join order
		roles[-2] = "sunday"
		var bot: Node = Session.add_bot(_sunday, 1)
		bot.place(Vector3(10, 0.05, 12), 0)
	for p: Node in Session.players.values(): # nobody dies unless the test is about that
		if not args.has("mortal"):
			Session.server._seats[p.id].hp = float(p.hero.health)
			p.health = p.hero.health
		elif p.alive and roles[p.id] == "ines" and NetworkTime.tick % 330 == 0 and measuring:
			Session.server.damage(p, 9999)
		if p.hero.index != ines_index:
			continue
		var marks := Shots.live(p, NetworkTime.tick)
		var hanging := Shots.hanging(p, NetworkTime.tick + 8).size() # her commands run a little ahead
		most_hanging = maxi(most_hanging, hanging)
		most_marks = maxi(most_marks, marks.size())
		after_death += int(not p.alive and not marks.is_empty())
		for t: Things.Thing in marks:
			server_marks.get_or_add(p.id, {})[t.lands] = [t.pos.x, t.pos.y, t.pos.z]


# ---- clients

func _on_did(slot: int, moment: int, _met: bool, p: Node) -> void:
	if not measuring or moment != Moment.LAND and not (slot == Kit.ULTIMATE and moment == Moment.BEAT):
		return
	if slot == Kit.ONE:
		did.recall[command.tick] = Shots.memo(p).flown.size()
	elif slot == Kit.ULTIMATE:
		did.bore[command.tick] = 1
		blasts[command.tick] = true
	elif slot == Kit.TWO:
		did.reel[command.tick] = 1
		_reeling = command.tick


func _on_own_shot(_from: Vector3, _to: Vector3) -> void:
	if measuring and Session.client and Session.local.hero.index == ines_index and Session.local.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE:
		fired[Session.local._tick] = true


func _think(p: Node, c: Command) -> void:
	command = c
	if measuring and Session.client:
		result.rtt = NetworkTimeSynchronizer.rtt * 1000.0
		result.players = Session.players.size()
		result.fixes = Session.client.kit_fixes
		view_age[0] += c.tick - p.drawn_tick
		view_age[1] += 1
		ticks[phase] = ticks.get(phase, 0) + 1
	if Session.client:
		_dress()
		if p.hero.index == ines_index:
			_note(p)
	match role:
		"ines", "rival": _ines(p, c)
		_: _runner(p, c)


## A headless run draws nobody. Hers are put on by hand, so that everything she draws runs on a client.
func _dress() -> void:
	for q: Node in Session.players.values():
		if q.hero.index == ines_index and not q._look:
			q._look = load(q.hero.look).new()
			q._look.player = q
			q.view.add_child(q._look)
			q._look.set_crew(Color.WHITE)
			result.dressed = result.get("dressed", 0) + 1


func _note(p: Node) -> void:
	if measuring:
		for e: Dictionary in Shots.memo(p).events:
			if e.has("at") and (fired.has(e.tick) or blasts.has(e.tick)):
				hung[e.tick] = [e.at.x, e.at.y, e.at.z]
		if _reeling >= 0 and not p.pulled() and p.kit.phase[Kit.TWO] != Phase.ACTIVE:
			reel_ends[_reeling] = [p.global_position.x, p.global_position.y, p.global_position.z]
			_reeling = -1
	for q: Node in Session.players.values():
		if q.is_local or q.hero.index != ines_index:
			continue
		for t: Things.Thing in Shots.live(q, p._tick):
			var known: Array = others.get_or_add(q.slot, {}).get_or_add(t.lands, [[t.pos.x, t.pos.y, t.pos.z], false])
			known[1] = known[1] or t.extra & Shots.HANGING != 0


func _nearest(p: Node) -> Node:
	var best: Node = null
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive and (not best or q.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = q
	return best


## Shoots, misses on purpose half the time, Reels to what hangs, Recalls, fires the three blasts.
func _ines(p: Node, c: Command) -> void:
	var enemy := _nearest(p)
	if not enemy or not p.alive:
		return
	_dodge(p, c, 9.0)
	var walk := c.direction()
	if p.global_position.z > 26 or p.global_position.z < 3: # stay on this side of the wall
		walk = Vector2(walk.x, -signf(p.global_position.z - 14))
	var eye: Vector3 = p.eye(p.drawn_frac)
	var side: Vector3 = (_drawn(enemy) - eye).cross(Vector3.UP).normalized()
	var turn: int = c.tick / 48 % 6
	var at := _drawn(enemy)
	if turn in [1, 3, 5]: # wide or over: it hangs
		at += side * (0.95 if turn == 1 else -0.95) + Vector3(0, 0.1 if turn != 5 else 2.0, 0)
	elif turn == 4: # near the edge of the body, either way
		at += side * rng.randf_range(-0.6, 0.6)
	c.aim_at(eye, at)
	var kit: Kit = p.kit
	var shots := Shots.hanging(p, c.tick)
	var right := Basis(Vector3.UP, c.yaw) * Vector3.RIGHT
	if not shots.is_empty() and kit.can_use(Kit.ONE): # step to where a line crosses somebody
		for way_: float in [0.0, 1.0, -1.0, 2.5, -2.5, 4.0, -4.0]:
			var to: Vector3 = p.global_position + right * way_
			if _crosses(p, shots, to):
				walk = Vector2.ZERO if way_ == 0.0 else Vector2((right * way_).x, (right * way_).z).rotated(c.yaw).normalized()
				break
	if _aim_for > 0:
		_aim_for -= 1
		c.aim_at(p.eye(), _reel_at)
		if _aim_for == 4:
			c.buttons |= Command.ABILITY_2
	elif kit.can_use(Kit.TWO) and c.tick % 20 == p.slot * 7 % 20 and not shots.is_empty():
		var far := -1.0
		for s: Dictionary in shots:
			var d: float = p.eye().distance_to(s.at)
			if d < 19.9 and d > far and s.at.z > 0.6 and Reel.sees(p, p.eye(), s.at, c.tick):
				far = d
				_reel_at = s.at
		if far > 0.0:
			_aim_for = 8
	elif kit.can_use(Kit.ULTIMATE) and c.tick % 100 < 4:
		c.buttons |= Command.ULTIMATE
	elif kit.can_use(Kit.ONE) and not shots.is_empty() and (_crosses(p, shots, p.global_position) and c.tick % 6 == 0 or c.tick % 200 == 0):
		c.buttons |= Command.ABILITY_1
	elif p.next_fire <= c.tick + 1 and c.tick % 12 < 6:
		c.buttons |= Command.FIRE
	if kit.phase[Kit.ONE] == Phase.WINDUP and _crosses(p, shots, p.global_position): # hold the line
		walk = Vector2.ZERO
	c.set_direction(walk.rotated(c.yaw))
	if hash(c.tick / 30 + p.slot) % 6 == 0:
		c.buttons |= Command.JUMP


## Whether a line from a hanging shot to her passes through an enemy.
func _crosses(p: Node, shots: Array, feet: Vector3) -> bool:
	var chest := feet + Vector3(0, Shots.CHEST, 0)
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.alive:
			for s: Dictionary in shots:
				var d := Gun.body_hit(s.at, chest, q.view.global_position, q.hero.body_radius, q.hero.body_height)
				if d >= 0.0 and d < Shots.path(p, s.at, chest):
					return true
	return false


## Runs about and shoots at the other crew's Ines.
func _runner(p: Node, c: Command) -> void:
	_dodge(p, c, 9.0)
	var walk := c.direction()
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.hero.index == ines_index:
			c.aim_at(p.eye(p.drawn_frac), _drawn(q))
			c.buttons |= Command.FIRE
	if p.global_position.z < 3:
		walk = Vector2(walk.x, 1)
	var stands: bool = c.tick / 110 % 2 == p.slot / 2 % 2 # now and then one stops to aim
	c.set_direction(Vector2.ZERO if stands else walk.rotated(c.yaw))
	if not stands and hash(c.tick / 30 + p.slot) % 3 == 0:
		c.buttons |= Command.JUMP
	c.buttons &= ~Command.RELOAD


func _finish() -> void:
	result.fired = fired
	result.hung = hung
	result.did = did
	result.reel_ends = reel_ends
	result.hits = hits
	result.others = others
	result.slot = Session.local.slot if Session.local else -1
	result.acts = acts
	result.server_marks = server_marks
	result.hurts = hurts
	result.most_hanging = most_hanging
	result.most_marks = most_marks
	result.after_death = after_death
	if Session.server:
		var slots := {}
		var crews := {}
		for p: Node in Session.players.values():
			slots[p.id] = p.slot
			crews[p.id] = p.crew
		result.slots = slots
		result.crews = crews
	super._finish()
