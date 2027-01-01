extends RefCounted
## Every sound there is: how many variants, what kind of thing it is to the ear, and its level in dB on top
## of the file's own (the files come out of audio2/*.py at about the loudness they should have beside each
## other). ui/sound.gd plays them.

## Which one gives way when there is more than anyone can follow. weight: the heavier one stays. crowd: how
## many of the kind at once. How far each carries is ui/spatial.gd CURVES.
const KINDS := {
	"hush": {weight = 0, crowd = 2}, # cloth, a hum
	"step": {weight = 1, crowd = 3},
	"hit": {weight = 2, crowd = 2}, # something struck, away from whoever did it
	"act": {weight = 3, crowd = 4}, # a blow, a throw, a small ability
	"gun": {weight = 4, crowd = 4}, # two each while near and far mix
	"warn": {weight = 5, crowd = 5}, # a wind-up: how long until it comes
	"big": {weight = 6, crowd = 5},
	"fall": {weight = 6, crowd = 3}, # somebody dies
	"ult": {weight = 9, crowd = 6}, # the whole map hears it
}
## The kinds from this weight up must be heard: the rest makes way while they sound.
const HEAVY := 5

## Not anybody's in particular: name -> [variants, dB].
const SHARED := {
	"hit": [5, 0.0], "hit_big": [3, 0.0], "kill": [1, 0.0], "hurt": [4, 0.0], "sear": [3, 0.0], "down": [1, 0.0],
	"jump": [3, -4.0], "reload": [1, 0.0], "empty": [1, 0.0], "refused": [1, 0.0],
	"captured_us": [1, 3.0], "captured_them": [1, 3.0], "stolen_us": [1, 3.0], "stolen_them": [1, 3.0], "tunnels": [1, 3.0], "claim": [1, 1.0],
	"round_won": [1, 0.0], "round_lost": [1, 0.0], "round_none": [1, 0.0], "match_won": [1, 0.0], "match_lost": [1, 0.0],
	"click": [1, 0.0], "vote": [1, 0.0], "capture_step": [1, 3.0],
	"ping": [1, 0.0], "ping_enemy": [1, 0.0], # a crew mate points something out, see main/pings.gd
	# a crate is broken open, see ui/crate.gd
	"crate_blow1": [1, 0.0], "crate_blow2": [1, 0.0], "crate_blow3": [1, 0.0], "crate_blow4": [1, 0.0], "crate_burst": [1, 0.0], "crate_slam": [1, 0.0],
	"crate_tarp": [1, 0.0], "crate_coat": [1, 0.0], "crate_lamp": [1, 0.0], "crate_gun": [1, 0.0], "crate_wear": [1, 0.0],
	"cart_creak": [5, 0.0], "cart_go": [1, 6.0], "cart_stop": [1, 3.0],
	"truck_creak": [4, 0.0], "truck_go": [1, 6.0], "truck_stop": [1, 3.0],
	"count_tick": [1, 0.0], "count_near": [1, 0.0], "count_3": [1, 0.0], "count_2": [1, 0.0], "count_1": [1, 0.0], "count_go": [1, 0.0],
	"count_end": [1, 0.0], "count_back": [1, -4.0],
	"shot": [4, 0.0],
	"moda_wall_hit": [4, 0.0], "moda_wall_break": [1, 0.0], "moda_wall_gone": [1, 0.0],
	"ring_hit": [4, 0.0], "bell_hit": [4, 0.0], "rubble_hit": [4, 0.0], "hole_knock": [2, 0.0], "ripple": [3, 0.0], "listen_ping": [1, 0.0],
	"seen_through": [1, 0.0], # these ten: DRAWN
}
const CALLS := ["captured_us", "captured_them", "stolen_us", "stolen_them", "tunnels", "round_won", "round_lost", "round_none", "match_won", "match_lost"]

