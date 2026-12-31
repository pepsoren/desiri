extends RefCounted
## What the player chose, kept between runs. A file that is broken, old or wrong in places gives the
## default for whatever cannot be used.

const Binds := preload("res://player/binds.gd")
const Crosshair := preload("res://ui/crosshair.gd")

const BASE_SENSITIVITY := 0.0022 # radians per mouse count at 1.0

## The pages of the settings, and what each one resets.
const SECTIONS := {
	"player": ["name", "address"],
	"controls": ["sensitivity", "aim_sensitivity", "invert_y", "invert_x", "aim_toggle", "raw_mouse", "binds", "hero_binds",
			"pad_look_x", "pad_look_y", "pad_deadzone", "pad_aim_help", "pad_vibration", "pad_signs", "pad_binds", "pad_hero_binds"],
	"crosshair": ["cross_per_hero", "crosshair", "hero_crosshairs", "hit_volume"],
	"video": ["preset", "window", "screen", "render_scale", "upscaler", "fps_cap", "vsync", "shadows", "effects", "aa", "view",
			"brightness", "show_fps"],
	"sound": ["volume", "effects_volume", "interface_volume", "announcer_volume", "voices_volume", "music_volume", "captions", "device", "mute_unfocused", "ears"],
	"interface": ["hud_size", "minimap_size", "enemy", "colours", "damage_numbers", "health_bars", "shake", "reduce_flashes"],
	"match": ["map", "bots"],
	"progress": ["tutorial_done", "hero", "tracks_heard"],
}
## [least, most, step]
const RANGES := {
	"sensitivity": [0.05, 5.0, 0.01], "aim_sensitivity": [0.1, 2.0, 0.01], "hit_volume": [0.0, 1.0, 0.05],
	"pad_look_x": [0.2, 3.0, 0.05], "pad_look_y": [0.2, 3.0, 0.05], "pad_deadzone": [0.05, 0.4, 0.01],
	"render_scale": [0.5, 1.0, 0.05], "view": [80.0, 110.0, 1.0], "brightness": [0.7, 1.4, 0.05],
	"volume": [0.0, 1.0, 0.05], "effects_volume": [0.0, 1.0, 0.05], "interface_volume": [0.0, 1.0, 0.05], "announcer_volume": [0.0, 1.0, 0.05], "voices_volume": [0.0, 1.0, 0.05], "music_volume": [0.0, 1.0, 0.05],
	"hud_size": [0.8, 1.3, 0.05], "minimap_size": [0.7, 1.5, 0.05], "shake": [0.0, 1.0, 0.05],
	"fps_cap": [0, 500, 1], "screen": [0, 15, 1], "enemy": [0, 3, 1],
}
const CHOICES := {
	"preset": ["low", "medium", "high", "custom"], "window": ["windowed", "borderless", "fullscreen"],
	"upscaler": ["bilinear", "fsr1", "fsr2"], "vsync": ["off", "on", "adaptive"],
	"shadows": ["off", "low", "medium", "high"], "effects": ["low", "medium", "high"],
	"aa": ["off", "fxaa", "smaa", "msaa2", "msaa4", "taa"],
	"colours": ["standard", "deuteranopia", "protanopia", "tritanopia"], "bots": ["easy", "normal", "hard"], "ears": ["headphones", "speakers"], "pad_signs": ["auto", "playstation", "xbox"],
	"map": MapData.MAPS,
}
const PRESETS := {
	"low": {"shadows": "low", "effects": "low", "aa": "off", "render_scale": 0.75, "upscaler": "fsr1"},
	"medium": {"shadows": "medium", "effects": "medium", "aa": "fxaa", "render_scale": 1.0, "upscaler": "bilinear"},
	"high": {"shadows": "high", "effects": "high", "aa": "msaa4", "render_scale": 1.0, "upscaler": "bilinear"},
}
const OLD := "player" # the one section everything used to be in

var path := "user://settings.cfg" ## Tests point this somewhere else.
var keep := true ## False for scripted runs: nothing is read or written.

