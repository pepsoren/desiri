extends RefCounted
## The server's half: runs everyone's commands once, judges shots in the past, sends the truth.

const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const Gun := preload("res://player/gun.gd")
const T := preload("res://sim/tuning.gd")
const Aim := preload("res://abilities/aim.gd")
const Cart := preload("res://sim/cart.gd")
const Ability := preload("res://abilities/ability.gd")
const Kit := preload("res://abilities/kit.gd")
const Moment := Ability.Moment
const Flight := preload("res://abilities/flight.gd")
const Healing := preload("res://abilities/healing.gd")
const Veil := preload("res://net/veil.gd")
const Deeds := preload("res://abilities/deeds.gd")
const Items := preload("res://abilities/items.gd")

const MAX_REWIND := 18 # ticks, 300 ms: nobody shoots further into the past than this
const REWIND_SLACK := 9 # ticks allowed beyond the measured round trip: drawing delay, jitter, waiting here
const MAX_LAG := 20 # ticks a player's commands may trail before the server moves on without them
const MAX_LEAD := 6 # ticks a command may claim to be from the future
const MAX_PACKETS := 12 # per player per tick, the rest is thrown away unread
const FELL_BY := 300 # ticks: whoever hurt them this shortly before they went over the edge gets the credit
const CATCH_UP := 6 # commands waiting before two are run per tick

## Every shot after judging, for tests: {shooter, tick, asked, used, victim, from, to}
signal judged(info: Dictionary)
signal acted(info: Dictionary) ## The same for abilities: {ability, player, tick, ...}
signal healed(info: Dictionary) ## Healing that did something: {healer, target, amount}
signal harmed(by: int, victim: int, amount: float) ## Damage that took health away
signal kept(by: int, amount: float) ## Damage `by` kept off someone: a ring, a bell, a shield, health on top of full

const PAIN_LASTS := 600 # ticks: who hurt you longer ago had no part in it

var respawn_ticks := int(T.RESPAWN_TIME * Gun.TICKS)
var auto_respawn := true ## Off: call respawn() yourself.
var charging := true ## Ultimates build up. Off outside of play.
var rewind := true ## Tests turn it off to prove they notice.
var usec := PackedInt32Array() ## Cost of each tick, kept only while `measure` is on.
var measure := false
var counts := {starved = 0, ghosts = 0, double = 0, clamped = 0, refused = 0}
var flying: Array = [] ## Shots that take time to arrive, see abilities/lob.gd: each has step(server) -> bool.

var healing := Healing.new()
var deeds := Deeds.new() ## What hits and takedowns set off for items and the shop.
var flights := Flight.new() ## Shots that take time to arrive.
var veil := Veil.new() ## What each crew may not know yet.

var _session: Node
var _seats := {} # id -> Seat
var _shots := PackedByteArray()
var _said := PackedByteArray() # last tick's shots, said once more in case a packet was lost
var _shot_count := 0 # numbers shots, so that one told twice is drawn once
var _flights := [] # [tick to say it again, player it is not for, bytes]
var _began := 0
var _now := 0


class Seat:
	var queue: Array[Command] = [] # waiting, oldest first
	var last := 0 # newest command run
	var heard := false
	var spare := 99 # fewest commands left waiting during the last second
	var spare_ticks := 0
	var packets := 0
	var hp := float(T.HEALTH)
	var hurt_at := -100000
	var fought_at := -100000 # the last tick they used a weapon or an attack, or hurt someone with anything
	var hurt_by := 0 # by someone of the other crew, 0 nobody
	var pains := {} # by whom -> [health they took lately, tick]: what the one who fell is shown
	var most := 0 # their full health when last looked: Stew changes it
	var inside := false # in a room of their own crew's
	var area_tick := -1 # the last tick they reached someone with a blast or a volley, and who that was
	var area_victim := 0
	var respawn_at := -1
	var landed_at := -100000 # tick of the last time they came down on their feet


