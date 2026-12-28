extends "res://tests/practice/shots.gd"
## What Anka's own screen says, in the practice yard, 1920x1080, to --out=FOLDER. Needs a window:
##   tests/motion/window.sh 40 <log> --audio-driver Dummy res://tests/abilities/anka_shots.tscn -- --out=/path

const State := preload("res://abilities/anka_state.gd")


func _run() -> void:
	await _wait(2.5)
	await _stand("anka", Vector3(-20, 0, 0), Vector3(0, 1.4, 0))
	await _save("idle")
	keys = Command.ALT
	await _wait(0.5)
	Session.local.kit.memory[State.LOAD] = 90
	await _wait(0.3)
	await _save("magnet-half")
	Session.local.kit.memory[State.LOAD] = State.HOLDS
	await _wait(0.3)
	await _save("magnet-full")
	keys = 0
	await _wait(1.5)
	main.game.practice.fill_ultimate()
	await _wait(0.5)
	await _save("ready")
	Session.server.damage(Session.local, 9999)
	await _wait(1.2)
	await _save("down")
	keys = Command.ULTIMATE
	await _wait(1.0)
	keys = 0
	await _save("rising")
	await _wait(1.3)
	await _save("up")
	Session.leave()
	get_tree().quit()
