extends RefCounted
## How Lejen's hands close round a pistol, and round a cartridge: worked out against the real skin and the real gun by
## work/models/build/lejen_grip.py, the thumb over the top of the grip and down. A pistol's axes: right, up, back; its
## origin is the middle of the grip. Hands: 0 his right one, 1 his left one, 2 the third.

const BONES := ["fingers%s1", "fingers%s2", "fingers%s3", "fingers%s4", "thumb%s"]
const MUZZLE := Vector3(0, 0.088, -0.348)
const HAMMER := Vector3(0, 0.127, 0.048)
const GATE := Vector3(-0.034, 0.080, -0.012) # where a cartridge goes in
const SIXTH := TAU / 6.0

static var _all := {}


static func _read() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://art/lejen_grips.json"))
	return _all


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _q(a: Array, left := false) -> Quaternion:
	return Quaternion(a[0], -a[1], -a[2], a[3]) if left else Quaternion(a[0], a[1], a[2], a[3])


static func other(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


## Where a hand's wrist is on a pistol, and how the hand is turned there from how the model stands.
static func hold(hand: int) -> Transform3D:
	var g: Dictionary = _read()["third" if hand == 2 else "own"]
	var wrist := _v(g.wrist)
	return Transform3D(Basis(_q(g.turn, hand == 1)), other(wrist) if hand == 1 else wrist)


## Along the fingers, to the thumb, out of the back of the hand, as the model stands.
static func rest(hand: int) -> Basis:
	var r: Array = _read()["third" if hand == 2 else "own"].rest
	var b := Basis(_v(r[0]), _v(r[1]), _v(r[2]))
	return Basis(other(b.x), other(b.y), other(b.z)) if hand == 1 else b


## The turn of a hand whose fingers point `along` and whose back looks `out`.
static func turned(hand: int, along: Vector3, out: Vector3) -> Quaternion:
	var d := along.normalized()
	var n := (out - d * out.dot(d)).normalized()
	var way := -1.0 if hand == 1 else 1.0
	return (Basis(d, n.cross(d) * way, n) * rest(hand).inverse()).get_rotation_quaternion()


## bone -> its turn, for hands with a bone for every joint. `what`: "own", "third", "pinch".
static func fingers(rig: RefCounted, side: String, what: String) -> Dictionary:
	var out := {}
	var its: Array = _read()[what].fingers
	for f in 5:
		for part in 3:
			out[rig.id[String(BONES[f]) % side + "abc"[part]]] = _q(its[f][part], side == "L")
	return out


## Where what is pinched is, from the wrist, as the model stands.
static func pinched(hand: int) -> Vector3:
	var at := _v(_read().pinch.at)
	return other(at) if hand == 1 else at


## Where his little fingers are, for motion/rig.gd: see palm().
static func little(third: bool) -> Array:
	return [-rest(2 if third else 0).y, -rest(1).y]
