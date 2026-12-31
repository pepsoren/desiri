extends "res://tests/vfx/mender_shots.gd"
## Seen through walls only for as long as somebody shows them: nothing of the outline stays on anybody afterwards, not
## with a blow in the middle of it. Needs a window, without one nobody has a figure:
##   tests/motion/window.sh 70 <log> --audio-driver Dummy res://tests/vfx/seen_test.tscn -- seen

const Seen := preload("res://abilities/reveals_view.gd")
const People := preload("res://vfx/people.gd")

var _bad := 0
var _good := 0


func check(ok: bool, text: String) -> void:
	_good += int(ok)
	_bad += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


## Whether anything on `p` is drawn through walls now.
func _through(p: Node) -> bool:
	for m: MeshInstance3D in People.figure(p).find_children("*", "MeshInstance3D", true, false):
		var paint: Material = m.material_overlay
		while paint:
			if paint == Seen.paint():
				return true
			paint = paint.next_pass
	return false


func seen() -> void:
	for k: String in ["ines", "korda", "lejen"]:
		await _scene("ines", Vector3.ZERO, Vector3(0.6, 1.1, -5), {foes[0]: [k, Vector3(0.6, 0, -5), Vector3(0, 1.4, 0)]})
		var foe: Node = foes[0]
		await _ticks(20)
		check(not _through(foe), "%s: not seen through walls when nobody shows them" % k)
		Session.server.damage(foe, 10, me.id)
		await _ticks(2)
		check(not _through(foe), "%s: nor when hit" % k)
		await _ticks(20)
		Session.reveals.show(me.crew, foe.slot, Session.reveals.OUTLINE, 40)
		await _ticks(6)
		check(_through(foe), "%s: seen while shown" % k)
		Session.server.damage(foe, 10, me.id)
		await _ticks(3)
		check(_through(foe), "%s: and while a blow lies over them" % k)
		await _ticks(60)
		check(not _through(foe), "%s: over when it is over" % k)
		var after := false
		for i in 3:
			Session.server.damage(foe, 10, me.id)
			for j in 8:
				await _ticks(1)
				after = after or _through(foe)
		check(not after, "%s: and no later blow brings it back" % k)
	print("%d passed, %d failed" % [_good, _bad])
	get_tree().quit(1 if _bad else 0)
	await get_tree().create_timer(60.0).timeout