func _init(session: Node) -> void:
	_session = session


func seat(p: Node) -> void:
	_seats[p.id] = Seat.new()
	_seats[p.id].last = _now - MAX_LAG
	_place(p)
	veil.arrive(p)


func unseat(p: Node) -> void:
	_leave(p)
	_session.things.clear(p.slot, _now)
	flying = flying.filter(func(f: RefCounted) -> bool: return f.owner != p.slot)
	flights.drop(p.slot)
	_seats.erase(p.id)
	veil.forget(p.id)
	deeds.forget(p.id)


## They stop being this hero, here or altogether.
func _leave(p: Node) -> void:
	for slot: int in p.hero.used:
		p.hero.abilities[slot].on_owner_left(self, p)


func begin() -> void:
	_began = Time.get_ticks_usec()


func end() -> void:
	if measure:
		usec.append(Time.get_ticks_usec() - _began)


# ---- commands in

func receive(id: int, bytes: PackedByteArray) -> void:
	var s: Seat = _seats.get(id)
	if not s:
		return
	s.packets += 1
	if s.packets > MAX_PACKETS:
		counts.refused += 1
		return
	for c: Command in Wire.read_commands(bytes):
		if c.tick <= s.last or c.tick < _now - 2 * MAX_LAG:
			continue # already run, or too late
		if c.tick > _now + MAX_LEAD:
			counts.refused += 1
			continue
		var i := s.queue.size()
		while i > 0 and s.queue[i - 1].tick > c.tick:
			i -= 1
		if i > 0 and s.queue[i - 1].tick == c.tick:
			continue # the first version of a command counts
		s.queue.insert(i, c)
		s.heard = true


func tick(now: int) -> void:
	_now = now
	_said = _shots
	_shots = PackedByteArray()
	for p in _session.players.values():
		var s: Seat = _seats[p.id]
		if p.id > 1:
			_run_waiting(p, s)
		else:
			var c := Command.new()
			c.tick = now
			c.view = p.drawn_tick if p.is_local else now - 1.0
			c.frac = p.drawn_frac if p.is_local else 1.0
			if p.brain.is_valid():
				p.brain.call(p, c)
				if p.is_local and not _session.keyboard: # the mouse owns the view, a click uses an older one
					p.look = Vector2(c.yaw, c.pitch)
			Wire.round_command(c)
			_run(p, s, c)
		s.packets = 0
		_mind_the_edge(p, s)
		_care(p, s)
	_serve()
	_session.things.prune(now)
	_send()


## What heroes and abilities do by themselves, once a tick: their owners' first, then what they have in the world.
func _serve() -> void:
	for p: Node in _session.players.values():
		p.hero.server_tick(self, p)
		for slot: int in p.hero.used:
			p.hero.abilities[slot].serve(self, p)
	for t: RefCounted in _session.things.all.duplicate():
		if _now < t.gone:
			t.ability.serve_thing(self, t)
	flights.advance(self)
	var up := flying
	flying = [] # what one that ends lets fly goes on from here
	up = up.filter(func(f: RefCounted) -> bool: return f.step(self))
	flying = up + flying
	_session.things.land(self, _now)
	healing.settle(self)


## One command per tick, so everyone moves at the same speed whatever their connection does.
## A late command leaves the player waiting a tick instead of guessing: the owner is never corrected
## for it. If there have been spare commands for a second, or a pile, run two to catch up.
func _run_waiting(p: Node, s: Seat) -> void:
	if s.queue.is_empty():
		s.spare = 0
		if s.heard:
			counts.starved += 1
			if _now - s.last > MAX_LAG: # gone quiet: fall and stand like anyone else
				counts.ghosts += 1
				var c := Command.new()
				c.tick = s.last + 1
				c.yaw = p.yaw
				c.pitch = p.pitch
				c.buttons = p.kit.holding() # going quiet is not letting go
				_run(p, s, c)
		return
	var n := 1
	s.spare = mini(s.spare, s.queue.size() - 1)
	s.spare_ticks += 1
	if s.spare_ticks >= 60:
		n = 2 if s.spare > 0 else 1
		s.spare = 99
		s.spare_ticks = 0
	if s.queue.size() > CATCH_UP:
		n = 2
	if n == 2:
		counts.double += 1
	for i in mini(n, s.queue.size()):
		_run(p, s, s.queue.pop_front())


