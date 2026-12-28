extends RefCounted
## THE ONE PLACE ANKA'S LOOK READS FROM: what she is doing, for her own screen and for everybody else's alike.
## Body, own hands, effects and sounds need nothing else of her rules (abilities/anka_*.gd).
##
##   var seen := State.Watch.new()          # one for each look, body or pair of hands
##   seen.follow(player, now)               # once a drawn frame; `now` is what show_act(act, now) was given
##
## and then, until the next frame:
##
##   seen.what       "" | "hammer" | "magnet" | "charge" | "restart": what her hands do. Restart only while she lies there
##   seen.phase      Ability.Phase: WINDUP, ACTIVE, RECOVER, 0 for nothing
##   seen.since      seconds in that phase, on this screen
##   seen.wind       0..1 of the wind-up, 1 once it is over
##   seen.side       hammer: 1.0 this swing goes from her right to her left, -1.0 back again
##   seen.load       magnet: 0..1, how full. Kept while it is let go of, 0 once it has gone off
##   seen.full       magnet: it holds all it can: it still stops shots, but its blast grows no more
##   seen.caught     true for the one frame in which something more was caught
##   seen.blast      true for the one frame in which it goes off: State.BLAST_AFTER ticks after she lets go
##   seen.force      0..1: how full it was at that blast. 0 is the small puff of an empty one
##   seen.dropped    true for the one frame in which it is broken off, and what it held falls to the ground
##   seen.way        charge: level, one metre long: where it goes, from the tick it starts running. ZERO otherwise
##   seen.carried    charge: the Player she has in front of her, or null
##   seen.down       UP, CAN (just killed, E brings her back), RISING (she pressed it), GONE (dead like anybody)
##   seen.down_since seconds in that
##   seen.risen      seconds since she stood up again by Restart, INF if she never did in this life
##   seen.ready      the ultimate is charged and she lives: the light in her chest burns brighter
##
## While she is CAN or RISING, player.view is hidden and player.alive false, as for all the dead: the body has to
## lie at player.view.global_position by itself (motion/actor.gd does) and must not be taken away before it is GONE.
## How long each thing takes is below, in ticks of 1/60 s. Swings and what follows them get shorter with attack speed.
##
## What happens to others is told once to every screen (Session.told, ServerSide.tell), for effects and sounds:
##   "anka_hit"     [slot, victims, things, at]     a swing met something
##   "anka_caught"  [slot, damage, at]              a shot has gone into the hammer, from `at`
##   "anka_blast"   [slot, eye, way, force, victims] the blast, `way` one metre long
##   "anka_grab"    [slot, victim's slot, at]       the charge has taken somebody along
##   "anka_slam"    [slot, victim's slot or -1, at] it ran into something: with somebody between, or alone
##   "anka_aside"   [slot, victim's slot, at]       somebody was brushed aside
##   "anka_restart" [slot, at]                      her heart turns over
##   "anka_rise"    [slot, at, victims]             she stands, and the blast round her

const Kit := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Here := preload("res://abilities/anka_state.gd")

# ---- how long things take, in ticks

const SWING_WINDUP := 23 # 0.38 s
const SWING_EVERY := 60
const SWING_AGAIN := 72 # 1.2 s from the last: by then it is on its way back to her right, and the next comes from there
const LIFT := 12 # 0.2 s
const HOLD := 180 # 3 s at most
const BLAST_AFTER := 9 # 0.15 s from letting go to the blast
const CHARGE_WINDUP := 18 # 0.3 s
const CHARGE_TICKS := 44 # 11 m at 15 m/s
const CHARGE_STOPS := 12 # to stand again after it
const WINDOW := 240 # 4 s to press it
const RESTART := 120 # 2 s until she stands

# ---- her predicted state, Kit.memory

const SIDE := 0 # the lowest bit is 1 when the last swing went from right to left; above it the tick it began at
const LOAD := 1 # damage in the hammer
const FUSE := 2 # commands until the blast, 0 for none
const YAW := 3 # of the charge
const RUN := 4 # flags of the charge
const CARRIED := 5 # who is taken along, their slot + 1. Only the server writes it
const LEFT := 6 # commands left to press Restart, dead. Only the server gives them
const WORDS := 7
const WHEN := 0x7FFF # what is kept of a tick in SIDE

# flags in RUN
const STOPPED := 1 # the charge has run into something
const RANK := 4 # bits from here: which of the other crew is carried, see rank(). Written with CARRIED

# ---- what everyone is told in one byte, Kit.shown()

const LOW := 15 # with the magnet up how full, 15 is all it can hold; in a charge who is carried, see rank()
const SHOWN_SIDE := 16
const SHOWN_READY := 32
const SHOWN_CAN := 64
const SHOWN_RISING := 128

const HOLDS := 160 # damage the hammer takes
const MINT := Color("7ff0c4") # her one colour

enum Down { UP, CAN, RISING, GONE }


static func hers(kit: RefCounted) -> bool:
	return kit.memory.size() == WORDS and kit.hero.key == "anka"


static func load_of(kit: RefCounted) -> float:
	return clampf(kit.memory[LOAD] / float(holds(kit)), 0.0, 1.0)


static func holds(kit: RefCounted) -> int:
	return HOLDS + roundi(kit.mods.card("deep_iron"))


