extends RefCounted
## THE ONE PLACE BALI'S LOOK, HANDS, EFFECTS AND SOUNDS READ FROM: what he is doing, for his own screen and for everybody
## else's alike, each at the tick that screen is showing. Nothing else of his rules (abilities/bali_*.gd) is needed.
##
##   var seen := State.Watch.new()          # one for each body, pair of hands, effect or ear: it remembers the last frame
##   seen.follow(player, now)               # once a drawn frame; `now` is what show_act(act, now) was given
##                                          # (elsewhere State.time_of(player) gives the same number)
##
## and then, until the next frame. "One frame" words are true for exactly one follow().
##
##   seen.what       "" | "thrust" | "leap" | "vault" | "throw" | "back": what his hands do. "back": the spear comes home
##   seen.phase      Ability.Phase: WINDUP, ACTIVE, RECOVER, 0 for nothing
##   seen.since      seconds in that phase
##   seen.wind       0..1 of the wind-up, 1 once it is over
##   seen.empty      his hands are empty: from the spear leaving them until it is in them again
##
##   LEFT CLICK
##   seen.blow       "thrust" | "right" | "left" | "kick": the blow under way or the last one
##   seen.struck     one frame: this blow is out, at its full length. The point goes THRUST_REACH, a fist FIST_REACH from the eye
##
##   LEAP
##   seen.leap       "" | "sink" | "fly"
##   seen.leap_way   one metre long: where he flies, from the first tick of "fly"
##   seen.leaped     one frame: he leaves the ground
##   seen.landed     one frame: the leap is over, or the dive has come down
##   seen.hit        with `landed` and until the next leap or vault: it met somebody (or something they built)
##
##   VAULT (ultimate)
##   seen.vault      "" | "plant" | "rise" | "top" | "dive" | "stuck"
##   seen.vault_since  seconds in that part. How long each may last: PLANT, RISE, WAITS, dive_whole, STUCK
##   seen.plant      where the butt of the spear stands on the ground, from "plant" to the end of "rise". INF otherwise.
##                   It is lifted off that spot LIFTS ticks into "rise"
##   seen.plant_way  level, one metre long: the way he goes
##   seen.mark       where the point comes down: "dive", "stuck" and the frame of landing. INF otherwise
##   seen.dive_from  where his feet were as he dived, seen.dive_share 0..1 how far he has come
##   seen.stuck_left seconds until the point is out of the ground again
##   seen.cut        one frame: a leap, vault or throw was broken off by a stagger, a hold or his death
##   State.aim(player)  his own screen only: {ok, at, feet} where the dive would go now, {} while there is none to aim
##
##   THE SPEAR (Q)
##   seen.spear      Spear.HAND | AIR | PERSON | WORLD | CART | CORD (torn back, flying home) | GRIP (his hand is on it, pulling)
##   seen.spear_at   the middle of what is seen of it: its POINT. INF in his hand, or in somebody this screen cannot see
##   seen.spear_way  the way the point looks, one metre long. The butt is LONG metres behind it
##   seen.spear_in   the Player who has it in them, or null; also while his hand is on it there
##   seen.spear_since  seconds in that place
##   seen.spear_left seconds until he tears it back by the cord, INF in his hand or in the air
##   seen.spear_back 0..1 of the way home (CORD) or of the pull (GRIP), else 0
##   seen.thrown, seen.sticks, seen.torn, seen.gripped, seen.home   one frame each: it leaves his hand; it has gone into
##                   somebody or something; the cord tears it loose; he takes hold of it; his hands are full again
##   seen.near       his own screen only: Q would take it back now
##   State.has_spear(q, tick)  the Balis whose spear is in `q`, an Array of Players: for the one who takes more damage
##
## The cord runs from his bracer to spear_at - spear_way * CORD_AT for as long as `empty`.
##
## Told once to every screen (Session.told, ServerSide.tell), with what only the server knows. Slots are -1 for nobody:
##   "bali_hit"    [slot, blow 0..3 (BLOWS), victim's slot, at, met]   a blow met somebody, or "thing", "bell", "screen", "wall", "cart"
##   "bali_leap"   [slot, victim's slot, at, kick]    the point (or the foot) of the leap met them, or something built
##   "bali_land"   [slot, at, victim's slot, [slots hurt beside them]]   the dive has come down
##   "bali_throw"  [slot, tick, from, way]            the spear leaves his hand; on his own screen at once
##   "bali_stick"  [slot, victim's slot, met, at, way] it has stopped: "player", "wall", "cart", "bell", "screen", "ring", "thing" or "" (out of reach)
##   "bali_grip"   [slot, victim's slot, at]          he pulls it out by hand; "bali_out" the same as it comes out
##   "bali_cord"   [slot, at]                         the cord tears it loose
## Everything that lasts is a Thing of his as well, so whoever joins late sees it too: see _spear() and _vault() below.

