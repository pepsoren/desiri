extends RefCounted
## What one player's items and cards do to their own kit. Abilities are shared by everyone who plays that hero,
## so nothing here ever writes to one: the code asks this instead of reading the plain number. With nothing
## owned every answer is the plain number.
##
## What is owned is part of the predicted state (write/read, inside Kit.save). A change is announced ahead of
## time like everything in things.gd: plan() names the command it counts from, and both machines
## apply it on exactly that one.

const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")
const Phase := preload("res://abilities/ability.gd").Phase

const BYTES := Items.SLOTS + 4 # one byte a slot, three of cards, one of the attack speed still owed
const TICKS := 60
const LONG_WAIT := 120 # ticks: shorter pauses are part of the ability, not a wait
const MOST_OFF := 0.25 # of a wait, whatever is added up
const ULTIMATE := 5 # kit slots
const RING := 2
const DROP := 3
const REEL := 3
const START_RUN := 120 # ticks Running Start lasts
const KEEP := 300 # ticks a plan is remembered, for commands that are run again

var items := Items.none() # one code a slot, see items.gd
var cards := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]) # points on each of the hero's cards
var owed := 0 # hundredths of a tick that attack speed has not yet taken off, part of the predicted state

var _hero := ""
var _plain := 0 # that hero's own health
var _plans: Array = [] # [tick, items, cards], oldest first
var _item := {} # key -> its number at the owned level
var _card := {} # key -> its number for its points
var _off := {} # slot -> ticks a card takes off its wait
var _more := {} # slot -> ticks a card makes it last longer
var _cut := [0, 0, 0] # server: until when each level of Salt works on this player
var _chalk := 0 # server: until when Chalk works
var _matches := 0 # and Matches


func set_hero(h: RefCounted) -> void:
	_plain = h.health
	if h.key != _hero:
		_hero = h.key
		cards.fill(0)
		_plans.clear() # those were for the other hero's cards
	_work_out()


## Owns exactly this from now on.
func own(new_items: PackedByteArray, new_cards: PackedByteArray) -> void:
	if new_items == items and new_cards == cards:
		return
	items = new_items.duplicate()
	items.resize(Items.SLOTS)
	cards = new_cards.duplicate()
	owed = 0
	_work_out()


## Owns this from command `tick` on.
func plan(tick: int, new_items: PackedByteArray, new_cards: PackedByteArray) -> void:
	_plans = _plans.filter(func(q: Array) -> bool: return q[0] > tick - KEEP and q[0] != tick)
	_plans.append([tick, new_items.duplicate(), new_cards.duplicate()])
	_plans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Every command: `last` is the one before it.
func follow(last: int, tick: int) -> void:
	for q: Array in _plans:
		if q[0] > last and q[0] <= tick:
			own(q[1], q[2])


func forget() -> void:
	_plans.clear()
	_cut = [0, 0, 0]
	_chalk = 0
	_matches = 0


func _work_out() -> void:
	_item.clear()
	_card.clear()
	_off.clear()
	_more.clear()
	for has in items:
		var at := Items.item(has)
		if at:
			_item[at.key] = float(at.steps[Items.level_of(has) - 1])
	var list := Cards.list(_hero)
	for i in list.size():
		if cards[i] > 0:
			var card: Dictionary = list[i]
			_card[card.key] = card.step * cards[i]
			if card.has("wait"):
				_off[card.wait] = roundi(card.step * cards[i] * TICKS)
			if card.has("active"):
				_more[card.active] = roundi(card.step * cards[i] * TICKS)


# ---- asked by the rest of the code

## The number of a card for the points on it, in the card's own unit. 0 without it.
func card(key: String) -> float:
	return _card.get(key, 0.0)


## The same in ticks, for cards that count seconds.
func card_ticks(key: String) -> int:
	return roundi(card(key) * TICKS) if _card.has(key) else 0


func item(key: String) -> float:
	return _item.get(key, 0.0)


func _share(key: String) -> float:
	return _item.get(key, 0.0) / 100.0


## Ticks an ability takes to be ready again.
func wait(a: RefCounted) -> int:
	if a.wait < LONG_WAIT or _off.is_empty() and not _item.has("watch"):
		return a.wait
	var left: float = (a.wait - _off.get(a.slot, 0)) * (1.0 - _share("watch"))
	return roundi(maxf(left, a.wait * (1.0 - MOST_OFF)))


## Ticks an ability lasts at most.
func active(a: RefCounted) -> int:
	return a.active + _more.get(a.slot, 0)


## Charge it takes.
func cost(a: RefCounted) -> int:
	return roundi(a.cost * (1.0 - _share("battery"))) if a.cost > 0 else 0


## Charge at which the ultimate is full.
func charge_full(hero: RefCounted) -> int:
	return roundi(hero.charge * (1.0 - _share("battery")))


