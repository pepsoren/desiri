extends RefCounted
## The cards: eight per hero, each tunes one thing that hero really does. Pick five, spread twelve points
## over them, one to four on each. Everyone has all of them from the start. Why these numbers: CARDS-ITEMS.md.

const COUNT := 8 # per hero
const PICKED := 5
const POINTS := 12
const MOST := 4 # on one card

## {key, title, icon, text (%s is the number for its points), step (per point), unit}. A card with `wait` takes
## that many seconds off that ability's wait, one with `active` makes it last longer; the others are asked
## for by name where they work: mods.card("key").
const ALL := {
	"sunday": [
		{key = "long_ring", title = "Long Ring", icon = "sunday-ring", text = "Ring holds %s longer", step = 0.1, unit = " s", active = 2},
		{key = "quick_ring", title = "Quick Ring", icon = "sunday-ring", text = "Ring is back %s sooner", step = 0.25, unit = " s", wait = 2},
		{key = "ring_walk", title = "Ring Walk", icon = "sunday-ring", text = "Run %s faster behind your Ring", step = 2.0, unit = "%"},
		{key = "thick_bell", title = "Thick Bell", icon = "sunday-drop", text = "The bell has %s more health", step = 12.0, unit = ""},
		{key = "quick_bell", title = "Quick Bell", icon = "sunday-drop", text = "The bell is back %s sooner", step = 0.3, unit = " s", wait = 3},
		{key = "light_back", title = "Light Back", icon = "sunday-drop", text = "Run %s faster while the bell is down", step = 2.0, unit = "%"},
		{key = "warm_bell", title = "Warm Bell", icon = "sunday-drop", text = "Your crew under the bell heals %s a second", step = 2.0, unit = ""},
		{key = "loud", title = "Loud", icon = "sunday-toll", text = "Shots you stop charge Toll %s more", step = 10.0, unit = "%"},
	],
	"ines": [
		{key = "fast_hands", title = "Fast Hands", icon = "ines-shot", text = "Reload %s faster", step = 3.0, unit = "%"},
		{key = "slow_glow", title = "Slow Glow", icon = "ines-shot", text = "Misses hang %s longer", step = 0.6, unit = " s"},
		{key = "quick_recall", title = "Quick Recall", icon = "ines-recall", text = "Recall is back %s sooner", step = 0.2, unit = " s", wait = 2},
		{key = "old_debts", title = "Old Debts", icon = "ines-recall", text = "Each Recall hit charges Full Bore by %s", step = 0.2, unit = " s"},
		{key = "quick_reel", title = "Quick Reel", icon = "ines-reel", text = "Reel is back %s sooner", step = 0.25, unit = " s", wait = 3},
		{key = "long_reel", title = "Long Reel", icon = "ines-reel", text = "Reel reaches %s further", step = 1.0, unit = " m"},
		{key = "loaded_reel", title = "Loaded Reel", icon = "ines-reel", text = "Reel loads %s", step = 1.0, unit = " more"},
		{key = "running_start", title = "Running Start", icon = "ines-reel", text = "Run %s faster for 2 s after Reel", step = 2.0, unit = "%"},
	],
	"koshen": [
		{key = "quick_dig", title = "Quick Dig", icon = "koshen-dig", text = "Dig is back %s sooner", step = 0.3, unit = " s", wait = 3},
		{key = "open_holes", title = "Open Holes", icon = "koshen-dig", text = "Holes stay open %s longer", step = 0.4, unit = " s"},
		{key = "up_and_out", title = "Up and Out", icon = "koshen-dig", text = "Run %s faster for 1 s out of a hole", step = 3.0, unit = "%"},
		{key = "burrow_rest", title = "Burrow Rest", icon = "koshen-dig", text = "Going down a hole heals %s", step = 4.0, unit = ""},
		{key = "blood_scent", title = "Blood Scent", icon = "koshen-claws", text = "A takedown takes %s off Dig", step = 0.75, unit = " s"},
		{key = "quick_ear", title = "Quick Ear", icon = "koshen-listen", text = "Listen is back %s sooner", step = 0.25, unit = " s", wait = 2},
		{key = "wide_ear", title = "Wide Ear", icon = "koshen-listen", text = "Listen reaches %s further", step = 1.0, unit = " m"},
		{key = "stonebreaker", title = "Stonebreaker", icon = "koshen-rubble", text = "Rubble hits lamps, kites and bells %s harder", step = 10.0, unit = "%"},
	],
	"merjensy": [
		{key = "spare_parts", title = "Spare Parts", icon = "merjensy-lamp", text = "A lost lamp is back %s sooner", step = 0.25, unit = " s"},
		{key = "thick_glass", title = "Thick Glass", icon = "merjensy-lamp", text = "Lamps have %s more health", step = 3.0, unit = ""},
		{key = "long_throw", title = "Long Throw", icon = "merjensy-lamp", text = "Throw lamps %s further", step = 0.75, unit = " m"},
		{key = "own_light", title = "Own Light", icon = "merjensy-lamp", text = "Your lamps heal you %s a second more", step = 1.0, unit = ""},
		{key = "afterglow", title = "Afterglow", icon = "merjensy-lamp", text = "Enemies stay seen %s longer after the light", step = 0.25, unit = " s"},
		{key = "strong_feed", title = "Strong Feed", icon = "merjensy-beam", text = "A lamp you feed heals %s a second more", step = 1.5, unit = ""},
		{key = "quick_overload", title = "Quick Overload", icon = "merjensy-overload", text = "Overload is back %s sooner", step = 0.25, unit = " s", wait = 2},
		{key = "long_watch", title = "Long Watch", icon = "merjensy-alllights", text = "Every light lasts %s longer", step = 0.3, unit = " s", active = 5},
	],
	"morra": [
		{key = "strong_cloth", title = "Strong Cloth", icon = "morra-kite", text = "The kite has %s more health", step = 10.0, unit = ""},
		{key = "quick_mend", title = "Quick Mend", icon = "morra-kite", text = "A lost kite is back %s sooner", step = 0.3, unit = " s"},
		{key = "fast_kite", title = "Fast Kite", icon = "morra-kite", text = "The kite flies %s faster", step = 6.0, unit = "%"},
		{key = "quick_charge", title = "Quick Charge", icon = "morra-bolt", text = "Bolts reach full power %s sooner", step = 0.3, unit = " s"},
		{key = "long_stake", title = "Long Stake", icon = "morra-stake", text = "Stake holds %s longer", step = 0.5, unit = " s"},
		{key = "quick_stake", title = "Quick Stake", icon = "morra-stake", text = "Stake is back %s sooner", step = 0.25, unit = " s", wait = 2},
		{key = "long_ride", title = "Long Ride", icon = "morra-ride", text = "Glide under the kite %s longer", step = 0.25, unit = " s"},
		{key = "quick_ride", title = "Quick Ride", icon = "morra-ride", text = "Ride is back %s sooner", step = 0.25, unit = " s", wait = 3},
	],
	"moda": [
		{key = "cold_barrels", title = "Cold Barrels", icon = "moda-minigun", text = "The minigun overheats %s later", step = 0.25, unit = " s"},
		{key = "quick_vent", title = "Quick Vent", icon = "moda-minigun", text = "Steam clears %s sooner", step = 0.15, unit = " s"},
		{key = "quick_shell", title = "Quick Shell", icon = "moda-shotgun", text = "Shotgun is back %s sooner", step = 0.25, unit = " s", wait = 1},
		{key = "thick_wall", title = "Thick Light", icon = "moda-shield", text = "The shield has %s more health", step = 20.0, unit = ""},
		{key = "long_wall", title = "Long Light", icon = "moda-shield", text = "Shield stands %s longer", step = 0.25, unit = " s", active = 2},
		{key = "quick_wall", title = "Quick Light", icon = "moda-shield", text = "Shield is back %s sooner", step = 0.3, unit = " s", wait = 2},
		{key = "long_roar", title = "Long Roar", icon = "moda-rally", text = "Rally lasts %s longer", step = 0.3, unit = " s"},
		{key = "thick_skin", title = "Thick Skin", icon = "moda-rally", text = "Rally gives %s more health", step = 5.0, unit = ""},
	],
	"reva": [
		{key = "far_blade", title = "Far Blade", icon = "reva-blade", text = "The blade flies %s further", step = 0.5, unit = " m"},
		{key = "fast_blade", title = "Fast Blade", icon = "reva-blade", text = "The blade flies %s faster", step = 3.0, unit = "%"},
		{key = "quick_dash", title = "Quick Dash", icon = "reva-dash", text = "Dash is back %s sooner", step = 0.25, unit = " s", wait = 1},
		{key = "clean_catch", title = "Clean Catch", icon = "reva-dash", text = "A catch in a dash takes %s more off", step = 0.25, unit = " s"},
		{key = "quick_rush", title = "Quick Rush", icon = "reva-rush", text = "Rush is back %s sooner", step = 0.4, unit = " s", wait = 2},
		{key = "long_rush", title = "Long Rush", icon = "reva-rush", text = "Rush lasts %s longer", step = 0.25, unit = " s", active = 2},
		{key = "thin_air", title = "Thin Air", icon = "reva-unseen", text = "Your shimmer shows %s closer", step = 0.25, unit = " m"},
		{key = "long_unseen", title = "Long Unseen", icon = "reva-unseen", text = "Unseen lasts %s longer", step = 0.5, unit = " s", active = 5},
	],
	"azza": [
		{key = "far_fire", title = "Far Fire", icon = "azza-fireball", text = "Fireball flies %s further", step = 1.0, unit = " m"},
		{key = "wide_fire", title = "Wide Burst", icon = "azza-fireball", text = "Fireball bursts %s wider", step = 0.15, unit = " m"},
		{key = "wide_frost", title = "Wide Frost", icon = "azza-frost", text = "Cold field reaches %s further", step = 0.15, unit = " m"},
		{key = "long_frost", title = "Long Frost", icon = "azza-frost", text = "Cold field holds %s longer", step = 0.2, unit = " s"},
		{key = "quick_frost", title = "Quick Frost", icon = "azza-frost", text = "Cold field is back %s sooner", step = 0.5, unit = " s", wait = 1},
		{key = "quick_drain", title = "Quick Drain", icon = "azza-drain", text = "Drain is back %s sooner", step = 0.4, unit = " s", wait = 2},
		{key = "deep_drain", title = "Deep Drain", icon = "azza-drain", text = "Drain heals %s more", step = 4.0, unit = ""},
		{key = "long_flames", title = "Long Flames", icon = "azza-blackfire", text = "Black flames burn %s longer", step = 0.25, unit = " s"},
	],
	"sella": [
		{key = "quick_fill", title = "Quick Fill", icon = "sella-pod", text = "The bag fills %s faster", step = 0.1, unit = " s"},
		{key = "wide_bloom", title = "Wide Bloom", icon = "sella-pod", text = "Pods pop %s wider", step = 0.1, unit = " m"},
		{key = "far_lob", title = "Long Lob", icon = "sella-pod", text = "Pods fly %s faster", step = 4.0, unit = "%"},
		{key = "long_life", title = "Deep Roots", icon = "sella-pod", text = "Pods last %s longer", step = 1.0, unit = " s"},
		{key = "quick_harvest", title = "Quick Harvest", icon = "sella-harvest", text = "Harvest is back %s sooner", step = 0.4, unit = " s", wait = 1},
		{key = "heavy_pod", title = "Heavy Pod", icon = "sella-sling", text = "The slung pod hurts %s more", step = 4.0, unit = ""},
		{key = "quick_sling", title = "Quick Sling", icon = "sella-sling", text = "The sling is back %s sooner", step = 0.6, unit = " s", wait = 2},
		{key = "long_float", title = "Long Float", icon = "sella-seed", text = "Float %s longer", step = 0.25, unit = " s"},
	],
	"korda": [
		{key = "quick_spool", title = "Quick Spool", icon = "korda-thread", text = "The tape winds back %s faster", step = 5.0, unit = "%"},
		{key = "tight_knot", title = "Tight Knot", icon = "korda-thread", text = "Ties hold %s longer", step = 0.1, unit = " s"},
		{key = "quick_flip", title = "Quick Flip", icon = "korda-flip", text = "Flip is back %s sooner", step = 0.3, unit = " s", wait = 1},
		{key = "spare_tape", title = "Spare Tape", icon = "korda-flip", text = "The guard has %s more health", step = 4.0, unit = ""},
		{key = "long_play", title = "Long Play", icon = "korda-loop", text = "The Loop plays %s longer", step = 0.4, unit = " s", active = 2},
		{key = "thick_case", title = "Thick Case", icon = "korda-loop", text = "The machine has %s more health", step = 10.0, unit = ""},
		{key = "quick_playback", title = "Quick Playback", icon = "korda-playback", text = "Playback is back %s sooner", step = 0.35, unit = " s", wait = 3},
		{key = "long_echo", title = "Long Echo", icon = "korda-playback", text = "The echo lasts %s longer", step = 0.25, unit = " s"},
	],
	"anka": [
		{key = "quick_lift", title = "Quick Magnet", icon = "anka-magnet", text = "Magnet is back %s sooner", step = 0.3, unit = " s", wait = 1},
		{key = "deep_iron", title = "Deep Iron", icon = "anka-magnet", text = "The hammer holds %s more damage", step = 12.0, unit = ""},
		{key = "long_hold", title = "Long Hold", icon = "anka-magnet", text = "The magnet stays up %s longer", step = 0.25, unit = " s", active = 1},
		{key = "steady_walk", title = "Steady Walk", icon = "anka-magnet", text = "Walk %s faster behind the magnet", step = 4.0, unit = "%"},
		{key = "quick_charge", title = "Quick Charge", icon = "anka-charge", text = "Charge is back %s sooner", step = 0.4, unit = " s", wait = 2},
		{key = "hard_wall", title = "Hard Wall", icon = "anka-charge", text = "Running them into a wall hurts %s more", step = 4.0, unit = ""},
		{key = "second_wind", title = "Second Wind", icon = "anka-restart", text = "Stand up with %s more health", step = 15.0, unit = ""},
		{key = "loud", title = "Live Wire", icon = "anka-restart", text = "Shots you catch charge Restart %s more", step = 10.0, unit = "%"},
	],
	"mender": [
		{key = "quick_gob", title = "Fast Spit", icon = "mender-spit", text = "Spit flies %s faster", step = 3.0, unit = "%"},
		{key = "fat_gob", title = "Fat Spit", icon = "mender-spit", text = "Spit is %s wider", step = 2.0, unit = " cm"},
		{key = "deep_quill", title = "Deep Quill", icon = "mender-quill", text = "Quills last %s longer", step = 0.3, unit = " s"},
		{key = "thick_sap", title = "Thick Sap", icon = "mender-quill", text = "Quills heal %s a second more", step = 1.0, unit = ""},
		{key = "quick_quill", title = "Quick Quill", icon = "mender-quill", text = "Quill is back %s sooner", step = 0.25, unit = " s", wait = 1},
		{key = "quick_leap", title = "Quick Leap", icon = "mender-leap", text = "Leap is back %s sooner", step = 0.4, unit = " s", wait = 2},
		{key = "strong_legs", title = "Strong Legs", icon = "mender-leap", text = "Pinto jumps %s further", step = 3.0, unit = "%"},
		{key = "barbed", title = "Barbed", icon = "mender-fetch", text = "Fetch's quills stay in %s longer", step = 0.25, unit = " s"},
	],
	"bali": [
		{key = "long_arm", title = "Long Arm", icon = "bali-thrust", text = "Thrust reaches %s further", step = 10.0, unit = " cm"},
		{key = "hard_hands", title = "Hard Hands", icon = "bali-hands", text = "Fists and kick hurt %s more", step = 2.0, unit = ""},
		{key = "quick_feet", title = "Quick Feet", icon = "bali-leap", text = "Leap thrust is back %s sooner", step = 0.25, unit = " s", wait = 1},
		{key = "swift_feet", title = "On to the Next", icon = "bali-leap", text = "A takedown with it takes %s off Leap thrust", step = 0.75, unit = " s"},
		{key = "quick_hands", title = "Quick Hands", icon = "bali-hands", text = "Empty hands is back %s sooner", step = 0.4, unit = " s", wait = 2},
		{key = "long_dive", title = "Long Dive", icon = "bali-vault", text = "The dive reaches %s further", step = 0.5, unit = " m"},
		{key = "loose_point", title = "Loose Point", icon = "bali-vault", text = "A missed dive holds you %s less", step = 0.05, unit = " s"},
		{key = "deep_spear", title = "Deep Spear", icon = "bali-hands", text = "Your spear stays in them %s longer", step = 0.25, unit = " s"},
	],
	"lejen": [
		{key = "fast_hands", title = "Spare Hands", icon = "lejen-pistol", text = "Reload %s faster", step = 4.0, unit = "%"},
		{key = "long_barrel", title = "Long Barrel", icon = "lejen-pistol", text = "Full damage %s further", step = 1.5, unit = " m"},
		{key = "quick_empty", title = "Quick Temper", icon = "lejen-empty", text = "Empty the gun is back %s sooner", step = 0.35, unit = " s", wait = 1},
		{key = "tight_fan", title = "Tight Fan", icon = "lejen-empty", text = "Empty the gun scatters %s less", step = 5.0, unit = "%"},
		{key = "long_walk", title = "Long Walk", icon = "lejen-walk", text = "The walk lasts %s longer", step = 0.2, unit = " s", active = 2},
		{key = "quick_walk", title = "Restless", icon = "lejen-walk", text = "The walk is back %s sooner", step = 0.5, unit = " s", wait = 2},
		{key = "good_boots", title = "Good Boots", icon = "lejen-walk", text = "Walk %s faster in The walk", step = 4.0, unit = "%"},
		{key = "word_spreads", title = "Word Spreads", icon = "lejen-hands", text = "A kill charges All hands by %s", step = 1.0, unit = " s"},
	],
}

