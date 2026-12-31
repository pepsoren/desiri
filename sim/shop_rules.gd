extends RefCounted
## Who has how much scrap, owns what and plays which cards. No nodes: main/shop.gd says who may buy now and what
## happened. Why these numbers: CARDS-ITEMS.md.

const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")

const START := 450.0
const TRICKLE := 2.5 # a second of play, for everyone, dead or alive
const PRESENCE := 2.0 # a second more on the point or at the cart
const OBJECTIVE := 150.0 # to each of the crew for a capture or a steal
const DAMAGE := 0.15 # per point of damage done to people
const THINGS := 0.1 # and to lamps, kites, pegs and bells
const HEALED := 0.2 # per point of healing given to others
const STOPPED := 0.1 # per point the ring or the bell stops
const KILL := 35.0
const ASSIST := 25.0
const ROUND_WON := 100.0
const ROUND_LOST := 200.0 # so nobody falls out of reach

const PAY := {"damage": DAMAGE, "things": THINGS, "healed": HEALED, "stopped": STOPPED, "kill": KILL, "assist": ASSIST}

## What a bot of each hero buys, in order; the same name again is its next level. The same list, read for whoever
## sits here, is the shop's one suggested buy. "armour" is Tin plate or Thick coat by what the others hurt with;
## the items in WHEN are passed over while there is nobody for them to work on, and then the last one named takes their
## place among the four. Without one, the last is never bought: there is no slot left for it.
const BUILDS := {
	"sunday": ["stew", "hobnails", "armour", "whetstone", "stew", "armour", "thermos", "whetstone", "stew", "armour", "whetstone", "hobnails", "thermos", "hobnails", "thermos"],
	"ines": ["whetstone", "salt", "whetstone", "armour", "oil", "whetstone", "oil", "armour", "salt", "chalk", "oil", "armour", "salt", "chalk", "chalk"],
	"koshen": ["hose", "whetstone", "stew", "hobnails", "hose", "armour", "whetstone", "stew", "hose", "hobnails", "armour", "whetstone", "stew", "hobnails", "armour"],
	"merjensy": ["ladle", "stew", "armour", "ladle", "battery", "stew", "armour", "ladle", "battery", "stew", "armour", "battery"],
	"morra": ["ladle", "watch", "armour", "ladle", "stew", "watch", "armour", "ladle", "stew", "watch", "armour", "stew"],
	"moda": ["stew", "armour", "whetstone", "hose", "stew", "armour", "whetstone", "hose", "stew", "armour", "whetstone", "hose"],
	"reva": ["whetstone", "salt", "hose", "armour", "whetstone", "oil", "hose", "armour", "whetstone", "salt", "oil", "hose", "armour", "salt", "oil"],
	"azza": ["fuse", "salt", "cup", "stew", "fuse", "watch", "cup", "fuse", "stew", "salt", "watch", "cup", "stew", "salt", "watch"],
	"sella": ["fuse", "oil", "stew", "salt", "fuse", "cup", "oil", "stew", "fuse", "salt", "cup", "oil", "stew", "salt", "cup"],
	"korda": ["whetstone", "armour", "oil", "salt", "whetstone", "stew", "oil", "armour", "whetstone", "salt", "stew", "oil", "armour", "salt", "stew"],
	"anka": ["stew", "armour", "whetstone", "thermos", "stew", "armour", "whetstone", "thermos", "stew", "armour", "whetstone", "thermos"],
	"mender": ["ladle", "stew", "armour", "watch", "ladle", "stew", "armour", "watch", "ladle", "stew", "armour", "watch"],
	"bali": ["whetstone", "stew", "hose", "armour", "whetstone", "stew", "hose", "armour", "whetstone", "stew", "hose", "armour"],
	"lejen": ["whetstone", "stew", "hose", "armour", "whetstone", "watch", "stew", "hose", "armour", "whetstone", "watch", "stew", "hose", "armour"],
}
# who the others have to have for an item to be worth a bot's scrap
const WHEN := {
	"salt": ["merjensy", "morra", "mender"],
	"crowbar": ["korda", "merjensy", "moda", "morra", "sella", "sunday"],
	"hobnails": ["sunday", "koshen", "azza"],
}
const BY_ABILITY := ["azza", "sella", "koshen"] # much of their damage is not their weapon's


class Purse:
	var crew := 0
	var bot := false
	var scrap := 0.0
	var earned := 0.0 # in this match, without the start
	var items := Items.none()
	var fresh: Array[int] = [0, 0, 0, 0] # per slot: paid on this visit for what is in it, comes back whole
	var done: Array = [] # this visit, for undo: [slot, code before, fresh before, what it did to the scrap]
	var sets := {} # hero key -> points, only those that differ from the ready-made one


var purses := {} # id -> Purse
var revision := 0 ## Goes up whenever someone owns something else.


func add(id: int, crew: int, bot: bool) -> void:
	var purse := Purse.new()
	purse.crew = crew
	purse.bot = bot
	# someone who comes in the middle starts level with the others
	var sum := 0.0
	for other: Purse in purses.values():
		sum += other.earned
	purse.earned = sum / purses.size() if purses else 0.0
	purse.scrap = START + purse.earned
	purses[id] = purse
	revision += 1


func remove(id: int) -> void:
	purses.erase(id)
	revision += 1


func new_match() -> void:
	for purse: Purse in purses.values():
		purse.scrap = START
		purse.earned = 0.0
		purse.items = Items.none()
		purse.fresh.fill(0)
		purse.done.clear()
	revision += 1


# ---- scrap

func give(id: int, amount: float) -> void:
	var purse: Purse = purses.get(id)
	if purse and amount > 0.0:
		purse.scrap += amount
		purse.earned += amount


