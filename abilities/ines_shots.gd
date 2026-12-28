extends RefCounted
## Ines's hanging shots and the shots that fly back. Used by the server, which decides, and by
## the owner's machine, which shows its own misses at once and guesses what it may Reel to or Recall.
##
## Every miss is a Thing, a MARK where it stopped. While HANGING it glows and can be used; then it is gone.
## A mark is known by the command that fired it (`born`), which is the same on both machines.

const Gun := preload("res://player/gun.gd")
const Ground := preload("res://abilities/ground.gd")
const Shape := preload("res://abilities/shape.gd")
const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Aim := preload("res://abilities/aim.gd")
const Wire := preload("res://net/wire.gd")

# Thing.extra
const MARK := 0
const FLIGHT := 1 ## `pos` is where it left from
const CAST := 2 ## `pos` is what the flights of the same moment fly to
const KIND := 3
const HANGING := 4
const RECALL := 8 ## drawing its line: it will fly

const LONGER := 4 # from this bit of a mark's extra on: what a card adds to its LIFE, in steps of LONGER_STEP
const LONGER_STEP := 6 # ticks

const SHORT := 0.25 # metres it hangs short of the map
const FAR := 30.0 # and never further along its line than this
const LIFE := 480 # ticks it hangs, 8 s, and see life()
const MOST_HANGING := 6
const LATE := 60 # ticks a mark is kept after its time, for commands that arrive late
const FOREVER := 1 << 20 # ticks: a mark goes only when something takes it
const CHEST := 1.17 # metres above her feet: what the lines go to
const MARK_SLOT := Kit.ONE # whose Things the marks are
const SPAWN_X := 75.5 # behind this and inside SPAWN_Z is a spawn room
const SPAWN_Z := 13.5


## What one machine remembers about one Ines, besides what Things says. Lives on the player's node.
class Memo:
	var recall: Array = [] # born ticks of the shots the winding-up Recall will take
	var reel := -1 # born tick of the shot the winding-up Reel goes to
	var reel_to := Vector3.INF # where her feet go for it
	var flown: Array = [] # positions of what took off in the last step
	var events: Array = [] # owner's machine: [{tick, at}] misses and [{tick, keys}] uses
	var flights: Array = [] # owner's machine, for drawing: {from, to, start, speed, stop}
	var air: Array = [] # server: the shots in flight


static func memo(p: Node) -> Memo:
	if not p.has_meta("ines"):
		p.set_meta("ines", Memo.new())
	return p.get_meta("ines")


# ---- what she has

## Her mark Things that are still there at `tick`, oldest first.
static func live(p: Node, tick: int) -> Array:
	var out := []
	if not p.things:
		return out
	for t: Things.Thing in p.things.all:
		# one that was taken away has `gone` behind it; one that stays has it far ahead
		if t.owner == p.slot and t.hero == p.hero.index and t.extra & KIND == MARK and t.gone > tick + 60:
			out.append(t)
	out.sort_custom(func(a: Things.Thing, b: Things.Thing) -> bool: return a.lands < b.lands)
	return out


## Ticks this mark hangs.
static func life(t: Things.Thing) -> int:
	return LIFE + (t.extra >> LONGER) * LONGER_STEP


## The same for one she fires now, in steps.
static func _longer(p: Node) -> int:
	return p.kit.mods.card_ticks("slow_glow") / LONGER_STEP


## Her misses as of command `tick`, oldest first: [{at, born, hanging}].
## On the owner's own machine what it has done since the last word from the server is added.
static func marks(p: Node, tick: int) -> Array:
	var out := []
	for t: Things.Thing in live(p, tick):
		out.append({"at": t.pos, "born": t.lands, "hanging": t.extra & HANGING != 0, "life": life(t)})
	if p.is_local and Session.client:
		for e: Dictionary in memo(p).events:
			if e.tick <= p.acked or e.tick > tick:
				continue
			if e.has("at"):
				if not out.any(func(s: Dictionary) -> bool: return s.born == e.tick):
					out.append({"at": e.at, "born": e.tick, "hanging": true, "life": LIFE + _longer(p) * LONGER_STEP})
					_trim(out, e.tick)
			else:
				out = out.filter(func(s: Dictionary) -> bool: return not s.born in e.keys)
	for s: Dictionary in out:
		s.hanging = s.hanging and tick >= s.born and tick - s.born < s.life
	return out


## Only the newest six hang.
static func _trim(list: Array, tick: int) -> void:
	var n := 0
	for i in range(list.size() - 1, -1, -1):
		if list[i].hanging and tick - list[i].born < list[i].life:
			n += 1
			if n > MOST_HANGING:
				list[i].hanging = false


static func hanging(p: Node, tick: int) -> Array:
	return marks(p, tick).filter(func(s: Dictionary) -> bool: return s.hanging)


