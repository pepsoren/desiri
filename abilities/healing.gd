extends RefCounted
## Healing from abilities, server only. offer() any number of times in a tick; settle() at the end of the
## tick gives each person only the strongest offer they had. Health is kept in fractions, so a little every
## tick adds up. Healing done to others earns charge the way damage does. Someone healing from their own
## source gets half. The two it is between are told of it twice a second, for their screens. Normal regeneration is separate (server_side._care).

const TICKS := 60.0
const EVERY := 30 ## Ticks from one word of it to the next.
const OVER := 12 ## Ticks without any before it counts as over.

var _offers := {} # target -> [per second, healer]
var _given := {} # [healer id, target id] -> {sum, last, said}: not told yet, the last tick of it and when it was told last


## `per_second` for this one tick. `healer` owns the source.
func offer(target: Node, per_second: float, healer: Node) -> void:
	var rate := per_second * (0.5 if target == healer else 1.0)
	if not _offers.has(target) or rate > _offers[target][0]:
		_offers[target] = [rate, healer]


## What they are offered this tick, after the halving, for tests.
func offered(target: Node) -> float:
	return _offers[target][0] if _offers.has(target) else 0.0


## Once a tick, by the server, after everyone has offered. (It is not kept here: the two would hold each
## other and neither would ever be freed.)
func settle(server: RefCounted) -> void:
	for target: Node in _offers:
		if not is_instance_valid(target):
			continue
		var healer: Node = _offers[target][1]
		var got: float = server.heal(target, _offers[target][0] / TICKS * target.kit.mods.healed(server.now(),
				healer.kit.mods if is_instance_valid(healer) else null))
		if got > 0.0 and is_instance_valid(healer) and healer != target:
			healer.kit.deed(got * healer.hero.charge_per_damage)
			server.healed.emit({healer = healer.id, target = target.id, amount = got})
			_note(server, healer.id, target.id, got)
	_offers.clear()
	_say(server)


func _note(server: RefCounted, healer: int, target: int, got: float) -> void:
	var pair := [healer, target]
	if not _given.has(pair):
		_given[pair] = {sum = 0.0, last = 0, said = server.now()}
		server.tell("healed", [healer, target, 0], [target]) # it begins: the face of who it is, before there is a number
	_given[pair].sum += got
	_given[pair].last = server.now()


func _say(server: RefCounted) -> void:
	var now: int = server.now()
	for pair: Array in _given.keys():
		var g: Dictionary = _given[pair]
		var over: bool = now - g.last > OVER
		if now - g.said >= EVERY or over:
			var whole := roundi(g.sum) if over else floori(g.sum)
			if whole > 0:
				server.tell("healed", pair + [whole], pair)
			g.sum -= whole
			g.said = now
		if over:
			_given.erase(pair)
