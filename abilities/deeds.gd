extends RefCounted
## Server only: what follows from hits and takedowns for items, cards and the shop. server_side.gd says what
## happened, this says what it sets off. A takedown is the kill and every hit in the seconds before it.

const Kit := preload("res://abilities/kit.gd")

const ASSIST_TICKS := 360 # a hit this long before still counts as a part in it

## Something worth scrap: kind "damage", "things", "kill" or "assist", and how much of it.
signal earned(id: int, kind: String, amount: float)

var _hits := {} # victim id -> {id of who hurt them -> tick}


func forget(id: int) -> void:
	_hits.erase(id)
	for log: Dictionary in _hits.values():
		log.erase(id)


## `by` has hurt `p`, who may be dead of it.
func hit(server: RefCounted, p: Node, by: Node, dealt: float) -> void:
	var now: int = server.now()
	if by.crew == p.crew:
		return
	if not _hits.has(p.id):
		_hits[p.id] = {}
	_hits[p.id][by.id] = now
	earned.emit(by.id, "damage", dealt)
	var mods: RefCounted = by.kit.mods
	if mods.item("salt") > 0.0:
		p.kit.mods.salted(mods.item("salt"), now)
	if mods.item("dye") > 0.0:
		var session: Node = server.session()
		session.reveals.show(by.crew, p.slot, session.reveals.OUTLINE, roundi(mods.item("dye") * 60.0))


func broke(by: Node, amount: int) -> void:
	if amount > 0:
		earned.emit(by.id, "things", amount)


func fell(server: RefCounted, p: Node, killer: int) -> void:
	var now: int = server.now()
	var log: Dictionary = _hits.get(p.id, {})
	_hits.erase(p.id)
	for id: int in server.session().players:
		var q: Node = server.session().players[id]
		if q.crew == p.crew or id != killer and now - log.get(id, -100000) > ASSIST_TICKS:
			continue
		earned.emit(id, "kill" if id == killer else "assist", 1.0)
		var mods: RefCounted = q.kit.mods
		mend(server, q, mods.item("flask"))
		if mods.card("blood_scent") > 0.0 and q.kit.phase[Kit.TWO] == Kit.Phase.WAITING:
			q.kit.left[Kit.TWO] = maxi(1, q.kit.left[Kit.TWO] - mods.card_ticks("blood_scent"))


## Health at once from an item or a card. Salt and Bandage work on it like on any healing.
static func mend(server: RefCounted, p: Node, amount: float) -> void:
	if amount > 0.0:
		server.heal(p, amount * p.kit.mods.healed(server.now()))
