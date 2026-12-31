extends "res://motion/gun_arms.gd"
## Lejen's third arm in his own view. For the bones it is the right arm of a skeleton of its own; it always has the pistol,
## and its first finger the trigger.

const Grips := preload("res://heroes/lejen_grips.gd")

var pull := 0.0 ## how far the trigger is drawn

var _round := {}
var _trigger := []


func _init(f: Node3D, hero: String) -> void:
	super(f, hero)
	_round = Grips.fingers(rig, "R", "third")
	_trigger = _knuckles[0][0]
	holds[0] = Grips.hold(2)
	take_hold()
	tied[0] = 1.0
	exact[0] = true


func _bend(i: int, _dt_: float) -> void:
	if i == 1: # nothing of it is there
		return
	for bone: int in _round:
		more[bone] = _round[bone]
	for part in [1, 2]:
		var bone: int = _trigger[0][part]
		more[bone] = (_round[bone] as Quaternion) * Quaternion(_trigger[1], deg_to_rad([0, 13, 16][part] * pull))
