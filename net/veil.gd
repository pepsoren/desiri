extends RefCounted
## While the doors are shut, a crew learns nothing new about the other one: not who they play now, nor
## what they do in their base. Server only. Whatever goes out to someone goes through here.

const Wire := preload("res://net/wire.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")

var on := false

var _known := {} # id -> [hero index, position, yaw]: all the other crew is told


func shut(players: Array) -> void:
	on = true
	_known.clear()
	for p: Node in players:
		_known[p.id] = [p.hero.index, p.global_position, p.yaw]


func open() -> void:
	on = false
	_known.clear()


## Someone who arrives while it is shut: nobody across the map has seen them yet.
func arrive(p: Node) -> void:
	if on:
		_known[p.id] = [0, p.global_position, p.yaw]


func forget(id: int) -> void:
	_known.erase(id)


## Whether someone of `crew` is to be kept from the truth about `p`.
func hides(crew: int, p: Node) -> bool:
	return on and p.crew != crew


func hero_of(p: Node) -> int:
	return _known.get(p.id, [0])[0]


func position_of(p: Node) -> Vector3:
	return _known[p.id][1] if _known.has(p.id) else p.global_position


## The block with no place for the `at`th player in it: for someone who may not know where they are just now,
## see server_side.gd hidden().
static func blank(block: PackedByteArray, at: int, p: Node) -> PackedByteArray:
	var out := block.duplicate()
	var o := 5 + at * Wire.PLAYER_BYTES
	out[o + 1] = Wire.ALIVE | ((p.life & 15) << 4)
	for i in range(2, 11):
		out[o + i] = 0
	out[o + 12] = Kit.ACT_GONE
	out[o + 13] = 0
	return out


## Rewrites the other crew's entries in a block from Wire.write_players(): standing where they were,
## whole, doing nothing.
func patch(block: PackedByteArray, players: Array, crew: int) -> PackedByteArray:
	var out := block.duplicate()
	var o := 5
	for p: Node in players:
		if hides(crew, p):
			var known: Array = _known.get(p.id, [0, p.global_position, p.yaw])
			var hero: RefCounted = Heroes.all()[known[0]]
			var at: Vector3 = known[1]
			out[o + 1] = Wire.ALIVE | Wire.GROUNDED | ((p.life & 15) << 4)
			for i in 3:
				out.encode_s16(o + 2 + i * 2, clampi(roundi(at[i] / Wire.POS_STEP), -32768, 32767))
			out.encode_u16(o + 8, roundi(known[2] / Wire.TURN) & 0xFFFF)
			out.encode_s8(o + 10, 0)
			out[o + 11] = clampi(ceili(float(hero.health) / hero.health_step), 0, 255)
			out[o + 12] = 0
			out[o + 13] = 0
		o += Wire.PLAYER_BYTES
	return out
