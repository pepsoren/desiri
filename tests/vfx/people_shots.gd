extends "res://tests/vfx/mender_shots.gd"
## What lies over people, on one hero after the other: a blow, their death, and the outline through a wall, at 1080p to
## screens/vfx/on_<hero>_*.png. Needs a window:
##   tests/motion/window.sh 80 <log> --audio-driver Dummy res://tests/vfx/people_shots.tscn -- only=sunday,sella some

func some() -> void:
	for k: String in only.split(","):
		await _scene("ines", Vector3(0, 0, 0), Vector3(0.6, 1.1, -5), {foes[0]: [k, Vector3(0.6, 0, -5), Vector3(0, 1.4, 0)]})
		main.ui.hide()
		await _ticks(20)
		Session.server.damage(foes[0], 40, me.id)
		await _strip("on_%s_blow" % k, [2, 5])
		await _ticks(30)
		Session.reveals.show(me.crew, foes[0].slot, Session.reveals.OUTLINE, 20)
		await _strip("on_%s_shown" % k, [8])
		await _ticks(40)
		Session.server.damage(foes[0], 9999, me.id)
		await _strip("on_%s_death" % k, [3, 9, 16, 26, 40, 60])
