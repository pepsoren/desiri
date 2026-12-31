extends RefCounted
## The tracks there are, and which one is next. A track is a folder with a blocks.json (written by tools/music/export.sh)
## and its files: nothing in the game knows a tempo or the name of a block.
## One track lasts from the pick to the end of a match. The next match has another one, and none comes back before
## all of them were heard. Each machine chooses for itself. The game always opens with the one that is its theme.

const FOLDERS: Array[String] = ["res://music"]
const STATES := ["menu", "pick", "build", "run", "fight", "high", "calm", "end", "fill"]


class Track:
	var name := ""
	var folder := ""
	var bar := 2.0 # seconds
	var long := 96000 # the same in samples: see ui/music_sound.gd
	var beats := 4 # to a bar
	var gain := 0.0 # dB, to be as loud as the others
	var lead := 1.0 # seconds of silence every file begins with
	var theme := false # the game opens with it
	var blocks := {} # name -> {bars, state, stems, tune, first, bare, won} and how it is left and entered: see tools/music/export.py
	var by_state := {} # state -> names
	var bridges := {} # name -> {kind, bars, line, stem}: what leads from one section to another
	var ties := {} # chord -> the bridge that holds it

	func beat() -> float:
		return bar / beats

	func ways(kind: String) -> Array:
		return bridges.keys().filter(func(k: String) -> bool: return bridges[k].kind == kind)

	func file(block: String, stem: String) -> String:
		return "%s/%s_%s.ogg" % [folder, block, stem]

	func of(state: String) -> Array:
		return by_state.get(state, [])


static var extra: Array[String] = [] ## More folders of tracks: tests.

var all: Array[Track] = []
var heard: Array[String] = [] ## In matches, since all of them had been; the latest last.
var _next: Track # for the next match
var _rng: RandomNumberGenerator


func _init(tracks: Array[Track], before: Array[String], rng: RandomNumberGenerator) -> void:
	all = tracks
	_rng = rng
	heard = before.filter(func(n: String) -> bool: return all.any(func(t: Track) -> bool: return t.name == n))
	_next = _any(_free())


## What `folders` have in them. One that cannot be read is left out.
static func read(folders: Array[String]) -> Array[Track]:
	var out: Array[Track] = []
	for folder in folders:
		for name in DirAccess.get_directories_at(folder):
			var path := folder.path_join(name)
			if FileAccess.file_exists(path + "/blocks.json"):
				var track := made(name, path, JSON.parse_string(FileAccess.get_file_as_string(path + "/blocks.json")))
				if track:
					out.append(track)
	return out


## Null if there is nothing in it to play.
static func made(name: String, folder: String, said: Variant) -> Track:
	if not said is Dictionary or not said.get("blocks") is Dictionary or said.get("samples_per_bar", 0) <= 0:
		return null
	var t := Track.new()
	t.name = name
	t.folder = folder
	t.bar = float(said.samples_per_bar) / float(said.get("rate", 48000))
	t.long = roundi(t.bar * 48000.0)
	t.beats = maxi(1, int(said.get("beats", 4)))
	t.gain = float(said.get("gain", 0.0))
	t.lead = float(said.get("lead", 1.0))
	t.theme = bool(said.get("theme", false))
	for key: String in said.blocks:
		var b: Dictionary = said.blocks[key]
		if b.get("state", "") in STATES and float(b.get("bars", 0.0)) > 0.0:
			t.blocks[key] = {"bars": float(b.bars), "state": b.state, "stems": b.get("stems", []), "tune": b.get("tune", false),
					"first": b.get("first", false), "bare": b.get("bare", false), "won": b.get("won", false),
					"chords": b.get("chords", []), "lines": _lines(b), "hush": b.get("hush", {}), "rubs": b.get("rubs", []),
					"opens": b.get("opens", true), "bye": b.get("bye", true), "pulse": b.get("pulse", "tops" in b.get("stems", []))}
			t.by_state.get_or_add(b.state, []).append(key)
	for key: String in said.get("bridges", {}):
		var b: Dictionary = said.bridges[key]
		# upbeats are for one section each, and only their name says for which
		t.bridges[key] = {"kind": key.left(key.rfind("_")) if b.kind == "up" else b.kind, "bars": float(b.bars), "line": int(b.line), "stem": b.stem}
		for chord: String in b.get("chords", []):
			t.ties[chord] = key
	return t if ["menu", "pick", "run", "fight", "high", "calm"].any(func(s: String) -> bool: return t.of(s) != []) else null


## How the end of each bar but the last is. Where a block does not say: a phrase has four bars.
static func _lines(b: Dictionary) -> Array:
	var bars := ceili(float(b.bars))
	if b.get("lines", []).size() >= bars - 1:
		return b.get("lines", [])
	return range(1, bars).map(func(i: int) -> String: return "held" if i % 4 == 0 else "note" if i % 2 == 0 else "mid")


## A new match: what it is played with. `on` is what the menu has just now: it goes on if it may.
func for_match(on: Track) -> Track:
	var track := on if on in _free() else _next
	if heard.size() >= all.size():
		heard = heard.slice(-1)
	heard.append(track.name)
	if heard.size() >= all.size(): # all of them: from the start, but not with the same one
		heard = [track.name]
	_next = _any(_free())
	return track


## What the menu begins with: the theme, or without one what the next match will have, so that it leads into it.
func for_menu() -> Track:
	for t in all:
		if t.theme:
			return t
	return _next


## And what it goes on with after a long time with `on`.
func after(on: Track) -> Track:
	if _next != on:
		return _next
	return _any(all.filter(func(t: Track) -> bool: return t != on)) if all.size() > 1 else on


## Those the next match may have.
func _free() -> Array:
	var out := all.filter(func(t: Track) -> bool: return not t.name in heard)
	if out:
		return out
	out = all.filter(func(t: Track) -> bool: return not heard or t.name != heard[-1])
	return out if out else all


func _any(some: Array) -> Track:
	return some[_rng.randi_range(0, some.size() - 1)] if some else null
