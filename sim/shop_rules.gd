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

## What bots buy, one level of each in turn. "salt" only while the others have someone who heals.
const WISHES := {
	"sunday": ["hobnails", "bandage", "pack", "crowbar"],
	"ines": ["salt", "coat", "pack", "flask"],
	"koshen": ["flask", "salt", "hobnails", "watch"],
	"merjensy": ["coat", "battery", "rations", "crowbar"],
	"morra": ["watch", "coat", "rations", "crowbar"],
	"moda": ["hobnails", "bandage", "battery", "crowbar"],
	"reva": ["salt", "coat", "flask", "pack"],
}
const INSTEAD_OF_SALT := "crowbar"


class Purse:
	var crew := 0
	var bot := false
	var scrap := 0.0
	var earned := 0.0 # in this match, without the start
	var items := PackedByteArray([0, 0, 0, 0])
	var bought: Array = [] # this visit: [category, what was owned before, what it cost]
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
		purse.items = PackedByteArray([0, 0, 0, 0])
		purse.bought.clear()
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


# ---- buying. Whether they may buy at all right now is the caller's to know.

## What the next level of this costs them, 0 if they cannot have it: another of its kind is owned, or it is full.
func next_price(id: int, category: int, kind: int) -> int:
	var purse: Purse = purses.get(id)
	if not purse or category < 0 or category >= Items.ALL.size() or kind < 0 or kind >= Items.ALL[category].size():
		return 0
	return price_after(purse.items, category, kind)


static func price_after(owned: PackedByteArray, category: int, kind: int) -> int:
	var has := owned[category]
	if has > 0 and Items.kind_of(has) != kind or Items.level_of(has) >= Items.LEVELS:
		return 0
	return Items.price(category, kind, Items.level_of(has) + 1)


func buy(id: int, category: int, kind: int) -> bool:
	var price := next_price(id, category, kind)
	if price <= 0 or purses[id].scrap < price:
		return false
	var purse: Purse = purses[id]
	purse.bought.append([category, purse.items[category], price])
	purse.items[category] = Items.code(kind, Items.level_of(purse.items[category]) + 1)
	purse.scrap -= price
	revision += 1
	return true


## Gives back the last thing bought in this visit, for all it cost.
func undo(id: int) -> bool:
	var purse: Purse = purses.get(id)
	if not purse or purse.bought.is_empty():
		return false
	var last: Array = purse.bought.pop_back()
	purse.items[last[0]] = last[1]
	purse.scrap += last[2]
	revision += 1
	return true


## They have left the shop: what they bought is theirs.
func leave(id: int) -> void:
	var purse: Purse = purses.get(id)
	if purse and purse.bought:
		purse.bought.clear()
		revision += 1


## A bot buys what it can afford of what it wants, and saves up for the next thing.
func bot_buys(id: int, hero: String, foes_heal: bool) -> void:
	while true:
		var want := wish(id, hero, foes_heal)
		if want.is_empty() or not buy(id, want[0], want[1]):
			return


## The next thing a bot wants: [category, kind], [] once it has everything.
func wish(id: int, hero: String, foes_heal: bool) -> Array:
	var purse: Purse = purses.get(id)
	if not purse or not WISHES.has(hero):
		return []
	for level in range(1, Items.LEVELS + 1):
		for key: String in WISHES[hero]:
			var at := Items.find(INSTEAD_OF_SALT if key == "salt" and not foes_heal else key)
			var has := purse.items[at[0]]
			if has > 0: # whatever it once chose here it goes on with
				at[1] = Items.kind_of(has)
			if Items.level_of(has) < level:
				return at
	return []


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
