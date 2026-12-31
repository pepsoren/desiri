extends SceneTree
## Which block of the music comes when (ui/music_order.gd), for every track there is: whole matches, an hour of menu,
## votes cut short, stalls, leaving, another track, tracks with hardly any blocks. No sound and no game. The ways from
## one section to another are held against their model in music_flow_test.gd, and against chance in music_news_test.gd.
##   godot --headless --path . -s res://tests/sound/music_order_test.gd

const Order := preload("res://ui/music_order.gd")
const Sound := preload("res://ui/music_sound.gd")
const Tracks := preload("res://ui/music_tracks.gd")

const RATE := float(Sound.RATE)

var failed := 0
var passed := 0
var now := 0.0
var order: Order
var started: Array[Sound] = []
var late := 0.0 # how much after its time a block was planned
var real: Array[Tracks.Track]


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _initialize() -> void:
	real = Tracks.read(Tracks.FOLDERS)
	check(real.size() >= 1 and real.filter(func(t: Tracks.Track) -> bool: return t.theme).size() == 1, "one of %s is the theme" % [real.map(func(t: Tracks.Track) -> String: return t.name)])
	for t in real:
		_files(t)
	check(Tracks.made("x", "", {"blocks": {}}) == null and Tracks.made("x", "", null) == null, "a broken list is no track")
	for t in real:
		for s in 10:
			_match(t, s, s == 0)
		_menu_hour(t)
	_cut_short()
	_stall()
	_leaving()
	_stolen()
	_tracks()
	_poor()
	print("music order: %d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))


# ---- helpers

func _new(some: Array[Tracks.Track], s: int, heard: Array[String] = []) -> void:
	order = Order.new(some, heard, s)
	now = 0.0
	late = 0.0
	started.clear()


## Lets time go by as the deck does, in steps of `by` seconds.
func _go(seconds: float, by := 0.03) -> void:
	var end := now + seconds
	while now < end - 0.0001:
		now = minf(now + by, end)
		order.step(now)
		for s in order.plan:
			if s.from <= now * RATE and not s in started:
				started.append(s)
				late = maxf(late, now - s.from / RATE)


## Signs of a fight for so long.
func _fight(seconds: float) -> void:
	for i in ceili(seconds / 0.5):
		order.sign(now)
		_go(0.5)


func _blocks() -> Array:
	var out := started.filter(func(s: Sound) -> bool: return s.is_block())
	out.sort_custom(func(a: Sound, b: Sound) -> bool: return a.at < b.at)
	return out


func _names() -> Array:
	return _blocks().map(func(s: Sound) -> String: return s.name)


func _of(state: String, from := 0.0) -> Array:
	return _blocks().filter(func(s: Sound) -> bool: return s.info().state == state and s.at >= from * RATE)


## The largest hole between two blocks of a track that nothing holds a chord over, in seconds.
func _hole() -> float:
	var out := 0.0
	var all := _blocks()
	for i in range(1, all.size()):
		var a: Sound = all[i - 1]
		if a.track == all[i].track and a.info().state != "end" and not a.last:
			var gap: float = (all[i].at - mini(a.end, a.out)) / RATE
			if not started.any(func(s: Sound) -> bool: return s.kind == "tie" and s.from <= mini(a.end, a.out) and s.out >= all[i].at):
				out = maxf(out, gap)
	return out


## Pairs that break the rules.
func _again() -> Array:
	var out := []
	var all := _blocks()
	for i in range(1, all.size()):
		var info: Dictionary = all[i].info()
		if all[i].track != all[i - 1].track or info.first or info.state in ["build", "end"]:
			continue
		var some: Array = all[i].track.of(info.state)
		for back in (3 if some.size() >= 6 else 2 if some.size() > 2 else 1):
			# the tune's rule is the stronger one, and so is that some are no way to begin
			var forced: bool = back > 0 and all[i - 1].info().tune or all[i - 1].info().state != info.state
			if i > back and all[i].name == all[i - 1 - back].name and not forced:
				out.append("%s again" % all[i].name)
		var others: bool = some.any(func(n: String) -> bool: return not all[i].track.blocks[n].tune and all[i].track.blocks[n].opens and n != all[i - 1].name)
		if info.tune and all[i - 1].info().tune and others:
			out.append("%s after %s" % [all[i].name, all[i - 1].name])
	return out


# ---- the tests

func _files(t: Tracks.Track) -> void:
	var bad := []
	for b: String in t.blocks:
		for stem: String in t.blocks[b].stems:
			if not FileAccess.file_exists(t.file(b, stem)) and not ResourceLoader.exists(t.file(b, stem)):
				bad.append(t.file(b, stem))
		for chord: String in t.blocks[b].chords:
			if t.ties and not t.ties.has(chord):
				bad.append("%s: nothing holds %s" % [b, chord])
		for other: String in t.blocks[b].rubs:
			if not t.bridges.has(other):
				bad.append("%s: no %s" % [b, other])
	for b: String in t.bridges:
		if not FileAccess.file_exists(t.file(b, t.bridges[b].stem)) and not ResourceLoader.exists(t.file(b, t.bridges[b].stem)):
			bad.append(t.file(b, t.bridges[b].stem))
	for kind: String in ["drive", "lift", "fall", "up_fight", "up_high", "bye", "swell"]:
		if not t.ways(kind):
			bad.append("no " + kind)
	for state: String in Tracks.STATES:
		if not t.of(state):
			bad.append("nothing for " + state)
	check(not bad, "%s: %d blocks and %d bridges, every stem has its file %s" % [t.name, t.blocks.size(), t.bridges.size(), bad])


func _match(track: Tracks.Track, s: int, loud: bool) -> void:
	_new([track], s)
	var bar := track.bar
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	order.menu(now)
	_go(rng.randf_range(3, 100))
	order.new_match()
	var doors := now + rng.randf_range(20, 45)
	var picked := now
	order.open_at(doors, now)
	_go(doors - now + 0.05)
	var bad := []
	var run := _of("run")
	if not run or absf(run[0].at / RATE - doors) > 0.0001:
		bad.append("no drop on the doors")
	var pick := _of("pick")
	if not pick or pick[0].at / RATE - picked > 5 * bar + 1.0:
		bad.append("the pick comes late")
	var build := _of("build")
	if build.size() != 1 or absf(build[0].end / RATE - doors) > 0.0001:
		bad.append("not one build that ends on the doors")
	_go(rng.randf_range(4 * bar, 20))
	var asked := now
	_fight(3.0)
	_fight(6 * bar + 3.0)
	if not _of("fight", asked) or not started.any(func(b: Sound) -> bool: return b.kind == "drive" and b.from / RATE - asked < bar):
		bad.append("no answer to a fight within a bar, or no fight")
	_fight(rng.randf_range(5, 40))
	asked = now
	order.steal(now)
	_go(3.0 * bar)
	if not _of("high", asked) and not (order.state == "high"):
		bad.append("a steal is not heard in time")
	_go(rng.randf_range(5, 40))
	asked = now
	order.safe(now)
	_go(rng.randf_range(10 * bar, 60))
	if not _of("calm", asked):
		bad.append("not calm after it")
	_fight(rng.randf_range(1, 25))
	asked = now
	order.finish(s % 2 == 0, now)
	_go(6.0)
	var end := _of("end")
	if end.size() != 1 or end[0].info().won != (s % 2 == 0) or end[0].at / RATE - asked > 2 * bar:
		bad.append("the end is not heard in time")
	# the next round of the same match: its last note is heard out, and the drop is on the doors again
	doors = now + 20.0
	order.open_at(doors, now)
	_go(24.0)
	run = _of("run", asked)
	if not run or absf(run[0].at / RATE - doors) > 0.0001:
		bad.append("no second drop on the doors")
	if end and end[0].out < end[0].end:
		bad.append("its last note is cut short by %.2f s" % ((end[0].end - end[0].out) / RATE))
	if _hole() > 0.0001:
		bad.append("a hole of %.3f s" % _hole())
	if _again():
		bad.append(str(_again()))
	if late > 0.031:
		bad.append("something planned %.3f s too late" % late)
	if loud or bad:
		check(not bad, "%s, match %d: the drop on the doors twice, fight, steal, calm and end in time %s" % [track.name, s, bad])
	else:
		passed += 1


func _menu_hour(track: Tracks.Track) -> void:
	_new([track], 5)
	order.menu(now)
	_go(3600.0, 0.1)
	var all := _blocks()
	var names := {}
	for b: Sound in all:
		names[b.name] = names.get(b.name, 0) + 1
	var bad := []
	if not all.all(func(b: Sound) -> bool: return b.info().state == "menu"):
		bad.append("some of them from a match")
	if names.size() != track.of("menu").size() or _again():
		bad.append("not all of them, or again too soon: %s" % [_again()])
	if _hole() > 0.0001:
		bad.append("a hole")
	var same := 0
	var followed := {}
	for i in range(1, all.size()):
		same += int(followed.get(all[i - 1].name, "") == all[i].name)
		followed[all[i - 1].name] = all[i].name
	if same >= all.size() / 5:
		bad.append("%d times the same follower twice" % same)
	var bare := all.filter(func(b: Sound) -> bool: return b.info().bare).size()
	if bare < all.size() / 3 - 1:
		bad.append("only %d nearly empty" % bare)
	var tunes := all.filter(func(b: Sound) -> bool: return b.info().tune and not b.rests)
	var least := 1000.0
	for i in range(1, tunes.size()):
		least = minf(least, (tunes[i].at - tunes[i - 1].at) / RATE)
	if least < 74.9:
		bad.append("a tune again after %.0f s" % least)
	if order.plan.size() > 6 or order.diary.size() > 400 or order.past.size() > 40:
		bad.append("something piles up")
	check(not bad, "%s: an hour of menu, %d blocks: %s %s" % [track.name, all.size(), names, bad])


func _cut_short() -> void:
	var theme: Tracks.Track = real.filter(func(t: Tracks.Track) -> bool: return t.theme)[0]
	for left: float in [20.0, 10.0, 7.3, 4.0, 2.0]:
		_new([theme], 7)
		order.menu(now)
		_go(5.0)
		order.open_at(now + 45.0, now)
		_go(12.37 if left > 15.0 else 25.1)
		var doors := now + left
		order.open_at(doors, now)
		_go(left + 3.0)
		var run := _of("run")
		var build := _of("build")
		check(run and absf(run[0].at / RATE - doors) < 0.0001 and (not build or absf(build[-1].end / RATE - doors) < 0.0001) and _hole() < 0.0001,
				"everybody ready, %.1f s left: the drop on the doors after %s" % [left, build[-1].name if build else "no build"])
	# the doors open and nobody had said so
	_new([theme], 9)
	order.menu(now)
	_go(5.0)
	order.open_at(now + 30.0, now)
	_go(10.0)
	order.opened(now)
	var asked := now
	_go(3.0)
	check(_of("run") and _of("run")[0].at / RATE - asked < 0.1, "doors that open unannounced: the drop at once")


func _stall() -> void:
	_new([real[0]], 11)
	order.menu(now)
	_go(3.0)
	var doors := now + 30.0
	order.open_at(doors, now)
	_go(90.0, 0.3)
	check(absf(_of("run")[0].at / RATE - doors) < 0.0001 and _hole() < 0.0001 and late < 0.301, "stalls of 0.3 s all the time move nothing")


func _leaving() -> void:
	_new([real[0]], 12)
	order.menu(now)
	_go(3.0)
	order.open_at(now + 20.0, now)
	_go(30.0)
	_fight(20.0)
	var left := now
	order.menu(now)
	_go(5.0 * real[0].bar)
	var on := order.playing(now)
	check(on and on.info().state == "menu" and on.at / RATE - left <= 4.6 * real[0].bar, "leaving a fight: the menu's music %.2f s later" % (on.at / RATE - left if on else 99.0))
	order.stop(now)
	_go(1.0)
	check(order.playing(now) == null, "turned down to nothing: silence")
	_go(8.0)
	check(order.plan.is_empty(), "and nothing left to play")
	order.walk(now)
	_go(1.0)
	check(order.playing(now) and order.playing(now).info().state == "calm", "turned up again in a match: there it is")


## A steal that is told while the music is still on its way into the match, and one nobody has said the end of.
func _stolen() -> void:
	_new([real[0]], 13)
	order.menu(now)
	_go(3.0)
	order.new_match()
	order.walk(now)
	order.steal(now)
	_go(12.0 * real[0].bar)
	check(order.state == "high", "come late, just after a steal: it is heard all the same (%s)" % order.state)
	order.finish(true, now)
	_go(5.0)
	order.open_at(now + 15.0, now)
	_go(25.0)
	check(order.state == "run", "a steal ends with its round (%s)" % order.state)


static func _made(name: String, bar: int, blocks: Dictionary) -> Tracks.Track:
	return Tracks.made(name, "res://nowhere/" + name, {"samples_per_bar": bar, "rate": 48000, "blocks": blocks})


## Another tempo and other names than the real ones', and nothing that says how to leave a block.
static func _second(name := "second", bar := 82286) -> Tracks.Track:
	var blocks := {}
	for row: Array in [["home", 8, "menu"], ["porch", 8, "menu"], ["dust", 8, "menu"], ["choose", 8, "pick"], ["wait", 8, "pick"], ["lift", 4, "build"],
			["go", 16, "run"], ["hit", 16, "fight"], ["kick", 16, "fight"], ["top", 8, "high"], ["stroll", 16, "calm"], ["hush", 8, "calm"], ["yes", 4, "end"], ["no", 4, "end"], ["roll", 1, "fill"]]:
		blocks[row[0]] = {"bars": row[1], "state": row[2], "stems": ["low"], "bare": row[0] in ["dust", "hush"], "won": row[0] == "yes", "first": row[0] in ["home", "choose", "go", "top"]}
	return _made(name, bar, blocks)


func _tracks() -> void:
	var theme: Tracks.Track = real.filter(func(t: Tracks.Track) -> bool: return t.theme)[0]
	var all: Array[Tracks.Track] = [theme, _second(), _second("third", 90000), _second("fourth", 70000)]
	for s in 6:
		_new(all, s)
		var had := []
		var fine := true
		order.menu(now)
		_go(6.0, 0.04)
		fine = order.track == theme
		for n in 9:
			order.new_match()
			var doors := now + 20.3
			order.open_at(doors, now)
			_go(24.0, 0.04)
			had.append(order.track.name)
			fine = fine and _of("run") and absf(_of("run")[-1].at / RATE - doors) < 0.0001
			_fight(5.0)
			order.finish(true, now)
			_go(6.0, 0.04)
			order.open_at(now + 14.0, now) # a second round
			_go(16.0, 0.04)
			order.finish(false, now)
			order.menu(now)
			_go(12.0, 0.04)
			fine = fine and order.track.name == had[-1]
		for i in range(1, had.size()):
			fine = fine and had[i] != had[i - 1]
		var firsts := had.slice(0, 4)
		firsts.sort()
		fine = fine and firsts == [theme.name, "fourth", "second", "third"]
		if s == 0 or not fine:
			check(fine, "nine matches, four tracks: one for a whole match, none twice running, all of them first, the drop on the doors: %s" % [had])
		else:
			passed += 1
	_new([theme, _second()], 3, [theme.name] as Array[String])
	check(order.track == theme, "the game opens with its theme, though the last match had it")
	order.menu(now)
	_go(6.0, 0.04)
	order.new_match()
	order.open_at(now + 20.3, now)
	_go(24.0, 0.04)
	check(order.track.name == "second", "but what was heard before the game was closed counts: the match has another")
	_new([theme, _second()], 3, [theme.name] as Array[String])
	order.menu(now)
	_go(3600.0, 0.1)
	var spans := []
	var bare := true
	var rests := []
	var blocks := _blocks()
	var since := 0.0
	for i in range(1, blocks.size()):
		if blocks[i].track != blocks[i - 1].track:
			spans.append(roundi(blocks[i].at / RATE - since))
			since = blocks[i].at / RATE
			bare = bare and blocks[i - 1].info().bare and blocks[i - 1].level("low", blocks[i - 1].end) == 0.0
			rests.append(snappedf((blocks[i].at - blocks[i - 1].end) / RATE, 0.1))
	check(spans.size() >= 5 and spans.all(func(x: int) -> bool: return x >= 340 and x <= 580), "an hour of menu: another track after %s s" % [spans])
	check(bare and rests.all(func(x: float) -> bool: return x >= 2.0 and x <= 5.0), "each time out of a nearly empty block that fades, after a rest of %s s" % [rests])
	# a match begins while the menu's track is on its way out
	_new([theme, _second()], 4, ["second"] as Array[String])
	order.menu(now)
	while not order.plan.any(func(b: Sound) -> bool: return b.last and b.end - 3 * RATE < now * RATE):
		_go(0.1, 0.05)
	order.new_match()
	var asked := now
	order.open_at(now + 30.0, now)
	_go(30.5)
	check(_of("run") and _of("pick") and _of("pick")[0].at / RATE - asked < 9.0, "a match in the middle of that: %s" % [_names().slice(-4)])


func _poor() -> void:
	var few := {
		"nothing but a fight": {"a": {"bars": 8, "state": "fight", "stems": ["low"]}},
		"a menu and a run": {"a": {"bars": 8, "state": "menu", "stems": ["low"], "tune": true}, "b": {"bars": 4, "state": "run", "stems": ["low"], "tune": true}},
		"no fills and no end": {"a": {"bars": 8, "state": "menu", "stems": []}, "b": {"bars": 8, "state": "run", "stems": []}, "c": {"bars": 8, "state": "high", "stems": []}, "d": {"bars": 2, "state": "build", "stems": []}},
	}
	for what: String in few:
		_new([_made("few", 90000, few[what])], 1)
		order.menu(now)
		_go(60.0, 0.04)
		order.new_match()
		var doors := now + 24.0
		order.open_at(doors, now)
		_go(24.0 + 30.0, 0.04)
		var hit := _blocks().any(func(b: Sound) -> bool: return absf(b.at / RATE - doors) < 0.0001)
		_fight(20.0)
		order.steal(now)
		_go(20.0, 0.04)
		order.safe(now)
		_go(20.0, 0.04)
		var hole := _hole() # after this one it is silent till the next round, as it has no end
		order.finish(true, now)
		_go(10.0, 0.04)
		order.open_at(now + 10.0, now)
		_go(30.0, 0.04)
		order.menu(now)
		_go(30.0, 0.04)
		var on := order.playing(now)
		check(hit and on and hole < 0.001, "a track with %s: still music (%s), no hole (%.3f), on the doors (%s)" % [what, on.name if on else "-", hole, hit])
