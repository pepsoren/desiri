extends RefCounted
## This machine's card presets: several per hero, each with a name, one of them the one you start with.
## Kept by card name, so that a new version with more, fewer or other cards still reads it; whatever no longer
## fits the rules is trimmed, never refused. The single sets of before (cards.json) become each hero's first.

const Cards := preload("res://abilities/cards.gd")

const MOST := 6 ## Presets a hero.
const NAME := 14 ## Letters of a name.
const VERSION := 1

var path := "user://presets.json" ## "": nothing is read or written.
var old_path := "user://cards.json"
var used := {} ## hero -> the preset picked for this match; the one you start with otherwise.

var _heroes := {} # hero -> {start: int, list: [{name: String, cards: PackedByteArray}]}
var _strange := {} # what the file holds for heroes this build does not know: kept as it was


## Any list of numbers, or card name -> number, made into points that may be played.
static func repair(hero: String, found: Variant) -> PackedByteArray:
	var all := Cards.list(hero)
	var points := PackedByteArray()
	points.resize(Cards.COUNT)
	for i in Cards.COUNT:
		var n: Variant = null
		if found is Dictionary and i < all.size():
			n = found.get(all[i].key)
		elif (found is Array or found is PackedByteArray) and i < found.size():
			n = found[i]
		if (n is float or n is int) and not is_nan(n) and not is_inf(n):
			points[i] = clampi(int(n), 0, Cards.MOST)
	# more cards than may be played: the weakest go, the last of them first
	while _count(points) > Cards.PICKED:
		var weakest := -1
		for i in points.size():
			if points[i] > 0 and (weakest < 0 or points[i] <= points[weakest]):
				weakest = i
		points[weakest] = 0
	while _sum(points) > Cards.POINTS:
		var most := 0
		for i in points.size():
			if points[i] >= points[most]:
				most = i
		points[most] -= 1
	return points


static func _count(points: PackedByteArray) -> int:
	var n := 0
	for p in points:
		n += int(p > 0)
	return n


static func _sum(points: PackedByteArray) -> int:
	var n := 0
	for p in points:
		n += p
	return n


static func clean(text: String) -> String:
	var out := ""
	for letter in text.left(64):
		if letter.unicode_at(0) >= 32:
			out += letter
	return out.strip_edges().left(NAME).strip_edges()


# ---- reading

## The presets of `hero`, never empty. Whoever changes them calls save().
func of(hero: String) -> Array:
	return _entry(hero).list


func _entry(hero: String) -> Dictionary:
	if not _heroes.has(hero):
		_heroes[hero] = {"start": 0, "list": [{"name": "Ready", "cards": Cards.ready_made(hero)}]}
	return _heroes[hero]


## Heroes with something of their own.
func heroes() -> Array:
	return _heroes.keys()


func start_of(hero: String) -> int:
	return _entry(hero).start


## The one in use: picked for this match, else the one you start with.
func current(hero: String) -> int:
	return clampi(used.get(hero, start_of(hero)), 0, of(hero).size() - 1)


func points(hero: String, index := -1) -> PackedByteArray:
	var all := of(hero)
	return all[index if index >= 0 and index < all.size() else current(hero)].cards.duplicate()


func name_of(hero: String, index := -1) -> String:
	var all := of(hero)
	return all[index if index >= 0 and index < all.size() else current(hero)].name


# ---- changing

func use(hero: String, index: int) -> void:
	if index >= 0 and index < of(hero).size():
		used[hero] = index


## A new match: everyone is back on the one they start with.
func forget_used() -> void:
	used = {}


func set_points(hero: String, index: int, to: PackedByteArray) -> bool:
	if index < 0 or index >= of(hero).size() or not Cards.legal(hero, to):
		return false
	of(hero)[index].cards = to.duplicate()
	return true


func rename(hero: String, index: int, to: String) -> bool:
	var fit := clean(to)
	if fit == "" or index < 0 or index >= of(hero).size():
		return false
	of(hero)[index].name = fit
	return true


