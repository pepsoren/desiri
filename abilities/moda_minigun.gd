extends "res://abilities/ability.gd"
## Moda's minigun (left click, held). The shooting is Hero.gun's; this keeps the spin and the heat, which
## are predicted state: run() comes before the gun on every command.

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")

# Kit.memory
const SPIN := 0 # ticks of spin-up reached
const COAST := 1 # ticks it keeps spinning with the key up
const HEAT := 2 # ticks, HEAT_FULL: it overheats
const STEAM := 3 # ticks of steam left
const RUN := 4 # ticks it has been firing without a pause
const BEAT := 5 # which shot of the second comes next
const WORDS := 6

# shown(): what others see
const SPINNING := 1
const FIRING := 2
const STEAMING := 4
const GLOW_AT := 3 # and the bits above those three say how red the barrels are,
const GLOW_MOST := 31 # from iron to this

const SHOTS := 11 # a second
const SPIN_UP := 36 # 0.6 s
const KEEPS := 24 # 0.4 s
const HEAT_FULL := 300 # 5 s of firing
const COOLS := 2 # times as fast as it heats
const STEAM_TICKS := 120 # 2 s
const SLOW := 0.65
const SPREAD_START := 2.6 # degrees
const SPREAD_END := 1.4
const SPREAD_OVER := 60.0 # ticks of firing


func _init() -> void:
	title = "Minigun"
	passive = true # no key starts it: Hero.gun fires it


## One command with the gun in his hands. True if it may fire.
func run(p: Node, c: RefCounted) -> bool:
	var m: PackedInt32Array = p.kit.memory
	if m[STEAM] > 0:
		m[STEAM] -= 1
		if m[STEAM] == 0:
			m[HEAT] = 0
		return false
	var held: bool = c.held(Command.FIRE)
	if held:
		m[SPIN] = mini(SPIN_UP, m[SPIN] + 1)
		m[COAST] = KEEPS
	elif m[COAST] > 0:
		m[COAST] -= 1
		if m[COAST] == 0:
			m[SPIN] = 0
	var ready: bool = held and m[SPIN] >= SPIN_UP
	# the wait between two shots counts as firing, so tapping between them cools nothing
	if c.tick < p.next_fire or ready and p.kit.can_fire():
		m[HEAT] += 1
		m[RUN] = mini(0xFFFF, m[RUN] + 1)
	else:
		m[HEAT] = maxi(0, m[HEAT] - COOLS)
		m[RUN] = 0
	if m[HEAT] >= full(p.kit):
		m[STEAM] = steam(p.kit)
		_stop(m)
		return false
	return ready


## Heat at which it overheats, and the ticks of steam that follow.
static func full(kit: RefCounted) -> int:
	return HEAT_FULL + kit.mods.card_ticks("cold_barrels")


static func steam(kit: RefCounted) -> int:
	return STEAM_TICKS - kit.mods.card_ticks("quick_vent")


## How red the barrels are, 0..1: the gun's heat, and while it steams what is left of the steam.
static func glow(kit: RefCounted) -> float:
	var m: PackedInt32Array = kit.memory
	return m[STEAM] / float(steam(kit)) if m[STEAM] > 0 else m[HEAT] / float(full(kit))


## The same from what others are told of him.
static func glow_shown(bits: int) -> float:
	return (bits >> GLOW_AT) / float(GLOW_MOST)


static func _stop(m: PackedInt32Array) -> void:
	m[SPIN] = 0
	m[COAST] = 0
	m[RUN] = 0


## Ticks to the next shot: SHOTS a second, on whole ticks.
func gap(kit: RefCounted) -> int:
	var every: float = TICKS / (SHOTS * (1.0 + kit.quick))
	var beat: int = kit.memory[BEAT]
	kit.memory[BEAT] = (beat + 1) % SHOTS
	return floori((beat + 1) * every + 0.001) - floori(beat * every + 0.001)


## Degrees: it closes in as he keeps firing.
func spread(kit: RefCounted) -> float:
	return lerpf(SPREAD_START, SPREAD_END, clampf((kit.memory[RUN] - 1) / SPREAD_OVER, 0.0, 1.0))


func pace(kit: RefCounted) -> float:
	return SLOW if kit.memory[SPIN] > 0 else 1.0


## Below ground nobody holds the trigger: it stops and cools.
func age(kit: RefCounted) -> void:
	if kit.under > 0:
		_stop(kit.memory)
		kit.memory[HEAT] = maxi(0, kit.memory[HEAT] - COOLS)


func on_death(kit: RefCounted) -> void:
	kit.memory.fill(0)


func shown(kit: RefCounted) -> int:
	var m: PackedInt32Array = kit.memory
	return (SPINNING if m[SPIN] > 0 else 0) | (FIRING if m[RUN] > 0 else 0) | (STEAMING if m[STEAM] > 0 else 0) \
		| clampi(roundi(glow(kit) * GLOW_MOST), 0, GLOW_MOST) << GLOW_AT
