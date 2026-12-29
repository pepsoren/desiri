extends SceneTree
## What a wrist does, between the forearm and the hand as they really are, for bali_flow.gd. By itself it proves the check
## on the clips of the model: as they are they must pass, and with a hand folded back on its forearm they must fail. (The
## first model had six such clips, 136 to 167 degrees: they failed here.)
##   tools/gate.sh timeout 40 godot --headless --path . --script res://tests/motion/bali_wrist.gd

const Rig := preload("res://motion/rig.gd")
const BEND := 60.0 ## degrees a wrist goes forward or back
const ASIDE := [-36.0, 28.0] ## to the little finger, to the thumb
const TWIST := 105.0 ## a forearm from thumbs up, with what the wrist adds
const CLIPS := ["idle", "crouch", "grip_vault", "grip_throw", "overhead", "planted", "run", "ready", "grip_rear", "grip_lead", "thrust", "jump", "open_guard"]


## Degrees: forward or back, to the side, and how far the forearm is twisted (from the thumb up on a bent arm).
static func of(rig: RefCounted, stands: Basis, arm: Array) -> Vector3:
	var shoulder: Vector3 = rig.at[arm[0]]
	var elbow: Vector3 = rig.at[arm[1]]
	var wrist: Vector3 = rig.at[arm[2]]
	var fore := (wrist - elbow).normalized()
	var hand := Basis(rig.bent[arm[2]] as Quaternion) * stands
	var f := hand.inverse() * fore
	var line := (wrist - shoulder).normalized()
	var out := (elbow - shoulder) - line * (elbow - shoulder).dot(line)
	var twist := 0.0
	if out.length() > 0.03: # a straight arm does not say where its elbow is
		var rests := Rig._frame(fore, out.normalized()) * (arm[6] as Basis) * stands
		var by := (hand * rests.inverse()).get_rotation_quaternion()
		twist = rad_to_deg(wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(fore), by.w), -PI, PI))
	return Vector3(rad_to_deg(atan2(f.y, f.x)), rad_to_deg(asin(clampf(f.z, -1.0, 1.0))), twist)


static func sound(w: Vector3) -> bool:
	return absf(w.x) <= BEND and w.y >= ASIDE[0] and w.y <= ASIDE[1] and absf(w.z) <= TWIST


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var hero: RefCounted = load("res://heroes/bali.gd").make()
	hero.ready(0)
	var world := Node3D.new()
	root.add_child(world)
	var b: RefCounted = load("res://tests/motion/bali_puppet.gd").new(world, hero)
	var body: Node3D = b.body
	var m: RefCounted = body.figure.mover
	var bad := 0
	for folds: int in [-1, 0, 1]: # none, the right hand, the left one
		for clip: String in CLIPS:
			var turns: Array = m.rig.learn(body.figure.clip(clip))
			for n in turns.size():
				m.rig.turn[n] = turns[n]
			m.rig.run()
			if folds >= 0:
				var hand: int = m._arms[folds][2]
				var across := (Basis(m.rig.bent[hand] as Quaternion) * (body._haft._stands[folds] as Basis)).z.normalized()
				m.rig.bent[hand] = Quaternion(across, deg_to_rad(140.0)) * (m.rig.bent[hand] as Quaternion)
			var its := [of(m.rig, body._haft._stands[0], m._arms[0]), of(m.rig, body._haft._stands[1], m._arms[1])]
			var fine: bool = sound(its[0]) and sound(its[1])
			var right: bool = fine == (folds < 0)
			bad += 0 if right else 1
			print("  %s %-11s %-7s right hand: bent %4.0f side %4.0f twist %4.0f   left: bent %4.0f side %4.0f twist %4.0f" % ["ok  " if right else "ODD ", clip, "sound" if fine else "folded", its[0].x, its[0].y, its[0].z, its[1].x, its[1].y, its[1].z])
	print("RESULT %s" % ("the check tells them apart" if bad == 0 else "%d told wrong" % bad))
	quit(mini(bad, 1))