## The set everyone starts with, in the order above.
const READY_MADE := {
	"sunday": [3, 0, 0, 4, 2, 2, 1, 0],
	"ines": [3, 2, 4, 0, 2, 0, 1, 0],
	"koshen": [4, 0, 2, 3, 2, 1, 0, 0],
	"merjensy": [4, 3, 0, 1, 0, 2, 2, 0],
	"morra": [4, 3, 2, 0, 0, 1, 0, 2],
	"moda": [3, 0, 0, 4, 0, 3, 2, 0],
	"reva": [3, 0, 3, 2, 2, 0, 0, 2],
	"azza": [0, 3, 2, 0, 0, 3, 2, 2],
	"sella": [3, 0, 0, 3, 2, 2, 2, 0],
	"korda": [0, 3, 3, 2, 0, 0, 2, 2],
	"anka": [3, 2, 0, 3, 2, 0, 2, 0],
	"mender": [2, 0, 3, 3, 0, 2, 0, 2],
	"bali": [3, 0, 3, 2, 2, 0, 0, 2],
	"lejen": [3, 0, 3, 0, 2, 2, 2, 0],
}


static func list(hero: String) -> Array:
	return ALL.get(hero, [])


static func ready_made(hero: String) -> PackedByteArray:
	return PackedByteArray(READY_MADE.get(hero, [0, 0, 0, 0, 0, 0, 0, 0]))


## Whether these points may be played: never more than five cards, twelve points, four on one.
static func legal(hero: String, points: PackedByteArray) -> bool:
	if not ALL.has(hero) or points.size() != COUNT:
		return false
	var used := 0
	var sum := 0
	for n in points:
		if n > MOST:
			return false
		used += int(n > 0)
		sum += n
	return used <= PICKED and sum <= POINTS


static func number(card: Dictionary, points: int) -> String:
	var n: float = card.step * points
	return ("%d" % roundi(n) if absf(n - roundf(n)) < 0.001 else ("%.2f" % n).trim_suffix("0")) + card.unit


static func says(card: Dictionary, points: int) -> String:
	return card.text.replace("%s", number(card, maxi(1, points)))
