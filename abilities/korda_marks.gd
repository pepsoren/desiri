extends "res://abilities/ability.gd"
## What Korda leaves on people, one Thing each, and the Lash's flight. No key: the slot only holds them.
## - TIE: a thread tied to an enemy: a little slower, and seen by Korda's crew through walls.
## - TEAR: what a Lash hit goes on doing for two seconds.
## - GUARD: the extra health of a flip back to the first side.
## - CATCH: the Loop's hold on an enemy.
## `extra` says who (slot, and which of their lives) and what. They are made by the server and reach their
## player on the same command on both machines (Things.NOTICE), so a slow or a hold never pulls anyone back.

const State := preload("res://abilities/korda_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Playback := preload("res://abilities/korda_playback.gd")

const TIE := 1
const TEAR := 2
const GUARD := 3
const CATCH := 4

const TIED := 90 # ticks, 1.5 s
const SLOW_TO := 85 # percent of normal speed
const TEAR_DAMAGE := 20
const TEAR_LASTS := 120 # 2 s
const TEAR_EVERY := 30
const HOLD := 42 # 0.7 s
const GUARD_HEALTH := 40
const GUARD_LASTS := 240 # 4 s
const BOOST := 1.2 # the Lash on someone tied or marked, from in the dome


func _init() -> void:
	title = "Tied"
	passive = true
	thing_view = "res://abilities/korda_view.gd"
	shot_radius = 0.25
	shot_from_drawn = true
	shot_left = "korda_lash"
	shot_met = "korda_lash_end"
	shot_met_sound = "korda_lash_wall"
	shot_met_body = "korda_lash_hit"
	shot_passes = "korda_lash_by"


static func who(p: Node) -> int:
	return p.slot | p.life << 8


static func kind(t: RefCounted) -> int:
	return t.extra >> 12


## The mark of `what` that is on `p` and has not ended by `tick`, or null.
static func of(things: RefCounted, what: int, p: Node, tick: int) -> RefCounted:
	for t in things.all:
		if t.extra == who(p) | what << 12 and tick < t.gone and t.ability.get_script() == load("res://abilities/korda_marks.gd"):
			return t
	return null


static func _add(server: RefCounted, korda: Node, on: Node, what: int, lands: int, lasts: int, health := 0) -> RefCounted:
	var t: RefCounted = korda.things.add(korda, Kit.MOVE, on.global_position, server.now(), lands, lands + lasts, health)
	t.extra = who(on) | what << 12
	return t


static func tie(server: RefCounted, korda: Node, victim: Node) -> void:
	var now: int = server.now()
	if of(korda.things, TIE, victim, now):
		return
	var lasts: int = TIED + korda.kit.mods.card_ticks("tight_knot")
	_add(server, korda, victim, TIE, now + korda.things.notice, lasts)
	server.acted.emit({ability = "tie", player = korda.id, victim = victim.id, tick = now, lasts = lasts})


## Another hit starts it afresh, it never adds up.
static func tear(server: RefCounted, korda: Node, victim: Node) -> void:
	var now: int = server.now()
	var t := of(korda.things, TEAR, victim, now)
	if not t:
		t = _add(server, korda, victim, TEAR, now, TEAR_LASTS + 1)
	t.mark = now
	t.gone = now + TEAR_LASTS + 1
	t.owner = korda.slot
	t.changed = now


static func catch(server: RefCounted, korda: Node, victim: Node) -> void:
	_add(server, korda, victim, CATCH, server.now() + korda.things.notice, HOLD)
	server.acted.emit({ability = "catch", player = korda.id, victim = victim.id, tick = server.now()})


static func guard(server: RefCounted, korda: Node) -> void:
	var now: int = server.now()
	var had := of(korda.things, GUARD, korda, now)
	if had: # never twice the health
		korda.things.remove(had, now)
	_add(server, korda, korda, GUARD, now, GUARD_LASTS, GUARD_HEALTH + int(korda.kit.mods.card("spare_tape")))


func touch(t: RefCounted, p: Node, c: RefCounted, last: int) -> void:
	if t.ability != self or t.extra & 0xFFF != who(p) or last >= t.lands or c.tick < t.lands or t.gone <= t.lands:
		return # not theirs, or not the command it reaches them on
	var what := kind(t)
	if what == GUARD or what == TEAR or p.is_safe(c.tick):
		return
	if what == TIE:
		var lasts: int = t.gone - t.lands
		# a harder slow that still has longer to run stays as hard
		var to := mini(SLOW_TO, p.kit.slow_to) if p.kit.status[Kit.SLOW] > lasts else SLOW_TO
		p.kit.affect(Kit.SLOW, lasts, to)
	elif what == CATCH:
		p.kit.affect(Kit.HELD, t.gone - t.lands)


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var what := kind(t)
	if what == GUARD:
		return
	var now: int = server.now()
	var session: Node = server.session()
	var on: Node = session.by_slot(t.extra & 255)
	if not on or not on.alive or who(on) != t.extra & 0xFFF:
		session.things.remove(t, now)
		return
	if what == TIE and t.stands(now):
		session.reveals.show(t.crew, on.slot, session.reveals.OUTLINE, 4)
	elif what == TEAR and now > t.mark and (now - t.mark) % TEAR_EVERY == 0 and now - t.mark <= TEAR_LASTS:
		var owner: Node = session.by_slot(t.owner)
		server.damage(on, TEAR_DAMAGE * TEAR_EVERY / TEAR_LASTS, owner.id if owner else 0, false, true)


func soaks(server: RefCounted, t: RefCounted, p: Node, amount: float) -> float:
	if kind(t) != GUARD or t.crew != p.crew or t.extra & 0xFFF != who(p) or t.health <= 0 or amount <= 0.0:
		return 0.0
	var took := mini(t.health, ceili(amount))
	t.health -= took
	t.changed = server.now()
	return minf(amount, took)


func extra_health(t: RefCounted, p: Node, tick: int) -> int:
	return t.health if kind(t) == GUARD and t.crew == p.crew and t.extra & 0xFFF == who(p) and t.stands(tick) else 0


# ---- the Lash

func shot_ends(server: RefCounted, s: RefCounted, _at: Vector3, _off: Vector3, victim: Node, _met: String, _thing: Object) -> bool:
	var session: Node = server.session()
	var shooter: Node = session.by_slot(s.owner)
	if not victim or not shooter:
		return false
	var now: int = server.now()
	var dealt: float = s.damage
	var boost: bool = s.has_meta("boost")
	if boost and (of(session.things, TIE, victim, now) or Playback.marked(session.things, victim, now)):
		dealt *= BOOST
	if server.damage(victim, roundi(dealt), shooter.id, false, true) > 0.0 and victim.alive:
		tear(server, shooter, victim)
		if boost:
			tie(server, shooter, victim)
	return true


func shot_node(_color: Color) -> Node3D:
	return preload("res://abilities/korda_shapes.gd").lash()


func other_sounds() -> PackedStringArray:
	return ["korda_lash", "korda_lash_wall", "korda_lash_hit", "korda_lash_by", "korda_tie", "korda_tied", "korda_tie_off",
			"korda_tear", "korda_caught", "korda_guard", "korda_guard_hit", "korda_guard_off"]
