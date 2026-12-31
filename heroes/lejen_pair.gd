extends "res://motion/arms.gd"
## Lejen's two ordinary arms in his own view: motion/arms.gd, and hands that close round a pistol or a cartridge exactly
## as it was worked out for them (heroes/lejen_grips.gd).

const Grips := preload("res://heroes/lejen_grips.gd")

var clasp := [0.0, 0.0] ## how far each is closed round a pistol
var pinch := [0.0, 0.0] ## or holds a cartridge

var _round := []
var _small := []


func _init(f: Node3D, hero: String) -> void:
	super(f, hero)
	for side: String in ["R", "L"]:
		_round.append(Grips.fingers(rig, side, "own"))
		_small.append(Grips.fingers(rig, side, "pinch"))


func _bend(i: int, dt: float) -> void:
	super(i, dt)
	for part: Array in [[pinch[i], _small[i]], [clasp[i], _round[i]]]:
		if part[0] > 0.0:
			for bone: int in part[1]:
				more[bone] = (more[bone] as Quaternion).slerp(part[1][bone], part[0])
