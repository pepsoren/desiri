extends RefCounted
## Korda's own predicted state (Kit.memory) and what everyone may know of them, read by all their abilities.
## The side they play is in it, so a flip happens at once on their own machine.

const SIDE := 0 # 0 the first side, 1 the far
const SPENT := 1 # shots off this side's tape
const REWIND := 2 # commands left until it is wound back, 0 when not winding
const DOME := 3 # above 0: standing in their own dome just now
const WORDS := 4

const SHOWN_FAR := 1
const SHOWN_WINDING := 2

const TAPE := [30, 8] # shots on each side's tape
const REWIND_TICKS := 84 # 1.4 s


static func far(kit: RefCounted) -> bool:
	return kit.memory.size() > SIDE and kit.memory[SIDE] == 1


static func boosted(kit: RefCounted) -> bool:
	return kit.memory.size() > DOME and kit.memory[DOME] > 0


static func tape(kit: RefCounted) -> int:
	return TAPE[1 if far(kit) else 0]


static func rewind_ticks(kit: RefCounted) -> int:
	return maxi(1, roundi(REWIND_TICKS * (1.0 - kit.mods.card("quick_spool") / 100.0) / (1.0 + kit.quick)))


## A full tape, on the side they are on.
static func wind(kit: RefCounted) -> void:
	kit.memory[SPENT] = 0
	kit.memory[REWIND] = 0
