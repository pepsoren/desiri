extends SceneTree
## The hand on a bot's mouse by itself: it arrives, never jumps, starts and stops softly, overshoots whoever turns round.
##   godot --headless --path . -s res://tests/bots/hand.gd

const Hand := preload("res://bots/hand.gd")

var failed := 0


func check(yes: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if yes else "FAIL", what])
	failed += int(not yes)


func _init() -> void:
	for deg: float in [6.0, 30.0, 90.0, 175.0]:
		var secs := 0.0
		var top := 0.0
		var kick := 0.0
		var past := 0
		var moves := 0.0
		for k in 60:
			var h := _hand(k)
			var there := -1
			var most := 0.0
			var v := 0.0
			var rising := false
			for t in 90:
				var was: Vector2 = h.at
				h.move(t, Vector2(deg_to_rad(deg), 0.05), deg_to_rad(3.0))
				var now := rad_to_deg(Vector2(wrapf(h.at.x - was.x, -PI, PI), h.at.y - was.y).length()) * 60.0
				kick = maxf(kick, absf(now - v))
				moves += float(rising and now < v and v > 6.0)
				rising = now > v
				v = now
				top = maxf(top, now)
				most = maxf(most, deg + rad_to_deg(wrapf(h.at.x - deg_to_rad(deg), -PI, PI)))
				if absf(rad_to_deg(wrapf(h.at.x - deg_to_rad(deg), -PI, PI))) < 3.0 and there < 0:
					there = t
			secs += there / 60.0 / 60.0
			past += int(most > deg + 0.5)
			if there < 0 or absf(rad_to_deg(wrapf(h.at.x - deg_to_rad(deg), -PI, PI))) > 3.0:
				check(false, "%d degrees: never got there" % deg)
		check(top < 700.0 and kick < 300.0, "%3d degrees in %.2f s, %.0f a second at the quickest, no jerk over %.0f; past it in %d of 60, %.1f movements" % [deg, secs, top, kick, past, moves / 60.0])
	# somebody who turns round is followed too far
	var over := 0.0
	var off := 0.0
	for k in 60:
		var h := _hand(k)
		var x := 0.0
		for t in 120:
			x += (0.5 if t < 60 else -0.5) / 60.0
			h.move(t, Vector2(x, 0.0), deg_to_rad(3.0))
			if t > 30 and t < 60:
				off += rad_to_deg(absf(h.at.x - x)) / 30.0 / 60.0
			if t == 66:
				over += rad_to_deg(h.at.x - x) / 60.0
	check(off < 2.0, "follows somebody who walks past to %.1f degrees" % off)
	check(over > 1.0, "and is %.1f degrees too far a tenth of a second after they turn round" % over)
	# asked twice in a tick, the last one counts
	var a := _hand(3)
	var b := _hand(3)
	for t in 60:
		a.move(t, Vector2(0.4, 0.1), 0.05)
		b.move(t, Vector2(-2.0, 0.4), 0.05)
		b.move(t, Vector2(0.4, 0.1), 0.05)
	check(a.at.distance_to(b.at) < 0.04, "asked twice in a tick, the last one counts")
	print("%d failed" % failed)
	quit(int(failed > 0))


func _hand(k: int) -> Hand:
	var h := Hand.new()
	h.rng = RandomNumberGenerator.new()
	h.rng.seed = k
	return h
