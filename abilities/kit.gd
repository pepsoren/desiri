extends RefCounted
## One player's abilities and status effects as they stand after a command. Part of the predicted state:
## step() runs the same on the server and on the owner's machine, save() and load_state() carry it over.
## Timers count commands, not clock ticks, so a client that skips ticks gains nothing.

const Command := preload("res://net/command.gd")
const Wire := preload("res://net/wire.gd")
const Ability := preload("res://abilities/ability.gd")
const Mods := preload("res://abilities/mods.gd")
const Items := preload("res://abilities/items.gd")
const Phase := Ability.Phase
const Moment := Ability.Moment

const SLOTS := 6
const WEAPON := 0 # left mouse
const ALT := 1 # which key presses which slot differs per hero: player/binds.gd
const ONE := 2
const TWO := 3
const MOVE := 4
const ULTIMATE := 5
const BUTTONS: Array[int] = [Command.FIRE, Command.ALT, Command.ABILITY_1, Command.ABILITY_2, Command.MOVE, Command.ULTIMATE]

# Status effects. Another of the same kind never adds up, the longer one counts; and someone affected for
# WORN_OUT ticks on end is immune until the same time has passed to WORN_IN.
const SLOW := 0
const SILENCE := 1
const HELD := 2 # no walking, jumping, pull or holes; turning, guns and other abilities work
const KINDS := 3
const UNDER_TICKS := 36 # "gone under": below ground on the way through a hole
const HOLE_REST := 60 # after coming up, before a hole takes them again
const WORN_OUT := 180
const WORN_IN := 60

# What others can see, in one byte
const ACT_SLOT := 7 # slot + 1 of what the hands do, 0 for nothing
const ACT_PHASE := 24
const ACT_SHIELD := 32
const ACT_SLOW := 64
const ACT_SILENCE := 128
const ACT_WHAT := 31 # slot and phase together
const ACT_HELD := 7 # no slot: held, and the hands do nothing
const ACT_GONE := 7 | Phase.WINDUP << 3 # no slot: sent to those who may not know where they are, with no place
const ACT_UNDER := 7 | Phase.ACTIVE << 3 # no slot: below ground

var hero: RefCounted
var phase := PackedByteArray()
var left := PackedInt32Array() # commands left in the phase
var charge := 0 # for the ultimate, in ticks of play
var charging := false # the server says when it builds up
var held := 0 # slots whose key was down in the last command, as bits
var status := PackedByteArray([0, 0, 0]) # commands left, per kind
var worn := PackedByteArray([0, 0, 0])
var slow_to := 100 # percent of normal speed
var under := 0 # commands left below ground, see Player
var under_to := Vector3.ZERO # where they come up
var hole_rest := 0 # commands before a hole takes them again
var bonus := 0 # ticks of this charge that came from damage and healing, counted only under Hero.deed_cap
# Boosts from others, given again on every command by whatever gives them (Ability.touch), so never saved.
# Of several the bigger one counts: set them with maxf().
var hurry := 0.0 # share of extra running speed
var quick := 0.0 # share of extra speed for attacks and reloads
var swift := 0.0 # share by which waits run faster, not the ultimate's
var memory := PackedInt32Array() # the hero's own predicted state, Hero.memory words of 16 bits. Abilities say what they mean
var mods := Mods.new() # what this player's items and cards change
var stopped := 0.0 # server: what earn() has given since the shop last looked
var ringed := 0.0 # server: damage's worth of that which a Ring stopped and nobody has looked at yet, in ticks of charge
var ring_gave := 0.0 # server: health their last Ring has given back so far
var _owed := 0.0 # server: parts of a tick of charge not yet given

## What happened in the last step: [slot, Moment]. Not state; read it right after step().
var moments: Array = []
## The owner's machine: where a thrown thing was sent on the last START, and the slot that had no room.
var spot := Vector3.INF
var refused := -1
## Things that reached this player in the last step: [Thing, data]. Only the server acts on them.
var reached: Array = []
var refused_slot := -1 # the last one refused and when: these stay, for a screen that draws less often than the game ticks
var refused_tick := -1


