extends RefCounted
## Every skin there is. A skin has an outfit, and mostly a weapon that goes with it: each is won and worn by itself,
## so one skin's outfit can carry another's weapon. "" is how a hero looks of their own accord.
## To add one: a line in ALL, and the files it changes with its key after the hero's: art/ines_gun.glb ->
## art/ines_winter_gun.glb. _rigged and _arms are the outfit, everything else of a hero's is the weapon; what has no
## file stays as it is. It keeps the model's bones, clips, size and grip. What is seen of a weapon on the body itself
## (desiri_look/figure.gd, CARRIED) is taken from the _rigged file of the weapon's skin.
## --skins=ines:winter,sella:rain puts one on everybody who plays that hero; ines:winter/ is the outfit alone and
## ines:/winter the weapon.

const OUTFIT := "outfit"
const WEAPON := "weapon"
const PARTS := [OUTFIT, WEAPON]
const ALL := { ## hero -> [[key, title, the parts it has]]
	"ines": [["winter", "Winter", PARTS]],
	"merjensy": [["white", "White", PARTS]],
	"sella": [["rain", "Rain", PARTS]],
}


## The skins `hero` has for `part`: [[key, title]], without the look they have anyway.
static func of(hero: String, part: String) -> Array:
	return ALL.get(hero, []).filter(func(s: Array) -> bool: return part in s[2]).map(func(s: Array) -> Array: return [s[0], s[1]])


static func exists(hero: String, part: String, skin: String) -> bool:
	return skin == "" or of(hero, part).any(func(s: Array) -> bool: return s[0] == skin)


## The file that holds what is in `path` for somebody who wears `skins`, {outfit, weapon}. They may come from another
## machine: what is no skin of that hero changes nothing.
static func file(path: String, part: String, skins: Dictionary) -> String:
	var hero := path.get_file().get_slice("_", 0)
	var skin: Variant = _asked(hero).get(part, skins.get(part))
	if not skin is String or skin == "" or not exists(hero, part, skin):
		return path
	var other := path.replace("/%s_" % hero, "/%s_%s_" % [hero, skin])
	return other if ResourceLoader.exists(other) else path


## What `who` wears, a player or whatever stands in for one. Nothing if they know of no skins.
static func worn(who: Object) -> Dictionary:
	var skins: Variant = who.get("skins") if who else null
	return skins if skins is Dictionary else {}


static func _asked(hero: String) -> Dictionary:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skins="):
			for pair in a.trim_prefix("--skins=").split(",", false):
				if pair.get_slice(":", 0) == hero:
					var skins := pair.get_slice(":", 1)
					return {OUTFIT: skins.get_slice("/", 0), WEAPON: skins.get_slice("/", 1) if "/" in skins else skins}
	return {}


## The files `hero` needs beside their own to wear `skins`.
static func scenes(hero: String, skins: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var keys := PARTS.map(func(part: String) -> Variant: return skins.get(part, "")).filter(func(key: Variant) -> bool:
		return ALL.get(hero, []).any(func(s: Array) -> bool: return key is String and s[0] == key))
	for name in ResourceLoader.list_directory("res://art/"):
		if name.ends_with(".glb") and keys.any(func(key: String) -> bool: return name.begins_with("%s_%s_" % [hero, key])):
			out.append("res://art/" + name)
	return out


static func title(hero: String, skin: String) -> String:
	for s: Array in ALL.get(hero, []):
		if s[0] == skin:
			return s[1]
	return ""


## Everything a crate can hold: [[hero, part, skin]].
static func prizes() -> Array:
	var out := []
	for hero: String in ALL:
		for s: Array in ALL[hero]:
			for part: String in s[2]:
				out.append([hero, part, s[0]])
	return out
