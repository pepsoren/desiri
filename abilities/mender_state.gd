extends RefCounted
## What the new healer is doing, for his look, his effects and sounds: all of it comes from here and from the Things
## of his abilities. See work/kits/MENDER.md.
##
## Kit.act() says which ability is in which phase. On top of that everyone may know (Kit.shown()):
##   JUMPED   the creature has thrown the two of them on and they have not landed yet
##   AWAY     the creature is not with him: it runs, bursts or comes back. Where it is: mender_fetch.gd place()
##
## Told once to every screen (Session.told):
##   "mender_spit"  [slot, born, from, way, start, speed]    a gob leaves; its speed counts the thrower's card.
##                   "mender_spit_end" [slot, born, at, met]
##   "mender_quill" the same for a quill thrown at a friend, "mender_quill_end"
##   "mender_burst" [slot, at, slots hit]             the quills go off
##   "mender_bound" [slot, at]                        its feet have met the ground and it jumps
## Things: Quill's, one for every friend who has one in them (`extra` is their slot), and Fetch's: the run, and one for
## every enemy with quills in them (`extra` is MARK and their slot).

const Kit := preload("res://abilities/kit.gd")

# Kit.memory
const FLAGS := 0
const TRIP := 1 # commands until the creature is back with him, 0 while it is
const WORDS := 2
const MISSED := 1 # the last quill met nobody: half its wait comes off
const IN_JUMP := 2

const JUMPED := 1
const AWAY := 2

const MARK := 0x8000


static func bits(kit: RefCounted) -> int:
	return (JUMPED if kit.memory[FLAGS] & IN_JUMP else 0) | (AWAY if away(kit) else 0)


static func away(kit: RefCounted) -> bool:
	return kit.memory[TRIP] > 0 and kit.phase[Kit.ULTIMATE] != preload("res://abilities/ability.gd").Phase.WINDUP


static func shown_of(p: Node) -> int:
	return p.kit.shown() if p.is_local else p.track.shown
