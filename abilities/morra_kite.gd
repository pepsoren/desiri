extends "res://abilities/ability.gd"
## Morra's kite: always in the air, no key. The server alone moves it and says what it does; everyone
## else draws it from what they are told. It is one Thing: `pos` is the middle of the cloth and `extra`
## says what state it is in.

const Kit := preload("res://abilities/kit.gd")
const Things := preload("res://abilities/things.gd")
const Track := preload("res://net/track.gd")
const Shape := preload("res://abilities/shape.gd")
const Wire := preload("res://net/wire.gd")
const Above := preload("res://abilities/morra_sky.gd")

# modes
const FULL := 0
const SMALL := 1
const FOLDED := 2
const UNFURL := 3
const DOWN := 4

const HEALTH := 250
const ULT_HEALTH := 500
const HIGH := 6.0 # metres over the floor under it
const FULL_CLEAR := 6.5
const SMALL_CLEAR := 4.5
const UNDER := 0.6 # under a low roof, this far below it
const FOLD_HIGH := 3.0
const WIDTH := 1.2 # the outer two of the three rays
const SPEED := 3.0
const HURRY := 6.0
const BEHIND := 12.0 # metres of path before it hurries
const REEL := 12.0
const UNFURL_TICKS := 60
const DOWN_TICKS := 600
const CHARGE_TICKS := 600
const FOLD_LOSES := 180
const STAKED_TICKS := 600
const CIRCLE := 4.0
const SMALL_CIRCLE := 2.5
const ULT_CIRCLE := 9.0
const HEAL := 20.0 # per second
const ULT_HEAL := 35.0
const ULT_SHELTER := 0.85
const GROW := 15 # ticks of open air before it opens out again, so roof edges do not make it flicker
const EASE := 0.12 # share of the way up or down per tick: most of it within half a second
const EASE_MOST := 0.1 # metres per tick
const CRUMB := 0.5 # metres between the points of her path
const NEAR := 1.2 # metres: her path closing on itself is cut short
const JUMPED := 2.0 # metres in a tick that nobody walks: it goes with them
const FOREVER := 30000


class State:
	var thing: Things.Thing
	var crumbs := PackedVector3Array() # floor points still to fly over, the next one first
	var at := Vector3.ZERO # the floor point of her path it is over
	var floor := 0.0 # the floor under it
	var y := 0.0 # its height
	var heading := Vector3.FORWARD
	var size := FULL # by the ceiling: FULL, SMALL or FOLDED
	var open_for := 0
	var charge := 0
	var spare := 0.0 # of a tick of charge
	var folded := 0
	var unfurl := 0
	var down := 0
	var life := -1
	var feet := Vector3.ZERO
	var ult := false
	var saved := HEALTH
	var held := false
	# staked
	var peg: Things.Thing
	var until := 0
	var reeling := false
	var walked := PackedVector3Array() # her path since the peg went in
	var trail := PackedVector3Array() # the peg's, on the cart
	var cut := false # they were taken away from it: the path back is broken


func _init() -> void:
	passive = true
	thing_target = true


static func state(p: Node) -> State:
	if not p.has_meta("morra_kite"):
		p.set_meta("morra_kite", State.new())
	return p.get_meta("morra_kite")


## Her kite as this machine knows it, null if there is none.
static func kite(things: Things, owner: int, tick: int) -> Things.Thing:
	return things.of(owner, Kit.MOVE, tick)


## The health of an unhurt one.
static func whole(p: Node) -> int:
	return HEALTH + p.kit.mods.sturdy()


static func mode(t: Things.Thing) -> int:
	return t.extra & 7


static func is_ult(t: Things.Thing) -> bool:
	return t.extra & 8 != 0


static func is_staked(t: Things.Thing) -> bool:
	return t.extra & 16 != 0


static func is_reeling(t: Things.Thing) -> bool:
	return t.extra & 32 != 0