func _run(p: Node, s: Seat, c: Command) -> void:
	s.last = c.tick
	var muzzle: Vector3 = p.eye(c.frac)
	p.kit.charging = charging
	var in_air: bool = not p.grounded
	if p.step(c):
		s.fought_at = _now
		_judge(p, c, muzzle)
	elif p.alive and p.kit.fights():
		s.fought_at = _now
	if in_air and p.grounded and p.alive:
		s.landed_at = _now
	if p.kit.moments:
		_act(p, s, c, muzzle)
	for r: Array in p.kit.reached:
		r[0].ability.on_reached(self, r[0], p, r[1])
	for slot: int in p.hero.used:
		if p.alive and p.kit.phase[slot] == Ability.Phase.ACTIVE:
			p.hero.abilities[slot].while_active(self, p, c)
	if p.alive:
		for slot: int in p.hero.used:
			if p.hero.abilities[slot].every_command:
				p.hero.abilities[slot].on_command(self, p, c, muzzle)


## What the abilities just did, decided here for everyone else.
func _act(p: Node, s: Seat, c: Command, eye: Vector3) -> void:
	for m: Array in p.kit.moments:
		var a: RefCounted = p.hero.abilities[m[0]]
		if p.is_local:
			p.did.emit(m[0], m[1], a.on_client(_session, p, c, m[1], eye))
		a.on_server(self, p, c, m[1], eye)


func session() -> Node:
	return _session


## The last command of `p`'s that has been run.
func commands_of(p: Node) -> int:
	return _seats[p.id].last


## Tick at which this player last came down on their feet.
func landed_at(p: Node) -> int:
	return _seats[p.id].landed_at


## Something for some players' screens: `to` are player ids, [] is everyone.
func tell(kind: String, data: Array, to: Array = []) -> void:
	if veil.on:
		return # only sound and sparks are told this way: none of it crosses the map while the doors are shut
	for id: int in (to if to else _session.players.keys()):
		if id > 1 and _session.multiplayer.get_peers().has(id):
			_session.news.rpc_id(id, kind, data)
		elif id == 1 and _session.local:
			_session.news(kind, data)


## A hit for the shooter's marker.
func say_hit(to: int, victim: int, amount: int) -> void:
	_say_hit(to, victim, amount)


func now() -> int:
	return _now


# ---- shots

## The server tick at which this player saw the others, as far as that is believed.
func seen_by(p: Node, c: Command) -> float:
	var newest := _now - 1.0
	var at := clampf(c.view, newest - _rewind_limit(p), newest)
	if at > c.view:
		counts.clamped += 1
	return at if rewind else newest


## The tick at which the player who gave this command saw the cart.
func cart_seen(c: Command) -> float:
	return maxf(Cart.picture(c), _now - MAX_REWIND - 2.0)


