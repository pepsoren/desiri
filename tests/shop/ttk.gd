extends Node
## Hits to kill and time to kill with every hero's weapon against every hero: plain, with each item that changes
## it at each level, and with the worst and the usual stacks. The numbers are the game's own (heroes, Mods).
##   godot --headless --path . res://tests/shop/ttk.tscn            the summary, and whether the rules hold
##   godot --headless --path . res://tests/shop/ttk.tscn -- --all   every table too
## A shot is the weapon's plain hit, every one landing, on somebody who does not heal. Moda's heat is left out.

const Items := preload("res://abilities/items.gd")
const Mods := preload("res://abilities/mods.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Bolt := preload("res://abilities/morra_bolt.gd")
const Fireball := preload("res://abilities/azza_fireball.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Drain := preload("res://abilities/azza_drain.gd")
const Blackfire := preload("res://abilities/azza_blackfire.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const State := preload("res://abilities/korda_state.gd")

const PLAIN := {}
# what is weighed, at about the same scrap: two items of three levels is 3,600 to 3,900
const ROWS := [
	["plain", {}, {}],
	["whetstone 1", {"whetstone": 1}, {}], ["whetstone 2", {"whetstone": 2}, {}], ["whetstone 3", {"whetstone": 3}, {}],
	["oil 1", {"oil": 1}, {}], ["oil 2", {"oil": 2}, {}], ["oil 3", {"oil": 3}, {}],
	["matches 3", {"matches": 3}, {}], ["chalk 3", {"chalk": 3}, {}],
	["stew 1", {}, {"stew": 1}], ["stew 2", {}, {"stew": 2}], ["stew 3", {}, {"stew": 3}],
	["plate 1", {}, {"plate": 1}], ["plate 2", {}, {"plate": 2}], ["plate 3", {}, {"plate": 3}],
	["tourniquet 1", {}, {"tourniquet": 1}], ["tourniquet 2", {}, {"tourniquet": 2}], ["tourniquet 3", {}, {"tourniquet": 3}],
	# a normal match pays 7 or 8 levels
	["paid attack (8 levels)", {"whetstone": 3, "oil": 3, "chalk": 2}, {}],
	["paid defence (8 levels)", {}, {"stew": 3, "plate": 3, "tourniquet": 2}],
	["paid against paid", {"whetstone": 3, "oil": 3, "chalk": 2}, {"stew": 3, "plate": 3, "tourniquet": 2}],
	# never paid for: everything that adds to damage against nothing, and the other way round
	["worst attack", {"whetstone": 3, "oil": 3, "chalk": 3, "matches": 3}, {}],
	["most defence", {}, {"stew": 3, "plate": 3, "tourniquet": 3}],
]

var failed := 0


func _ready() -> void:
	var all := "--all" in OS.get_cmdline_user_args()
	var heroes: Array = Heroes.all().filter(func(h: RefCounted) -> bool: return h.key != "gun")
	var keys: Array = heroes.map(func(h: RefCounted) -> String: return h.key)
	print("weapons: " + ", ".join(heroes.map(func(h: RefCounted) -> String:
		var w := weapon(h)
		return "%s %d every %.2f s on %d health" % [h.key, w.damage, w.gap / 60.0, h.health])))
	var least := {} # row name -> [share of the plain time, who, on whom]
	var turned := {} # row name -> how many of the 81 pairs need another number of hits
	var most := {} # row name -> the slowest against plain, and the sum for the mean
	for a: RefCounted in heroes:
		var table := {}
		for row: Array in ROWS:
			table[row[0]] = heroes.map(func(v: RefCounted) -> Array: return fight(a, row[1], v, row[2]))
		for name: String in table:
			for i in heroes.size():
				var plain: Array = table.plain[i]
				var got: Array = table[name][i]
				var share: float = got[1] / plain[1] if plain[1] > 0.0 else 1.0
				if not least.has(name) or share < least[name][0]:
					least[name] = [share, a.key, keys[i]]
				var sum: Array = most.get(name, [0.0, 0.0])
				most[name] = [maxf(sum[0], share), sum[1] + share / (heroes.size() * heroes.size())]
				turned[name] = turned.get(name, 0) + int(got[0] != plain[0])
		if all:
			print("\n%s shoots            %s" % [a.key, " ".join(keys.map(func(k: String) -> String: return "%-11s" % k))])
			for row: Array in ROWS:
				print("  %-23s %s" % [row[0], " ".join(table[row[0]].map(func(f: Array) -> String: return "%2d / %4.1fs " % f))])
	print("\nitem or stack: of 81 pairs how many need another number of hits, and the time to kill against plain")
	for row: Array in ROWS.slice(1):
		var l: Array = least[row[0]]
		print("  %-23s %2d turned, mean x%.2f, from x%.2f (%s on %s) to x%.2f" % [row[0], turned[row[0]], most[row[0]][1], l[0], l[1], l[2], most[row[0]][0]])
	for name: String in ["paid attack (8 levels)", "worst attack"]:
		check(least[name][0] >= 0.5, "no %s kills in under half the plain time (x%.2f at worst)" % [name, least[name][0]])
	_answers(heroes)
	_abilities(heroes)
	print("%s" % ("all rules hold" if failed == 0 else "%d rules broken" % failed))
	get_tree().quit(1 if failed else 0)


func check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	failed += int(not ok)


## What a hero's weapon does: damage a hit, ticks to the first, ticks from hit to hit, hits before it must fill.
func weapon(h: RefCounted) -> Dictionary:
	if h.gun:
		var moda: bool = h.key == "moda"
		return {damage = h.gun.damage, first = 0, gap = 60.0 / 11.0 if moda else float(h.gun.fire_ticks), pause = 60.0 / 11.0 if moda else float(h.gun.fire_ticks),
				mag = h.gun.mag, reload = h.gun.reload_ticks}
	var a: RefCounted = h.abilities[Kit.WEAPON]
	if h.key == "korda": # the first side's needles; the far side's Lash is weighed below
		return {damage = Tape.DAMAGE, first = 0, gap = float(Tape.EVERY), pause = float(Tape.EVERY), mag = State.TAPE[0], reload = State.REWIND_TICKS}
	var damage: int = {"morra": Bolt.DAMAGE, "azza": Fireball.DAMAGE, "sella": Pod.DIRECT}.get(h.key, a.get("damage") if a.get("damage") != null else 0)
	if h.key == "reva": # her throw at 10 m: out and back before the next
		var out: float = 10.0 / a.speed * 60.0
		return {damage = damage, first = a.windup + int(out), gap = a.windup + out + 10.0 / a.back_speed * 60.0, pause = 10.0 / a.back_speed * 60.0, mag = 0, reload = 0}
	return {damage = damage, first = a.windup, gap = float(a.windup + a.active + a.recover), pause = float(a.recover),
			mag = Pod.BAG if h.key == "sella" else 0, reload = Pod.FILL if h.key == "sella" else 0}


static func mods(h: RefCounted, items: Dictionary) -> Mods:
	var m := Mods.new()
	m.set_hero(h)
	var owned := Items.none()
	var slot := 0
	for key: String in items:
		owned[slot] = Items.code(Items.find(key), items[key])
		slot += 1
	m.own(owned, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))
	m.came_out(0) # Matches and Chalk as if both were running
	m.took_down(0)
	return m


## [hits, seconds] from the first press until `v` with `theirs` is dead of `a` with `mine`.
func fight(a: RefCounted, mine: Dictionary, v: RefCounted, theirs: Dictionary) -> Array:
	var w := weapon(a)
	var by := mods(a, mine)
	var on := mods(v, theirs)
	var most: int = v.health + on.stew()
	var haste := minf(by.haste(), Items.HASTE_MOST)
	# the whole turn gets shorter by the share, off the pause; a gun's turn is all pause
	var gap: float = w.gap / (1.0 + haste)
	if a.key == "reva":
		var back: float = w.pause / (1.0 + Items.RETURN * haste)
		gap = w.gap - w.pause + back
	var hp := float(most)
	var hits := 0
	var ticks := float(w.first)
	while hp > 0.0 and hits < 999:
		if hits > 0:
			var wait := gap
			if w.mag > 0 and hits >= w.mag:
				if a.key == "sella":
					wait = maxf(gap, w.reload) # the bag fills one pod at a time
				elif hits % int(w.mag) == 0:
					wait = w.reload
			ticks += wait
		var dealt: float = w.damage * on.taken(true, hp <= most * Items.LOW) * by.hurts(true, 1)
		if w.damage < most and dealt >= most:
			dealt = most - 1.0
		hp -= dealt
		hits += 1
	return [hits, ticks / 60.0]


## Defence must answer attack at about the same scrap.
func _answers(heroes: Array) -> void:
	var out := 0.0
	var back := 0.0
	var n := 0
	for a: RefCounted in heroes:
		for v: RefCounted in heroes:
			var plain: float = fight(a, {}, v, {})[1]
			out += fight(a, {"whetstone": 3, "oil": 3}, v, {})[1] / plain
			back += fight(a, {}, v, {"stew": 3, "plate": 3})[1] / plain
			n += 1
	print("\nat 3,600 scrap each: Whetstone and Oil can 3 kill in x%.2f of the time, Stew and Tin plate 3 make it last x%.2f" % [out / n, back / n])
	var both := 0.0
	for a: RefCounted in heroes:
		for v: RefCounted in heroes:
			both += fight(a, {"whetstone": 3, "oil": 3}, v, {"stew": 3, "plate": 3})[1] / fight(a, {}, v, {})[1]
	check(absf(both / n - 1.0) <= 0.15, "bought against each other they about cancel (x%.2f)" % (both / n))


## The big single hits of abilities: none of them may become a kill from full by items.
func _abilities(heroes: Array) -> void:
	var list := [["ines", "Recall", 40], ["ines", "Full Bore", 150], ["azza", "Blackfire middle", Blackfire.MIDDLE], ["azza", "Drain", Drain.DAMAGE],
			["koshen", "Cave-in", 100], ["merjensy", "Overload", 90], ["sella", "all pops at once", Pod.ALL_MOST]]
	var made: Array = []
	var full := {"fuse": 3, "chalk": 3, "matches": 3}
	for entry: Array in list:
		var by: RefCounted = heroes.filter(func(h: RefCounted) -> bool: return h.key == entry[0])[0]
		var share := mods(by, full).hurts(false, 1)
		for v: RefCounted in heroes:
			if entry[2] < v.health and entry[2] * share >= v.health:
				made.append("%s %s on %s" % [entry[0], entry[1], v.key])
	print("\nability hits the clamp keeps from killing outright: %s" % [", ".join(made) if made else "none, the cap alone does it"])