func pay(id: int, kind: String, amount: float) -> void:
	give(id, amount * PAY.get(kind, 0.0))


## Everyone of that crew.
func pay_crew(crew: int, amount: float) -> void:
	for id: int in purses:
		if purses[id].crew == crew:
			give(id, amount)


# ---- buying and selling. Whether they may at all right now is the caller's to know.

## The slot the next level of item `index` would go into, -1 if they cannot have it: full, or no slot free.
static func slot_for(owned: PackedByteArray, index: int) -> int:
	if index < 0 or index >= Items.ALL.size():
		return -1
	var slot := Items.slot_of(owned, index)
	if slot >= 0:
		return slot if Items.level_of(owned[slot]) < Items.LEVELS else -1
	return owned.find(0)


## What the next level of this costs, 0 if it cannot be had.
static func price_after(owned: PackedByteArray, index: int) -> int:
	var slot := slot_for(owned, index)
	return Items.price(index, Items.level_of(owned[slot]) + 1) if slot >= 0 else 0


func next_price(id: int, index: int) -> int:
	var purse: Purse = purses.get(id)
	return price_after(purse.items, index) if purse else 0


func buy(id: int, index: int) -> bool:
	var price := next_price(id, index)
	if price <= 0 or purses[id].scrap < price:
		return false
	var purse: Purse = purses[id]
	var slot := slot_for(purse.items, index)
	purse.done.append([slot, purse.items[slot], purse.fresh[slot], -price])
	purse.items[slot] = Items.code(index, Items.level_of(purse.items[slot]) + 1)
	purse.fresh[slot] += price
	purse.scrap -= price
	revision += 1
	return true


## What selling what is in `slot` would give: all of it for what was bought on this visit, else three quarters.
static func refund_of(owned: int, fresh: int) -> int:
	var paid := Items.worth(owned)
	return mini(fresh, paid) + int((paid - mini(fresh, paid)) * Items.SELL)


func refund(id: int, slot: int) -> int:
	var purse: Purse = purses.get(id)
	if not purse or slot < 0 or slot >= Items.SLOTS or purse.items[slot] == 0:
		return 0
	return refund_of(purse.items[slot], purse.fresh[slot])


func sell(id: int, slot: int) -> bool:
	var back := refund(id, slot)
	if back <= 0:
		return false
	var purse: Purse = purses[id]
	purse.done.append([slot, purse.items[slot], purse.fresh[slot], back])
	purse.items[slot] = 0
	purse.fresh[slot] = 0
	purse.scrap += back
	revision += 1
	return true


## Takes back the last thing done on this visit, buying or selling, exactly.
func undo(id: int) -> bool:
	var purse: Purse = purses.get(id)
	if not purse or purse.done.is_empty():
		return false
	var last: Array = purse.done.pop_back()
	purse.items[last[0]] = last[1]
	purse.fresh[last[0]] = last[2]
	purse.scrap -= last[3]
	revision += 1
	return true


## They have left the shop: what they did there stands.
func leave(id: int) -> void:
	var purse: Purse = purses.get(id)
	if purse and purse.done:
		purse.done.clear()
		purse.fresh.fill(0)
		revision += 1


# ---- what to buy next

## Whether this item has anyone to work on among the others, and suits them.
static func suits(key: String, foes: Array) -> bool:
	if not WHEN.has(key):
		return true
	return foes.is_empty() or foes.any(func(hero: String) -> bool: return hero in WHEN[key])


## Which of the two armours answers these others.
static func armour(foes: Array) -> String:
	var by_ability := foes.filter(func(hero: String) -> bool: return hero in BY_ABILITY).size()
	return "coat" if by_ability * 2 > foes.size() else "plate"


## The item a player of `hero` who owns `owned` should buy next against `foes` (hero keys), -1 if the list is done.
static func advice(owned: PackedByteArray, hero: String, foes: Array) -> int:
	var seen := {}
	for name: String in BUILDS.get(hero, []):
		var key := name
		if name == "armour":
			key = armour(foes)
			for other: String in ["plate", "coat"]: # whichever they already went for they go on with
				if Items.slot_of(owned, Items.find(other)) >= 0:
					key = other
		elif not suits(name, foes):
			continue
		var index := Items.find(key)
		seen[key] = seen.get(key, 0) + 1
		var slot := Items.slot_of(owned, index)
		var level := Items.level_of(owned[slot]) if slot >= 0 else 0
		if level < seen[key] and slot_for(owned, index) >= 0:
			return index
	return -1


func wish(id: int, hero: String, foes: Array) -> int:
	var purse: Purse = purses.get(id)
	return advice(purse.items, hero, foes) if purse else -1


## A bot buys what it can afford of what it wants and saves up for the rest. `settled`: play is on and the others'
## heroes are known, so what no longer works on anybody may be sold to make room.
func bot_buys(id: int, hero: String, foes: Array, settled := false) -> void:
	var purse: Purse = purses.get(id)
	if not purse:
		return
	if settled and not foes.is_empty() and purse.items.find(0) < 0:
		for slot in Items.SLOTS:
			if not suits(Items.item(purse.items[slot]).key, foes):
				sell(id, slot)
				break
	while true:
		var want := wish(id, hero, foes)
		if want < 0 or not buy(id, want):
			return


# ---- cards

## Remembers someone's own points for a hero. False if nobody may play them.
func set_cards(id: int, hero: String, points: PackedByteArray) -> bool:
	if not purses.has(id) or not Cards.legal(hero, points):
		return false
	purses[id].sets[hero] = points.duplicate()
	return true


func cards(id: int, hero: String) -> PackedByteArray:
	var purse: Purse = purses.get(id)
	if purse and purse.sets.has(hero):
		return purse.sets[hero]
	return Cards.ready_made(hero)