# ---- a shot has been judged

## Where a shot that went from `from` to `to` comes to hang, or INF: it met someone or something of
## theirs, the Ring took it, or it would be in a room where nothing may be put.
static func miss_point(p: Node, from: Vector3, direction: Vector3, to: Vector3, victim: Node, stopped: String, thing: RefCounted) -> Vector3:
	if victim or stopped in ["ring", "magnet"] or stopped == "thing" or stopped == "screen" or stopped == "bell" and thing.crew != p.crew:
		return Vector3.INF
	var far := from.distance_to(to)
	var at := from + direction * (FAR if far > FAR else maxf(0.0, far - SHORT))
	return Vector3.INF if barred(at) else at


## A tunnel room or a base spawn room.
static func barred(at: Vector3) -> bool:
	return MapData.kept(at, SPAWN_X) and (MapData.terrain != null or absf(at.x) < SPAWN_X or absf(at.z) < SPAWN_Z)


## Server: hangs a miss there. Of more than six the oldest goes.
static func add_mark(server: RefCounted, p: Node, born: int, at: Vector3) -> void:
	var now: int = server.now()
	var mark: Things.Thing = p.things.add(p, MARK_SLOT, at, now, born, born + FOREVER)
	mark.extra = MARK | HANGING | _longer(p) << LONGER
	var all := live(p, born)
	var n := 0
	for i in range(all.size() - 1, -1, -1):
		var t: Things.Thing = all[i]
		if t.extra & HANGING and born - t.lands < life(t):
			n += 1
			if n > MOST_HANGING:
				if t.extra & RECALL: # it is on its way out by itself
					t.extra &= ~HANGING
					t.changed = now
				else:
					spend(t, now)


## Server: this mark is used up or over.
static func spend(t: Things.Thing, now: int) -> void:
	t.extra &= ~(HANGING | RECALL)
	t.gone = now
	t.changed = now


## Server, every tick: what has hung its time goes, unless a Recall is drawing its line.
static func fade(p: Node, now: int) -> void:
	for t: Things.Thing in live(p, now):
		if now - t.lands > life(t) + LATE and not t.extra & RECALL:
			spend(t, now)


## The owner's machine: the same, as a guess, until the server has run that command.
static func predict(p: Node, born: int, at: Vector3) -> void:
	_note(p, {"tick": born, "at": Wire.round_pos(at)})


## The owner's machine: these shots are used from command `tick` on.
static func used(p: Node, tick: int, keys: Array) -> void:
	if p.is_local and Session.client:
		_note(p, {"tick": tick, "keys": keys.duplicate()})


static func _note(p: Node, event: Dictionary) -> void:
	var events := memo(p).events
	for i in range(events.size() - 1, -1, -1):
		if events[i].tick == event.tick and events[i].has("at") == event.has("at") or events[i].tick < p.acked - 60:
			events.remove_at(i)
	var i := events.size()
	while i > 0 and events[i - 1].tick > event.tick:
		i -= 1
	events.insert(i, event)


# ---- flying back

## Where a shot leaving `from` for `to` dies on the map: [metres it flies, whether something cut it short].
static func path(p: Node, from: Vector3, to: Vector3) -> float:
	var hit := Ground.ray(p.get_world_3d().direct_space_state, from, to)
	return from.distance_to(hit.position if hit else to)


## Server: these marks' shots take off for her chest, `speed` metres a second. One person takes at most
## `most` of them. They are judged against people as she saw them, like a shot from a gun.
static func volley(server: RefCounted, p: Node, c: RefCounted, from: Array, speed: float, damage: int, most: int, slot: int) -> void:
	var now: int = server.now()
	var to := Wire.round_pos(p.global_position + Vector3(0, CHEST, 0))
	var seen: float = server.seen_by(p, c)
	var hits := {} # id -> times hit by this volley
	var longest := 1
	for at: Vector3 in from:
		var length := path(p, at, to)
		var ticks := ceili(length / speed * 60.0)
		longest = maxi(longest, ticks)
		var thing: Things.Thing = p.things.add(p, slot, at, now, now, now + ticks + 1)
		thing.extra = FLIGHT
		memo(p).air.append({"thing": thing, "from": at, "way": (to - at).normalized(), "length": length, "speed": speed,
				"damage": damage, "debt": slot == Kit.ONE, "most": most, "hits": hits, "start": now, "seen": seen, "ahead": c.tick - now,
				"done": 0.0, "passed": {}, "picture": server.cart_seen(c) - now, "inside": true})
	var aim: Things.Thing = p.things.add(p, slot, to, now, now, now + longest + 1)
	aim.extra = CAST