const Kit := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase
const Lob := preload("res://abilities/lob.gd")
const Wire := preload("res://net/wire.gd")
const Here := preload("res://abilities/bali_state.gd")

enum Spear { HAND, AIR, PERSON, WORLD, CART, CORD, GRIP }

const SPEAR := Kit.ONE # the slot of Empty hands
const VAULT := Kit.ULTIMATE

const LONG := 2.15 # metres, the spear
const CORD_AT := 0.42 # metres behind the point: the binding the cord is tied to
const GREEN := Color("b7c56a") # his one colour, see kits/BALI.md

# ---- how long things take, in ticks

const THRUST_WINDUP := 7 # 0.12 s
const THRUST_EVERY := 36
const FIST_WINDUP := 6
const FIST_EVERY := 20 # 0.34 s
const GOES_ON := 54 # 0.9 s from one blow to the start of the next, or the row begins again
const SINK := 11 # 0.18 s
const FLIES := 32 # 8 m at 15 m/s
const PLANT := 15
const RISE := 36
const LIFTS := 5 # 0.08 s into the rise the butt leaves the ground
const WAITS := 21 # 0.35 s at the top
const DIVES := Vector2(9.0, 36.0) # metres a second as he tips over, and from 0.18 s on
const STUCK := 27 # 0.45 s
const THROW := 27 # 0.45 s
const LASTS := 300 # 5 s
const TEAR := 21 # 0.35 s on the cord
const GRIP := 15 # 0.25 s by hand
const LOOSE := 24 # from the death of who has it in them until he tears it back: his own machine hears of it before

const THRUST_REACH := 3.6 # what the lunge and the point can be seen to cover, see kits/BALI-MOVES.md
const FIST_REACH := 2.2
const THROW_SPEED := 46.0
const THROW_FALLS := 4.0
const THROW_REACH := 35.0

# ---- his predicted state, Kit.memory

const FLAGS := 0
const BLOW := 1 # the last blow, two bits; above it the ticks left to go on with the row
const YAW := 2 # of the leap or the vault
const PITCH := 3 # of the leap
const CLOCK := 4 # commands in this part of the vault
const BASE := 5 # height of the ground the vault began on
const MARK := 6 # and 7, 8: where the point comes down
const MET := 9 # who the leap or the dive met: slot + 1, or BUILT and the number of a Thing. The same on both machines as a rule
const WORDS := 10
const BUILT := 0x8000

# flags
const STAGE := 7 # the part of the vault, see below
const HIT := 8
const PLANTING := 16 # the wind-up of a vault
const LEVEL := 32 # the leap keeps to the ground
const STOPPED := 64
const WANTS := 128 # left click has been pressed in the rise
const BY_HAND := 256
const LEAPING := 512
const FEET := 1024 # the leap is a kick
const DROPS := 2048 # out of a vault that was cut off in the air: he falls straight down and can do nothing about it
const AGAIN := 4096 # the leap felled somebody, see its card

enum Stage { NONE, RISE, TOP, DIVE, STUCK }