var name := "Player"
var lent_name := "" ## grapple's, for as long as nobody has chosen one here. Not saved.
var address := "" ## The last one joined.
# controls
var sensitivity := 1.0
var aim_sensitivity := 1.0 ## Times the above, while an aimed ability is held.
var invert_y := false
var invert_x := false
var aim_toggle := false ## Aimed abilities: one press to aim, another to let go.
var raw_mouse := true ## Every mouse report on its own, not summed up per frame.
var binds := {} ## action -> [code, code], only what differs from the project's.
var hero_binds := {} ## hero -> {action -> [code, code]}
# the pad. invert_x, invert_y, aim_sensitivity and aim_toggle above are its too.
var pad_look_x := 1.0 ## How fast the right stick turns, sideways.
var pad_look_y := 1.0 ## And up and down.
var pad_deadzone := 0.15 ## How far a stick goes before it counts.
var pad_aim_help := true ## The turn slows on an enemy.
var pad_vibration := true
var pad_signs := "auto" ## Whose names the buttons have on screen: by the pad that is held, or always one maker's.
var pad_binds := {} ## action -> [code, code], only what differs from Binds.PAD_DEFAULTS.
var pad_hero_binds := {} ## hero -> {action -> [code, code]}
# crosshair
var cross_per_hero := false
var crosshair := Crosshair.USUAL.duplicate()
var hero_crosshairs := {} ## hero -> crosshair
var hit_volume := 1.0
# video
var preset := "high"
var window := "windowed"
var screen := 0
var render_scale := 1.0
var upscaler := "bilinear"
var fps_cap := 240
var vsync := "on"
var shadows := "high"
var effects := "high"
var aa := "msaa4"
var view := 110.0 ## Field of view, sideways, at 16:9.
var brightness := 1.0
var show_fps := false
# sound
var volume := 0.7
var effects_volume := 1.0
var interface_volume := 1.0
var announcer_volume := 1.0
var voices_volume := 1.0
var music_volume := 0.7
var captions := false ## What the heroes say, written.
var device := "Default"
var ears := "headphones" ## Speakers: no time between the ears.
var mute_unfocused := true
# interface
var hud_size := 1.0
var minimap_size := 1.0
var enemy := 0 ## Which of Look.FOES.
var colours := "standard"
var damage_numbers := true
var health_bars := true
var shake := 1.0
var reduce_flashes := false
# match
var map: String = MapData.MAPS[0] ## Where a match on this machine is played.
var bots := "normal"
# progress
var tutorial_done := false ## The tutorial has been finished once.
var hero := "" ## The one last played, "" for none yet: they stand at the cart on the menu.
var tracks_heard := "" ## Of the music, in matches, since all of them were: with commas between (ui/music_tracks.gd).


func load_file() -> void:
	var file := ConfigFile.new()
	if not keep or not FileAccess.file_exists(path):
		return
	if file.load(path) != OK: # not thrown away: somebody may want to mend it
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken"))
		return
	var usual: RefCounted = get_script().new()
	for section: String in SECTIONS:
		for key: String in SECTIONS[section]:
			var found: Variant = null
			if file.has_section_key(section, key):
				found = file.get_value(section, key)
			elif file.has_section_key(OLD, key):
				found = file.get_value(OLD, key)
			set(key, _sound_value(key, found, usual.get(key)))
	# what the first settings file called them
	if not file.has_section_key("video", "window") and file.get_value(OLD, "fullscreen", false) is bool and file.get_value(OLD, "fullscreen", false):
		window = "borderless"


## `found` if it can be used for `key`, made to fit; the default otherwise.
static func _sound_value(key: String, found: Variant, usual: Variant) -> Variant:
	match key:
		"hero":
			return found if found is String and Binds.HEROES.has(found) else usual
		"binds":
			return _sound_binds(found)
		"pad_binds":
			return _sound_binds(found, true)
		"hero_binds", "pad_hero_binds":
			var out := {}
			if found is Dictionary:
				for hero: Variant in found:
					if hero is String and Binds.HEROES.has(hero):
						var own := _sound_binds(found[hero], key == "pad_hero_binds")
						if own:
							out[hero] = own
			return out
		"crosshair":
			return Crosshair.sound(found)
		"hero_crosshairs":
			var out := {}
			if found is Dictionary:
				for hero: Variant in found:
					if hero is String and Binds.HEROES.has(hero):
						out[hero] = Crosshair.sound(found[hero])
			return out
	if usual is bool:
		return found if found is bool else usual
	if usual is int or usual is float:
		if not (found is int or found is float) or is_nan(found) or is_inf(found):
			return usual
		var limits: Array = RANGES[key]
		var fitted := clampf(found, limits[0], limits[1])
		return roundi(fitted) if usual is int else fitted
	if not found is String:
		return usual
	if CHOICES.has(key):
		return found if found in CHOICES[key] else usual
	if key == "name":
		var cut: String = found.strip_edges().left(16)
		return cut if cut else usual
	return found.left(200)


static func _sound_binds(found: Variant, pad := false) -> Dictionary:
	var out := {}
	if not found is Dictionary:
		return out
	var known := Binds.actions()
	for action: Variant in found:
		if not action is String or not action in known or not found[action] is Array:
			continue
		var pair := ["", ""]
		for i in mini(2, found[action].size()):
			if Binds.pad_valid(found[action][i]) if pad else Binds.valid(found[action][i]):
				pair[i] = found[action][i]
		if action == "pause": # Esc and the pad's Menu always open the menu
			pair[0] = Binds.pad_defaults("pause")[0] if pad else Binds.defaults("pause")[0]
		out[action] = pair
	return out