func _judge(p: Node, c: Command, muzzle: Vector3) -> void:
	var direction := Gun.spread(c.look_direction(), p.slot, c.tick, p.hero.gun_spread(p))
	var gun: Gun.Spec = p.hero.gun_now(p)
	var shot := trace(p, c, muzzle, direction, gun.max_range)
	var victim: Node = shot.victim
	show_shot(p, muzzle, shot.to)
	judged.emit({shooter = p.id, tick = c.tick, asked = c.view, used = shot.seen, victim = victim.id if victim else 0, from = muzzle, to = shot.to,
			stopped = shot.met, thing = shot.thing.id if shot.met == "thing" else -1})
	if victim:
		damage(victim, Gun.damage_at(shot.d, gun), p.id, false, true)
	elif shot.met in ["bell", "thing", "screen"]:
		hurt_thing(shot.thing, Gun.damage_at(shot.d, gun), p)
	elif shot.met == "ring":
		shot.thing.kit.earn(Gun.damage_at(shot.d, gun) * shot.thing.hero.charge_per_stopped)
	elif shot.met == "magnet":
		caught(shot.thing, Gun.damage_at(shot.d, gun), p, muzzle)
	p.hero.on_shot(self, p, c, muzzle, direction, shot.to, victim, shot.met, shot.thing if shot.met not in ["ring", "magnet"] else null)


## What a shot from `muzzle` along `direction`, at most `reach` metres, meets, judged as `p` saw things with
## command `c`: {to, d: metres or INF, victim: player or null, met: "" or what stopped it (see Aim.stop),
## thing: that bell, thing, screen, or holder of the ring or magnet, seen: the server tick the others were taken at}.
## With `basic` false it is an ability's, which a magnet lets by.
func trace(p: Node, c: Command, muzzle: Vector3, direction: Vector3, reach: float, basic := true) -> Dictionary:
	var at := seen_by(p, c)
	var end := Gun.wall_point(p.get_world_3d().direct_space_state, muzzle, direction, reach)
	var victim: Node = null
	var shield := Aim.stop(_session, p, muzzle, end, maxi(c.tick, _now - MAX_REWIND), at, cart_seen(c), true, basic)
	var nearest: float = shield[0]
	for q in _session.players.values():
		if q.crew == p.crew or not q.alive or not q.track.sample(at):
			continue
		if not q.track.alive or q.track.life != q.life or q.track.act & Kit.ACT_WHAT == Kit.ACT_UNDER:
			continue # already dead there, has respawned since, or was below ground
		var feet: Vector3 = q.global_position if q.hero.carrier and q.hero.carrier.carrying(q, p) else q.track.pos # drawn right before them
		var d := Gun.body_hit(muzzle, end, feet, q.hero.body_radius, q.hero.body_height)
		if d >= 0 and d < nearest:
			nearest = d
			victim = q
	if nearest < INF:
		end = muzzle + direction * nearest
		if shield[1] == "magnet" and not victim: # it bends into it
			end = shield[2].hero.catcher.catch_point(shield[2].track.pos, shield[2].track.yaw)
	return {"to": end, "d": nearest, "victim": victim, "met": "" if victim else shield[1], "thing": null if victim else shield[2], "seen": at}


## Tells everyone of a shot that hits at once, for its tracer and its sound.
func show_shot(p: Node, from: Vector3, to: Vector3) -> void:
	var o := _shots.size()
	_shots.resize(o + 26)
	_shots[o] = p.slot
	_shots[o + 25] = _shot_count
	_shot_count = (_shot_count + 1) % 256
	for i in 3:
		_shots.encode_float(o + 1 + i * 4, from[i])
		_shots.encode_float(o + 13 + i * 4, to[i])
	p.shot.emit(from, to)


## The measured round trip plus a little, never over the cap, so a good connection cannot claim a bad one.
func _rewind_limit(p: Node) -> float:
	if p.id <= 1:
		return MAX_REWIND
	return minf(MAX_REWIND, ceilf(round_trip(p)) + REWIND_SLACK)


## Ticks there and back to whoever plays them, as measured. 0 for bots and whoever sits at the server.
func round_trip(p: Node) -> float:
	var link: ENetPacketPeer = _session.enet.get_peer(p.id) if _session.enet and p.id > 1 else null
	return link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) * Gun.TICKS / 1000.0 if link else 0.0


# ---- health

