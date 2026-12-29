extends "res://tests/motion/bali_puppet.gd"
## Bali's own hands (heroes/bali_own.gd) played without the game, by the times of his rules, drawn 120 times a second.
## For tests/motion/bali_own_flow.gd (numbers) and bali_own_sheet.gd (pictures).

signal drawn(dt: float)

var act := 0 ## what is done to him: Kit.ACT_SILENCE, Kit.ACT_HELD
var hidden := false ## he sees himself from outside


func _dress(_in_game: bool) -> void:
	p.is_local = true
	body = load("res://heroes/bali_own.gd").new()
	body.player = p
	body.seen = seen
	p.head.add_child(body)
	body.wake()


func _draw() -> void:
	for half in 2:
		if half == 1:
			for one: String in ["struck", "leaped", "landed", "cut", "thrown", "sticks", "torn", "gripped", "home"]:
				seen.set(one, false)
			seen.since += DT / 2.0
			seen.spear_since += DT / 2.0
			seen.vault_since += DT / 2.0
		var out: bool = seen.vault in ["rise", "top", "dive"] or seen.vault == "stuck" and seen.stuck_left > 0.2 or seen.vault == "plant" and seen.vault_since > 0.085 or hidden or not p.alive
		if out:
			body.visible = false
		else:
			if not body.visible:
				body.wake()
				body.visible = true
			body.show_act(act, DT / 2.0)
		drawn.emit(DT / 2.0)
	seen.since -= DT / 2.0
	seen.spear_since -= DT / 2.0
	seen.vault_since -= DT / 2.0
