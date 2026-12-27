extends RefCounted
## What abilities put in the world: bells, sound waves. The server makes them and tells everyone in the
## snapshots; every change is told NOTICE ticks before it counts, so each machine can apply it to its own
## player on exactly the same command as the server does.

const Shape := preload("res://abilities/shape.gd")
const Wire := preload("res://net/wire.gd")

const NOTICE := 12 # ticks: covers a one-way trip of 200 ms
const REPEAT := 10 # ticks between repeats of something that has not changed
const KEEP := 60 # ticks it is remembered after it has gone, for commands that arrive late
const BYTES := 18
const Track := preload("res://net/track.gd")


class Thing:
	var id := 0
	var hero := 0 # index
	var slot := 0 # of the ability
	var owner := 0 # slot of the player
	var crew := 0
	var pos := Vector3.ZERO # on the floor
	var born := 0
	var lands := 0 # tick from which it counts
	var gone := 0 # tick from which it no longer does. Before `lands`: called off
	var health := 0
	var changed := 0
	var extra := 0 # 16 bits that are sent along; what they mean is up to the ability
	var ability: RefCounted
	var mark := -1 # server only, never sent: for the ability
	var landed := false # server only: on_lands has been called
	var track: Track # where it was, for things that move and can be shot: kept by its ability
	var ride: Array = [] # where on the cart it sits, for one that rides it: kept by its ability

	func stands(tick: int) -> bool:
		return tick >= lands and tick < gone


var all: Array[Thing] = []
## The solid cart, see sim/cart.gd: a wall that moves, for everything abilities do.
var cart: RefCounted:
	get:
		return _session.cart
var notice := NOTICE ## Tests lower it to prove they notice.
var _session: Node
var _next := 0


func _init(session: Node) -> void:
	_session = session


# ---- server

func add(p: Node, slot: int, pos: Vector3, now: int, lands: int, gone: int, health := 0) -> Thing:
	var t := Thing.new()
	for i in 256: # one that lasts long keeps its number
		if not all.any(func(o: Thing) -> bool: return o.id == _next):
			break
		_next = (_next + 1) % 256
	t.id = _next
	_next = (_next + 1) % 256
	t.hero = p.hero.index
	t.slot = slot
	t.owner = p.slot
	t.crew = p.crew
	t.pos = Wire.round_pos(pos)
	t.born = now
	t.lands = lands
	t.gone = gone
	t.health = health
	t.changed = now
	t.ability = p.hero.abilities[slot]
	all.append(t)
	return t


## Calls it off before it has landed.
func cancel(t: Thing, now: int) -> void:
	if t and now < t.lands:
		t.gone = mini(t.gone, now)
		t.changed = now


## Breaks it: a moment later it is gone.
func crack(t: Thing, now: int) -> void:
	if t.gone > now + notice:
		t.gone = now + notice
		t.changed = now


func hurt(t: Thing, amount: int, now: int) -> void:
	if not t.stands(now) or t.health <= 0:
		return
	t.health = maxi(0, t.health - amount)
	t.changed = now
	if t.health == 0:
		t.ability.thing_broke(self, t, now)


## Sets what is sent along, and tells everyone if it is news.
func set_extra(t: Thing, extra: int, now: int) -> void:
	if t.extra != extra:
		t.extra = extra
		t.changed = now


func move(t: Thing, pos: Vector3, now: int) -> void:
	t.pos = Wire.round_pos(pos)
	t.changed = now


## Gone at once, without the notice: picked up or moved by its owner.
func remove(t: Thing, now: int) -> void:
	if t.gone > now:
		t.gone = now
		t.lands = mini(t.lands, now)
		t.changed = now


## Whoever owned them has left or changed hero, or with -1 a new round begins.
func clear(owner := -1, now := 0) -> void:
	for t in all:
		if (owner < 0 or t.owner == owner) and t.gone > now:
			t.gone = now
			t.changed = now


## Server, every tick: whatever has just begun to count.
func land(server: RefCounted, now: int) -> void:
	for t in all.duplicate():
		if not t.landed and now >= t.lands and t.gone > t.lands:
			t.landed = true
			t.ability.on_lands(server, t)


func prune(now: int) -> void:
	if all:
		all = all.filter(func(t: Thing) -> bool: return now < t.gone + KEEP)


# ---- asked by anyone

## The newest one from this player's ability that has not gone by `tick`.
func of(owner: int, slot: int, tick: int) -> Thing:
	for i in range(all.size() - 1, -1, -1):
		if all[i].owner == owner and all[i].slot == slot and tick < all[i].gone:
			return all[i]
	return null