## A bell takes damage from the other crew, and from anyone who is under it.
func hurt_thing(t: RefCounted, amount: int, by: Node) -> void:
	if by.crew != t.ability.thing_foe(t) and _session.things.over(by.global_position, _now) != t:
		return
	var was: int = t.health
	if was <= 0 or not t.stands(_now):
		return
	if t.ability.thing_hit(self, t, amount, by):
		_say_hit(by.id, 0, amount)
		return
	var stopped := amount
	amount = roundi(amount * by.kit.mods.against_things())
	_session.things.hurt(t, amount, _now)
	if by.crew != t.crew:
		_seats[by.id].fought_at = _now
		deeds.broke(by, was - t.health)
	var owner: Node = _session.by_slot(t.owner)
	if owner and by.crew != t.crew and (t.ability.thing_solid or t.ability.thing_screen): # what a bell or a screen keeps off its owner
		owner.kit.earn(stopped * owner.hero.charge_per_stopped, false)
	elif by.crew != t.crew and t.ability.thing_target: # damage done, like any other
		by.kit.deed((was - t.health) * by.hero.charge_per_damage)
	_say_hit(by.id, 0, amount)


## A shot of `amount` by `by`, on its way from `from`, was taken out of the air by `p` (Ability.catches).
func caught(p: Node, amount: int, by: Node, from: Vector3) -> void:
	p.kit.earn(amount * p.hero.charge_per_stopped, false)
	kept.emit(p.id, amount)
	p.hero.catcher.on_caught(self, p, amount, by, from)


func _say_hit(to: int, victim: int, amount: int) -> void:
	if to > 1 and _session.multiplayer.get_peers().has(to):
		_session.hit.rpc_id(to, victim, amount)
	elif to == 1 and _session.local:
		_session.hit(victim, amount)


## Who of the other crew hurt them last, 0 nobody: their screen points that way.
func hurt_by(p: Node) -> int:
	return _seats[p.id].hurt_by if _seats.has(p.id) else 0


## `area`: reaches several at once. `weapon`: the weapon did it (its shot, swing, blade or orb), not an
## ability. `at_most`: whatever items add, no more than this. Returns how much health it took, 0 if none.
func damage(p: Node, amount: int, by := 0, area := false, weapon := false, at_most := INF) -> float:
	var s: Seat = _seats[p.id]
	# nobody is hurt in their own open tunnel room, wherever the shooter's screen had them
	if not p.alive or _safe(p, s):
		return 0.0
	var who: Node = _session.players.get(by)
	var foe: Node = who if who and who.crew != p.crew else null
	var most: int = p.max_health()
	var share: float = p.kit.mods.taken(weapon, s.hp <= most * Items.LOW)
	var sheltered := 1.0
	var shelter: RefCounted = null
	var opened := 0.0
	for t in _session.things.all:
		if t.stands(_now):
			var lets: float = t.ability.shelters(t, p, _now)
			if lets < sheltered:
				sheltered = lets
				shelter = t
			opened = maxf(opened, t.ability.opens(t, p, _now))
			if foe:
				opened = maxf(opened, t.ability.opens_for(t, p, foe, _now))
	var dealt: float = amount * share * sheltered * (1.0 + opened) * p.kit.tough()
	if foe:
		dealt *= foe.kit.mods.hurts(weapon, _now)
		if amount < most and dealt >= most:
			dealt = most - 1.0 # no item makes one hit of what was two
	dealt = minf(dealt, at_most)
	var told := roundi(dealt)
	var soaked := 0.0 # by health on top of full, which is lost first
	for t in _session.things.all:
		if t.stands(_now):
			var took: float = t.ability.soaks(self, t, p, dealt - soaked)
			soaked += took
			if took > 0.0 and foe:
				_say_kept(t, took)
	if shelter and foe:
		_say_kept(shelter, dealt / sheltered - dealt)
	var taken := maxf(0.0, minf(dealt, s.hp + soaked))
	harmed.emit(by, p.id, taken)
	if foe:
		_seats[foe.id].fought_at = _now
		_drink(foe, p, clampf(dealt - soaked, 0.0, s.hp), area, weapon)
	s.hp -= dealt - soaked
	s.hurt_at = _now
	if dealt > 0.0:
		p.kit.hurt()
		for slot: int in p.hero.used:
			p.hero.abilities[slot].on_damaged(self, p, dealt)
	if _session.players.has(by) and _session.players[by].crew != p.crew:
		s.hurt_by = by
		var pain: Array = s.pains.get(by, [0.0, 0])
		s.pains[by] = [taken + (pain[0] if _now - pain[1] <= PAIN_LASTS else 0.0), _now]
	_say_hit(by, p.id, told)
	if _session.players.has(by) and by != p.id:
		_session.players[by].kit.deed(minf(dealt, dealt + s.hp) * _session.players[by].hero.charge_per_damage)
		deeds.hit(self, p, _session.players[by], minf(dealt, dealt + s.hp))
	p.health = maxi(0, ceili(s.hp))
	p.hurt.emit(told)
	if s.hp <= 0:
		_kill(p, by)
	return taken