func set_hero(h: RefCounted) -> void:
	hero = h
	mods.set_hero(h)
	phase.resize(SLOTS)
	left.resize(SLOTS)
	memory.resize(h.memory)
	reset()


## As every round starts: everything ready, the ultimate empty. Dying is not this, see break_off().
func reset() -> void:
	phase.fill(Phase.READY)
	left.fill(0)
	status.fill(0)
	worn.fill(0)
	moments.clear()
	reached.clear()
	spot = Vector3.INF
	charge = 0
	bonus = 0
	_owed = 0.0
	memory.fill(0)
	under = 0
	hole_rest = 0
	mods.owed = 0


# ---- every command

## Before anything else in a command.
func begin() -> void:
	moments.clear()
	reached.clear()
	refused = -1
	hurry = 0.0
	quick = 0.0
	swift = 0.0


func step(p: Node, c: Command) -> void:
	_statuses()
	_build(1)
	_age()
	if hero.used.is_empty():
		held = 0
		return
	if swift > 0.0: # so many ticks more in every so many commands, told from the command's number alone
		var more := int((c.tick + 1) * swift + 0.001) - int(c.tick * swift + 0.001)
		if more > 0:
			for slot: int in hero.used:
				if slot != ULTIMATE:
					hero.abilities[slot].hasten(self, more)
	for slot: int in hero.used:
		if phase[slot] != Phase.READY:
			_advance(p, c, slot)
	var now := 0
	for slot: int in hero.used:
		if c.held(BUTTONS[slot]):
			now |= 1 << slot
	for slot: int in hero.used:
		if hero.abilities[slot].passive:
			continue
		var down := now >> slot & 1 == 1
		var let_go := not down and held >> slot & 1 == 1
		if let_go if hero.abilities[slot].on_release else down:
			_try(p, c, slot)
	held = now


## A dead player's: waits and charge go on, and what is past stopping still comes.
func rest(p: Node, c: Command) -> void:
	_statuses()
	_build(1)
	_age()
	for slot: int in hero.used:
		if phase[slot] != Phase.READY:
			_advance(p, c, slot)
	held = 0


func _age() -> void:
	for slot: int in hero.used:
		hero.abilities[slot].age(self)


func _statuses() -> void:
	if hole_rest > 0:
		hole_rest -= 1
	for kind in KINDS:
		if status[kind] > 0:
			status[kind] -= 1
			worn[kind] += 1
			if worn[kind] >= WORN_OUT:
				status[kind] = 0
		elif worn[kind] > 0:
			worn[kind] -= 1


func _advance(p: Node, c: Command, slot: int) -> void:
	var a: Ability = hero.abilities[slot]
	left[slot] -= 1
	if left[slot] > 0 and not (phase[slot] == Phase.ACTIVE and a.over(p, c)):
		if phase[slot] == Phase.ACTIVE and a.beats(left[slot]):
			moments.append([slot, Moment.BEAT])
			a.predicted(p, c, Moment.BEAT)
		return
	match phase[slot]:
		Phase.WINDUP:
			if a.cost:
				charge = 0
				bonus = 0
			_enter(a, slot, Phase.ACTIVE)
			moments.append([slot, Moment.LAND])
			a.predicted(p, c, Moment.LAND)
		Phase.ACTIVE:
			_enter(a, slot, Phase.RECOVER)
			moments.append([slot, Moment.END])
			a.predicted(p, c, Moment.END)
		Phase.RECOVER:
			_enter(a, slot, Phase.WAITING)
		_:
			phase[slot] = Phase.READY
			left[slot] = 0


## The next phase that takes any time.
func _enter(a: Ability, slot: int, from: int) -> void:
	for at: Array in [[Phase.WINDUP, a.windup_ticks(self)], [Phase.ACTIVE, mods.active(a)], [Phase.RECOVER, a.recover_ticks(self)], [Phase.WAITING, mods.wait(a)]]:
		if at[0] >= from and at[1] > 0:
			phase[slot] = at[0]
			left[slot] = at[1]
			if quick > 0.0 and at[0] != Phase.WAITING and _weapon(slot): # faster attacks, never shorter waits
				left[slot] = maxi(1, roundi(at[1] / (1.0 + quick)))
			# attack speed from items takes its time off the pause after a blow or a throw, never off its wind-up
			if at[0] == Phase.RECOVER and _weapon(slot) and mods.haste() > 0.0:
				left[slot] = _hurried(a, left[slot])
			return
	phase[slot] = Phase.READY
	left[slot] = 0


