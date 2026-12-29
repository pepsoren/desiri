extends "res://abilities/ability.gd"
## His left click. With the spear: one straight thrust, to the first it meets. With empty hands: right fist, left fist, and a
## kick that pushes back, for as long as he keeps going. See work/kits/BALI.md.

const State := preload("res://abilities/bali_state.gd")
const Kit := preload("res://abilities/kit.gd")
const Line := preload("res://abilities/bali_line.gd")

const DAMAGE := 55
const FISTS: Array[int] = [0, 35, 35, 55] # by State.BLOWS
const WIDE := 0.3
const FIST_WIDE := 0.6


func _init() -> void:
	title = "Thrust"
	windup = State.THRUST_WINDUP
	recover = State.THRUST_EVERY - State.THRUST_WINDUP
	needs_view = true
	world_look = "res://abilities/bali_view.gd"
	sound = "none" # shown() says which blow it is, see sounds()


func other_sounds() -> PackedStringArray:
	return ["bali_thrust", "bali_fist", "bali_kick", "bali_thrust_hit", "bali_fist_hit", "bali_kick_hit", "bali_thrust_wall"]


func windup_ticks(kit: RefCounted) -> int:
	return State.FIST_WINDUP if State.empty(kit) else State.THRUST_WINDUP


func recover_ticks(kit: RefCounted) -> int:
	return State.FIST_EVERY - State.FIST_WINDUP if State.empty(kit) else State.THRUST_EVERY - State.THRUST_WINDUP


func face(p: Node) -> Dictionary:
	return {"title": "Fists", "icon": "bali-fists"} if State.empty(p.kit) else {}


static func reach(p: Node, blow: int) -> float:
	return State.FIST_REACH if blow else State.THRUST_REACH + p.kit.mods.card("long_arm") / 100.0


static func amount(p: Node, blow: int) -> int:
	return FISTS[blow] + roundi(p.kit.mods.card("hard_hands")) if blow else DAMAGE


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	var word: int = p.kit.memory[State.BLOW]
	if moment == Moment.START:
		var blow := 0
		if State.empty(p.kit):
			blow = word & 3
			blow = blow + 1 if word >> 2 > 0 and blow in [1, 2] else 1
		p.kit.memory[State.BLOW] = blow
	elif moment == Moment.LAND:
		p.kit.memory[State.BLOW] = word & 3 | State.GOES_ON << 2


func age(kit: RefCounted) -> void:
	if kit.memory[State.BLOW] >> 2 > 0:
		kit.memory[State.BLOW] -= 4


func _meets(session: Node, p: Node, c: RefCounted, eye: Vector3, seen: float) -> Dictionary:
	var blow: int = p.kit.memory[State.BLOW] & 3
	return Line.first(session, p, c, eye, eye + c.look_direction() * reach(p, blow), FIST_WIDE if blow else WIDE, seen)


func on_server(server: RefCounted, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> void:
	if moment != Moment.LAND:
		return
	var blow: int = p.kit.memory[State.BLOW] & 3
	var m := _meets(server.session(), p, c, eye, server.seen_by(p, c))
	var hit := Line.strike(server, p, m, amount(p, blow), true)
	if hit >= 0 and blow == 3:
		Line.push(m.who, c.look_direction())
	if m.met:
		server.tell("bali_hit", [p.slot, blow, hit, m.at, m.met])
	server.acted.emit({ability = State.BLOWS[blow], player = p.id, tick = c.tick, met = m.met, hit = [m.who.id] if hit >= 0 else []})


func on_client(session: Node, p: Node, c: RefCounted, moment: Moment, eye: Vector3) -> bool:
	return moment == Moment.LAND and _meets(session, p, c, eye, c.view).met in ["player", "thing", "bell", "screen"]


func shown(kit: RefCounted) -> int:
	return State.bits(kit)


func on_death(kit: RefCounted) -> void:
	kit.memory.fill(0)
