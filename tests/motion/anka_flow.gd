extends "res://tests/motion/own_flow.gd"
## The same for Anka, with her own chains; and that both fists stay on the haft of the hammer whenever they hold it.
##   tests/motion/anka_flow.sh [chain;chain] [table]


## What is too much for her: the fist under the head goes over with the hammer, back and all, and the whole arm turns with it.
## And a blow of hers goes from one edge of the picture to the other in a tenth of a second, as one with such a hammer
## does: her arms start and stop harder in it than anybody else's, up to these.
const BLOW := {"wrist": 2.6, "elbow": 2.1, "bent": 82.0}


func _init() -> void:
	sinks = true


func _judge(chain: String, m: Dictionary) -> void:
	for what: String in BLOW:
		if m[what] <= BLOW[what]:
			m[what] = minf(m[what], BENT if what == "bent" else LIMITS[what][0])
	if m.wrung > WRUNG and m.wrung <= 90.0:
		m.wrung = WRUNG
	super(chain, m)


func _chains(hero: RefCounted) -> Dictionary:
	var gap := [[0.9, {}]]
	var on := {"move": Vector2(0, 1)}
	var blow := [[0.383, {"slot": Kit.WEAPON, "phase": W, "strike": 0.4}], [0.617, {"slot": Kit.WEAPON, "phase": R, "strike": 0.20}]]
	var lift := [[0.2, {"slot": Kit.ALT, "phase": W, "hits": true}]]
	var hold := [[1.0, {"slot": Kit.ALT, "phase": A}]]
	var blast := [[0.15, {"slot": Kit.ALT, "phase": R, "strike": 0.35}]]
	var ram := [[0.3, {"slot": Kit.ONE, "phase": W, "hits": true}], [0.733, {"slot": Kit.ONE, "phase": A, "move": Vector2(0, 2)}], [0.2, {"slot": Kit.ONE, "phase": R}]]
	var out := {
		"rest": [[13.5, {}]],
		"running, turning, stopping": [[0.6, on], [0.5, on.merged({"spin": 4.0})], [0.5, {"move": Vector2(1, 0), "spin": -5.0}]] + gap,
		"landing": [[0.05, {"jump": true}], [1.3, {}]] + gap,
		"one blow": blow + gap,
		"blow after blow": blow + blow + blow + blow + gap,
		"blows at a run": _with([[0.5, {}]] + blow + blow + gap, on),
		"blow in a jump": [[0.05, {"jump": true}]] + blow + gap,
		"a blow stopped": [[0.25, {"slot": Kit.WEAPON, "phase": W, "hits": true}], [0.12, {"hits": true}]] + gap,
		"magnet": lift + hold + blast + gap,
		"magnet at a walk": _with(lift + hold + hold + blast + gap, {"move": Vector2(0.4, 0.4)}),
		"a tap of the magnet": lift + [[0.02, {"slot": Kit.ALT, "phase": A}]] + blast + gap,
		"charge": ram + gap,
		"charge cut short": [[0.3, {"slot": Kit.ONE, "phase": W, "hits": true}], [0.15, {"slot": Kit.ONE, "phase": A}]] + gap,
		"blow, magnet, blow": blow + lift + hold + blast + [[0.1, {}]] + blow + gap,
		"blow, charge, blow": blow + ram + blow + gap,
		"magnet, charge": lift + hold + blast + ram + gap,
	}
	return out
