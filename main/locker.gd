extends RefCounted
## What this machine's player has earned: points and levels, crates not opened yet, skins won, and what they last
## wore as each hero. Kept on this machine, like the card presets; nothing in it changes how the game plays.
## Every level is a crate. A crate holds one thing they do not have; with nothing left to win it waits.

const Skins := preload("res://main/skins.gd")

const VERSION := 1
const PLAYED := 100 ## Points for a match played to its end,
const WON := 50 ## for winning it,
const DEEDS := 50 ## and at most this for what they did in it.
const STEP := 100 ## The first level costs this, every one after it as much more again,
const DEAREST := 400 ## up to this.

var on := true ## Levels, crates and skins are for those who play through grapple: main.gd and with_grapple.gd say. Off: nothing is earned or worn.
var path := "user://locker.json" ## "": nothing is read or written.
var points := 0 ## On the way to the next level.
var level := 1
var crates := 0 ## Not opened yet.
var won := {} ## "hero/part/skin" -> true
var worn := {} ## hero -> {outfit, weapon}: what they last chose

var _rng := RandomNumberGenerator.new()
var _drawn := [] # see coming()


func _init() -> void:
	_rng.randomize()


static func name_of(hero: String, part: String, skin: String) -> String:
	return "%s/%s/%s" % [hero, part, skin]


func has(hero: String, part: String, skin: String) -> bool:
	return skin == "" or on and won.has(name_of(hero, part, skin))


## What they wear as `hero`, only ever something they have.
func wearing(hero: String, part: String) -> String:
	var skin: String = worn.get(hero, {}).get(part, "")
	return skin if Skins.exists(hero, part, skin) and has(hero, part, skin) else ""


## False for something they do not have.
func wear(hero: String, part: String, skin: String) -> bool:
	if not Skins.exists(hero, part, skin) or not has(hero, part, skin):
		return false
	worn.get_or_add(hero, {})[part] = skin
	return true


# ---- earning

## What the level they are on costs.
func needed() -> int:
	return cost(level)


static func cost(of_level: int) -> int:
	return mini(DEAREST, STEP * of_level)


## For a match that was played to its end. `row`: theirs in the table at the end, see main/flow.gd.
static func worth(row: Dictionary, victory: bool) -> int:
	var did: float = row.get("kills", 0) * 3.0 + row.get("assists", 0) * 2.0 + row.get("cart", 0) * 0.1 \
			+ (row.get("damage", 0) + row.get("healed", 0) + row.get("shielded", 0)) / 400.0
	return PLAYED + (WON if victory else 0) + mini(DEEDS, roundi(did))


## The new levels this brought, each of them a crate.
func earn(amount: int) -> int:
	if not on:
		return 0
	var up := 0
	points += maxi(0, amount)
	while points >= needed():
		points -= needed()
		level += 1
		crates += 1
		up += 1
	return up


# ---- crates

## What could still be in one: [[hero, part, skin]].
func left() -> Array:
	return Skins.prizes().filter(func(p: Array) -> bool: return not has(p[0], p[1], p[2]))


func can_open() -> bool:
	return on and crates > 0 and not left().is_empty()


## What is in the next one, so that it can be got ready: [hero, part, skin], empty if there is none or nothing to
## win. Nobody has it yet, and it stays the same until the crate is opened.
func coming() -> Array:
	if not can_open():
		return []
	var from := left()
	if not _drawn in from:
		_drawn = from[_rng.randi_range(0, from.size() - 1)]
	return _drawn


## Opens one: [hero, part, skin], empty if there is none or nothing to win. It is theirs from now.
func open() -> Array:
	var got := coming()
	if got.is_empty():
		return []
	_drawn = []
	crates -= 1
	won[name_of(got[0], got[1], got[2])] = true
	return got


# ---- the file

func load_file() -> void:
	points = 0
	level = 1
	crates = 0
	won = {}
	worn = {}
	_drawn = []
	if path == "" or not FileAccess.file_exists(path):
		return
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Dictionary:
		# not thrown away: somebody may want to mend it
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken"))
		return
	level = _whole(read.get("level"), 1, 100000)
	points = mini(_whole(read.get("points"), 0, 100000), needed() - 1)
	crates = _whole(read.get("crates"), 0, 100000)
	if read.get("won") is Array:
		for one: Variant in read.won: # also of skins this build does not know: another one may
			if one is String and one.length() < 100:
				won[one] = true
	if read.get("worn") is Dictionary:
		for hero: Variant in read.worn:
			if hero is String and read.worn[hero] is Dictionary:
				var kept := {}
				for part: String in Skins.PARTS:
					if read.worn[hero].get(part) is String:
						kept[part] = read.worn[hero][part]
				worn[hero] = kept


static func _whole(found: Variant, least: int, most: int) -> int:
	return clampi(int(found), least, most) if found is float and is_finite(found) else least


func save() -> void:
	if not on or path == "":
		return
	var f := FileAccess.open(path + ".new", FileAccess.WRITE) # whole or not at all
	if not f:
		return
	f.store_string(JSON.stringify({"version": VERSION, "level": level, "points": points, "crates": crates, "won": won.keys(), "worn": worn}))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".new"), ProjectSettings.globalize_path(path))
