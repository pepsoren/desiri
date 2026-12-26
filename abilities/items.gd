extends RefCounted
## The shop's items: four categories, one item of each at a time, three levels. Why these and these prices:
## CARDS-ITEMS.md. An owned item is one number per category: 0 nothing, else kind * 3 + level.

const ATTACK := 0
const DEFENCE := 1
const HEALING := 2
const UTILITY := 3
const CATEGORIES := ["ATTACK", "DEFENCE", "HEALING", "UTILITY"]
const LEVELS := 3

## Per category: {key, title, price (of level 1; 2 and 3 cost twice and three times that), icon,
## text (what it does), steps (how much, per level), unit}
const ALL := [
	[
		{key = "salt", title = "Salt", price = 300, icon = "item-salt", text = "Who you hit is healed less, for 2 s", steps = [15, 30, 45], unit = "%"},
		{key = "crowbar", title = "Crowbar", price = 250, icon = "item-crowbar", text = "Hits lamps, kites, pegs and bells harder", steps = [20, 40, 60], unit = "%"},
		{key = "dye", title = "Dye", price = 250, icon = "item-dye", text = "Your crew sees who you hit through walls", steps = [1.0, 1.5, 2.0], unit = " s"},
	],
	[
		{key = "hobnails", title = "Hobnails", price = 300, icon = "item-hobnails", text = "Slows, holds and staggers end sooner", steps = [12, 24, 36], unit = "%"},
		{key = "coat", title = "Thick coat", price = 300, icon = "item-coat", text = "Blasts and ultimates hurt less", steps = [5, 10, 15], unit = "%"},
	],
	[
		{key = "bandage", title = "Bandage", price = 250, icon = "item-bandage", text = "You are healed more", steps = [10, 20, 30], unit = "%"},
		{key = "flask", title = "Flask", price = 250, icon = "item-flask", text = "Health for every takedown", steps = [10, 20, 30], unit = ""},
		{key = "rations", title = "Rations", price = 200, icon = "item-rations", text = "Health comes back faster out of a fight", steps = [15, 30, 45], unit = "%"},
	],
	[
		{key = "pack", title = "Light pack", price = 300, icon = "item-pack", text = "Run faster", steps = [1.5, 3.0, 4.5], unit = "%"},
		{key = "watch", title = "Old watch", price = 350, icon = "item-watch", text = "Abilities are back sooner", steps = [3, 6, 9], unit = "%"},
		{key = "battery", title = "Battery", price = 350, icon = "item-battery", text = "Ultimate is ready sooner", steps = [4, 7, 10], unit = "%"},
	],
]

const SALT_TICKS := 120


static func code(kind: int, level: int) -> int:
	return kind * LEVELS + level if level > 0 else 0


static func kind_of(owned: int) -> int:
	return (owned - 1) / LEVELS if owned > 0 else -1


static func level_of(owned: int) -> int:
	return (owned - 1) % LEVELS + 1 if owned > 0 else 0


## {} for nothing.
static func item(category: int, owned: int) -> Dictionary:
	return ALL[category][kind_of(owned)] if owned > 0 else {}


## What going from `level` - 1 to `level` costs.
static func price(category: int, kind: int, level: int) -> int:
	return ALL[category][kind].price * level


## [category, kind] of a key, [] if there is none.
static func find(key: String) -> Array:
	for category in ALL.size():
		for kind: int in ALL[category].size():
			if ALL[category][kind].key == key:
				return [category, kind]
	return []


static func number(at: Dictionary, level: int) -> String:
	var n: float = at.steps[level - 1]
	return ("%d" % int(n) if n == floorf(n) else "%.1f" % n) + at.unit