func walls(tick: int) -> Array[Thing]:
	var out: Array[Thing] = []
	for t in all:
		if t.ability.thing_solid and t.stands(tick):
			out.append(t)
	return out


## The standing bell that `feet` are under, or null.
func over(feet: Vector3, tick: int) -> Thing:
	for t in walls(tick):
		if Shape.inside(feet, t.pos, t.ability.thing_radius, t.ability.thing_height):
			return t
	return null


## The first screen of the other crew than `crew` met along from->to: [metres, Thing], or [INF, null].
## It stands by the tick of the command, like a bell; one that rides the cart is where the cart was at `picture`.
func screen(crew: int, from: Vector3, to: Vector3, tick: int, picture: float) -> Array:
	var out := [INF, null]
	for t in all:
		if t.crew != crew and t.ability.thing_screen and t.stands(tick):
			var d: float = t.ability.screen_hit(t, from, to, cart, picture)
			if d >= 0.0 and d < out[0]:
				out = [d, t]
	return out


## Health `p` has on top of full at `tick`.
func extra_health(p: Node, tick: int) -> int:
	var out := 0
	for t in all:
		out += t.ability.extra_health(t, p, tick)
	return out


## Whether something here keeps a slow from working on someone whose feet are at `feet`.
func frees_slow(feet: Vector3, tick: int) -> bool:
	for t in all:
		if t.ability.frees_slow(t, feet, tick):
			return true
	return false


func touch(p: Node, c: RefCounted, last: int) -> void:
	for t in all:
		t.ability.touch(t, p, c, last)


## The things that `crew` can hit at `tick`: the other crew's, as a rule (Ability.thing_foe).
func targets(crew: int, tick: int) -> Array[Thing]:
	var out: Array[Thing] = []
	for t in all:
		if t.ability.thing_target and t.ability.thing_foe(t) == crew and t.health > 0 and t.stands(tick):
			out.append(t)
	return out


## Metres along from->to at which a Thing of shape `s` (Ability.thing_shape) is met, or -1.
static func meets(from: Vector3, to: Vector3, s: Dictionary) -> float:
	return Shape.cylinder(from, to, s.centre, s.radius, s.height) if s else -1.0


# ---- packing

## `crew` 0 or 1: only that crew's things, see net/veil.gd.
func write(now: int, crew := -1) -> PackedByteArray:
	var out := PackedByteArray([0])
	for t in all:
		if now - t.changed >= NOTICE and (now + t.id) % REPEAT != 0 or crew >= 0 and t.crew != crew:
			continue
		if out[0] == 255:
			break
		var o := out.size()
		out[0] += 1
		out.resize(o + BYTES)
		out[o] = t.id
		out[o + 1] = t.hero << 4 | t.slot << 1 | t.crew
		out[o + 2] = t.owner
		out[o + 3] = mini(255, now - t.born)
		for i in 3:
			out.encode_s16(o + 4 + i * 2, clampi(roundi(t.pos[i] / Wire.POS_STEP), -32768, 32767))
		out.encode_s16(o + 10, clampi(t.lands - now, -32768, 32767))
		out.encode_s16(o + 12, clampi(t.gone - now, -32768, 32767))
		out.encode_u16(o + 14, clampi(t.health, 0, 65535))
		out.encode_u16(o + 16, t.extra & 0xFFFF)
	return out


## Returns where the block ends, or -1 if it makes no sense.
func read(b: PackedByteArray, o: int, tick: int, latest: bool, heroes: Array) -> int:
	if o >= b.size() or o + 1 + b[o] * BYTES > b.size():
		return -1
	var end := o + 1 + b[o] * BYTES
	o += 1
	while o < end:
		var hero := b[o + 1] >> 4
		var slot := b[o + 1] >> 1 & 7
		if latest and hero < heroes.size() and slot < 6 and heroes[hero].abilities[slot]:
			var t: Thing = null
			for known in all:
				if known.id == b[o]:
					t = known
			if not t:
				t = Thing.new()
				t.id = b[o]
				all.append(t)
			t.hero = hero
			t.slot = slot
			t.crew = b[o + 1] & 1
			t.owner = b[o + 2]
			t.born = tick - b[o + 3]
			t.pos = Vector3(b.decode_s16(o + 4), b.decode_s16(o + 6), b.decode_s16(o + 8)) * Wire.POS_STEP
			t.lands = tick + b.decode_s16(o + 10)
			t.gone = tick + b.decode_s16(o + 12)
			t.health = b.decode_u16(o + 14)
			t.ability = heroes[hero].abilities[slot]
			t.extra = b.decode_u16(o + 16)
			t.ability.thing_heard(t, tick)
		o += BYTES
	return end