## name -> [variants, kind, dB]. No variants means just name.ogg.
const ALL := {
	# Sunday
	"swing": [4, "act", 0.0], "swing_hit": [4, "hit", 0.0],
	"ring_windup": [1, "warn", 0.0], "ring_up": [1, "big", 0.0], "ring_hit": [4, "hit", 0.0], "ring_down": [1, "act", 0.0],
	"bell_throw": [1, "warn", 0.0], "bell_fall": [1, "warn", 0.0], "bell_land": [1, "big", 0.0],
	"bell_hit": [4, "hit", 0.0], "bell_break": [1, "big", 0.0],
	"toll_windup": [1, "ult", 0.0], "toll": [1, "ult", 0.0], "staggered": [1, "act", 0.0],
	# Ines
	"ines_shot": [6, "gun", 0.0], "ines_miss": [3, "hit", 0.0],
	"ines_recall": [1, "warn", 0.0], "ines_line": [2, "hit", 0.0], "ines_volley": [1, "big", -5.0],
	"ines_reel": [1, "warn", 0.0], "ines_bore_charge": [1, "ult", 0.0], "ines_bore": [3, "gun", 0.0], "ines_reload": [1, "step", 0.0],
	# Koshen
	"claw_swing": [4, "act", 3.0], "claw_hit": [4, "hit", 3.0],
	"rubble_lift": [6, "act", 0.0], "rubble_throw": [6, "act", 2.0], "rubble_hit": [4, "hit", 0.0],
	"dig_scrape": [1, "warn", 0.0], "dig_under": [1, "warn", 0.0], "hole_open": [1, "big", 0.0], "hole_knock": [2, "warn", 0.0],
	"hole_in": [1, "act", 0.0], "hole_out": [1, "act", 0.0],
	"listen_plant": [1, "warn", 0.0], "listen_ping": [1, "warn", 0.0], "ripple": [3, "hit", 0.0],
	"cave_start": [1, "ult", 0.0], "cave_rumble": [1, "ult", 0.0], "cave_drop": [1, "ult", 0.0], "held": [1, "act", 0.0],
	# Merjensy
	"beam_on": [1, "act", 3.0], "beam_off": [1, "act", 0.0],
	"lamp_throw": [2, "act", 3.0], "lamp_on": [2, "act", 5.0], "lamp_break": [3, "hit", 0.0],
	"overload_start": [1, "warn", 0.0], "overload_whine": [1, "warn", 0.0], "overload_burst": [2, "big", 0.0],
	"every_light_buzz": [1, "ult", -3.0], "every_light_on": [1, "ult", 0.0], "seen_through": [1, "act", 0.0],
	# Morra
	"bolt_fire": [6, "gun", 0.0], "bolt_hit": [4, "hit", 0.0],
	"stake_windup": [1, "warn", 0.0], "stake_in": [1, "big", 0.0], "stake_out": [1, "act", 0.0],
	"ride_windup": [1, "warn", 0.0], "ride_up": [1, "act", 0.0],
	"sail_crack": [1, "ult", 0.0], "sail_open": [1, "ult", -4.0],
	"kite_snap": [1, "big", 0.0], "kite_up": [1, "act", 0.0],
	# Reva
	"reva_blade_throw": [5, "act", -2.5], "reva_blade_turn": [3, "act", 0.0], "reva_blade_catch": [4, "act", 0.0],
	"reva_blade_hit": [4, "hit", 0.0], "reva_blade_wall": [4, "hit", 0.0],
	"reva_dash": [1, "act", 0.0], "reva_bump": [3, "hit", 0.0], "reva_rush": [1, "act", 0.0], "reva_rush_end": [1, "act", 0.0],
	"reva_unseen_windup": [1, "warn", 0.0], "reva_unseen_end": [1, "big", 0.0],
	# Moda; his shots are loops, see MODA_GUN
	"moda_spin_up": [1, "warn", 0.0], "moda_spin_down": [1, "act", 0.0], "moda_fire_end": [3, "gun", 0.0], "moda_overheat": [1, "warn", 0.0],
	"moda_shotgun_wind": [1, "warn", 0.0], "moda_shotgun": [1, "big", -1.0],
	"moda_wall_slam": [1, "warn", 0.0], "moda_wall_up": [1, "big", 0.0], "moda_wall_hit": [4, "hit", 0.0],
	"moda_wall_break": [1, "big", 0.0], "moda_wall_gone": [1, "act", 0.0],
	"moda_rally_roar": [1, "ult", 0.0], "moda_rally_on": [1, "ult", 0.0],
	# Azza
	"azza_fire_draw": [5, "act", 0.0], "azza_fire": [8, "act", 0.0], "azza_fire_pass": [3, "act", 0.0],
	"azza_fire_burst": [8, "hit", 2.5], "azza_fire_hit": [8, "hit", 5.0], "azza_core": [5, "hush", 0.0],
	"azza_frost_windup": [1, "warn", 0.0], "azza_frost_creep": [1, "big", 0.0], "azza_frost_step": [3, "act", 0.0], "azza_frost_thaw": [1, "act", 0.0],
	"azza_drain_windup": [1, "warn", 0.0], "azza_drain": [1, "act", 0.0], "azza_drain_hit": [1, "big", 0.0], "azza_drain_gone": [1, "hit", 0.0], "azza_drain_back": [1, "act", 0.0],
	"azza_black_windup": [1, "ult", 0.0], "azza_black": [1, "ult", 0.0], "azza_black_burst": [1, "ult", 0.0], "azza_flames_end": [1, "act", 0.0],
	"azza_cape": [3, "step", 0.0],
	# Sella
	"sella_toss": [7, "act", 2.0], "sella_harvest": [1, "act", 0.0], "sella_fill": [1, "act", 0.0], "sella_full": [1, "act", 0.0],
	"sella_pod_fly": [4, "hush", 0.0], "sella_pod_stick": [5, "hit", 0.0], "sella_pod_hit": [5, "hit", 2.0], "sella_pod_ripe": [3, "act", 4.0],
	"sella_pod_swell": [3, "warn", 0.0], "sella_pod_pop": [5, "act", 0.0], "sella_pod_pop_big": [4, "big", 0.0], "sella_pod_pop_run": [3, "big", 3.0], "sella_pod_wither": [3, "hit", 0.0], "sella_pod_break": [4, "act", 1.0],
	"sella_sling": [1, "warn", 0.0], "sella_sling_throw": [3, "act", 0.0], "sella_sling_burst": [3, "big", 0.0],
	"sella_seed_windup": [1, "ult", 0.0], "sella_seed_open": [1, "ult", 0.0], "sella_seed_down": [1, "act", 0.0], "sella_seed_tear": [1, "big", 0.0], "sella_seed_land": [1, "act", 0.0],
	"sella_rain_pod": [5, "hush", 0.0], "sella_rain_pop": [7, "act", 0.0], "sella_seed_hit": [4, "hit", 0.0],
	"sella_coat": [3, "step", 0.0],
	# Korda
	"korda_needle": [8, "act", 0.0], "korda_needle_hit": [6, "hit", 3.0], "korda_needle_wall": [4, "hit", 1.0], "korda_needle_by": [4, "act", 0.0],
	"korda_tie": [3, "act", 2.0], "korda_tied": [1, "act", 0.0], "korda_tie_off": [1, "hit", 0.0],
	"korda_lash_wind": [3, "warn", -2.0], "korda_lash": [4, "act", 1.0], "korda_lash_hit": [4, "act", 3.0], "korda_lash_wall": [3, "hit", 4.0], "korda_lash_by": [3, "act", 0.0], "korda_tear": [2, "hit", 2.0],
	"korda_rewind": [1, "act", 0.0], "korda_rewound": [1, "act", 0.0],
	"korda_flip_wind": [1, "warn", 0.0], "korda_flip_far": [1, "big", 0.0], "korda_flip_first": [1, "big", 0.0],
	"korda_loop_throw": [1, "warn", 0.0], "korda_loop_land": [1, "act", 2.0], "korda_loop_wind": [1, "warn", 3.0], "korda_loop_start": [1, "act", 3.0], "korda_loop_end": [1, "act", 4.0],
	"korda_loop_hit": [3, "hit", 2.0], "korda_loop_break": [1, "big", 0.0], "korda_caught": [2, "act", 2.0],
	"korda_playback_wind": [1, "warn", 0.0], "korda_playback": [2, "act", 1.0], "korda_playback_wall": [2, "hit", 4.0], "korda_marked": [1, "act", 0.0],
	"korda_echo_on": [1, "act", 3.0], "korda_echo_hit": [4, "act", 1.0], "korda_echo_sent": [3, "act", 1.0], "korda_echo_off": [1, "act", 4.0],
	"korda_guard": [1, "act", 0.0], "korda_guard_hit": [3, "hit", 2.0], "korda_guard_off": [1, "hit", 0.0],
	"korda_reel_wind": [1, "ult", 2.0], "korda_reel_open": [1, "ult", 0.0], "korda_reel_end": [1, "act", 0.0], "korda_grey": [1, "act", 0.0],
	"korda_coat": [3, "step", 0.0],
	# Anka
	"anka_swing": [5, "act", 3.0], "anka_sweep": [6, "act", 4.0], "anka_hit": [6, "act", 0.0], "anka_hit_built": [4, "act", 0.0], "anka_wall": [5, "hit", 0.0],
	"anka_magnet_up": [1, "warn", 0.0], "anka_caught": [8, "act", 0.0], "anka_magnet_full": [1, "big", 0.0], "anka_magnet_dead": [2, "act", 0.0],
	"anka_blast_full": [3, "big", 0.0], "anka_blast": [3, "big", 0.0], "anka_puff": [1, "act", 0.0], "anka_dropped": [1, "big", 0.0],
	"anka_charge_wind": [1, "warn", 0.0], "anka_charge": [1, "warn", 0.0], "anka_charge_stop": [1, "act", 0.0],
	"anka_grab": [2, "big", 0.0], "anka_slam": [2, "big", 0.0], "anka_slam_bare": [2, "big", 0.0], "anka_aside": [3, "act", 0.0],
	"anka_beat": [1, "act", 0.0], "anka_ready": [1, "warn", 4.0], "anka_click": [2, "act", 0.0], "anka_restart": [1, "ult", 2.0], "anka_rise": [1, "ult", 0.0],
	"anka_coat": [3, "step", 0.0],
	# Jubal and Pinto
	"mender_spit": [8, "gun", 0.0], "mender_spit_hit": [8, "hit", 2.0], "mender_spit_wall": [6, "hit", 0.0],
	"mender_quill": [6, "act", 0.0], "mender_quill_in": [4, "act", 0.0], "mender_quill_wall": [5, "hit", 0.0], "mender_take": [4, "act", 0.0],
	"mender_leap": [3, "act", 0.0], "mender_bound": [3, "big", 0.0], "mender_down": [3, "act", 0.0],
	"mender_send": [1, "ult", 0.0], "mender_off": [1, "ult", 0.0], "mender_pounce": [1, "ult", 0.0], "mender_burst": [2, "ult", 0.0],
	"mender_pierced": [4, "act", 2.0], "mender_opened": [1, "act", 0.0], "mender_home": [2, "act", 0.0],
	"mender_idle": [8, "hush", 0.0], "mender_coat": [3, "step", 0.0],

	"bali_thrust": [8, "gun", 0.0], "bali_thrust_hit": [8, "act", 0.0], "bali_thrust_wall": [6, "hit", 0.0], "bali_thrust_wood": [5, "hit", 0.0], "bali_thrust_built": [4, "act", 0.0],
	"bali_sink": [3, "warn", 0.0], "bali_leap": [3, "act", 2.0], "bali_leap_hit": [4, "big", 0.0], "bali_leap_land": [3, "act", 0.0],
	"bali_plant": [2, "ult", 0.0], "bali_rise": [2, "ult", 0.0], "bali_dive": [1, "ult", 0.0], "bali_dive_short": [1, "ult", 0.0],
	"bali_dive_hit": [3, "ult", 0.0], "bali_dive_ground": [3, "ult", 0.0], "bali_pull_free": [2, "act", 0.0],
	"bali_throw_wind": [1, "warn", 0.0], "bali_throw": [2, "big", 0.0], "bali_spear_fly": [2, "act", 0.0],
	"bali_spear_in": [2, "big", 1.0], "bali_spear_wall": [2, "big", 0.0], "bali_spear_cart": [1, "big", 0.0],
	"bali_grip": [2, "act", 0.0], "bali_spear_out": [2, "act", 0.0], "bali_cord": [1, "act", 0.0], "bali_home": [3, "act", 0.0],
	"bali_fist": [6, "act", 0.0], "bali_kick": [4, "act", 0.0], "bali_fist_hit": [8, "act", 0.0], "bali_kick_hit": [4, "act", 0.0], "bali_fist_wall": [4, "hit", 0.0],
	"bali_flying_kick": [2, "act", 2.0], "bali_flying_kick_hit": [3, "big", 0.0], "bali_coat": [3, "step", 0.0],
	# Lejen
	"lejen_shot": [8, "gun", 0.0], "lejen_burst": [8, "gun", 0.0], "lejen_all": [6, "gun", 0.0],
	"lejen_cock": [3, "warn", 0.0], "lejen_dry": [3, "act", 0.0],
	"lejen_open": [3, "step", 0.0], "lejen_round": [6, "step", 0.0], "lejen_shut": [2, "step", 0.0], "lejen_filled": [2, "act", 0.0], "lejen_load": [1, "step", 5.0],
	"lejen_walk": [2, "warn", 0.0], "lejen_walk_end": [2, "act", 0.0],
	"lejen_tread_stone": [8, "act", 0.0], "lejen_tread_wood": [6, "act", 0.0], "lejen_tread_water": [6, "act", 0.0],
	"lejen_hands": [1, "ult", 0.0], "lejen_hands_end": [2, "act", 0.0], "lejen_coat": [3, "step", 0.0],
	# everyone
	"fall_sunday": [1, "fall", 0.0], "fall_ines": [1, "fall", 0.0], "fall_koshen": [1, "fall", 0.0],
	"fall_merjensy": [1, "fall", 0.0], "fall_morra": [1, "fall", 0.0], "fall_reva": [1, "fall", 0.0], "fall_moda": [1, "fall", 0.0], "fall_azza": [1, "fall", 0.0], "fall_sella": [1, "fall", -1.5], "fall_korda": [1, "fall", 0.0], "fall_anka": [1, "fall", 0.0], "fall_mender": [1, "fall", 0.0], "fall_bali": [1, "fall", 0.0], "fall_lejen": [1, "fall", 0.0], "fall_gun": [1, "fall", 0.0],
	"near_miss": [5, "act", 0.0], "ult_ready": [1, "act", 0.0],
	"step_heavy_stone": [6, "step", 0.0], "step_heavy_wood": [6, "step", 0.0], "step_heavy_water": [6, "step", 0.0],
	"step_boots_stone": [6, "step", 0.0], "step_boots_wood": [6, "step", 0.0], "step_boots_water": [6, "step", 0.0],
	"step_wire_stone": [6, "step", 0.0], "step_wire_wood": [6, "step", 0.0], "step_wire_water": [6, "step", 0.0],
	"step_paws_stone": [6, "step", 0.0], "step_paws_wood": [6, "step", 0.0], "step_paws_water": [6, "step", 0.0],
	"step_thin_stone": [6, "step", 0.0], "step_thin_wood": [6, "step", 0.0], "step_thin_water": [6, "step", 0.0],
	"step_robe_stone": [6, "step", 0.0], "step_robe_wood": [6, "step", 0.0], "step_robe_water": [6, "step", 0.0],
	"land_robe": [3, "step", 0.0],
	"step_child_stone": [6, "step", 0.0], "step_child_wood": [6, "step", 0.0], "step_child_water": [6, "step", 0.0],
	"land_child": [3, "step", 0.0],
	"step_plate_stone": [6, "step", 0.0], "step_plate_wood": [6, "step", 0.0], "step_plate_water": [6, "step", 0.0],
	"land_plate": [3, "step", 0.0],
	"step_rags_stone": [6, "step", 0.0], "step_linen_stone": [6, "step", 0.0], "step_rags_wood": [6, "step", 0.0], "step_linen_wood": [6, "step", 0.0], "step_rags_water": [6, "step", 0.0], "step_linen_water": [6, "step", 0.0],
	"land_rags": [3, "step", 0.0], "land_linen": [3, "step", 0.0],
	"step_spurs_stone": [6, "step", 0.0], "step_spurs_wood": [6, "step", 0.0], "step_spurs_water": [6, "step", 0.0], "land_spurs": [3, "step", 0.0],
	"land_heavy": [3, "step", 0.0], "land_boots": [3, "step", 0.0], "land_wire": [3, "step", 0.0], "land_paws": [3, "step", 0.0], "land_thin": [3, "step", 0.0],
}
## What others hear is another recording than what is at your own ear: name -> {ending: variants}.
const VERSIONS := {
	"shot": {"_near": 4, "_far": 3}, "ines_shot": {"_near": 6, "_far": 4, "_in": 6}, "ines_bore": {"_near": 3, "_far": 2}, "bolt_fire": {"_near": 6, "_far": 3},
	"swing": {"_near": 4}, "claw_swing": {"_near": 4},
	"reva_blade_throw": {"_near": 4},
	"azza_fire": {"_near": 5},
	"azza_drain_windup": {"_near": 1}, "azza_drain": {"_near": 1}, "azza_drain_hit": {"_near": 1}, "azza_drain_back": {"_near": 1},
	"sella_toss": {"_near": 5},
	"korda_needle": {"_near": 5}, "korda_lash": {"_near": 4},
	"anka_sweep": {"_near": 5},
	"mender_spit": {"_near": 6, "_far": 4}, "mender_quill": {"_near": 5},
	"bali_thrust": {"_near": 6, "_far": 4}, "bali_fist": {"_near": 5},
	"lejen_shot": {"_near": 6, "_far": 4}, "lejen_burst": {"_near": 6, "_far": 4}, "lejen_all": {"_near": 4, "_far": 3},
	"moda_fire_end": {"_near": 3, "_far": 2},
}
const GUNS := {"shot": true, "ines_shot": true, "ines_bore": true, "bolt_fire": true, "moda_fire_end": true, "mender_spit": true, "bali_thrust": true, "lejen_shot": true, "lejen_burst": true, "lejen_all": true}
## Loops: name -> dB. ui/sound.gd looper() makes them, run() starts them.
const LOOPS := {
	"crate_bed": 0.0,
	"ambient": 8.0, "cart_loop": 0.0, "truck_loop": 0.0, "capture_loop": 0.0, "low_health": 5.0,
	"beam_loop": 4.0, "beam_burn": 4.0, "beam_heal": 2.0, "hurt_burn": 8.0, "lamp_hum": 0.0, "sail_hum": 6.0,
	"reva_blade_loop": 4.0,
	"azza_frost_loop": 3.0, "azza_drain_hum": 2.0, "azza_drain_light": 4.0, "azza_black_hum": 5.0, "azza_flames": 4.0,
	"sella_seed_hum": 3.0,
	"korda_loop_play": 3.0, "korda_echo_hum": 3.0, "korda_reel_play": 4.0, "korda_reel_man": 4.0,
	"anka_magnet_hum": 0.0, "anka_magnet_load": 0.0,
	"mender_mend": 0.0, "mender_run": 0.0,
	"bali_spear_rush": 2.0, "bali_cord_hold": 0.0,
	"moda_fire": -1.5, "moda_fire_near": 0.0, "moda_fire_far": 0.0, "moda_barrels": 0.0, "moda_heat": 0.0, "moda_steam": 0.0,
}