func _say_kept(t: RefCounted, amount: float) -> void:
	var owner: Node = _session.by_slot(t.owner)
	if owner:
		kept.emit(owner.id, amount)


## Life steal: `real` health has just been taken off `from`. It gives no scrap and shields give none back.
func _drink(by: Node, from: Node, real: float, area: bool, weapon: bool) -> void:
	var share: float = by.kit.mods.steals(weapon)
	for slot: int in by.hero.used:
		share += by.hero.abilities[slot].drinks(by.kit)
	if share <= 0.0 or real <= 0.0:
		return
	if area:
		var s: Seat = _seats[by.id]
		if s.area_tick != _now:
			s.area_tick = _now
			s.area_victim = from.id
		elif s.area_victim != from.id:
			share *= Items.AREA_SHARE
	heal(by, real * share * by.kit.mods.healed(_now))


func _kill(p: Node, by: int) -> void:
	var s: Seat = _seats[p.id]
	p.alive = false
	p.velocity = Vector3.ZERO
	p.safe_until = 0
	p.from_room = false
	p.pull_off()
	p.kit.begin()
	p.kit.break_off(true)
	var last := Command.new()
	last.tick = s.last
	_act(p, s, last, p.eye())
	p.hero.on_death(self, p)
	for slot: int in p.hero.used:
		p.hero.abilities[slot].on_owner_died(self, p)
	s.respawn_at = _now + respawn_ticks
	deeds.fell(self, p, by)
	var killer: Node = _session.players.get(by)
	if killer and killer.crew != p.crew:
		killer.hero.on_kill(self, killer, p)
	_session.died.rpc(p.id, by)
	if auto_respawn:
		tell("down", [s.respawn_at] + _pains(s), [p.id]) # their countdown, on the second


## [id, health taken, id, ...] of those who brought someone down, the most first.
func _pains(s: Seat) -> Array:
	var who: Array = s.pains.keys().filter(func(id: int) -> bool: return _now - s.pains[id][1] <= PAIN_LASTS and roundi(s.pains[id][0]) > 0)
	who.sort_custom(func(a: int, b: int) -> bool: return s.pains[a][0] > s.pains[b][0])
	var out := []
	for id: int in who.slice(0, 3):
		out.append_array([id, roundi(s.pains[id][0])])
	return out


## Off the map: gone, whatever protected them. Nobody's doing, unless someone had just hurt them.
func _mind_the_edge(p: Node, s: Seat) -> void:
	if p.alive and p.global_position.y < MapData.low():
		s.hp = 0.0
		p.health = 0
		_kill(p, s.hurt_by if _now - s.hurt_at <= FELL_BY and _session.players.has(s.hurt_by) else 0)


