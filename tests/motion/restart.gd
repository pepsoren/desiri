extends Node3D
## A hero who stops in the middle of a step and walks on again: no foot may be sent far away, whatever the clock of
## the steps says (it begins anew after 64 strides).
##   godot --headless --path . res://tests/motion/restart.tscn

const Gait := preload("res://motion/gait.gd")
const Figure := preload("res://desiri_look/figure.gd")


func _ready() -> void:
	var worst := 0.0
	var usual := 0.0 # while they simply run on
	var jump := 0.0 # the furthest a foot goes in a sixtieth of a second, seen from the body
	var run_jump := 0.0
	var when := ""
	var at := ""
	for key: String in ["anka", "bali", "morra", "reva"]:
		var figure: Node3D = Figure.make(key)
		add_child(figure)
		await get_tree().process_frame
		var level := func(_p: Vector3, _level: float) -> float: return 0.0
		for pause in range(2, 20):
			var gait := Gait.new(figure.mover.rig, figure.mover.style)
			var body := Vector3.ZERO
			gait.plant(body, 0.0)
			var stopped := 0
			var was := {}
			var v := Vector3.ZERO
			for tick in 60 * 45:
				if stopped == 0 and gait.clock > 64.0 + pause * 0.05:
					stopped = tick
				v = v.move_toward(Vector3.ZERO if stopped and tick < stopped + pause else Vector3(0, 0, -6.0), 1.0) # as fast as they stop and set off in the game
				if stopped and tick > stopped + 90:
					break
				body += v / 60.0
				gait.aim_hips(0.0)
				gait.step(body, v, 0.0, 1.0 / 60.0, level)
				for f in gait.feet:
					var off: float = (f.spot - body).length()
					var leap: float = ((f.spot - body) - was.get(f, f.spot - body)).length()
					was[f] = f.spot - body
					if not stopped and tick > 60:
						usual = maxf(usual, off)
						run_jump = maxf(run_jump, leap)
					elif stopped:
						if leap > jump:
							jump = leap
							when = "%s, stopped for %d, tick %d, s %.2f, walking %s" % [key, pause, tick - stopped, f.s, gait.walking]
					if off > worst:
						worst = off
						at = "%s, stopped for %d ticks" % [key, pause]
		figure.queue_free()
	var good := worst < usual + 0.35 and jump < 0.4
	print("  %s  a foot is never further away than %.2f m (%s), running on %.2f; it moves %.2f m at once at most, running on %.2f (%s)" % ["ok   " if good else "FAIL ", worst, at, usual, jump, run_jump, when])
	get_tree().quit(0 if good else 1)
