extends RefCounted
## What each hero does with their own hands, in their own view, when nothing has happened for a while. Added to the
## way they hold things, so it always comes back to it.

const Keys := preload("res://motion/curve.gd")
const M := preload("res://motion/mover.gd")

static var _all := {}


static func of(hero: String) -> Dictionary:
	if not _all:
		_all = {
			# weighs the iron: up, let go, caught
			"sunday": {"long": 2.2, "move": Keys.table({
				M.HR: [[0, 0, 0, 0], [0.22, 0.01, -0.05, 0.02], [0.55, -0.05, 0.13, -0.02], [0.72, -0.05, 0.14, -0.02], [0.92, -0.02, -0.07, 0.02], [1.15, 0, 0.025, 0], [1.45, 0, -0.01, 0], [2.2, 0, 0, 0]],
				M.RR: [[0, 0, 0, 0], [0.55, 0.30, 0.10, 0.25], [0.92, -0.16, 0, -0.05], [1.3, 0.04, 0, 0], [2.2, 0, 0, 0]]})},
			# turns the lock to the light and back
			"ines": {"long": 3.0, "move": Keys.table({
				M.GP: [[0, 0, 0, 0], [0.5, -0.07, 0.035, 0.07], [1.0, -0.075, 0.04, 0.075], [1.9, -0.07, 0.035, 0.07], [2.5, 0.0, -0.012, 0.0], [3.0, 0, 0, 0]],
				M.GR: [[0, 0, 0, 0], [0.5, 0.16, 0.24, 0.72], [1.0, 0.17, 0.26, 0.62], [1.2, 0.17, 0.27, 0.80], [1.9, 0.16, 0.25, 0.74], [2.5, -0.02, -0.01, -0.05], [3.0, 0, 0, 0]]})},
			# the claws come up and are whetted on each other
			"koshen": {"long": 2.4, "move": Keys.table({
				M.HR: [[0, 0, 0, 0], [0.4, -0.13, 0.10, 0.0], [0.62, -0.17, 0.05, -0.08], [0.84, -0.13, 0.12, 0.03], [1.06, -0.17, 0.05, -0.08], [1.28, -0.13, 0.12, 0.03], [1.8, 0.02, -0.03, 0], [2.4, 0, 0, 0]],
				M.HL: [[0, 0, 0, 0], [0.4, 0.13, 0.08, 0.02], [0.62, 0.15, 0.13, 0.05], [0.84, 0.16, 0.05, -0.06], [1.06, 0.15, 0.13, 0.05], [1.28, 0.16, 0.05, -0.06], [1.85, -0.02, -0.03, 0], [2.4, 0, 0, 0]],
				M.RR: [[0, 0, 0, 0], [0.4, 0.2, 0.45, 0.2], [1.3, 0.2, 0.5, 0.2], [2.0, 0, 0, 0]],
				M.RL: [[0, 0, 0, 0], [0.4, 0.2, -0.45, -0.2], [1.3, 0.2, -0.5, -0.2], [2.0, 0, 0, 0]]})},
			# lifts the lantern, looks at the flame, sets it swinging again
			"merjensy": {"long": 3.2, "move": Keys.table({
				M.HL: [[0, 0, 0, 0], [0.30, 0.03, 0.04, 0], [0.38, 0.03, 0.04, 0], [0.75, 0.10, 0.17, -0.04], [1.7, 0.10, 0.16, -0.04], [1.85, 0.12, 0.19, -0.05], [2.2, 0.01, -0.03, 0.01], [2.5, 0, 0.012, 0], [3.2, 0, 0, 0]],
				M.HR: [[0, 0, 0, 0], [0.75, 0.03, -0.05, 0.03], [1.8, 0.03, -0.05, 0.03], [2.3, 0, 0, 0]],
				M.RL: [[0, 0, 0, 0], [0.75, 0.2, 0.15, 0], [1.8, 0.2, 0.2, 0], [2.3, 0, 0, 0]]})},
			# the kite pulls: the machine goes up with the line and is brought down again
			"morra": {"long": 2.6, "move": Keys.table({
				M.GP: [[0, 0, 0, 0], [0.18, 0, 0.05, -0.03], [0.45, -0.01, 0.035, -0.02], [0.62, -0.02, 0.065, -0.04], [1.1, -0.02, -0.03, 0.05], [1.5, 0, 0.012, 0], [2.6, 0, 0, 0]],
				M.GR: [[0, 0, 0, 0], [0.18, 0.16, 0.04, 0.10], [0.45, 0.10, 0.02, 0.05], [0.62, 0.20, 0.06, 0.16], [1.1, -0.09, -0.03, -0.12], [1.5, 0.03, 0, 0.03], [2.6, 0, 0, 0]]})},
			# weighs the gun: up, a look at it, let down again
			"moda": {"long": 2.8, "move": Keys.table({
				M.GP: [[0, 0, 0, 0], [0.5, -0.07, 0.05, 0.02], [1.7, -0.07, 0.055, 0.02], [2.2, 0.0, -0.035, 0.0], [2.5, 0, 0.01, 0], [2.8, 0, 0, 0]],
				M.GR: [[0, 0, 0, 0], [0.5, 0.04, 0.20, 0.45], [1.1, 0.05, 0.22, 0.30], [1.7, 0.04, 0.20, 0.45], [2.2, -0.05, 0, -0.03], [2.8, 0, 0, 0]]})},
			# Reva's hands have joints of their own too: heroes/reva_own.gd
			"reva": {"long": 1.0, "move": {}},
			# lifts the fire a little and turns it, breathing with it
			"azza": {"long": 4.8, "move": Keys.table({
				M.HR: [[0, 0, 0, 0], [1.3, -0.030, 0.045, 0.010], [2.8, -0.030, 0.050, 0.010], [4.8, 0, 0, 0]],
				M.RR: [[0, 0, 0, 0], [1.3, 0.05, 0.10, 0.07], [2.8, 0.05, -0.08, 0.09], [4.8, 0, 0, 0]],
				M.HL: [[0, 0, 0, 0], [1.6, 0.035, 0.040, -0.015], [3.0, 0.035, 0.045, -0.015], [4.8, 0, 0, 0]],
				M.RL: [[0, 0, 0, 0], [1.6, 0.12, 0.10, 0.10], [3.0, 0.14, 0.12, 0.12], [4.8, 0, 0, 0]]})},
			# Korda's hands have joints of their own: what they do at rest is in heroes/korda_body.gd
			"korda": {"long": 1.0, "move": {}},
			"anka": {"long": 1.0, "move": {}}, # the same: heroes/anka_own.gd
			# and so have Sella's: heroes/sella_own.gd
			"sella": {"long": 1.0, "move": {}},
			"mender": {"long": 1.0, "move": {}}, # and Jubal's
			"bali": {"long": 1.0, "move": {}}, # heroes/bali_own.gd
			"lejen": {"long": 1.0, "move": {}}, # heroes/lejen_own.gd
		}
	return _all[hero]