# ---- attack speed

## How many times as often they attack as plain: the roar and the item together, to a limit.
func rate() -> float:
	var out := 1.0 + quick
	if mods.haste() > 0.0:
		out = maxf(out, minf(out * (1.0 + mods.haste()), 1.0 + Items.HASTE_MOST))
	return out


## Ticks of a weapon's wind-up and blow together as they stand, which the pause comes after.
func _before_pause(a: Ability) -> int:
	return roundi(a.windup_ticks(self) / (1.0 + quick)) + roundi(a.active / (1.0 + quick))


## The pause after a weapon's blow with attack speed from items: the whole turn gets shorter by its share, all
## of it off the pause. Parts of a tick are kept for the next one, so the long run is exact.
func _hurried(a: Ability, pause: int) -> int:
	var before := _before_pause(a)
	var exact := (before + pause) * 100.0 * (1.0 + quick) / rate() - before * 100.0 + mods.owed
	var out := maxi(1, int(exact) / 100)
	mods.owed = clampi(int(exact) - out * 100, 0, 99)
	return out


## The same to the eye: ticks the pause after a weapon in `slot` takes, for what is drawn and heard.
func pause_of(slot: int) -> float:
	var a: Ability = hero.abilities[slot]
	var pause := a.recover_ticks(self)
	if not _weapon(slot) or pause <= 0:
		return pause
	var before := _before_pause(a)
	return maxf(1.0, (before + pause / (1.0 + quick)) * (1.0 + quick) / rate() - before)


## How much faster than plain the move after a weapon in `slot` has to be shown to be done in time.
func pace_shown(slot: int) -> float:
	var a: Ability = hero.abilities[slot] if hero else null
	return maxf(1.0, a.recover_ticks(self) / pause_of(slot)) if a and a.recover_ticks(self) > 0 else 1.0


## Ticks from a shot of a gun to the next, `plain` without anything. Call it once a shot: it keeps the parts.
func gap(plain: int) -> int:
	if mods.haste() <= 0.0:
		return maxi(1, roundi(plain / (1.0 + quick)))
	var exact := plain * 100.0 / rate() + mods.owed
	var out := maxi(1, int(exact) / 100)
	mods.owed = clampi(int(exact) - out * 100, 0, 99)
	return out


func _try(p: Node, c: Command, slot: int) -> void:
	if not can_use(slot):
		return
	var a: Ability = hero.abilities[slot]
	if not a.can_start(p, c):
		refused = slot
		refused_slot = slot
		refused_tick = p._tick
		return
	if not _weapon(slot) and phase[WEAPON] == Phase.WINDUP: # drops the swing, but not the time it takes
		phase[WEAPON] = Phase.RECOVER
		left[WEAPON] += hero.abilities[WEAPON].recover_ticks(self)
	for other: int in hero.used:
		if other != WEAPON and not _weapon(slot) and hero.abilities[other].weapon and phase[other] == Phase.WINDUP:
			phase[other] = Phase.RECOVER
			left[other] += hero.abilities[other].recover_ticks(self)
	_enter(a, slot, Phase.WINDUP)
	moments.append([slot, Moment.START])
	a.predicted(p, c, Moment.START)


## Ready, charged, hands free and not silenced.
func can_use(slot: int) -> bool:
	var a: Ability = hero.abilities[slot]
	if not a or phase[slot] != Phase.READY or mods.cost(a) > charge or under > 0 or not a.keyed(self):
		return false
	if not _weapon(slot) and status[SILENCE] > 0:
		return false
	for other: int in a.not_while:
		if phase[other] == Phase.ACTIVE:
			return false
	for other: int in hero.used:
		if other != slot and _busy(other) and not (_weapon(other) and not _weapon(slot)):
			return false
	return true


