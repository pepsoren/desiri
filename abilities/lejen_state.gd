extends RefCounted
## What Lejen's predicted state means (Kit.memory) and what others can see of it (Kit.shown).

const Kit := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase

# Kit.memory
const WAY := 0 # how the gun fires in this command, one of the three below
const BURST := 1 # shots of Empty the gun still to come
const LEFT := 2 # clicks left in All hands
const PRESS := 3 # ticks a click still waits for the guns
const DOWN := 4 # whether the trigger was down in the last command
const WORDS := 5

const PISTOL := 0
const EMPTYING := 1
const ALL := 2

# shown()
const WALKS := 1
const HANDS := 2
const LEFT_AT := 2 # from this bit up: clicks left in All hands, three bits


static func walking(kit: RefCounted) -> bool:
	return kit.phase[Kit.ONE] == Phase.ACTIVE


static func all_hands(kit: RefCounted) -> bool:
	return kit.phase[Kit.ULTIMATE] == Phase.ACTIVE


## Clicks left in All hands, from what everyone is told.
static func left_shown(bits: int) -> int:
	return bits >> LEFT_AT & 7


static func bits_of(p: Node) -> int:
	if p.is_local:
		return p.kit.shown()
	return p.track.shown if p.track else 0 # a figure in the menu has none