## Ticks of power built up (0 to 600), or left until it returns when it is down.
static func count(t: Things.Thing) -> int:
	return (t.extra >> 7) * 2


## The healing circle it has in this state, 0 for none.
static func circle(t: Things.Thing) -> float:
	match mode(t):
		FULL:
			return ULT_CIRCLE if is_ult(t) else CIRCLE
		SMALL:
			return SMALL_CIRCLE
	return 0.0


# ---- the flight, on the server

func serve(server: RefCounted, p: Node) -> void:
	var now: int = server.now()
	var st := state(p)
	var things: Things = p.things
	var feet: Vector3 = p.global_position
	var lost: bool = not st.thing or st.thing.gone <= now or not things.all.has(st.thing)
	if not p.alive: # she dies: peg and kite go at once
		_end(st.thing, now)
		_end(things.of(p.slot, Kit.ONE, now), now)
		st.thing = null
		st.peg = null
		st.charge = 0
		st.down = 0
		return
	if lost or st.life != p.life:
		st.charge = 0
		st.down = 0
		_arrive(p, st, now, false)
	elif feet.distance_to(st.feet) > JUMPED and st.down == 0: # taken somewhere at once
		if st.peg != null and not st.reeling: # pegged, it stays where it is
			st.walked = PackedVector3Array([_floor_point(feet)])
			st.cut = true
		else:
			if st.reeling:
				_end(things.of(p.slot, Kit.ONE, now), now)
			_arrive(p, st, now, true)
	st.feet = feet
	st.life = p.life
	var under := _floor_point(feet)
	var peg := _peg(server, p, st, now)
	var t := st.thing
	if st.down > 0:
		_fall(p, st, now)
		return
	if t.health <= 0 or peg and peg.health <= 0:
		_shot_down(p, st, now)
		return

	var ult: bool = p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE
	if ult and not st.ult:
		st.saved = t.health
		t.health = ULT_HEALTH
	elif st.ult and not ult:
		t.health = mini(st.saved, whole(p))
	st.ult = ult

	var held: bool = p.kit.phase[Kit.TWO] == Phase.WINDUP or p.kit.phase[Kit.TWO] == Phase.ACTIVE
	if st.held and not held:
		st.crumbs.clear() # she has ridden up to it: the old path is behind her
	st.held = held
	if held and p.kit.memory[0] == 1 and p.kit.phase[Kit.TWO] == Phase.ACTIVE and not p.pulled(): # it carries her
		st.at = Vector3(feet.x, under.y, feet.z)
		st.floor = under.y
		st.y = feet.y + 1.0 + p.hero.body_height # Ride.BELOW
	if not held: # while she is on her way up to it, it stands still
		_fly(st, under, things, now, p.kit.mods.card("fast_kite"))

	if st.unfurl > 0:
		st.unfurl -= 1
	elif st.size == FULL:
		st.spare += CHARGE_TICKS / float(CHARGE_TICKS - p.kit.mods.card_ticks("quick_charge")) - 1.0
		st.charge = mini(st.charge + 1 + int(st.spare), CHARGE_TICKS)
		st.spare -= int(st.spare)
	if st.size == FOLDED:
		st.folded += 1
		if st.folded >= FOLD_LOSES:
			st.charge = 0
	else:
		st.folded = 0

	_tell(st, now, UNFURL if st.unfurl > 0 and st.size != FOLDED else st.size, st.charge)
	_heal(server, p, st, now)