func _weapon(slot: int) -> bool:
	return slot == WEAPON or hero.abilities[slot].weapon


## Whether this command was fighting: the weapon at work, or an attack begun or landed, whatever it met.
func fights() -> bool:
	for slot: int in hero.used:
		if _weapon(slot) and (phase[slot] == Phase.WINDUP or phase[slot] == Phase.ACTIVE):
			return true
	return moments.any(func(m: Array) -> bool:
		return m[1] != Moment.END and m[1] != Moment.BREAK and (_weapon(m[0]) or hero.abilities[m[0]].attacks))


func _busy(slot: int) -> bool:
	return phase[slot] == Phase.WINDUP or phase[slot] == Phase.RECOVER \
			or phase[slot] == Phase.ACTIVE and not hero.abilities[slot].free_hands


## Cuts off wind-ups that can still be stopped, and with `dead` whatever is held up by the player.
func break_off(dead: bool) -> void:
	for slot: int in hero.used:
		var a: Ability = hero.abilities[slot]
		if phase[slot] == Phase.WINDUP and left[slot] > a.no_return and (dead or a.breaks or not _weapon(slot)):
			phase[slot] = Phase.READY
			left[slot] = 0
			if not _weapon(slot): # a stopped ability waits its time like a used one
				_enter(a, slot, Phase.WAITING)
			if a.cost: # stopping an ultimate is worth something: half of it is gone
				charge = charge / 2
				bonus = bonus / 2
			moments.append([slot, Moment.BREAK])
		elif dead and phase[slot] == Phase.ACTIVE and (a.shield > 0.0 or a.ends_on_death):
			_enter(a, slot, Phase.WAITING)
	if dead:
		status[HELD] = 0
		under = 0
		for slot: int in hero.used:
			hero.abilities[slot].on_death(self)


# ---- status effects

func affect(kind: int, ticks: int, percent := 100) -> void:
	if worn[kind] > WORN_IN and status[kind] == 0 or steady():
		return
	status[kind] = maxi(status[kind], mods.held_for(ticks))
	if kind == SLOW:
		slow_to = percent
	elif kind == SILENCE:
		break_off(false)


## Below ground or not sent: there is nobody to draw or meet.
static func absent(act_byte: int) -> bool:
	return act_byte & ACT_WHAT == ACT_UNDER or act_byte & ACT_WHAT == ACT_GONE


## `legs` is what walking on the ground multiplies by (items), `rally` a friend's speed on top of that. A
## burst of their own does not add to the rally: the bigger of the two counts.
func speed(legs := 1.0, rally := 0.0) -> float:
	var out := slow_to / 100.0 if status[SLOW] > 0 else 1.0
	var faster := 1.0
	for slot: int in hero.used:
		if phase[slot] == Phase.WINDUP:
			out *= hero.abilities[slot].windup_speed
		elif phase[slot] == Phase.ACTIVE:
			faster = maxf(faster, hero.abilities[slot].haste(self))
	return out * maxf(faster * legs, legs + rally)


## Ends this ACTIVE ability at once, from inside a step.
func finish(p: Node, c: Command, slot: int) -> void:
	var a: Ability = hero.abilities[slot]
	if not a or phase[slot] != Phase.ACTIVE:
		return
	_enter(a, slot, Phase.RECOVER)
	moments.append([slot, Moment.END])
	a.predicted(p, c, Moment.END)


## Share of normal speed that what the hands are doing leaves. Unlike speed(), nothing that keeps a slow
## off someone changes it.
func pace() -> float:
	var out := 1.0
	for slot: int in hero.used:
		out *= hero.abilities[slot].pace(self)
	return out


## Nothing slows, holds, staggers or shoves them, see Ability.steadies().
func steady() -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].steadies(self):
			return true
	return false


func kept_down() -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].keeps_down(self):
			return true
	return false


## The share of damage to them that gets through what they are doing.
func tough() -> float:
	var out := 1.0
	for slot: int in hero.used:
		out *= hero.abilities[slot].toughens(self)
	return out