func save() -> void:
	if not keep:
		return
	var file := ConfigFile.new()
	for section: String in SECTIONS:
		for key: String in SECTIONS[section]:
			file.set_value(section, key, get(key))
	file.save(path)


func shown_name() -> String:
	return lent_name if name == "Player" and lent_name else name


## `typed` into a field that showed shown_name().
func take_name(typed: String) -> void:
	var now := typed.strip_edges()
	if now != shown_name():
		name = now if now else "Player"


## One page back to how it came.
func reset(section: String) -> void:
	var usual: RefCounted = get_script().new()
	for key: String in SECTIONS[section]:
		set(key, usual.get(key))


# ---- video

## Low, medium or high: everything that goes with it.
func use_preset(which: String) -> void:
	preset = which
	for key: String in PRESETS.get(which, {}):
		set(key, PRESETS[which][key])


## After one of the values a preset sets was changed by hand.
func mind_preset() -> void:
	preset = "custom"
	for which: String in PRESETS:
		var values: Dictionary = PRESETS[which]
		if values.keys().all(func(key: String) -> bool: return get(key) == values[key]):
			preset = which


# ---- crosshair

## The crosshair `hero` is drawn with.
func crosshair_of(hero: String) -> Dictionary:
	return hero_crosshairs.get(hero, crosshair) if cross_per_hero else crosshair


func set_crosshair(hero: String, key: String, value: Variant) -> void:
	var made := crosshair_of(hero).duplicate()
	made[key] = value
	use_crosshair(hero, made)


func use_crosshair(hero: String, made: Dictionary) -> void:
	if cross_per_hero and hero:
		hero_crosshairs[hero] = Crosshair.sound(made)
	else:
		crosshair = Crosshair.sound(made)


# ---- keys, and with `pad` the pad's buttons

## Gives the keys to the one place that knows which key is which.
func use_binds() -> void:
	Binds.everyone = _trimmed(binds)
	Binds.own = {}
	for hero: String in hero_binds:
		Binds.own[hero] = _trimmed(hero_binds[hero])
	Binds.pad_everyone = _trimmed(pad_binds)
	Binds.pad_own = {}
	for hero: String in pad_hero_binds:
		Binds.pad_own[hero] = _trimmed(pad_hero_binds[hero])


static func _trimmed(from: Dictionary) -> Dictionary:
	var out := {}
	for action: String in from:
		out[action] = from[action].filter(func(code: String) -> bool: return code != "")
	return out


## The two keys of an action as the page shows them, "" for none. With a hero: theirs, or else everyone's.
func keys_of(action: String, hero := "", pad := false) -> Array:
	var theirs := pad_hero_binds if pad else hero_binds
	var all := pad_binds if pad else binds
	if hero and theirs.get(hero, {}).has(action):
		return theirs[hero][action].duplicate()
	if all.has(action):
		return all[action].duplicate()
	var out := Binds.pad_defaults(action) if pad else Binds.defaults(action)
	out.resize(2)
	return out.map(func(code: Variant) -> String: return code if code else "")


func set_key(action: String, index: int, code: String, hero := "", pad := false) -> void:
	var pair := keys_of(action, hero, pad)
	pair[index] = code
	if code and pair[1 - index] == code:
		pair[1 - index] = ""
	var theirs := pad_hero_binds if pad else hero_binds
	if hero:
		if not theirs.has(hero):
			theirs[hero] = {}
		theirs[hero][action] = pair
	else:
		(pad_binds if pad else binds)[action] = pair
	use_binds()


## Back to the project's keys, or for one hero back to everyone's.
func reset_keys(hero := "", pad := false) -> void:
	if hero:
		(pad_hero_binds if pad else hero_binds).erase(hero)
	elif pad:
		pad_binds = {}
		pad_hero_binds = {}
	else:
		binds = {}
		hero_binds = {}
	use_binds()


## Other actions that use a key of this one at the same time. Votes, the open shop's numbers and playing never meet.
func clashes(action: String, hero := "", pad := false) -> Array[String]:
	var mine := keys_of(action, hero, pad).filter(func(code: String) -> bool: return code != "")
	var out: Array[String] = []
	for other in Binds.actions():
		if other == action or not _together(action, other):
			continue
		if hero and other in Binds.PLACES and Binds.slot_at(hero, other) < 0:
			continue
		if keys_of(other, hero, pad).any(func(code: String) -> bool: return code in mine):
			out.append(other)
	return out


static func _together(a: String, b: String) -> bool:
	if a in ["choose", "practice_panel"] and b in ["choose", "practice_panel"]: # a match and the yard
		return false
	var always := ["pause", "scoreboard", "shop", "abilities", "practice_panel"]
	return a in always or b in always or a.begins_with("vote_") == b.begins_with("vote_") and a.begins_with("slot_") == b.begins_with("slot_")
