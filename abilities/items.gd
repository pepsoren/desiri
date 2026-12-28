extends RefCounted
## The shop's items: twenty, under four headings that are only there to find them by. Anyone owns any four, each
## once, at three levels. Why these and these numbers: CARDS-ITEMS.md. An owned item is one byte,
## code(index, level): 0 is an empty slot.

const SLOTS := 4
const LEVELS := 3
const SHELF := 5 # items under each heading, one after another in ALL
const HEADINGS := ["WEAPON", "ABILITY", "DEFENCE", "UTILITY"]
const SELL := 0.75 # of what was paid; what was bought on this visit comes back whole

# Where things that add up stop. CARDS-ITEMS.md says what each is there to prevent.
const DAMAGE_MOST := 0.19 # Whetstone or Fuse, with Chalk and Matches
const ARMOUR_MOST := 0.30 # Tin plate or Thick coat, with Tourniquet
const HASTE_MOST := 0.35 # Oil can together with Moda's roar
const HEALED_MOST := 0.40 # Bandage with a healer's Ladle
const AREA_SHARE := 1.0 / 3.0 # of the life steal, from the second person one blast or volley reaches
const LOW := 0.34 # of full health: Tourniquet works at and below this
const STEW_MOST := 0.18 # of the hero's own health
const RETURN := 4.0 # Reva's blade comes home this many times her share of attack speed faster
const SALT_TICKS := 120
const AFTER_TICKS := 360 # how long Chalk and Matches last

## {key, title, price (of level 1; 2 and 3 cost twice and three times that), icon, text (what it does, one
## sentence), steps (how much, per level), sign (before the number), unit}
const ALL := [
	{key = "whetstone", title = "Whetstone", price = 300, icon = "item-whetstone", text = "Your weapon hurts more", steps = [6, 12, 18], sign = "+", unit = "%"},
	{key = "oil", title = "Oil can", price = 300, icon = "item-oil", text = "You attack more often", steps = [7, 14, 21], sign = "+", unit = "%"},
	{key = "hose", title = "Hose", price = 350, icon = "item-hose", text = "Weapon damage heals you", steps = [8, 14, 20], sign = "", unit = "%"},
	{key = "salt", title = "Salt", price = 300, icon = "item-salt", text = "Who you hit is healed less for 2 s", steps = [10, 20, 30], sign = "-", unit = "%"},
	{key = "crowbar", title = "Crowbar", price = 250, icon = "item-crowbar", text = "Lamps, kites and bells break faster", steps = [20, 40, 60], sign = "+", unit = "%"},

	{key = "fuse", title = "Fuse", price = 300, icon = "item-fuse", text = "Your abilities hurt more", steps = [6, 12, 18], sign = "+", unit = "%"},
	{key = "cup", title = "Tin cup", price = 350, icon = "item-cup", text = "Ability damage heals you", steps = [8, 14, 20], sign = "", unit = "%"},
	{key = "watch", title = "Old watch", price = 350, icon = "item-watch", text = "Abilities are back sooner", steps = [4, 8, 12], sign = "-", unit = "%"},
	{key = "battery", title = "Battery", price = 350, icon = "item-battery", text = "Your ultimate is ready sooner", steps = [5, 10, 15], sign = "-", unit = "%"},
	{key = "chalk", title = "Chalk", price = 250, icon = "item-chalk", text = "You hurt more for 6 s after a takedown", steps = [5, 10, 15], sign = "+", unit = "%"},

	{key = "stew", title = "Stew", price = 300, icon = "item-stew", text = "More health", steps = [6, 12, 18], sign = "+", unit = "%"},
	{key = "plate", title = "Tin plate", price = 300, icon = "item-plate", text = "Weapons hurt you less", steps = [5, 10, 15], sign = "-", unit = "%"},
	{key = "coat", title = "Thick coat", price = 300, icon = "item-coat", text = "Abilities hurt you less", steps = [6, 12, 18], sign = "-", unit = "%"},
	{key = "tourniquet", title = "Tourniquet", price = 250, icon = "item-tourniquet", text = "Below a third health you are hurt less", steps = [10, 20, 30], sign = "-", unit = "%"},
	{key = "hobnails", title = "Hobnails", price = 300, icon = "item-hobnails", text = "Slows, holds and staggers end sooner", steps = [12, 24, 36], sign = "-", unit = "%"},

	{key = "bandage", title = "Bandage", price = 250, icon = "item-bandage", text = "You are healed more", steps = [10, 20, 30], sign = "+", unit = "%"},
	{key = "ladle", title = "Ladle", price = 300, icon = "item-ladle", text = "You heal others more", steps = [6, 12, 18], sign = "+", unit = "%"},
	{key = "thermos", title = "Thermos", price = 300, icon = "item-thermos", text = "At the point or cart you heal, even in a fight", steps = [4, 8, 12], sign = "", unit = "/s"},
	{key = "matches", title = "Matches", price = 250, icon = "item-matches", text = "You hurt more for 6 s out of a tunnel room", steps = [6, 12, 18], sign = "+", unit = "%"},
	{key = "pack", title = "Light pack", price = 300, icon = "item-pack", text = "You run faster", steps = [2, 4, 6], sign = "+", unit = "%"},
]


static func code(index: int, level: int) -> int:
	return index * LEVELS + level if level > 0 else 0


## The place in ALL of an owned item, -1 for none.
static func index_of(owned: int) -> int:
	var index := (owned - 1) / LEVELS if owned > 0 else -1
	return index if index < ALL.size() else -1


static func level_of(owned: int) -> int:
	return (owned - 1) % LEVELS + 1 if owned > 0 else 0


## {} for nothing.
static func item(owned: int) -> Dictionary:
	var index := index_of(owned)
	return ALL[index] if index >= 0 else {}


## Empty slots.
static func none() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SLOTS)
	return out


## The slot that holds item `index`, -1 if it is not owned.
static func slot_of(owned: PackedByteArray, index: int) -> int:
	for slot in owned.size():
		if index_of(owned[slot]) == index:
			return slot
	return -1


## What going from `level` - 1 to `level` costs.
static func price(index: int, level: int) -> int:
	return ALL[index].price * level


## What was paid for all of an owned item's levels.
static func worth(owned: int) -> int:
	var level := level_of(owned)
	return ALL[index_of(owned)].price * level * (level + 1) / 2 if level > 0 else 0


## -1 if there is none.
static func find(key: String) -> int:
	for index in ALL.size():
		if ALL[index].key == key:
			return index
	return -1


static func number(at: Dictionary, level: int) -> String:
	var n: float = at.steps[level - 1]
	return at.sign + ("%d" % int(n) if n == floorf(n) else "%.1f" % n) + at.unit


static func levels(owned: PackedByteArray) -> int:
	var n := 0
	for has in owned:
		n += level_of(has)
	return n
