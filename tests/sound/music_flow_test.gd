extends SceneTree
## Whether ui/music_order.gd does what the rules were written as, to the sample: the same made-up matches as in
## music_flow.json (tools/music/reference.py), with the same choice of blocks (of the first track the game had: its list is in tracks/flow). Every sound, where it begins, and every ramp.
##   godot --headless --path . -s res://tests/sound/music_flow_test.gd

const Order := preload("res://ui/music_order.gd")
const Sound := preload("res://ui/music_sound.gd")
const Tracks := preload("res://ui/music_tracks.gd")


class Told extends Order: ## Chooses what it is told to.
	var choices: Array
	var wrong := ""
	var all: Array[Sound] = [] # that were not taken back

	func _choose(from: String, _opens := false, _bare := false) -> String:
		if not choices or choices[0][0] != from:
			wrong = "asked for %s, not %s" % [from, choices[0] if choices else "nothing"]
			return super(from)
		return choices.pop_front()[1]

	func _put(s: Sound) -> Sound:
		if s.stems:
			all.append(s)
		return super(s)

	func _take_back(s: Sound) -> void:
		all.erase(s)
		super(s)


func _initialize() -> void:
	var track: Tracks.Track = Tracks.read(["res://tests/sound/tracks/flow"])[0]
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/sound/music_flow.json"))
	var failed := 0
	var sounds := 0
	var ramps := 0
	for i in cases.size():
		var bad := _play(cases[i], track)
		if bad:
			failed += 1
			print("  FAIL  match %d: %s" % [i, bad])
		sounds += cases[i].sounds.size()
		for s: Array in cases[i].sounds:
			for stem: String in s[3]:
				ramps += s[3][stem].size() - 1
	print("  %s    %d matches, %d sounds and %d ramps: the same to the sample" % ["ok" if not failed else "--", cases.size(), sounds, ramps])
	print("music flow: %d passed, %d failed" % [cases.size() - failed, failed])
	quit(int(failed > 0))


func _play(case: Dictionary, track: Tracks.Track) -> String:
	var order := Told.new([track] as Array[Tracks.Track], [], 1)
	order.choices = case.chosen
	order._add(order._first_of("menu"), 0)
	order.state = "menu"
	var events: Array = case.events
	var next := 0
	for i in int(case.until * 50):
		var now := i * 0.02
		while next < events.size() and roundi(events[next][0] * Sound.RATE) <= i * 960:
			var e: Array = events[next]
			next += 1
			match e[1]:
				"pick", "move": order.open_at(e[2], now)
				"sign": order.sign(now)
				"steal": order.steal(now)
				"safe": order.safe(now)
				"menu": order.menu(now)
				_: order.finish(e[1] == "won", now)
		order.step(now)
		if order.wrong:
			return "%s at %.2f s, the last changes %s" % [order.wrong, now, order.changes.slice(-3)]
	if order.changes.map(func(c: Array) -> String: return "%d %s" % c) != case.changes.map(func(c: Array) -> String: return "%d %s" % c):
		return "sections %s, not %s" % [order.changes, case.changes]
	var mine := order.all
	mine.sort_custom(_before)
	var theirs: Array = case.sounds
	theirs.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or a[2] == b[2] and a[0] < b[0])
	for i in maxi(mine.size(), theirs.size()):
		var m := "nothing" if i >= mine.size() else "%s at %d from %d" % [mine[i].name, mine[i].at, mine[i].from]
		var t := "nothing" if i >= theirs.size() else "%s at %d from %d" % theirs[i].slice(0, 3)
		if m != t:
			return "%s, not %s" % [m, t]
		for stem: String in mine[i].stems:
			var bad := _differ(mine[i].curve(stem), theirs[i][3].get(stem, []))
			if bad:
				return "%s, %s: %s" % [m, stem, bad]
	return ""


static func _before(a: Sound, b: Sound) -> bool:
	return a.from < b.from or a.from == b.from and a.name < b.name


static func _differ(mine: Array, theirs: Array) -> String:
	var got := []
	for r: Array in mine:
		if r[0] >= 0:
			got.append(r)
	if not theirs or got.size() != theirs.size() - 1:
		return "%s, not %s" % [mine, theirs]
	for i in got.size():
		var want: Array = theirs[i + 1]
		if got[i][0] != int(want[0]) or got[i][1] != int(want[1]) or absf(got[i][2] - want[2]) > 0.00001 or absf(got[i][3] - want[3]) > 0.00001:
			return "ramp %s, not %s" % [got[i], want]
	return ""