## False while something that needs both hands winds up or goes on.
func can_fire() -> bool:
	for slot: int in hero.used:
		if phase[slot] == Phase.WINDUP and hero.abilities[slot].windup_holds_fire or phase[slot] == Phase.ACTIVE and hero.abilities[slot].braced:
			return false
	# nor on the very tick it lets go: the abilities act after the gun on the server, before it at home
	return not moments.any(func(m: Array) -> bool: return m[1] == Moment.LAND and hero.abilities[m[0]].windup_holds_fire)


## Charge for what the ring or, with `ring` false, something else of theirs stops.
func earn(ticks: float, ring := true) -> void:
	stopped += ticks
	if ring:
		ringed += ticks
	_build(ticks * mods.loud())


func _build(ticks: float) -> void:
	if hero.charge > 0 and charging:
		charge = mini(charge + roundi(ticks), mods.charge_full(hero))


## Charge for damage dealt and healing done. With Hero.deed_cap, at most that much of one charge comes
## from them, and parts of a tick are kept until they make one.
func deed(ticks: float) -> void:
	if hero.deed_cap <= 0:
		_build(ticks)
		return
	if hero.charge <= 0 or not charging:
		return
	_owed += ticks
	var whole := mini(int(_owed), hero.deed_cap - bonus)
	_owed -= int(_owed)
	whole = clampi(whole, 0, maxi(0, mods.charge_full(hero) - charge))
	charge += whole
	bonus += whole


## Takes them below ground, to come up at `to`. A weapon half swung is dropped.
func go_under(to: Vector3) -> void:
	under = UNDER_TICKS
	under_to = to
	for slot: int in hero.used:
		if phase[slot] == Phase.WINDUP and _weapon(slot):
			phase[slot] = Phase.RECOVER
			left[slot] = maxi(1, hero.abilities[slot].recover_ticks(self))


## Whether a hole may take them: not held, not just come up, and not winding up anything but a weapon.
func holes_take() -> bool:
	if hole_rest > 0 or status[HELD] > 0 or under > 0:
		return false
	for slot: int in hero.used:
		if phase[slot] == Phase.WINDUP and not _weapon(slot) or phase[slot] == Phase.ACTIVE and hero.abilities[slot].braced:
			return false
	return true


## Cannot walk or jump: held, or doing something that takes standing still.
func rooted() -> bool:
	if status[HELD] > 0:
		return true
	for slot: int in hero.used:
		var a: Ability = hero.abilities[slot]
		if phase[slot] == Phase.WINDUP and a.still_windup or phase[slot] == Phase.ACTIVE and a.still_active:
			return true
	return false


# ---- asked by others

func unseen() -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].unseen(self):
			return true
	return false


## Metres beyond which the other crew may not know where this player is, 0 for no hiding.
func hidden_beyond() -> float:
	var out := 0.0
	for slot: int in hero.used:
		var far: float = hero.abilities[slot].hidden_beyond(self)
		if far > 0.0 and (out == 0.0 or far < out):
			out = far
	return out


## Dead, but getting up by themselves, see Ability.rises().
func rises() -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].rises(self):
			return true
	return false


## `bits` as in shown(): whether someone who shows them walks without a sound.
## See Ability.veiled. `bits` is what this screen was last told of them.
func veiled(bits: int) -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].veiled(bits):
			return true
	return false


func quiet(bits: int) -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].quiet(bits):
			return true
	return false


## `bits` as in shown(): metres at which the other crew hears their steps, 0 for the usual.
func heavy(bits: int) -> float:
	var out := 0.0
	for slot: int in hero.used:
		out = maxf(out, hero.abilities[slot].heavy(bits))
	return out


func hurt() -> void:
	for slot: int in hero.used:
		hero.abilities[slot].on_hurt(self)


## Metres of the ring this player holds up right now, 0 for none.
func shield() -> float:
	for slot: int in hero.used:
		if phase[slot] == Phase.ACTIVE and hero.abilities[slot].shield > 0.0 and under == 0:
			return hero.abilities[slot].shield
	return 0.0