## Gives back health, in fractions too. Returns how much of it did something.
func heal(p: Node, amount: float) -> float:
	var s: Seat = _seats[p.id]
	if not p.alive or s.hp >= p.max_health():
		return 0.0
	var was := s.hp
	s.hp = minf(p.max_health(), s.hp + amount)
	p.health = ceili(s.hp)
	return s.hp - was


## Health that goes by itself, down to `floor` and no further: nobody's doing, and nothing answers it.
## For the practice yard's friends (main/practice.gd), so that there is somebody to heal.
func bleed(p: Node, amount: float, floor: float) -> void:
	var s: Seat = _seats[p.id]
	if not p.alive or s.hp <= floor:
		return
	s.hp = maxf(floor, s.hp - amount)
	s.hurt_at = _now # or it would come back by itself
	p.health = ceili(s.hp)


## Sends a shot that takes time to arrive to everyone but its shooter, who drew it already.
func show_flight(p: Node, b: PackedByteArray) -> void:
	_tell_flight(p.id, b)
	_flights.append([_now + 2, p.id, b]) # and once more, in case a packet was lost
	if _session.local and _session.local != p and not veil.hides(_session.local.crew, p):
		_session.flying(b)


func _tell_flight(from: int, b: PackedByteArray) -> void:
	var p: Node = _session.players.get(from)
	for q in _session.players.values():
		if q.id > 1 and q.id != from and not (p and veil.hides(q.crew, p)):
			_session.flying.rpc_id(q.id, b)


## Nothing shot is left in the air, or waiting to be told again.
func drop_shots() -> void:
	flying.clear()
	flights.clear()
	_flights.clear()


## Whole again, after a change of hero.
func refit(p: Node) -> void:
	_session.things.clear(p.slot, _now)
	flights.drop(p.slot)
	flying = flying.filter(func(f: RefCounted) -> bool: return f.owner != p.slot)
	_seats[p.id].most = p.max_health()
	_seats[p.id].hp = p.max_health()
	p.health = p.max_health()


## Up again where they lie, by something of their own: another life, with that much health. The step that ended their
## lying has already done the same to `alive` and `life`.
func stand_up(p: Node, health: float) -> void:
	var s: Seat = _seats[p.id]
	s.most = p.max_health()
	s.hp = minf(health, s.most)
	s.hurt_by = 0
	s.hurt_at = _now
	s.pains.clear()
	s.respawn_at = -1
	p.health = ceili(s.hp)
	_session.respawned.rpc(p.id, NAN)


## Their countdown, for a way back at another tick than the usual.
func tell_back(p: Node, at: int) -> void:
	if auto_respawn:
		tell("down", [at] + _pains(_seats[p.id]), [p.id])


## The practice yard, whose dead are back sooner than in a match: this one not before `ticks` from now.
func keep_down(p: Node, ticks: int) -> void:
	_seats[p.id].respawn_at = maxi(_seats[p.id].respawn_at, _now + ticks)


func respawn(p: Node) -> void:
	p.life = (p.life + 1) % 16
	_place(p)
	_session.respawned.rpc(p.id, p.yaw)


func _place(p: Node) -> void:
	var s: Seat = _seats[p.id]
	var where: Transform3D = _session.spawn_point.call(p)
	p.place(where.origin, where.basis.get_euler().y)
	p.alive = true
	s.most = p.max_health()
	s.hp = s.most
	s.hurt_by = 0
	s.pains.clear()
	p.health = s.most
	s.respawn_at = -1
	p.from_room = MapData.in_own_room(p.crew, where.origin)
	p.safe_until = 0 if p.from_room else maxi(s.last, _now) + int(T.SPAWN_PROTECTION * Gun.TICKS)
	p.protected = true


## By the player's own clock, unless that has stopped.
func _safe(p: Node, s: Seat) -> bool:
	return p.is_safe(maxi(s.last, _now - MAX_LAG))