# ---- what everyone is told in one byte, Kit.shown()

const SHOWN_EMPTY := 1
const SHOWN_BLOW := 6
const SHOWN_STAGE := 56
const SHOWN_HIT := 64

const BLOWS: Array[String] = ["thrust", "right", "left", "kick"]

# ---- his Things. Both numbers sent with one, `extra` and `health`, carry what it needs.

# the spear, of Q: extra >> 13 is where, `health` its yaw. In somebody: extra & 255 their slot, five bits of
# pitch above it, and the yaw is told from theirs. Else 13 bits of pitch. In the air `pos` is where it was thrown from and
# `born` when; stuck, `pos` is the point and `lands` when it went in. On the cart both are the cart's own.
# `gone` is when it is in his hand again.
enum Place { AIR, PERSON, WORLD, CART, HAND_PERSON, HAND_WORLD, HAND_CART, CORD } # HAND_: he is pulling it out. CORD: torn loose
const SLACK := 4 # ticks a spear that is being pulled is there longer than the pull, for commands that come late
# the vault: extra >> 14 is 1 for the plant (pos the butt, lands the rise, 14 bits of yaw) and 2 for the dive (pos the mark, born
# the dive, lands its end; the other 30 bits lead from there to where he dived)
const KIND_PLANT := 1
const KIND_DIVE := 2


static func bits(kit: RefCounted) -> int:
	var flags: int = kit.memory[FLAGS]
	return (SHOWN_EMPTY if empty(kit) else 0) | (kit.memory[BLOW] & 3) << 1 | (flags & STAGE) << 3 | (SHOWN_HIT if flags & HIT else 0)


## His spear is out of his hands.
static func empty(kit: RefCounted) -> bool:
	return kit.phase[SPEAR] in [Phase.ACTIVE, Phase.RECOVER]


static func stage(kit: RefCounted) -> int:
	return kit.memory[FLAGS] & STAGE


static func set_stage(kit: RefCounted, to: int) -> void:
	kit.memory[FLAGS] = kit.memory[FLAGS] & ~STAGE | to
	kit.memory[CLOCK] = 0


## Metres a second `n` ticks into the dive: he tips over, and falls faster and faster.
static func dive_speed(n: int) -> float:
	return minf(DIVES.y, DIVES.x + (DIVES.y - DIVES.x) * n / 11.0)


## Ticks a dive over so many metres takes.
static func dive_ticks(far: float) -> int:
	var n := 0
	while far > 0.0:
		far -= dive_speed(n) / 60.0
		n += 1
	return maxi(3, n)


static func pack_yaw(yaw: float) -> int:
	return roundi(yaw * 65536.0 / TAU) & 0xFFFF


static func pack_pitch(pitch: float) -> int:
	return roundi(clampf(pitch, -PI / 2, PI / 2) * 65534.0 / PI) + 32768


static func yaw_of(kit: RefCounted) -> float:
	return kit.memory[YAW] * TAU / 65536.0


## The way of the leap, one metre long.
static func way_of(kit: RefCounted) -> Vector3:
	return Basis.from_euler(Vector3((kit.memory[PITCH] - 32768) * PI / 65534.0, yaw_of(kit), 0)) * Vector3.FORWARD


static func flat_of(kit: RefCounted) -> Vector3:
	return Basis(Vector3.UP, yaw_of(kit)) * Vector3.FORWARD


static func put_mark(kit: RefCounted, at: Vector3) -> void:
	for i in 3:
		kit.memory[MARK + i] = clampi(roundi(at[i] / Wire.POS_STEP), -32768, 32767) & 0xFFFF


static func mark_of(kit: RefCounted) -> Vector3:
	return Vector3(_metres(kit.memory[MARK]), _metres(kit.memory[MARK + 1]), _metres(kit.memory[MARK + 2]))


static func _metres(word: int) -> float:
	return (word - 65536 if word >= 32768 else word) * Wire.POS_STEP