## What everyone may see besides act(), see Ability.shown().
func shown() -> int:
	var out := 0
	for slot: int in hero.used:
		out |= hero.abilities[slot].shown(self)
	return out


## True when the next command may be judged against the picture this player has.
func needs_view() -> bool:
	for slot: int in hero.used:
		if hero.abilities[slot].looking(self):
			return true
	return false


## Keys whose letting go starts something: kept down for a player whose commands stopped coming.
func holding() -> int:
	var out := 0
	for slot: int in hero.used:
		if held >> slot & 1 == 1 and hero.abilities[slot].on_release:
			out |= BUTTONS[slot]
	return out


func act() -> int:
	if under > 0:
		return ACT_UNDER
	var out := 0
	for slot: int in hero.used:
		if _busy(slot):
			out = slot + 1 | phase[slot] << 3
			if not _weapon(slot):
				break
	if out == 0 and status[HELD] > 0:
		out = ACT_HELD
	if shield() > 0.0:
		out |= ACT_SHIELD
	if status[SLOW] > 0:
		out |= ACT_SLOW
	if status[SILENCE] > 0:
		out |= ACT_SILENCE
	return out


# ---- packing: the hero, two bytes per ability, and the rest only while it matters

func save() -> PackedByteArray:
	var b := PackedByteArray()
	var affected := status[0] | status[1] | status[2] | worn[0] | worn[1] | worn[2] != 0
	var holed := under > 0 or hole_rest > 0
	b.resize(3 + hero.used.size() * 2 + (2 if hero.charge > 0 else 0) + (2 if hero.deed_cap > 0 else 0) + memory.size() * 2 + (7 if affected else 0) + (8 if holed else 0))
	b[0] = hero.index
	b[1] = held
	b[2] = int(charging) | int(affected) << 1 | int(holed) << 2 | int(mods.any()) << 3
	var o := 3
	for slot: int in hero.used:
		b.encode_u16(o, phase[slot] << 13 | left[slot])
		o += 2
	if hero.charge > 0:
		b.encode_u16(o, charge)
		o += 2
	if hero.deed_cap > 0:
		b.encode_u16(o, bonus)
		o += 2
	for word: int in memory:
		b.encode_u16(o, word)
		o += 2
	if affected:
		for kind in KINDS:
			b[o + kind] = status[kind]
			b[o + KINDS + kind] = worn[kind]
		b[o + KINDS * 2] = slow_to
		o += KINDS * 2 + 1
	if holed:
		b[o] = under
		b[o + 1] = hole_rest
		for i in 3:
			b.encode_s16(o + 2 + i * 2, clampi(roundi(under_to[i] / Wire.POS_STEP), -32768, 32767))
	if mods.any():
		b.append_array(mods.write())
	return b


## `b` must be for the hero this kit has.
func load_state(b: PackedByteArray) -> void:
	held = b[1]
	charging = b[2] & 1 != 0
	var o := 3
	for slot: int in hero.used:
		var v := b.decode_u16(o)
		phase[slot] = v >> 13
		left[slot] = v & 0x1FFF
		o += 2
	if hero.charge > 0:
		charge = b.decode_u16(o)
		o += 2
	if hero.deed_cap > 0:
		bonus = b.decode_u16(o)
		o += 2
	for i in memory.size():
		memory[i] = b.decode_u16(o)
		o += 2
	var affected := b[2] & 2 != 0
	for kind in KINDS:
		status[kind] = b[o + kind] if affected else 0
		worn[kind] = b[o + KINDS + kind] if affected else 0
	if affected:
		slow_to = b[o + KINDS * 2]
		o += KINDS * 2 + 1
	var holed := b[2] & 4 != 0
	under = b[o] if holed else 0
	hole_rest = b[o + 1] if holed else 0
	if holed:
		under_to = Vector3(b.decode_s16(o + 2), b.decode_s16(o + 4), b.decode_s16(o + 6)) * Wire.POS_STEP
		o += 8
	if b[2] & 8:
		mods.read(b, o)
	elif mods.any():
		mods.own(Items.none(), PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))