func _care(p: Node, s: Seat) -> void:
	p.protected = p.alive and _safe(p, s)
	_refill(p, s)
	var inside: bool = p.alive and MapData.in_own_room(p.crew, p.global_position)
	if s.inside and not inside and p.alive:
		p.kit.mods.came_out(_now)
	s.inside = inside
	if not p.alive:
		if auto_respawn and _now >= s.respawn_at and not p.kit.rises():
			respawn(p)
	elif s.hp < s.most and _now - maxi(s.hurt_at, s.fought_at) >= T.REGEN_DELAY * Gun.TICKS \
			and (p.protected or not inside): # no healing in a room that is shut
		s.hp = minf(s.most, s.hp + T.REGEN_PER_SECOND / float(Gun.TICKS))
		p.health = ceili(s.hp)


## Health follows full health when that changes, up and down, so that buying and selling never heals.
func _refill(p: Node, s: Seat) -> void:
	var most: int = p.max_health()
	if most != s.most and s.most > 0 and p.alive:
		s.hp = clampf(s.hp + most - s.most, 1.0, most)
		p.health = ceili(s.hp)
	s.most = most


# ---- truth out

func _send() -> void:
	var all: Array = _session.players.values()
	for p in all:
		p.track.put(_now, Wire.round_pos(p.global_position), p.yaw, p.pitch, p.alive, p.life, p.kit.act(), p.kit.shown())
	var block: PackedByteArray = Wire.write_players(_now, all) + _session.things.write(_now) + _session.rooms.write(_now) + _session.cart.write(_now)
	var blocks := [block, block]
	var told := _shots + _said
	var shots := [told, told]
	if veil.on:
		var players := Wire.write_players(_now, all)
		for crew in 2:
			blocks[crew] = veil.patch(players, all, crew) + _session.things.write(_now, crew) + _session.rooms.write(_now) + _session.cart.write(_now)
			shots[crew] = _shots_of(told, crew)
	var vanished := all.filter(func(p: Node) -> bool: return p.alive and p.kit.hidden_beyond() > 0.0)
	for p in all:
		if p.id > 1:
			var mine: PackedByteArray = blocks[p.crew]
			for q: Node in vanished:
				if hidden(p, q):
					mine = Veil.blank(mine, all.find(q), q)
			_session.snapshot.rpc_id(p.id, mine + Wire.write_own(_seats[p.id].last, p.save()))
			if shots[p.crew]:
				_session.shots.rpc_id(p.id, shots[p.crew])
	_session.reveals.send()
	while _flights and _flights[0][0] <= _now:
		_tell_flight(_flights[0][1], _flights[0][2])
		_flights.pop_front()


## Whether `viewer` may not know where `p` is just now: unseen, too far off for the shimmer, and nothing
## shows them. `share` of that distance, for eyes that are worse at it than a person's.
func hidden(viewer: Node, p: Node, share := 1.0) -> bool:
	if viewer.crew == p.crew or not p.alive:
		return false
	var far: float = p.kit.hidden_beyond()
	if far <= 0.0 or viewer.alive and viewer.global_position.distance_to(p.global_position) <= far * share:
		return false
	return not _session.reveals.shows(viewer.crew, p.slot)


## Of the shots in `told`, those fired by `crew`: all that crew gets while the doors are shut.
func _shots_of(told: PackedByteArray, crew: int) -> PackedByteArray:
	var out := PackedByteArray()
	for o in range(0, told.size() - 25, 26):
		var p: Node = _session.by_slot(told[o])
		if p and p.crew == crew:
			out.append_array(told.slice(o, o + 26))
	return out


## Only when someone plays on the server's own machine.
func draw(dt: float) -> void:
	var frac := Engine.get_physics_interpolation_fraction()
	var at := _now - 1.0 + frac
	for p in _session.players.values():
		if p.is_local:
			p.draw_local(at, frac, dt)
		else:
			p.draw_remote(at, false, _session.local != null and hidden(_session.local, p))
