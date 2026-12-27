extends "res://tests/abilities/sella_test.gd"
## Korda's own arms: the ends of their sleeves never come into sight, in any move, on either side of the tape,
## however they turn, look, run or are shot at. The measuring is Sella's.
##   tests/motion/korda_sleeves.sh [first|far]

const Theirs := preload("res://heroes/korda_body.gd")


func _sleeves() -> void:
	seed(7)
	var args := OS.get_cmdline_user_args()
	for far: bool in [false, true]:
		if "first" in args and far or "far" in args and not far:
			continue
		_side_of_tape(far)


func _side_of_tape(far: bool) -> void:
	var p := someone(0, at(0.0), Heroes.find("korda"), at(0.0) + Vector3(0, 1.0, 0) + fwd * 30.0)
	p.is_local = true
	var body: Node3D = Theirs.new()
	body.player = p
	add_child(body)
	var views: Node = ApplyScript.new() # not in the tree: only its view field is wanted
	views.settings = SettingsScript.new()
	var ends := _ends(body.figure)
	check(ends.size() == 2, "both of their arms have an end to watch (%s)" %
			[", ".join(ends.keys().map(func(k: String) -> String: return "%s: %d vertices, %s" % [k, ends[k].loop.size(), "open" if ends[k].open else "closed"]))])
	var moves := {"nothing for 14 s": -1, "Flip": Kit.ALT, "winding back": -3, "going down": -2}
	if far:
		moves.merge({"the Lash": Kit.WEAPON, "Playback": Kit.TWO})
	else:
		moves.merge({"needles": -4, "the Loop": Kit.ONE, "Last reel": Kit.ULTIMATE})
	var ways := ["standing", "turning fast", "looking right up and down", "running and jumping", "being shot"]
	for move: String in moves:
		var slot: int = moves[move]
		var worst := INF
		var when := ""
		for how in ways.size():
			var steps: Array = [] # [slot, phase, seconds into it]
			if slot >= 0:
				# the abilities of the side that plays share a slot with those of the other: only the times are asked for
				var wind: int = {Kit.WEAPON: 7, Kit.ALT: 12, Kit.ONE: 18, Kit.TWO: 18, Kit.ULTIMATE: 90}[slot]
				for n in 2:
					for k in wind:
						steps.append([slot, Ability.Phase.WINDUP, k * DT])
					for k in 6:
						steps.append([slot, Ability.Phase.RECOVER, k * DT])
					for k in 70:
						steps.append([-1, 0, 0.0])
			else:
				for k in (840 if move.begins_with("nothing") else 200):
					steps.append([-1, 0, 0.0])
			p.alive = true
			body.winding = false
			body.turn_to(far)
			for i in 90: # settled first, then watched
				_arm_frame(body, p, 0, i, -1, 0, 0.0)
			body.winding = slot == -3
			p.alive = slot != -2
			for i in steps.size():
				if slot == -4 and i % 10 == 0 and i < 120:
					body.muzzle()
				if slot in [Kit.ALT, Kit.ULTIMATE] and steps[i][1] == Ability.Phase.RECOVER and steps[i][2] == 0.0:
					body.turn_to(not body.far if slot == Kit.ALT else true)
				_arm_frame(body, p, how, i, steps[i][0], steps[i][1], steps[i][2])
				if not body.figure.visible or i % 2 == 1 and slot == -1:
					continue
				var here := {}
				for arm: String in ends:
					here[arm] = _skinned(ends[arm], p)
				for view: float in VIEWS:
					views.settings.view = view
					views.look_through(p)
					for shape: String in SHAPES:
						for arm: String in ends:
							var by := _outside(here[arm], p.head.scale, p.camera, SHAPES[shape])
							if by < worst:
								worst = by
								when = "%s sleeve, %s, %.2f s in, view %d, %s" % [arm, ways[how], i * DT, view, shape]
				p.head.scale = Vector3.ONE
		check(worst > CLEAR, "%s, %-18s sleeve ends out of sight: worst %+.3f m (%s)" % ["far side" if far else "first side", move + ":", worst, when])
	p.alive = true
	p.velocity = Vector3.ZERO
	p.grounded = true
	p.is_local = false
	body.queue_free()
	views.free()