## Server, every tick: moves her shots on and lets them hit.
static func fly(server: RefCounted, p: Node) -> void:
	var m := memo(p)
	if m.air.is_empty():
		return
	var now: int = server.now()
	var session: Node = server.session()
	for f: Dictionary in m.air.duplicate():
		var thing: Things.Thing = f.thing
		var age: int = now - f.start
		if thing.gone <= now and age * f.speed / 60.0 < f.length: # a new round, or she is someone else now
			m.air.erase(f)
			continue
		if age <= 0:
			continue
		var next := minf(f.length, age * f.speed / 60.0)
		var a: Vector3 = f.from + f.way * f.done
		var b: Vector3 = f.from + f.way * next
		var seen: float = f.seen + age if server.rewind else now - 1.0
		var met := _barrier(session, p, a, b, now + f.ahead, seen, f)
		if met:
			b = a + f.way * met[0]
		for q: Node in session.players.values():
			if q.crew == p.crew or not q.alive or f.passed.has(q.id) or not q.track.sample(seen):
				continue
			if not q.track.alive or q.track.life != q.life or f.hits.get(q.id, 0) >= f.most:
				continue
			if Gun.body_hit(a, b, q.track.pos, q.hero.body_radius, q.hero.body_height) >= 0.0:
				f.passed[q.id] = true
				f.hits[q.id] = f.hits.get(q.id, 0) + 1
				server.damage(q, f.damage, p.id, true)
				if f.debt:
					p.kit.earn(p.kit.mods.card_ticks("old_debts"))
		for t: Things.Thing in session.things.all:
			if not t.ability.thing_target or t.ability.thing_foe(t) != p.crew or not t.stands(now) or f.passed.has(-1000 - t.id):
				continue
			var s: Dictionary = t.ability.thing_shape(t, now)
			if s.is_empty():
				continue
			if Gun.body_hit(a, b, s.centre - Vector3(0, s.height / 2.0, 0), s.radius, s.height) >= 0.0:
				f.passed[-1000 - t.id] = true
				server.hurt_thing(t, f.damage, p)
		if met:
			if met[1] == null: # the cart
				pass
			elif met[1] is Things.Thing:
				if met[1].crew != p.crew:
					server.hurt_thing(met[1], f.damage, p)
			elif met.size() > 2: # taken out of the air
				server.caught(met[1], f.damage, p, a)
			else:
				met[1].kit.earn(f.damage * met[1].hero.charge_per_stopped)
			thing.gone = now
			thing.changed = now
		if met or next >= f.length:
			m.air.erase(f)
		else:
			f.done = next


## The first bell, the cart, or enemy Ring from outside, between `a` and `b`: [metres, Thing, null or player], or [].
## A shot the cart has rolled over still gets out of it.
static func _barrier(session: Node, p: Node, a: Vector3, b: Vector3, tick: int, seen: float, f: Dictionary) -> Array:
	var out := []
	var cart: float = session.cart.blocks(a, b, session.server.now() + f.picture)
	f.inside = f.inside and cart == 0.0
	if cart >= 0.0 and not f.inside:
		out = [cart, null]
	for t: Things.Thing in session.things.walls(tick):
		var d := Shape.cross_bell(a, b, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0 and (not out or d < out[0]):
			out = [d, t]
	var screen: Array = session.things.screen(p.crew, a, b, tick, session.server.now() + f.picture)
	if screen[0] < INF and (not out or screen[0] < out[0]):
		out = [screen[0], screen[1]]
	for q: Node in session.players.values():
		if q.crew == p.crew or q.hero.shield <= 0.0 or not q.track.sample(seen):
			continue
		if q.track.act & Kit.ACT_SHIELD == 0 or not q.track.alive or q.track.life != q.life:
			continue
		var d := Shape.enter_ball(a, b, q.track.pos + Vector3(0, 1.0, 0), q.hero.shield)
		if d >= 0.0 and (not out or d < out[0]):
			out = [d, q]
	var taken := Aim.magnet(session, p.crew, a, b, seen)
	if taken[1] and (not out or taken[0] < out[0]):
		out = [taken[0], taken[1], "magnet"]
	return out


## Server: she has died, and everything of hers goes with her.
static func clear(server: RefCounted, p: Node) -> void:
	memo(p).air.clear()
	p.things.clear(p.slot, server.now())


## The owner's machine, for drawing: its own shots on their way.
static func show_volley(p: Node, tick: int, speed: float) -> void:
	var m := memo(p)
	var to: Vector3 = p.global_position + Vector3(0, CHEST, 0)
	m.flights = m.flights.filter(func(f: Dictionary) -> bool: return f.start > tick - 120 and f.start != tick)
	for at: Vector3 in m.flown:
		m.flights.append({"from": at, "to": to, "start": tick, "speed": speed, "stop": path(p, at, to)})