## The tick at which this player saw the others with command `c`, as far as that is believed: the same on both machines,
## for what is judged inside step(). Only while Ability.looking() asks for it.
static func view_of(p: Node, c: RefCounted) -> float:
	return Session.server.seen_by(p, c) if Session.server else c.view


# ---- the spear as a Thing

static func way_from(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


static func turn_of(way: Vector3) -> Vector2:
	return Vector2(atan2(-way.x, -way.z), asin(clampf(way.y, -1.0, 1.0)))


## Server: what is sent of a spear at `place` that looks along `way` (from the person's own yaw, or in the cart's own axes).
static func pack_spear(place: int, way: Vector3, slot := 0) -> Array:
	var turn := turn_of(way)
	var up := (turn.y + PI / 2) / PI
	var extra := place << 13 | (roundi(up * 31.0) << 8 | slot & 255 if place in [Place.PERSON, Place.HAND_PERSON] else roundi(up * 8191.0))
	return [extra, pack_yaw(turn.x)]


static func place_of(t: RefCounted) -> int:
	return t.extra >> 13


static func in_person(t: RefCounted) -> bool:
	return place_of(t) in [Place.PERSON, Place.HAND_PERSON]


static func by_hand(t: RefCounted) -> bool:
	return place_of(t) in [Place.HAND_PERSON, Place.HAND_WORLD, Place.HAND_CART]


## The way it looks, in the person's or the cart's own axes if it is there.
static func way_in(t: RefCounted) -> Vector3:
	var up: float = (t.extra >> 8 & 31) / 31.0 if in_person(t) else (t.extra & 8191) / 8191.0
	return way_from(t.health * TAU / 65536.0, up * PI - PI / 2)


## The spear of the Bali in `owner`'s slot that is out of his hands at `tick`, or null.
static func spear_of(owner: int, tick: float) -> RefCounted:
	for i in range(Session.things.all.size() - 1, -1, -1):
		var t: RefCounted = Session.things.all[i]
		if t.owner == owner and t.slot == SPEAR and t.ability.get("is_balis_spear") and tick >= t.born - 1.0 and tick < t.gone:
			return t
	return null


static func has_spear(q: Node, tick: float) -> Array:
	var out := []
	for t: RefCounted in Session.things.all:
		if t.slot == SPEAR and t.ability.get("is_balis_spear") and in_person(t) and t.extra & 255 == q.slot and tick >= t.lands and tick < t.gone:
			var p: Node = Session.by_slot(t.owner)
			if p:
				out.append(p)
	return out


static func dive_offset(t: RefCounted) -> Vector3:
	var all: int = (t.extra & 0x3FFF) << 16 | t.health
	return Vector3((all >> 20 & 1023) - 512, (all >> 10 & 1023) - 512, (all & 1023) - 512) / 32.0


static func pack_dive(off: Vector3) -> Array:
	var all := 0
	for i in 3:
		all = all << 10 | clampi(roundi(off[i] * 32.0) + 512, 0, 1023)
	return [KIND_DIVE << 14 | all >> 16, all & 0xFFFF]


# ---- what his own machine knows before the server says it

static var said := {} ## His own slot -> {plant, way, plant_tick, from, dive_tick, throw: {born, from, way, ends, met, who}}


static func note(p: Node, key: String, what: Variant) -> void:
	if p.is_local:
		if not said.has(p.slot):
			said[p.slot] = {}
		said[p.slot][key] = what


static func noted(p: Node, key: String, none: Variant) -> Variant:
	return said.get(p.slot, {}).get(key, none) if p.is_local else none


static func time_of(p: Node) -> float:
	if p.is_local:
		return p._tick - 1.0 + Engine.get_physics_interpolation_fraction()
	if Session.client:
		return minf(Session.client.view_tick, Session.client.newest)
	return NetworkTime.tick - 1.0 + Engine.get_physics_interpolation_fraction()


static func aim(p: Node) -> Dictionary:
	if not p.is_local or not p.alive or p.kit.phase[VAULT] != Phase.ACTIVE or not stage(p.kit) in [Stage.RISE, Stage.TOP]:
		return {}
	return p.hero.abilities[VAULT].plan(p, p.look.x, p.look.y)


# ---- what a screen makes of it

class Watch:
	const NAMES := {Kit.WEAPON: "thrust", Kit.ALT: "leap", VAULT: "vault", SPEAR: "throw"}

	var what := ""
	var phase := 0
	var since := 0.0
	var wind := 0.0
	var empty := false
	var blow := "thrust"
	var struck := false
	var leap := ""
	var leap_way := Vector3.ZERO
	var leaped := false
	var landed := false
	var hit := false
	var vault := ""
	var vault_since := 0.0
	var plant := Vector3.INF
	var plant_way := Vector3.FORWARD
	var mark := Vector3.INF
	var dive_from := Vector3.INF
	var dive_whole := 0.5
	var dive_share := 0.0
	var stuck_left := 0.0
	var cut := false
	var spear := Spear.HAND
	var spear_at := Vector3.INF
	var spear_way := Vector3.FORWARD
	var spear_in: Node = null
	var spear_since := 0.0
	var spear_left := INF
	var spear_back := 0.0
	var thrown := false
	var sticks := false
	var torn := false
	var gripped := false
	var home := false
	var near := false

	var _slot := -1
	var _from := 0.0
	var _vault_from := 0.0
	var _spear_from := 0.0
	var _flight := {} # {born, from, way} of the spear in the air, kept until it is drawn at its end
	var _last := Vector3.INF # where the point was drawn last
	var _was_way := Vector3.FORWARD
	var _seen_once := false

	func follow(p: Node, now: float) -> void:
		var own: bool = p.is_local
		if not own:
			p.track.sample(now) # whoever judged a shot since the last frame has left it elsewhere
		var act: int = p.kit.act() if own else p.track.act
		var bits: int = p.kit.shown() if own else p.track.shown
		var alive: bool = p.alive if own else p.track.alive
		var slot := (act & Kit.ACT_SLOT) - 1
		var doing := (act & Kit.ACT_PHASE) >> 3
		if not alive or not NAMES.has(slot) or Kit.absent(act):
			slot = -1
			doing = 0
		var was_slot := _slot
		var was_phase := phase
		var was_vault := vault
		if slot != _slot or doing != phase:
			_from = now
		_slot = slot
		phase = doing
		since = maxf(0.0, (now - _from) / 60.0)
		what = "back" if slot == SPEAR and doing == Phase.RECOVER else NAMES.get(slot, "")
		wind = 0.0 if slot < 0 else 1.0 if doing != Phase.WINDUP else clampf(since * 60.0 / _windup(slot, bits), 0.0, 1.0)
		empty = alive and bits & SHOWN_EMPTY != 0
		blow = BLOWS[(bits & SHOWN_BLOW) >> 1]
		struck = slot == Kit.WEAPON and doing == Phase.RECOVER and (was_slot != slot or was_phase != doing)
		hit = bits & SHOWN_HIT != 0
		# ---- the leap
		var was_leap := leap
		leap = "" if slot != Kit.ALT else "sink" if doing == Phase.WINDUP else "fly" if doing == Phase.ACTIVE else ""
		leaped = leap == "fly" and was_leap != "fly"
		if leap == "fly":
			leap_way = Here.way_of(p.kit) if own else Here.way_from(p.track.yaw, p.track.pitch) if leaped else leap_way
		# ---- the vault
		var part: int = (bits & SHOWN_STAGE) >> 3 if alive else 0
		vault = "plant" if slot == VAULT and doing == Phase.WINDUP else ["", "rise", "top", "dive", "stuck"][part] if part < 5 else ""
		if vault != was_vault:
			_vault_from = now
		vault_since = maxf(0.0, (now - _vault_from) / 60.0)
		landed = was_leap == "fly" and leap == "" and alive or was_vault == "dive" and (vault == "stuck" or vault == "" and hit and alive)
		cut = was_leap == "sink" and leap == "" or was_vault in ["rise", "top"] and vault == "" or was_vault == "dive" and vault == "" and not landed \
				or was_vault == "plant" and vault == "" or was_slot == SPEAR and was_phase == Phase.WINDUP and slot != SPEAR and not empty
		_vault(p, now, own)
		_spear(p, now, own, alive)
		_seen_once = true

	static func _windup(slot: int, bits: int) -> int:
		match slot:
			Kit.ALT:
				return SINK
			VAULT:
				return PLANT
			SPEAR:
				return THROW
		return FIST_WINDUP if bits & SHOWN_EMPTY else THRUST_WINDUP

	func _vault(p: Node, now: float, own: bool) -> void:
		plant = Vector3.INF
		stuck_left = maxf(0.0, STUCK / 60.0 - vault_since) if vault == "stuck" else 0.0
		if vault == "" and not landed:
			mark = Vector3.INF
			dive_from = Vector3.INF
			dive_share = 0.0
			return
		if own:
			if vault in ["plant", "rise"]:
				plant = Here.noted(p, "plant", Vector3.INF)
				plant_way = Here.noted(p, "way", Vector3.FORWARD)
			if vault in ["dive", "stuck"]:
				mark = Here.mark_of(p.kit)
				dive_from = Here.noted(p, "from", p.global_position)
		else:
			for t: RefCounted in Session.things.all:
				if t.owner != p.slot or t.slot != VAULT or not t.ability.get("is_balis_vault") or now < t.born - 1.0 or now >= t.gone:
					continue
				if t.extra >> 14 == KIND_PLANT and vault in ["plant", "rise"]:
					plant = t.pos
					plant_way = Basis(Vector3.UP, (t.extra & 0x3FFF) * TAU / 16384.0) * Vector3.FORWARD
				elif t.extra >> 14 == KIND_DIVE and vault in ["dive", "stuck"]:
					mark = t.pos
					dive_from = t.pos + Here.dive_offset(t)
		if mark != Vector3.INF and dive_from != Vector3.INF:
			dive_whole = Here.dive_ticks(mark.distance_to(dive_from) - 0.6) / 60.0 # his feet stop short of it
			dive_share = clampf(vault_since / dive_whole, 0.0, 1.0) if vault == "dive" else 1.0

	func _spear(p: Node, now: float, own: bool, alive: bool) -> void:
		var was := spear
		var t: RefCounted = Here.spear_of(p.slot, now) if alive else null
		near = own and alive and empty and p.hero.abilities[SPEAR].usable_now(p)
		spear_in = null
		spear_back = 0.0
		spear_left = INF
		if not empty:
			spear = Spear.HAND
			spear_at = Vector3.INF
			_flight = {}
		elif own and _own_flight(p, now, t):
			pass
		elif t:
			_in_world(p, t, now, own)
		else: # his hands are empty and nothing is known of it yet, or no more
			spear = was if was != Spear.HAND else Spear.AIR
		if spear in [Spear.CORD, Spear.GRIP] and _last != Vector3.INF:
			_homeward(p)
		if spear != was:
			_spear_from = now
		spear_since = maxf(0.0, (now - _spear_from) / 60.0)
		thrown = _seen_once and was == Spear.HAND and spear != Spear.HAND
		sticks = was in [Spear.HAND, Spear.AIR] and spear in [Spear.PERSON, Spear.WORLD, Spear.CART] and _seen_once
		torn = spear == Spear.CORD and was != Spear.CORD
		gripped = spear == Spear.GRIP and was != Spear.GRIP
		home = _seen_once and alive and was != Spear.HAND and spear == Spear.HAND

	## His own machine draws it from the tick he lets go, and stops it where it sees it stop, until the server has spoken.
	func _own_flight(p: Node, now: float, t: RefCounted) -> bool:
		var f: Dictionary = Here.noted(p, "throw", {})
		if not f or p.kit.phase[SPEAR] != Phase.ACTIVE or t and Here.place_of(t) != Place.AIR:
			return false
		var age: float = maxf(0.0, now - f.born)
		if age > f.ends + 40.0: # nobody has said anything for long
			return false
		_flight = f
		if age < f.ends:
			spear = Spear.AIR
			spear_at = Lob.at(f.from, f.way, THROW_SPEED, THROW_FALLS, age)
			spear_way = Lob.way_at(f.way, THROW_SPEED, THROW_FALLS, age).normalized()
		else: # it waits there a moment for the server's word
			spear = Spear.AIR
			spear_at = Lob.at(f.from, f.way, THROW_SPEED, THROW_FALLS, f.ends)
			spear_way = Lob.way_at(f.way, THROW_SPEED, THROW_FALLS, f.ends).normalized()
		_last = spear_at
		_was_way = spear_way
		return true

	func _in_world(p: Node, t: RefCounted, now: float, own: bool) -> void:
		var place: int = Here.place_of(t)
		if place == Place.AIR:
			_flight = {"born": t.born, "from": t.pos, "way": Here.way_in(t)}
		if place == Place.AIR or not own and now < t.lands and _flight:
			var age: float = maxf(0.0, now - _flight.born)
			spear = Spear.AIR
			spear_at = Lob.at(_flight.from, _flight.way, THROW_SPEED, THROW_FALLS, age)
			spear_way = Lob.way_at(_flight.way, THROW_SPEED, THROW_FALLS, age).normalized()
			_last = spear_at
			_was_way = spear_way
			return
		var whole := GRIP if Here.by_hand(t) or own and p.kit.memory[FLAGS] & BY_HAND else TEAR
		var pulls: bool = p.kit.phase[SPEAR] == Phase.RECOVER if own else Here.by_hand(t) or place == Place.CORD
		var left: float = p.kit.left[SPEAR] - (now - p._tick) if own else t.gone - now - (SLACK if pulls else TEAR)
		var at := Vector3.INF
		var way: Vector3 = Here.way_in(t)
		match place:
			Place.PERSON, Place.HAND_PERSON:
				spear_in = Session.by_slot(t.extra & 255)
				if spear_in and spear_in.view.visible:
					var turned := Basis(Vector3.UP, spear_in.view.global_rotation.y)
					way = turned * way
					at = spear_in.view.global_position + Vector3(0, spear_in.hero.body_height * IN_AT, 0)
			Place.CART, Place.HAND_CART:
				if Session.cart.is_here():
					var pose: Transform3D = Session.cart.at_time(now)
					at = pose * t.pos
					way = pose.basis * way
			_:
				at = t.pos
		spear_at = at
		spear_way = way
		if at != Vector3.INF:
			_last = at
			_was_way = way
		if pulls:
			spear = Spear.GRIP if whole == GRIP else Spear.CORD
			spear_back = clampf(1.0 - left / whole, 0.0, 1.0)
			spear_left = 0.0
			if spear == Spear.CORD:
				spear_in = null
		else:
			spear = Spear.PERSON if Here.in_person(t) else Spear.CART if place == Place.CART else Spear.WORLD
			spear_left = maxf(0.0, left / 60.0)

	## On its way to his hand, butt first.
	func _homeward(p: Node) -> void:
		if spear == Spear.GRIP:
			return
		var hand: Vector3 = p.view.global_position + Vector3(0, p.hero.eye * 0.8, 0)
		var k := spear_back * spear_back # torn loose, then faster and faster
		spear_at = _last.lerp(hand, k) + Vector3(0, 0.5 * sin(PI * k), 0)
		spear_way = _was_way.slerp((_last - hand).normalized(), minf(1.0, spear_back * 3.0)) if _last.distance_to(hand) > 0.1 and _was_way.dot((_last - hand).normalized()) > -0.99 else _was_way


const IN_AT := 0.62 # share of their height at which it is in somebody