## Level, one metre long.
static func way_of(kit: RefCounted) -> Vector3:
	return Basis(Vector3.UP, kit.memory[YAW] * TAU / 65536.0) * Vector3.FORWARD


## Which of the other crew somebody is, 1 for the lowest slot: four bits are enough for it. 0: nobody.
static func rank(p: Node, slot: int) -> int:
	var out := 0
	var there := false
	for q: Node in Session.players.values():
		if q.crew != p.crew and q.slot <= slot:
			out += 1
			there = there or q.slot == slot
	return out if there else 0


static func ranked(p: Node, at: int) -> Node:
	if at <= 0:
		return null
	for q: Node in Session.players.values():
		if q.crew != p.crew and rank(p, q.slot) == at:
			return q
	return null


## What everyone may know of her state, see the bits above.
static func bits(kit: RefCounted) -> int:
	var out: int = SHOWN_SIDE if kit.memory[SIDE] & 1 else 0
	if kit.phase[Kit.ALT] in [Phase.ACTIVE, Phase.RECOVER]:
		var part := load_of(kit)
		out |= LOW if part >= 1.0 else mini(LOW - 1, ceili(part * LOW))
	elif kit.phase[Kit.ONE] == Phase.ACTIVE and kit.memory[CARRIED]:
		out |= kit.memory[RUN] >> RANK & LOW
	if kit.phase[Kit.ULTIMATE] == Phase.WINDUP:
		out |= SHOWN_RISING
	elif kit.memory[LEFT] > 0:
		out |= SHOWN_CAN
	if kit.charge >= kit.mods.cost(kit.hero.abilities[Kit.ULTIMATE]):
		out |= SHOWN_READY
	return out


# ---- what a screen makes of it

class Watch:
	const NAMES := {Kit.WEAPON: "hammer", Kit.ALT: "magnet", Kit.ONE: "charge", Kit.ULTIMATE: "restart"}
	const WINDS := {Kit.WEAPON: SWING_WINDUP, Kit.ALT: LIFT, Kit.ONE: CHARGE_WINDUP, Kit.ULTIMATE: RESTART}

	var what := ""
	var phase := 0
	var since := 0.0
	var wind := 0.0
	var side := 1.0
	var load := 0.0
	var full := false
	var caught := false
	var blast := false
	var force := 0.0
	var dropped := false
	var way := Vector3.ZERO
	var carried: Node = null
	var down := Down.UP
	var down_since := 0.0
	var risen := INF
	var ready := false

	var _slot := -1
	var _from := 0.0
	var _down_from := 0.0
	var _rose := -INF
	var _life := -1

	func follow(p: Node, now: float) -> void:
		var own: bool = p.is_local
		var act: int = p.kit.act() if own else p.track.act
		var bits: int = p.kit.shown() if own else p.track.shown
		var alive: bool = p.alive if own else p.track.alive
		var life: int = p.life if own else p.track.life
		var slot := (act & Kit.ACT_SLOT) - 1
		var doing := (act & Kit.ACT_PHASE) >> 3
		if slot < 0 or not NAMES.has(slot) or not alive and slot != Kit.ULTIMATE:
			slot = -1
			doing = 0
		caught = false
		blast = false
		dropped = false
		var was_slot := _slot
		var was_phase := phase
		if slot != _slot or doing != phase:
			_from = now
		_slot = slot
		phase = doing
		what = NAMES.get(slot, "")
		since = maxf(0.0, (now - _from) / 60.0)
		wind = 0.0 if slot < 0 else 1.0 if doing != Phase.WINDUP else clampf(since * 60.0 / WINDS[slot], 0.0, 1.0)
		side = 1.0 if bits & SHOWN_SIDE else -1.0
		_magnet(slot, doing, was_slot, was_phase, bits, alive, act)
		way = Vector3.ZERO
		carried = null
		if slot == Kit.ONE and doing == Phase.ACTIVE:
			way = Here.way_of(p.kit) if own else Basis(Vector3.UP, p.track.yaw) * Vector3.FORWARD # she cannot turn in it
			carried = Session.by_slot(p.kit.memory[CARRIED] - 1) if own and p.kit.memory[CARRIED] else null if own else Here.ranked(p, bits & LOW)
		ready = alive and bits & SHOWN_READY != 0
		var is_down := Down.UP if alive else Down.RISING if bits & SHOWN_RISING else Down.CAN if bits & SHOWN_CAN else Down.GONE
		if is_down != down:
			if is_down == Down.UP and down == Down.RISING:
				_rose = now
			_down_from = now
			down = is_down
		if life != _life:
			if _rose != now:
				_rose = -INF
			_life = life
		down_since = (now - _down_from) / 60.0
		risen = (now - _rose) / 60.0 if alive else INF

	func _magnet(slot: int, doing: int, was_slot: int, was_phase: int, bits: int, alive: bool, act: int) -> void:
		if slot == Kit.ALT and doing != Phase.WINDUP:
			var part := (bits & LOW) / float(LOW)
			caught = part > load and doing == Phase.ACTIVE
			load = part if doing == Phase.ACTIVE else maxf(part, load)
			full = part >= 1.0
			return
		if was_slot == Kit.ALT and was_phase in [Phase.ACTIVE, Phase.RECOVER]: # over: gone off, or broken off
			dropped = not alive or was_phase == Phase.ACTIVE or act & Kit.ACT_SILENCE != 0
			blast = not dropped
			force = load if blast else 0.0
		load = 0.0
		full = false