## A new one, with the ready-made cards. Its place, -1 if there is no room.
func add(hero: String) -> int:
	return _put(hero, Cards.ready_made(hero), "Preset")


func copy(hero: String, index: int) -> int:
	if index < 0 or index >= of(hero).size():
		return -1
	return _put(hero, of(hero)[index].cards, of(hero)[index].name)


func _put(hero: String, cards: PackedByteArray, like: String) -> int:
	var all := of(hero)
	if all.size() >= MOST:
		return -1
	var names := all.map(func(p: Dictionary) -> String: return p.name)
	var n := 2
	var called := like
	if like == "Preset":
		n = all.size() + 1
		called = "%s %d" % [like, n]
	while called in names:
		var tail := " %d" % n
		called = like.left(NAME - tail.length()).strip_edges() + tail
		n += 1
	all.append({"name": called, "cards": cards.duplicate()})
	return all.size() - 1


## The last one stays: there is always one.
func remove(hero: String, index: int) -> bool:
	var entry := _entry(hero)
	if index < 0 or index >= entry.list.size() or entry.list.size() < 2:
		return false
	entry.list.remove_at(index)
	if entry.start > index or entry.start >= entry.list.size():
		entry.start -= 1
	entry.start = clampi(entry.start, 0, entry.list.size() - 1)
	if used.has(hero):
		if used[hero] == index:
			used.erase(hero)
		elif used[hero] > index:
			used[hero] -= 1
	return true


func set_start(hero: String, index: int) -> void:
	if index >= 0 and index < of(hero).size():
		_entry(hero).start = index


# ---- the file

func load_file() -> void:
	_heroes = {}
	_strange = {}
	used = {}
	if path == "":
		return
	if not FileAccess.file_exists(path):
		_carry_over()
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Dictionary or not read.get("heroes") is Dictionary:
		# not thrown away: somebody may want to mend it
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken"))
		_carry_over()
		return
	for hero: Variant in read.heroes:
		if not hero is String:
			continue
		var found: Variant = read.heroes[hero]
		if not Cards.ALL.has(hero):
			_strange[hero] = found
			continue
		if not found is Dictionary or not found.get("presets") is Array:
			continue
		var list := []
		for p: Variant in found.presets:
			if p is Dictionary and list.size() < MOST:
				var called := clean(p.get("name") if p.get("name") is String else "")
				list.append({"name": called if called else "Preset %d" % (list.size() + 1), "cards": repair(hero, p.get("cards"))})
		if list.is_empty():
			continue
		var start: Variant = found.get("start", 0)
		_heroes[hero] = {"start": clampi(int(start) if start is float else 0, 0, list.size() - 1), "list": list}


## The one set a hero had before there were presets.
func _carry_over() -> void:
	if old_path == "" or not FileAccess.file_exists(old_path):
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(old_path))
	if not read is Dictionary:
		return
	for hero: Variant in read:
		if hero is String and Cards.ALL.has(hero) and read[hero] is Array:
			_heroes[hero] = {"start": 0, "list": [{"name": "Mine", "cards": repair(hero, read[hero])}]}
	if not _heroes.is_empty():
		save()


func save() -> void:
	if path == "":
		return
	var out := _strange.duplicate()
	for hero: String in _heroes:
		var all := Cards.list(hero)
		var presets := []
		for p: Dictionary in _heroes[hero].list:
			var cards := {}
			for i in all.size():
				if p.cards[i] > 0:
					cards[all[i].key] = p.cards[i]
			presets.append({"name": p.name, "cards": cards})
		out[hero] = {"start": _heroes[hero].start, "presets": presets}
	var f := FileAccess.open(path + ".new", FileAccess.WRITE) # whole or not at all
	if not f:
		return
	f.store_string(JSON.stringify({"version": VERSION, "heroes": out}))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".new"), ProjectSettings.globalize_path(path))
