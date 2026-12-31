extends RefCounted
## How each hero moves, in numbers. See MOTION.md for who they are. Metres, seconds, radians.
##   slow, fast    strides a second at a creep and at full speed (a stride is two steps)
##   reach         how far the body travels over a foot that is down
##   wide, narrow  the feet from the middle, standing and running;  stagger: left foot ahead by;  turned: hips
##   bob, sway, roll, twist   the hips over the legs;  high, snap, kick, push, meet, early   the foot in the air
##   pump, port   how a carried weapon swings at a run, and how much higher it is held than in the clip
##   hang          the arms as they hang: forward, down to the side, elbow, forearm in;  hang_l: the left one if it differs
##   nod, bow      the share of looking up and down that the head and the chest take
##   low, low_run  how far the hips are lowered;  lean: into the run;  shoulder: they turn against the hips

const SUNDAY := {
	"nod": 0.62, "bow": 0.42, # share of looking up and down that the head and the chest take
	"load": 0.3, # the arm with the chain hardly swings
	"skirt": true,
	"slow": 0.95, "fast": 2.05, "reach": 0.76, "wide": 0.25, "narrow": 0.16, "stagger": 0.10, "turned": -0.22, "toes": 0.22, "ball": 0.12,
	"bob": 0.055, "sway": 0.055, "roll": 0.10, "twist": 0.17, "high": 0.24, "snap": 0.97, "kick": 0.35, "push": 0.75, "meet": 0.28,
	"low": 0.045, "low_run": 0.12, "lean": 0.19, "shoulder": 0.26, "heave": 0.12, "breath": [0.23, 0.020], "sit": 1.9, "sit_damp": 0.34, "give": 0.050,
	"tuck_r": Vector3(0.20, 0.26, 0.26), "tuck_l": Vector3(0.18, 0.08, -0.24), "drop": Vector3(0.25, 0.02, 0.12),
	"arm": 0.55, "arm_out": 0.10, "elbow": 0.35, "look": 7.0, "stiff": 1.7,
	"hang": [0.07, 0.40, 0.24, 0.12], "hang_l": [0.07, 0.41, 0.24, 0.14], "fold": 0.12, "knees": 0.30,
	"thick": [["hips", 0.24], ["chest", 0.30], ["head", 0.14], ["handR", 0.08], ["handL", 0.08], ["forearmR", 0.10], ["forearmL", 0.10], ["shinR", 0.09], ["shinL", 0.09], ["footR", 0.08], ["footL", 0.08]],
}
const INES := {
	"skirt": true, "pump": 2.3, "port": Vector3(0, 0.10, -0.05), # the rifle at a run
	"slow": 1.05, "fast": 2.15, "reach": 0.84, "wide": 0.13, "narrow": 0.075, "stagger": 0.17, "turned": -0.30, "toes": 0.12, "ball": 0.10,
	"bob": 0.032, "sway": 0.018, "roll": 0.045, "twist": 0.20, "high": 0.24, "snap": 0.97, "kick": 0.55, "push": 0.85, "meet": 0.24,
	"low": 0.030, "low_run": 0.07, "lean": 0.20, "shoulder": 0.27, "heave": 0.04, "breath": [0.20, 0.007], "sit": 2.8, "sit_damp": 0.55, "give": 0.034,
	"tuck_r": Vector3(0.09, 0.34, 0.28), "tuck_l": Vector3(0.09, 0.10, -0.26), "drop": Vector3(0.11, 0.0, 0.10),
	"arm": 0.4, "arm_out": 0.0, "elbow": 0.3, "look": 16.0, "stiff": 3.0,
	"hang": [0.07, 0.35, 0.24, 0.17], "knees": 0.10,
	"thick": [["hips", 0.13], ["chest", 0.15], ["head", 0.10], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
const KOSHEN := {
	"slow": 1.5, "fast": 2.9, "reach": 0.54, "wide": 0.27, "narrow": 0.19, "stagger": 0.12, "turned": -0.18, "toes": 0.30, "ball": 0.13,
	"bob": 0.070, "sway": 0.060, "roll": 0.13, "twist": 0.22, "high": 0.20, "snap": 0.97, "kick": 0.4, "push": 0.85, "meet": 0.20,
	"low": 0.10, "low_run": 0.12, "lean": 0.30, "shoulder": 0.32, "heave": 0.16, "breath": [0.42, 0.024], "sit": 2.4, "sit_damp": 0.38, "give": 0.050,
	"tuck_r": Vector3(0.24, 0.24, 0.16), "tuck_l": Vector3(0.22, 0.12, -0.20), "drop": Vector3(0.28, 0.0, 0.14),
	"arm": 0.7, "arm_out": 0.0, "elbow": 0.3, "look": 9.0, "stiff": 2.2,
	"hang": [0.35, 0.10, 0.45, 0.10], "fold": 0.62, "knees": 0.45,
	"thick": [["hips", 0.22], ["chest", 0.26], ["head", 0.20], ["handR", 0.07], ["handL", 0.07], ["forearmR", 0.09], ["forearmL", 0.09], ["shinR", 0.08], ["shinL", 0.08], ["footR", 0.07], ["footL", 0.07]],
}
const MERJENSY := {
	"slow": 0.85, "fast": 1.8, "reach": 1.0, "wide": 0.21, "narrow": 0.17, "stagger": 0.08, "turned": -0.10, "toes": 0.04, "ball": 0.12,
	"bob": 0.050, "sway": 0.050, "roll": 0.055, "twist": 0.10, "high": 0.52, "snap": 0.97, "kick": 0.15, "push": 0.45, "meet": 0.30, "early": 1.0,
	"low": 0.035, "low_run": 0.12, "lean": 0.09, "shoulder": 0.05, "heave": 0.0, "breath": [0.0, 0.0], "sit": 3.4, "sit_damp": 0.22, "give": 0.040,
	"tuck_r": Vector3(0.20, 0.46, 0.22), "tuck_l": Vector3(0.20, 0.34, 0.02), "drop": Vector3(0.22, 0.0, 0.08),
	"arm": 0.45, "arm_out": 0.16, "elbow": 0.5, "look": 9.0, "stiff": 2.6,
	"hang": [0.07, 0.36, 0.24, 0.14], "knees": 0.05, "servo": true, "spring_y": 0.9,
	"thick": [["hips", 0.14], ["chest", 0.18], ["head", 0.10], ["handR", 0.05], ["handL", 0.05], ["forearmR", 0.06], ["forearmL", 0.06], ["shinR", 0.07], ["shinL", 0.07], ["footR", 0.06], ["footL", 0.06]],
}
const MORRA := {
	"pump": 1.7,
	"slow": 1.2, "fast": 2.6, "reach": 0.64, "wide": 0.15, "narrow": 0.085, "stagger": 0.16, "turned": -0.28, "toes": 0.16, "ball": 0.10,
	"bob": 0.055, "sway": 0.020, "roll": 0.06, "twist": 0.18, "high": 0.24, "snap": 0.97, "kick": 0.6, "push": 1.05, "meet": 0.12,
	"low": 0.020, "low_run": 0.06, "lean": 0.05, "shoulder": 0.16, "heave": 0.03, "breath": [0.27, 0.010], "sit": 2.6, "sit_damp": 0.42, "give": 0.030,
	"tuck_r": Vector3(0.12, 0.36, 0.24), "tuck_l": Vector3(0.11, 0.14, -0.28), "drop": Vector3(0.12, -0.02, 0.14),
	"arm": 0.5, "arm_out": 0.0, "elbow": 0.3, "look": 12.0, "stiff": 2.6,
	"hang": [0.07, 0.45, 0.24, 0.10], "knees": 0.14,
	"thick": [["hips", 0.13], ["chest", 0.15], ["head", 0.11], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
const MODA := { # very heavy: low slow feet, the weight rolls side to side and lands late, the drum with it
	"nod": 0.6, "bow": 0.32, "arm": 0.3, "arm_out": 0.08,
	"slow": 0.78, "fast": 1.65, "reach": 0.92, "wide": 0.31, "narrow": 0.23, "stagger": 0.10, "turned": -0.14, "toes": 0.24, "ball": 0.13,
	"bob": 0.070, "sway": 0.080, "roll": 0.095, "twist": 0.11, "high": 0.18, "snap": 0.97, "kick": 0.2, "push": 0.5, "meet": 0.3,
	"low": 0.050, "low_run": 0.10, "lean": 0.12, "shoulder": 0.12, "heave": 0.09, "breath": [0.19, 0.022], "sit": 1.7, "sit_damp": 0.32, "give": 0.075,
	"tuck_r": Vector3(0.28, 0.24, 0.22), "tuck_l": Vector3(0.28, 0.10, -0.20), "drop": Vector3(0.30, 0.0, 0.10),
	"elbow": 0.3, "look": 7.0, "stiff": 4.0, "spring_y": 0.8,
	"hang": [0.07, 0.30, 0.24, 0.10], "knees": 0.30,
	"thick": [["hips", 0.30], ["chest", 0.40], ["head", 0.18], ["forearmR", 0.24], ["handL", 0.09], ["forearmL", 0.13], ["shinR", 0.12], ["shinL", 0.12], ["footR", 0.10], ["footL", 0.10]],
}
# light and quick: long low strides, leaning into them, hardly a bounce
const REVA := {
	"slow": 1.0, "fast": 2.05, "reach": 0.98, "wide": 0.13, "narrow": 0.065, "stagger": 0.15, "turned": -0.22, "toes": 0.10, "ball": 0.11,
	"bob": 0.018, "sway": 0.016, "roll": 0.04, "twist": 0.18, "high": 0.22, "snap": 0.97, "kick": 0.75, "push": 1.05, "meet": 0.14,
	"low": 0.055, "low_run": 0.15, "lean": 0.34, "shoulder": 0.20, "heave": 0.02, "breath": [0.30, 0.008], "sit": 2.8, "sit_damp": 0.46, "give": 0.030,
	"tuck_r": Vector3(0.12, 0.38, 0.28), "tuck_l": Vector3(0.11, 0.14, -0.28), "drop": Vector3(0.12, -0.02, 0.12),
	"arm": 0.45, "arm_out": 0.05, "elbow": 0.30, "look": 14.0, "stiff": 2.8,
	"hang": [0.07, 0.40, 0.24, 0.12], "knees": 0.24,
	"thick": [["hips", 0.12], ["chest", 0.15], ["head", 0.11], ["handR", 0.05], ["handL", 0.05], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
# slow certainty: long level strides, a straight back, nothing hurried; what hangs on her comes after
const AZZA := {
	"skirt": true,
	"slow": 0.95, "fast": 1.95, "reach": 0.92, "wide": 0.115, "narrow": 0.06, "stagger": 0.10, "turned": -0.16, "toes": 0.14, "ball": 0.10,
	"bob": 0.020, "sway": 0.014, "roll": 0.035, "twist": 0.13, "high": 0.18, "snap": 0.97, "kick": 0.35, "push": 0.70, "meet": 0.22,
	"low": 0.020, "low_run": 0.075, "lean": 0.13, "shoulder": 0.12, "heave": 0.015, "breath": [0.17, 0.010], "sit": 1.9, "sit_damp": 0.55, "give": 0.026,
	"tuck_r": Vector3(0.10, 0.24, 0.20), "tuck_l": Vector3(0.10, 0.08, -0.22), "drop": Vector3(0.10, 0.0, 0.10),
	"arm": 0.26, "arm_out": 0.05, "elbow": 0.22, "look": 8.0, "stiff": 3.6,
	"hang": [0.07, 0.34, 0.26, 0.14], "knees": 0.10,
	"thick": [["hips", 0.13], ["chest", 0.16], ["head", 0.12], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
# a child in a coat too big for her: short quick steps that bounce and wobble, arms flapping, the coat swinging
const SELLA := {
	"skirt": true,
	"slow": 1.7, "fast": 3.3, "reach": 0.34, "wide": 0.085, "narrow": 0.05, "stagger": 0.05, "turned": -0.10, "toes": 0.14, "ball": 0.06,
	"bob": 0.040, "sway": 0.030, "roll": 0.12, "twist": 0.20, "high": 0.13, "snap": 0.97, "kick": 0.75, "push": 0.8, "meet": 0.2,
	"low": 0.010, "low_run": 0.035, "lean": 0.14, "shoulder": 0.22, "heave": 0.06, "breath": [0.36, 0.006], "sit": 2.4, "sit_damp": 0.36, "give": 0.024,
	"tuck_r": Vector3(0.07, 0.19, 0.13), "tuck_l": Vector3(0.06, 0.08, -0.14), "drop": Vector3(0.07, 0.0, 0.06),
	"arm": 0.9, "arm_out": 0.22, "elbow": 0.35, "look": 8.0, "stiff": 1.8,
	"hang": [0.10, 0.42, 0.30, 0.10], "knees": 0.16,
	"thick": [["hips", 0.10], ["chest", 0.13], ["head", 0.14], ["handR", 0.03], ["handL", 0.03], ["forearmR", 0.04], ["forearmL", 0.04], ["shinR", 0.04], ["shinL", 0.04], ["footR", 0.04], ["footL", 0.04]],
}
# two sides of one tape, both upright: composed, level and light on the first; wider, quicker and loose on the far one
const KORDA := {
	"skirt": true,
	"slow": 1.0, "fast": 2.1, "reach": 0.86, "wide": 0.12, "narrow": 0.06, "stagger": 0.12, "turned": -0.18, "toes": 0.12, "ball": 0.10,
	"bob": 0.024, "sway": 0.016, "roll": 0.038, "twist": 0.14, "high": 0.20, "snap": 0.97, "kick": 0.45, "push": 0.80, "meet": 0.20,
	"low": 0.020, "low_run": 0.07, "lean": 0.12, "shoulder": 0.14, "heave": 0.015, "breath": [0.20, 0.008], "sit": 2.4, "sit_damp": 0.50, "give": 0.028,
	"tuck_r": Vector3(0.10, 0.32, 0.24), "tuck_l": Vector3(0.10, 0.10, -0.24), "drop": Vector3(0.11, 0.0, 0.10),
	"arm": 0.36, "arm_out": 0.04, "elbow": 0.25, "look": 12.0, "stiff": 3.0,
	"hang": [0.07, 0.38, 0.24, 0.14], "knees": 0.10,
	"thick": [["hips", 0.14], ["chest", 0.18], ["head", 0.12], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
const KORDA_FAR := {
	"skirt": true,
	"slow": 1.2, "fast": 2.5, "reach": 0.82, "wide": 0.19, "narrow": 0.10, "stagger": 0.17, "turned": -0.30, "toes": 0.18, "ball": 0.11,
	"bob": 0.046, "sway": 0.040, "roll": 0.085, "twist": 0.24, "high": 0.26, "snap": 0.97, "kick": 0.65, "push": 1.0, "meet": 0.14,
	"low": 0.045, "low_run": 0.11, "lean": 0.16, "shoulder": 0.28, "heave": 0.05, "breath": [0.34, 0.012], "sit": 2.8, "sit_damp": 0.40, "give": 0.034,
	"tuck_r": Vector3(0.14, 0.36, 0.26), "tuck_l": Vector3(0.14, 0.12, -0.26), "drop": Vector3(0.14, 0.0, 0.12),
	"arm": 0.7, "arm_out": 0.16, "elbow": 0.30, "look": 14.0, "stiff": 2.2,
	"hang": [0.10, 0.52, 0.34, 0.10], "knees": 0.24,
	"thick": [["hips", 0.14], ["chest", 0.18], ["head", 0.12], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
# a war hero who has all the time in the world: wide low stance, long heavy strides, the weight set down each time
const ANKA := {
	"skirt": true,
	"slow": 0.92, "fast": 1.90, "reach": 0.90, "wide": 0.23, "narrow": 0.125, "stagger": 0.19, "turned": -0.34, "toes": 0.20, "ball": 0.12,
	"bob": 0.040, "sway": 0.034, "roll": 0.060, "twist": 0.15, "high": 0.22, "snap": 0.97, "kick": 0.40, "push": 0.80, "meet": 0.26,
	"low": 0.050, "low_run": 0.10, "lean": 0.20, "shoulder": 0.16, "heave": 0.05, "breath": [0.20, 0.014], "sit": 2.0, "sit_damp": 0.42, "give": 0.044,
	"tuck_r": Vector3(0.16, 0.28, 0.26), "tuck_l": Vector3(0.15, 0.08, -0.24), "drop": Vector3(0.19, 0.0, 0.11),
	"arm": 0.45, "arm_out": 0.06, "elbow": 0.30, "look": 9.0, "stiff": 3.2,
	"hang": [0.07, 0.36, 0.26, 0.14], "knees": 0.24,
	"thick": [["hips", 0.18], ["chest", 0.22], ["head", 0.12], ["handR", 0.05], ["handL", 0.06], ["forearmR", 0.07], ["forearmL", 0.08], ["shinR", 0.08], ["shinL", 0.08], ["footR", 0.07], ["footL", 0.07]],
}
const MENDER := {
	"slow": 0.95, "fast": 1.95, "reach": 0.94, "wide": 0.13, "narrow": 0.06, "stagger": 0.14, "turned": -0.16, "toes": 0.16, "ball": 0.11,
	"bob": 0.030, "sway": 0.026, "roll": 0.045, "twist": 0.17, "high": 0.22, "snap": 0.97, "kick": 0.50, "push": 0.85, "meet": 0.22,
	"low": 0.022, "low_run": 0.075, "lean": 0.16, "shoulder": 0.17, "heave": 0.035, "breath": [0.22, 0.010], "sit": 2.2, "sit_damp": 0.42, "give": 0.034,
	"tuck_r": Vector3(0.11, 0.34, 0.26), "tuck_l": Vector3(0.11, 0.12, -0.26), "drop": Vector3(0.12, 0.0, 0.11),
	"arm": 0.55, "arm_out": 0.05, "elbow": 0.28, "look": 10.0, "stiff": 2.6, "nod": 0.80,
	"hang": [0.06, 0.36, 0.22, 0.14], "knees": 0.12,
	"thick": [["hips", 0.13], ["chest", 0.16], ["head", 0.14], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.06], ["footL", 0.06]],
}
# trained since he was a child: level, light, nothing wasted. How deep he stands and how his feet are set changes with
# what he does, see heroes/bali_body.gd: these are his numbers at ease
const BALI := {
	"skirt": true, "nod": 0.92, "bow": 0.45,
	"slow": 1.05, "fast": 2.15, "reach": 0.92, "wide": 0.115, "narrow": 0.060, "stagger": 0.05, "turned": -0.14, "toes": 0.14, "ball": 0.10,
	"bob": 0.022, "sway": 0.014, "roll": 0.034, "twist": 0.15, "high": 0.23, "snap": 0.97, "kick": 0.55, "push": 0.80, "meet": 0.20,
	"low": 0.0, "low_run": 0.0, "lean": 0.16, "shoulder": 0.15, "heave": 0.012, "breath": [0.21, 0.006], "sit": 2.8, "sit_damp": 0.55, "give": 0.026,
	"tuck_r": Vector3(0.10, 0.36, 0.26), "tuck_l": Vector3(0.10, 0.12, -0.26), "drop": Vector3(0.11, 0.0, 0.10),
	"arm": 0.50, "arm_out": 0.05, "elbow": 0.45, "look": 14.0, "stiff": 3.0,
	"hang": [0.07, 0.36, 0.24, 0.14], "knees": 0.14,
	"thick": [["hips", 0.12], ["chest", 0.15], ["head", 0.11], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.05], ["forearmL", 0.05], ["shinR", 0.06], ["shinL", 0.06], ["footR", 0.05], ["footL", 0.05]],
}
# has never hurried in his life: long, even, level strides, the head riding still under the hat
const LEJEN := {
	"nod": 0.80, "bow": 0.40,
	"slow": 0.92, "fast": 1.98, "reach": 0.96, "wide": 0.115, "narrow": 0.050, "stagger": 0.15, "turned": -0.24, "toes": 0.15, "ball": 0.11,
	"bob": 0.026, "sway": 0.030, "roll": 0.044, "twist": 0.16, "high": 0.21, "snap": 0.97, "kick": 0.45, "push": 0.80, "meet": 0.26,
	"low": 0.018, "low_run": 0.075, "lean": 0.15, "shoulder": 0.16, "heave": 0.022, "breath": [0.19, 0.009], "sit": 2.2, "sit_damp": 0.48, "give": 0.032,
	"tuck_r": Vector3(0.10, 0.34, 0.26), "tuck_l": Vector3(0.10, 0.12, -0.26), "drop": Vector3(0.11, 0.0, 0.10),
	"arm": 0.48, "arm_out": 0.06, "elbow": 0.34, "look": 11.0, "stiff": 2.8,
	"hang": [0.10, 0.26, 0.40, 0.14], "knees": 0.12,
	"thick": [["hips", 0.14], ["chest", 0.16], ["head", 0.13], ["handR", 0.04], ["handL", 0.04], ["forearmR", 0.06], ["forearmL", 0.06], ["forearm3", 0.05], ["hand3", 0.05], ["shinR", 0.07], ["shinL", 0.07], ["footR", 0.06], ["footL", 0.06]],
}
const ALL := {"sunday": SUNDAY, "ines": INES, "koshen": KOSHEN, "merjensy": MERJENSY, "morra": MORRA, "moda": MODA, "reva": REVA, "azza": AZZA, "sella": SELLA,
		"korda": KORDA, "korda_far": KORDA_FAR, "anka": ANKA, "mender": MENDER, "bali": BALI, "lejen": LEJEN}