## A new one over her, unfurling. `kept`: it only moved with her, so it is as hurt as it was.
func _arrive(p: Node, st: State, now: int, kept: bool) -> void:
	var health: int = st.thing.health if kept and st.thing else whole(p)
	_end(st.thing, now)
	var under := _floor_point(p.global_position)
	st.at = under
	st.floor = under.y
	st.crumbs.clear()
	st.heading = Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	st.unfurl = UNFURL_TICKS
	st.folded = 0
	st.held = false
	st.peg = null
	st.reeling = false
	if not kept:
		st.ult = false
	var clear := _clear(under.x, under.z, st.floor, st.heading)
	st.size = size_for(clear)
	st.open_for = 0
	st.y = st.floor + _height(clear)
	st.thing = p.things.add(p, slot, Vector3(under.x, st.y, under.z), now, now + p.things.notice, now + FOREVER, health)
	st.thing.track = Track.new()


static func _end(t: Things.Thing, now: int) -> void:
	if t and t.gone > now:
		t.gone = now
		t.changed = now


static func _floor_point(feet: Vector3) -> Vector3:
	return Vector3(feet.x, Above.floor_below(feet.x, feet.z, feet.y + 0.3), feet.z)


static func size_for(clear: float) -> int:
	return FULL if clear >= FULL_CLEAR else (SMALL if clear >= SMALL_CLEAR else FOLDED)


static func _height(clear: float) -> float:
	if clear >= FULL_CLEAR:
		return HIGH
	if clear >= SMALL_CLEAR:
		return clear - UNDER
	return maxf(0.5, minf(clear - 0.4, FOLD_HIGH))


## The lowest of three rays across its width. A side ray with a wall between says nothing.
static func _clear(x: float, z: float, floor: float, heading: Vector3) -> float:
	var out := Above.clear_above(x, z, floor)
	var side := Vector3(-heading.z, 0, heading.x).normalized() * WIDTH
	var middle := Vector3(x, floor + 1.5, z)
	for way: Vector3 in [side, -side]:
		if not Above.blocked(middle, middle + way):
			out = minf(out, Above.clear_above(x + way.x, z + way.z, floor))
	return out


## Adds where she is to a path, cutting off any loop she has just closed.
static func _walked(path: PackedVector3Array, under: Vector3) -> PackedVector3Array:
	if path and path[path.size() - 1].distance_to(under) < CRUMB:
		return path
	for i in path.size() - 3:
		if path[i].distance_to(under) < NEAR and _clear_way(path[i], under):
			path.resize(i + 1)
			break
	path.append(under)
	return path


