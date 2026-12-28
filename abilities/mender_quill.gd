extends "res://abilities/mender_spit.gd"
## His right click: a quill thrown at a friend. It goes past enemies, sticks in the first friend it meets and heals them
## for a while; as long as one of his heals somebody he has half of it himself. Missed, the wait is half as long.

const Things := preload("res://abilities/things.gd")
const Healing := preload("res://abilities/healing.gd")

const HEALS := 35.0 # a second
const LASTS := 6.0 # seconds
const WAIT := 4.0
const MISSED := 0.5 # of the wait is taken off


class Quill:
	extends Lob.Shot
	var ability: RefCounted

	func ends(server: RefCounted, thrower: Node, stop: Vector3, met: String, who: Variant, _a: Vector3, _b: Vector3) -> void:
		var friend: Node = who if met == "player" else null
		if friend:
			ability.stick(server, thrower, friend)
		else:
			ability.missed(thrower)
		server.acted.emit({ability = news, player = by, tick = born, met = met if met else "nothing", hit = [friend.id] if friend else [], at = stop, age = age})
		server.tell(news + "_end", [owner, born, stop, met])


func _init() -> void:
	super()
	title = "Quill"
	windup = seconds(0.15)
	recover = seconds(0.25)
	wait = seconds(WAIT)
	weapon = false
	news = "mender_quill"
	speed = 48.0
	gravity = 6.0
	early = 8
	sound = "mender_quill"


## The spit's cards are not for quills.
func speed_of(_p: Node) -> float:
	return speed


func wider(_p: Node) -> float:
	return 0.0


func other_sounds() -> PackedStringArray:
	return ["mender_quill_in", "mender_quill_wall", "mender_take", "mender_mend"]


func _make() -> Lob.Shot:
	var shot := Quill.new()
	shot.ability = self
	shot.mends = true
	shot.basic = false
	shot.radius = 0.3
	return shot


func lasts(healer: Node) -> int:
	return seconds(LASTS) + healer.kit.mods.card_ticks("deep_quill")


## Server: into them, or the time starts again if one of his is in them already.
func stick(server: RefCounted, healer: Node, friend: Node) -> void:
	var now: int = server.now()
	for t: Things.Thing in in_friends(healer, now):
		if t.extra == friend.slot:
			healer.things.remove(t, now)
	var t: Things.Thing = healer.things.add(healer, slot, healer.global_position, now, now, now + lasts(healer))
	healer.things.set_extra(t, friend.slot, now)
	t.mark = friend.life


func missed(healer: Node) -> void:
	if healer.kit.phase[slot] in [Phase.RECOVER, Phase.WAITING]:
		healer.kit.memory[State.FLAGS] |= State.MISSED


## Inside step(): what a miss takes off comes off as the wait goes on, on both machines the same.
func age(kit: RefCounted) -> void:
	if kit.phase[slot] == Phase.WAITING and kit.memory[State.FLAGS] & State.MISSED:
		kit.memory[State.FLAGS] &= ~State.MISSED
		kit.left[slot] = maxi(1, kit.left[slot] - roundi(kit.mods.wait(self) * MISSED))


func predicted(p: Node, _c: RefCounted, moment: Moment) -> void:
	if moment == Moment.START:
		p.kit.memory[State.FLAGS] &= ~State.MISSED


static func in_friends(healer: Node, tick: int) -> Array:
	return healer.things.all.filter(func(t: Things.Thing) -> bool:
		return t.owner == healer.slot and t.slot == Kit.ALT and t.ability == healer.hero.abilities[Kit.ALT] and t.stands(tick))


func serve_thing(server: RefCounted, t: RefCounted) -> void:
	var now: int = server.now()
	if not t.stands(now):
		return
	var healer: Node = server.session().by_slot(t.owner)
	var friend: Node = server.session().by_slot(t.extra)
	if not healer or not friend or not friend.alive or friend.life != t.mark or friend.crew != t.crew:
		server.session().things.remove(t, now)
		return
	var rate: float = HEALS + healer.kit.mods.card("thick_sap")
	server.healing.offer(friend, rate, healer)
	if healer.alive:
		server.healing.offer(healer, rate, healer) # half of it counts, see healing.gd
