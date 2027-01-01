extends "res://abilities/ability.gd"
## Korda's ultimate (E), Last reel: the last day plays aloud in a dome round where they stood. Each enemy in
## it sees grey for a moment, once. It stops nobody and no shot. All the while Korda is on the far side, and in
## the dome the Lash comes faster, never needs rewinding, ties as Thread does and hits the tied and marked
## harder.

const State := preload("res://abilities/korda_state.gd")
const Kit := preload("res://abilities/kit.gd")

const WINDUP_TICKS := 90 # 1.5 s
const LASTS := 480 # 8 s
const RADIUS := 12.0
const GREY := 60 # ticks an enemy sees grey, 1 s
const UNDER := 2.0 # feet this far below its floor are still inside


func _init() -> void:
	title = "Last reel"
	attacks = true
	windup = WINDUP_TICKS
	active = LASTS
	cost = seconds(150)
	free_hands = true
	still_windup = true
	windup_holds_fire = true
	ends_on_death = true
	sound = "korda_reel_wind"
	thing_radius = RADIUS
	thing_height = RADIUS
	thing_view = "res://abilities/korda_view.gd"


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.LAND:
		p.kit.memory[State.SIDE] = 1
		p.kit.memory[State.DOME] = 2
		State.wind(p.kit)
	elif moment == Moment.END: # still on the far side, and Flip is there to be had
		p.kit.phase[Kit.ALT] = Phase.READY
		p.kit.left[Kit.ALT] = 0


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, _eye: Vector3) -> void:
	var now: int = server.now()
	match moment:
		Moment.START:
			var lands := now + windup
			var t = p.things.add(p, slot, p.global_position, now, lands, lands + p.kit.mods.active(self))
			t.mark = 0 # who has had the grey, a bit a player
			server.acted.emit({ability = "reel", player = p.id, tick = c.tick, at = t.pos, lands = lands, gone = t.gone})
		Moment.BREAK:
			p.things.cancel(p.things.of(p.slot, slot, now), now)


static func inside(t: RefCounted, feet: Vector3) -> bool:
	return feet.y >= t.pos.y - UNDER and feet.distance_to(t.pos) <= RADIUS


func touch(t: RefCounted, p: Node, c: RefCounted, _last: int) -> void:
	if t.ability == self and t.owner == p.slot and t.crew == p.crew and t.stands(c.tick) and inside(t, p.global_position):
		p.kit.memory[State.DOME] = 2


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var now: int = server.now()
	if not t.stands(now):
		return
	var session: Node = server.session()
	for q: Node in session.players.values():
		if q.crew == t.crew or not q.alive or q.protected or q.kit.under > 0 or t.mark >> q.slot & 1 or not inside(t, q.global_position):
			continue
		if session.things.over(q.global_position, now) != session.things.over(t.pos + Vector3(0, 0.05, 0), now):
			continue
		t.mark |= 1 << q.slot
		server.tell("korda_grey", [t.id], [q.id])
		server.acted.emit({ability = "grey", player = q.id, tick = now})


func on_owner_died(server: RefCounted, p: Node) -> void:
	for t: RefCounted in p.things.all:
		if t.owner == p.slot and t.ability == self and server.now() < t.gone:
			p.things.remove(t, server.now())


func thing_sounds(t: RefCounted, tick: float) -> Array:
	var out := []
	if tick >= t.lands and tick < t.lands + 20 and t.gone > t.lands:
		out.append(["korda_reel_open", "open", true])
	if tick >= t.gone - 40 and tick < t.gone and t.gone - t.lands > 40:
		out.append(["korda_reel_end", "ends", false])
	return out


func thing_loop(t: RefCounted, tick: float) -> Array:
	return ["korda_reel_play", RADIUS, t.pos + Vector3(0, 1.5, 0), (tick - t.lands) / 60.0] if t.stands(int(tick)) else []


## The tape itself has only the noise. In here you hear what Korda hears in it: a man, whichever crew you are.
func thing_within(t: RefCounted, tick: float, feet: Vector3) -> Array:
	return ["korda_reel_man", (tick - t.lands) / 60.0] if t.stands(int(tick)) and inside(t, feet) else []


func other_sounds() -> PackedStringArray:
	return ["korda_reel_open", "korda_reel_play", "korda_reel_man", "korda_reel_end", "korda_grey"]