static func _clear_way(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < 1.0 and not Above.blocked(a + Vector3(0, 1.5, 0), b + Vector3(0, 1.5, 0))


func _fly(st: State, under: Vector3, things: Things, now: int, faster := 0.0) -> void:
	var staked := st.peg != null and not st.reeling
	var goal := under
	if staked:
		var on_floor := Vector3(st.peg.pos.x, Above.floor_below(st.peg.pos.x, st.peg.pos.z, st.peg.pos.y + 0.3), st.peg.pos.z)
		goal = on_floor
		st.walked = _walked(st.walked, under)
		if st.trail.is_empty() or st.trail[st.trail.size() - 1].distance_to(on_floor) >= CRUMB:
			st.trail.append(on_floor)
			st.crumbs.append(on_floor)
	elif st.at.distance_to(under) < NEAR and _clear_way(st.at, under):
		st.crumbs = PackedVector3Array([under])
	else:
		st.crumbs = _walked(st.crumbs, under)

	var behind := 0.0
	var from := st.at
	for c in st.crumbs:
		behind += from.distance_to(c)
		from = c
	var pace := REEL if st.reeling else (HURRY if staked or behind > BEHIND else SPEED * (1.0 + faster / 100.0))
	var step := pace / TICKS
	var was := st.at
	while step > 0.0 and st.crumbs:
		var d := st.at.distance_to(st.crumbs[0])
		if d > step:
			st.at = st.at.move_toward(st.crumbs[0], step)
			step = 0.0
		else:
			st.at = st.crumbs[0]
			st.crumbs.remove_at(0)
			step -= d
	if step > 0.0:
		st.at = st.at.move_toward(goal, step)
	var moved := st.at - was
	moved.y = 0
	if moved.length() > 0.01:
		st.heading = moved.normalized()

	st.floor = Above.floor_below(st.at.x, st.at.z, st.at.y + 0.6)
	var clear := _clear(st.at.x, st.at.z, st.floor, st.heading)
	var want := size_for(clear)
	if want >= st.size:
		st.size = want
		st.open_for = 0
	else:
		st.open_for += 1
		if st.open_for >= GROW:
			st.size = want
			st.open_for = 0

	# come down before a low roof, not in it
	var target := st.floor + _height(clear)
	var ahead := st.at
	var left := pace * 0.5
	var next := 0
	while left > 0.0:
		var to := st.crumbs[next] if next < st.crumbs.size() else goal
		var d := minf(minf(ahead.distance_to(to), left), 0.75)
		if d < 0.01:
			if next >= st.crumbs.size():
				break
			next += 1
			continue
		ahead = ahead.move_toward(to, d)
		left -= d
		var floor := Above.floor_below(ahead.x, ahead.z, ahead.y + 0.6)
		var roof := _clear(ahead.x, ahead.z, floor, st.heading)
		if roof < FULL_CLEAR:
			target = minf(target, floor + _height(roof))
	st.y += clampf((target - st.y) * EASE, -EASE_MOST, EASE_MOST)

	if st.reeling and st.crumbs.is_empty() and st.at.distance_to(under) < 1.0:
		st.reeling = false
		if st.peg: # back: the wait for the next one starts now
			things.crack(st.peg, now)
			st.peg = null


## Her peg: it rides the cart, and the kite is reeled in when its time is up or Q is pressed again.
func _peg(server: RefCounted, p: Node, st: State, now: int) -> Things.Thing:
	var peg: Things.Thing = p.things.of(p.slot, Kit.ONE, now)
	if not peg or peg.gone <= now + p.things.notice: # none, or on its way out
		st.peg = null
		st.reeling = false
		return null
	if peg.extra & 1 and p.cart.is_here():
		peg.pos = Wire.round_pos(p.cart.at(now) * (peg.get_meta("offset") as Vector3))
		peg.changed = now
		peg.track.put(now, peg.pos, 0.0, 0.0, true, 0)
	if now < peg.lands:
		return peg
	if st.peg != peg:
		st.peg = peg
		st.until = peg.lands + STAKED_TICKS + p.kit.mods.card_ticks("long_stake")
		st.walked = PackedVector3Array([_floor_point(p.global_position)])
		st.trail = PackedVector3Array()
		st.cut = false
		p.set_meta("morra_reel", false)
		server.acted.emit({ability = "staked", player = p.id, tick = now, at = peg.pos, cart = peg.extra & 1})
	if not st.reeling and (now >= st.until or p.get_meta("morra_reel", false)):
		st.reeling = true
		peg.extra |= 2
		peg.changed = now
		st.crumbs = _way_back(st)
		server.acted.emit({ability = "reel", player = p.id, tick = now})
		if st.cut and not _clear_way(st.at, st.walked[st.walked.size() - 1]): # no way back to fly: it comes to them
			p.things.crack(peg, now)
			_arrive(p, st, now, true)
			return null
	return peg


## The shortest way back to her that she has walked: the latest stretch of it that can be flown straight to.
static func _way_back(st: State) -> PackedVector3Array:
	for i in range(st.walked.size() - 1, -1, -1):
		if _clear_way(st.at, st.walked[i]):
			return st.walked.slice(i)
	var out := st.trail.duplicate()
	out.reverse()
	out.append_array(st.walked)
	return out


func _shot_down(p: Node, st: State, now: int) -> void:
	st.thing.health = 0
	st.down = DOWN_TICKS - p.kit.mods.card_ticks("quick_mend")
	st.charge = 0
	st.ult = false
	st.held = false
	st.reeling = false
	st.peg = null
	var peg: Things.Thing = p.things.of(p.slot, Kit.ONE, now)
	if peg:
		p.things.crack(peg, now)
	st.thing.set_meta("sheltered", {})
	_tell(st, now, DOWN, st.down)


## Cloth on its way to the ground; after ten seconds it comes back over her.
func _fall(p: Node, st: State, now: int) -> void:
	st.down -= 1
	if st.down <= 0:
		_arrive(p, st, now, false)
		_tell(st, now, UNFURL if st.size != FOLDED else FOLDED, 0)
		return
	st.floor = Above.floor_below(st.at.x, st.at.z, st.y)
	st.y = maxf(st.floor + 0.2, st.y - 7.0 / TICKS)
	_tell(st, now, DOWN, st.down)


func _tell(st: State, now: int, how: int, value: int) -> void:
	var t := st.thing
	t.pos = Wire.round_pos(Vector3(st.at.x, st.y, st.at.z))
	t.extra = how | int(st.ult) << 3 | int(st.peg != null) << 4 | int(st.reeling) << 5 | int(st.held) << 6 | mini(511, ceili(value / 2.0)) << 7
	t.changed = now
	t.gone = now + FOREVER
	t.track.put(now, t.pos, 0.0, 0.0, true, 0, t.extra & 15)


func _heal(server: RefCounted, p: Node, st: State, now: int) -> void:
	var t := st.thing
	var sheltered := {}
	var radius := circle(t)
	if radius > 0.0:
		var spot := Vector3(t.pos.x, st.floor, t.pos.z)
		for q: Node in server.session().players.values():
			if q.crew != p.crew or not q.alive or q.global_position.distance_to(spot) > radius:
				continue
			if not reaches(p.things, t.pos, q.global_position + Vector3(0, q.hero.eye, 0), now):
				continue
			server.healing.offer(q, ULT_HEAL if st.ult else HEAL, p)
			if st.ult:
				sheltered[q.id] = true
	t.set_meta("sheltered", sheltered)


## Nothing solid between the kite and a head: no wall, roof, tunnel door or bell.
static func reaches(things: Things, from: Vector3, head: Vector3, tick: int) -> bool:
	if Above.blocked(from, head):
		return false
	for wall in things.walls(tick):
		if Shape.cross_bell(from, head, wall.pos, wall.ability.thing_radius, wall.ability.thing_height) >= 0.0:
			return false
	return true


# ---- what others ask of its Thing

func shelters(thing: RefCounted, p: Node, _tick: int) -> float:
	return ULT_SHELTER if (thing.get_meta("sheltered", {}) as Dictionary).has(p.id) else 1.0


func thing_shape(thing: RefCounted, tick: float) -> Dictionary:
	if not thing.track or not thing.track.sample(tick):
		return {}
	var how: int = thing.track.act & 7
	var size := Vector2(1.2, 1.4) # radius, height
	match how:
		DOWN:
			return {}
		FOLDED:
			size = Vector2(0.45, 0.6)
		SMALL, UNFURL:
			size = Vector2(0.95, 1.1)
		FULL:
			if thing.track.act & 8:
				size = Vector2(1.8, 2.0)
	return {centre = thing.track.pos, radius = size.x, height = size.y}


## It does not go when it is shot down: it lies there as cloth until it comes back.
func thing_broke(_things: RefCounted, _thing: RefCounted, _now: int) -> void:
	pass


func thing_heard(thing: RefCounted, tick: int) -> void:
	if not thing.track:
		thing.track = Track.new()
	thing.track.put(tick, thing.pos, 0.0, 0.0, true, 0, thing.extra & 15)


## Its hum, and the big one opening: ui/ears.gd.
func thing_sounds(thing: RefCounted, _tick: float) -> Array:
	if thing.extra & 7 == DOWN:
		return [["kite_snap", "snap", false]]
	if not is_ult(thing) and thing.extra & 7 == UNFURL:
		return [["kite_up", "up", false]]
	return []