## Share of normal speed on the ground. In the air everyone is as fast as ever, so no jump reaches further.
func run(kit: RefCounted) -> float:
	var out := 1.0 + _share("pack")
	if _card.is_empty():
		return out
	var more := 0.0
	if _card.has("ring_walk") and kit.phase[RING] == Phase.ACTIVE:
		more += card("ring_walk")
	if _card.has("light_back") and kit.phase[DROP] == Phase.ACTIVE:
		more += card("light_back")
	if _card.has("up_and_out") and kit.hole_rest > 0:
		more += card("up_and_out")
	if _card.has("running_start") and kit.phase[REEL] == Phase.WAITING \
			and wait(kit.hero.abilities[REEL]) - kit.left[REEL] < START_RUN:
		more += card("running_start")
	return out + more / 100.0


## Share of extra attacks from items.
func haste() -> float:
	return _share("oil")


func reload(gun: RefCounted) -> int:
	return roundi(gun.reload_ticks * (1.0 - card("fast_hands") / 100.0))


## Ticks a slow, a hold or a stagger of `ticks` lasts on this player.
func held_for(ticks: int) -> int:
	return maxi(1, roundi(ticks * (1.0 - _share("hobnails"))))


## Share of extra charge for what the ring or the bell stops.
func loud() -> float:
	return 1.0 + card("loud") / 100.0


## Extra health on top of the hero's own.
func stew() -> int:
	return roundi(_plain * _share("stew"))


# ---- server only

## Salt of that strength has got into them. Of several the strongest counts.
func salted(percent: float, now: int) -> void:
	var level := Items.ALL[Items.find("salt")].steps.find(int(percent)) as int
	if level >= 0:
		_cut[level] = now + Items.SALT_TICKS


## The share of healing they lose now.
func cut(now: int) -> float:
	for level in [2, 1, 0]:
		if _cut[level] > now:
			return Items.ALL[Items.find("salt")].steps[level] / 100.0
	return 0.0


## Share of any healing from an ability or an item that works on them. `from`: the mods of whoever is healing
## them, if that is somebody else.
func healed(now: int, from: RefCounted = null) -> float:
	var more := 1.0 + _share("bandage")
	if from and from != self:
		more *= 1.0 + from._share("ladle")
	return minf(more, 1.0 + Items.HEALED_MOST) * (1.0 - cut(now))


## A takedown of theirs, for Chalk.
func took_down(now: int) -> void:
	_chalk = now + Items.AFTER_TICKS


## They have just come out of a tunnel room of their own, for Matches.
func came_out(now: int) -> void:
	_matches = now + Items.AFTER_TICKS


## Share of damage they do to people, with `weapon` or an ability.
func hurts(weapon: bool, now: int) -> float:
	var more := _share("whetstone" if weapon else "fuse")
	if _chalk > now:
		more += _share("chalk")
	if _matches > now:
		more += _share("matches")
	return 1.0 + minf(more, Items.DAMAGE_MOST)


## Share of damage that reaches them. `low`: they are badly hurt already.
func taken(weapon: bool, low: bool) -> float:
	var less := _share("plate" if weapon else "coat")
	if low:
		less += _share("tourniquet")
	return 1.0 - minf(less, Items.ARMOUR_MOST)


## Share of the damage they do to people that comes back to them as health.
func steals(weapon: bool) -> float:
	return _share("hose" if weapon else "cup")


## Health a second from Thermos, at the point or the cart.
func warmth() -> float:
	return _item.get("thermos", 0.0)


## What the hero's cards add to the health of their bell, lamps, kite, shield or mushroom.
func sturdy() -> int:
	return roundi(card("thick_bell") + card("thick_glass") + card("strong_cloth") + card("thick_wall") + card("thick_cap"))


## What an unhurt bell, lamp or kite of that player has, from the plain number.
static func whole(t: RefCounted, plain: int) -> int:
	var owner: Node = Session.by_slot(t.owner)
	return plain + (owner.kit.mods.sturdy() if owner else 0)


## Share of the damage that lamps, kites, pegs and bells take.
func against_things() -> float:
	return 1.0 + _share("crowbar")


# ---- packing

func any() -> bool:
	return not _item.is_empty() or not _card.is_empty()


func write() -> PackedByteArray:
	var b := items.duplicate()
	b.resize(BYTES)
	var bits := 0
	for i in cards.size():
		bits |= cards[i] << i * 3
	var o := Items.SLOTS
	b[o] = bits & 255
	b[o + 1] = bits >> 8 & 255
	b[o + 2] = bits >> 16 & 255
	b[o + 3] = owed
	return b


func read(b: PackedByteArray, o: int) -> void:
	var c := o + Items.SLOTS
	var bits := b[c] | b[c + 1] << 8 | b[c + 2] << 16
	var points := PackedByteArray()
	for i in 8:
		points.append(bits >> i * 3 & 7)
	own(b.slice(o, c), points)
	owed = b[c + 3]