## Moda's shots, 11 a second for as long as he holds the trigger: at your own ear, from close by, from far off.
## They begin with the first shot, never somewhere in the middle.
const MODA_GUN := ["moda_fire", "moda_fire_near", "moda_fire_far"]

## Heard where and when they are drawn (abilities/things_view.gd and koshen_view.gd ask for them by name);
## everything else is ui/ears.gd and ui/ears_world.gd. And what kind the cart's sounds are.
const DRAWN := {"ring_hit": "hit", "bell_hit": "hit", "rubble_hit": "hit", "hole_knock": "warn", "ripple": "hit", "listen_ping": "warn", "seen_through": "act",
		"moda_wall_hit": "hit", "moda_wall_break": "big", "moda_wall_gone": "act",
		"jump": "step", "cart_creak": "act", "cart_go": "act", "cart_stop": "act", "truck_creak": "act", "truck_go": "act", "truck_stop": "act", "capture_step": "big"}

## How each hero walks; everyone else wears boots.
const FEET := {"sunday": "heavy", "koshen": "paws", "merjensy": "thin", "ines": "wire", "moda": "heavy", "reva": "boots", "azza": "robe", "sella": "child", "korda": "boots", "anka": "plate", "mender": "rags", "bali": "linen", "lejen": "spurs"}
## When this is heard, that wind-up of the same player is over.
const ENDS := {"lamp_break": "overload_whine", "overload_burst": "overload_whine", "kite_snap": "sail_crack", "bell_break": "bell_fall",
		"korda_rewound": "korda_rewind", "korda_flip_wind": "korda_rewind", "korda_reel_open": "korda_flip_far",
		"anka_charge": "anka_charge_wind", "anka_rise": "anka_restart", "mender_bound": "mender_leap",
		"bali_leap": "bali_sink", "bali_flying_kick": "bali_sink", "bali_rise": "bali_plant", "bali_throw": "bali_throw_wind"}
