extends "res://ui/music_plan.gd"
## Which piece of the music comes when, and how one leads into the next: no sound, no clock and no nodes of its own, so
## a test can play an hour of it in a moment. The plan itself and which block is taken are in ui/music_plan.gd;
## ui/music_deck.gd plays it. The game says what happens, step() lets the time go by.
##  - News is answered within a beat, by drums or by their leaving, over what is on. The section itself changes where the
##    block that is on ends a phrase, the cheapest such line in a window. On the way the stems hand over one by one, and
##    the chord that is on is held over the line.
##  - The drop belongs to the doors. The music moves onto their grid once, in a breath: the old pulse stops at the end of
##    a phrase, its chord is held, the new one begins.
##  - Other news before the line calls it off: the old section is still on and simply comes back.
##  - Two tracks are never heard together: one is gone before the other begins.
## Seconds outside, the sound card's (ui/music_deck.gd); samples inside (ui/music_sound.gd). Nothing is ever changed
## that is nearer than `margin`.

const LOUD := ["run", "fight", "high"]

# where a section may be left
const COST := {"free": 0.0, "held": 0.3, "up": 0.8, "note": 1.2, "mid": 2.5} # of a line, by what the tune does there
const WAIT := 0.35 # and for each bar until then
const JUST_BEGUN := 0.5 # and in the first two bars of a block
const LAST_NOTE := 2.0 # and before the end of a round is over
const UP := [1.25, 5.0] # bars: how soon and how late the line may come
const URGENT := [0.6, 2.3]
const RISE := [1.6, 3.6]
const DOWN := [2.7, 6.5]
const OUT := [2.0, 4.5] # to the menu
const GRID := [2, 5] # lines of the doors' grid, counted from now

# when
const AHEAD := 62400 # a block is decided 1.3 s before it begins: longer than the silence files begin with
const REAL := 2 * RATE # the signs of a fight must have spread over this long before a section changes for it
const GONE := 3 * RATE # no sign for this long: only a scuffle, the drums leave again
const HOLDS := 8 * RATE # a fight is over so long after its last sign
const STAY := {"fight": 8, "calm": 4, "run": 4} # bars; the cart and the end of a round wait for nothing
const RUNS := 2 # blocks of running: after that it is walking
const BEFORE := 3.6 # bars before a build that the way to it begins
const LATE := 12000 # the drop may come this much after the doors before it is brought forward
const SAME := 1920 # the doors may be off this much before anything is moved for them
const NUDGE := 14400 # and this much without another build

# lengths
const HUSH := 6720 # a tune is silent this long before the note it must not play
const RING := 43200 # a last long note, over the line
const SHUT := 1440 # drums
const SOFT := 9600 # mids
const STEP_ASIDE := 2400 # drums that make room for other drums

# another track
const STAYS := [360.0, 480.0] # seconds of one track in a menu, from and to
const FAREWELL := 6 * RATE # it then fades, at the end of a bare block
const REST := 168000 # and nothing before the next
const GONE_IN := 19200 # where a match cannot wait

var doors := NEVER
var loose := false ## No match is on, only the practice yard: there a track may change as in the menu.

var _since := 0 # when this state began
var _way := {} # {line, to, down, old, new, made} while a section leads into the next
var _back := 0 # when what was called off last is wholly back
var _drive: Sound # the drums that answer
var _first := -NEVER # sign of this fight
var _last := -NEVER
var _stolen := false # the cart, just now
var _build := {} # {name, at}: the last bars before the doors
var _breath := {} # {old, made, new}: the way to the build, while it can be called off
var _fresh := false # a new round has begun: with the next block comes its track
var _stays := 0
var _taken := {} # what was before this track, in case it is taken back


func _init(all: Array[Tracks.Track], heard: Array[String] = [], seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	tracks = Tracks.new(all, heard, _rng)
	track = tracks.for_menu()
	_stays = roundi(_rng.randf_range(STAYS[0], STAYS[1]) * RATE)


# ---- what the game says

## Another round than the one before begins with what is said next.
func new_round() -> void:
	_fresh = true


## Back to the menu: after the last note of a round, or out of a match that is still on.
func menu(seconds: float) -> void:
	var now := _samples(seconds)
	_stolen = false
	if state == "menu" and not _way or _way and _way.to == "menu":
		return
	_say(now, "STATE menu")
	if state == "menu": # it had not left yet
		_unplan(now)
		return
	_track_from = now
	if state == "":
		_from_nothing("menu", now)
	elif state == "end":
		_add(_choose("menu"), maxi(_newest().end, _soon(now)), {}, true)
		_enter("menu", _newest().at)
	else:
		_unplan(now)
		if not _call_off_build(now, "menu"):
			_down(now, "menu", OUT)
	_first = -NEVER
	_last = -NEVER
	doors = NEVER


## The practice yard, or a match that has long been on.
func walk(seconds: float) -> void:
	var now := _samples(seconds)
	if not _fresh and (state == "calm" and (not _way or _way.to != "menu") or _way and _way.to == "calm"):
		return
	_say(now, "STATE calm")
	_unplan(now)
	if state == "calm" and not _fresh:
		return
	var other := _changes(now)
	if state == "" or not _newest():
		_from_nothing("calm", now)
		return
	doors = NEVER
	if _call_off_build(now, "calm") and not other:
		return
	if other:
		var way := _line(now, OUT[0], OUT[1])
		_quit(way, now, way.at + way.old.track.long)
		_opened_softly(_add(_choose("calm", true), way.at + way.old.track.long, {"low": 0.0, "tops": 0.0, "mids": 0.7}, true))
		_enter("calm", _newest().at)
	elif state == "end":
		_add(_choose("calm"), maxi(_newest().end, _soon(now)), {}, true)
		_enter("calm", _newest().at)
	else:
		_down(now, "calm", OUT)


## The doors open at `at`. Said once when the choosing begins, and again whenever that has changed.
func open_at(at: float, seconds: float) -> void:
	var now := _samples(seconds)
	var door := _samples(at)
	if not _fresh and (state in ["pick", "build"] or state == "run" and _since > now + _margin()):
		_move(door, now)
		return
	if not _fresh and state == "run" and absi(door - _since) < NUDGE: # this drop is all but there, or has just been
		return
	_stolen = false
	_say(now, "STATE pick, doors in %.2f s" % ((door - now) / float(RATE)))
	_unplan(now)
	_call_off_build(now)
	doors = door
	_first = -NEVER
	_last = -NEVER
	var other := _changes(now)
	if state == "" or not _newest(): # nothing is on, or nothing had begun yet
		_pick_from_nothing(now)
	elif other:
		_pick_other(now, _on(now).track)
	else:
		_pick(now)
	_plan_build(now)


## They are open, whatever was said before.
func opened(seconds: float) -> void:
	var now := _samples(seconds)
	if state in ["pick", "build", "run"] and (_since if state == "run" else doors) < now + LATE and not _fresh:
		return
	_say(now, "STATE run")
	_way = {}
	_build = {}
	_breath = {}
	var t := _soon(now)
	if _changes(now):
		_hush(t, GONE_IN)
		t += GONE_IN + 960
	else:
		_break_off(t)
	doors = t
	_add(_opening("run"), t, {}, true)
	_enter("run", t)
	_runs = 1


## You have noticed something of a fight: every time, see ui/music_fight.gd.
func sign(seconds: float) -> void:
	var now := _samples(seconds)
	if now - _last > GONE:
		_first = now
	_last = now
	if _way and _way.down and state == "fight" and _way.to != "menu":
		_unplan(now)
	if not state in ["run", "calm"] or not _here(now) or _drive or _way and (not _way.down or _way.to == "menu"):
		return
	_unplan(now)
	_answer(now)


## The cart is stolen, or it is nearly over.
func steal(seconds: float) -> void:
	var now := _samples(seconds)
	_stolen = true
	if not state in ["run", "fight", "calm", "high"] or not _here(now) or _way and _way.to == "menu":
		return
	_unplan(now)
	if state == "high":
		return
	if not _drive:
		_answer(now)
	_up(now, "high", URGENT if state in LOUD else RISE)


## And that is over. Always said after steal(), sooner or later.
func safe(seconds: float) -> void:
	var now := _samples(seconds)
	_stolen = false
	if _way and _way.to == "high": # before the section came
		_unplan(now)
		if _drive and (state in LOUD or _last == -NEVER):
			_undrive(now)
	if state != "high" or _way:
		return
	if now - _last < HOLDS:
		_up(now, "fight", UP)
	else:
		_down(now, "calm", DOWN)


## The round is over: the next bar, whatever is on. This one may jolt.
func finish(won: bool, seconds: float) -> void:
	var now := _samples(seconds)
	if state in ["", "end"]:
		return
	_stolen = false
	_say(now, "STATE end, " + ("won" if won else "lost"))
	_unplan(now)
	_call_off_build(now)
	doors = NEVER
	var ends := track.of("end")
	ends = _or(ends.filter(func(k: String) -> bool: return track.blocks[k].won == won), ends)
	var beat := _beat()
	var line := _next_bar(now)
	var soon := _next_beat(now)
	if line - soon < beat and line != _on(now).end: # two beats more
		line += 2 * beat
	var room := line - soon
	_cut_after(line)
	var old := _on(line - 1)
	_leave(old, line, "mid", -1)
	var fill := _fill(room) if won else ""
	var from := line - int(track.blocks[fill].bars * track.long) if fill else line - (track.beats if room >= track.long else 2 if room >= 2 * beat else 1) * beat
	if fill:
		_put(Sound.new(track, fill, "fill", from, track.blocks[fill].bars, from, track.blocks[fill].stems))
		old.ramp(DRUMS, from, 960, 0.0)
	elif room >= beat:
		old.ramp(DRUMS, soon, room, 0.0)
	if _drive:
		_drive.ramp(["tops"], from if room >= beat else line, STEP_ASIDE, 0.0)
		_drive.out = line + beat
		_drive = null
	if room >= beat:
		_tie(old, line, now, 0.7, 0.0 if won else 1.0, 1.0 if won else 2.0)
	if ends:
		_add(ends[_rng.randi_range(0, ends.size() - 1)], line, {}, true)
	else: # it has none: it just stops there
		old.ramp(STEMS, line - SHUT, RATE, 0.0)
		old.end = mini(old.end, line + RATE)
		old.out = line + RATE
	_enter("end", line)
	_first = -NEVER
	_last = -NEVER


## Silence, softly.
func stop(seconds: float) -> void:
	var now := _samples(seconds)
	if state == "":
		return
	_stolen = false
	_say(now, "STATE none")
	_way = {}
	_build = {}
	_breath = {}
	_drive = null
	state = ""
	doors = NEVER
	_hush(now + _margin(), GONE_IN)


func _from_nothing(to: String, now: int) -> void:
	var at := _soon(now)
	_hush(now + _margin(), mini(GONE_IN, at - now - _margin()))
	_add(_opening(to), at, {}, true)
	_enter(to, at)


# ---- as time goes by

func step(seconds: float) -> void:
	var now := _samples(seconds)
	var on := _on(now)
	plan = plan.filter(func(s: Sound) -> bool: return now < s.over() or s == on and state != "")
	if state == "":
		return
	if _way and now >= _way.line - _margin():
		_enter(_way.to, _way.line)
		_way = {}
	if _stolen and not _way and state in ["run", "fight", "calm"] and _here(now): # it was told while this was still on its way here
		steal(seconds)
	_feed(now + AHEAD, now)
	if state == "pick" and not _way and now >= (_build.at if _build else doors) - BEFORE * track.long:
		_to_build(now)
	if state == "build" and now >= doors - AHEAD:
		_to_run()
	if _drive and _drive.end - now < AHEAD and not _way:
		_drive = _bridge("drive", _drive.end, _drive.end, _drive.level("tops", _drive.end) if _drive.stems else 0.0)
	if state in ["run", "calm"] and _drive and not _way:
		if _last - _first >= REAL and now - _last <= GONE and now >= _since + int((STAY[state] - 1.25) * track.long):
			_up(now, "fight", UP)
		elif now - _last > GONE:
			_undrive(now)
	if state == "fight" and not _way and now - _last >= HOLDS and now >= _since + (STAY.fight - 2) * track.long:
		_down(now, "calm", DOWN)
	if state == "run" and not _way and not _drive and _runs >= RUNS and _newest().end - now <= 4.3 * track.long:
		_say(now, "nobody met: walking")
		_down(now, "calm", [], _newest().end)


## What is heard at `seconds`: the block that is on, or null.
func playing(seconds: float) -> Sound:
	var now := _samples(seconds)
	var on := _on(now)
	return on if on and on.at <= now and now < mini(on.end, on.out) else null


## Blocks of the same state follow one another by themselves.
func _feed(until: int, now: int) -> void:
	while state not in ["", "end", "build"] and not _way:
		var before := _newest()
		if before.track != track and not before.last: # another track is about to take over
			return
		if before.last:
			if before.end + REST > until:
				return
			_take(tracks.after(track), before.end + REST)
			_add(_opening(state), before.end + REST)
			_newest().was.merge(_taken, true)
			continue
		if before.end > until or _build and before.end >= _build.at - 2 or state == "pick" and before.end >= doors:
			return
		var changes_soon: bool = (state == "menu" or loose and state == "calm") and before.end - _track_from > _stays and tracks.all.size() > 1
		var at := before.end
		if at < _soon(now): # the doors have moved, and what was to come is not coming
			at += ceili((_soon(now) - at) / float(_beat())) * _beat()
		_add(_choose(state, false, changes_soon), at)
		_runs += int(state == "run")
		var next := _newest()
		if changes_soon and (next.info().bare or not _of(state).any(func(k: String) -> bool: return track.blocks[k].bare)): # else with the next one
			var fade := mini(FAREWELL, (next.end - next.at) / 2)
			next.ramp(STEMS, next.end - fade, fade, 0.0)
			next.out = next.end
			next.last = true
			_say(next.end - fade, "this track goes")


func _enter(to: String, at: int) -> void:
	state = to
	_since = at


# ---- the answer

## Thin drums over what is on. In a quiet section they take the rhythm over from its own; in a loud one they lie on top.
func _answer(now: int) -> void:
	var t := _next_beat(now)
	var on := _on(t)
	var beat := _beat()
	var loud := state in LOUD
	_drive = _bridge("drive", on.at + (t - on.at) / track.long * track.long, t, 0.0)
	_drive.ramp(["tops"], t, beat if loud else 2 * beat, 0.4 if loud else 0.62)
	if loud:
		return
	for s in plan:
		if s == on or s.kind == "fall" and s.end > t:
			s.ramp(["tops"], t, track.long, 0.0)


func _undrive(now: int) -> void:
	var t := _next_bar(now)
	_say(t, "the drums leave again")
	_drive.ramp(["tops"], t, track.long, 0.0)
	_drive.out = t + track.long
	if not state in LOUD:
		_on(t).ramp(["tops"], t, track.long, 1.0)
	_drive = null
	_first = _last


# ---- from one section to the next

## The cheapest line between so many bars from now: {at, old, how, hush}, hush being where its tune must stop, or -1.
func _line(now: int, soonest: float, latest: float) -> Dictionary:
	var from := now + int(soonest * track.long)
	var to := now + int(latest * track.long)
	_feed(to, now)
	var best := {}
	for s in plan:
		if not s.is_block() or s.end <= now:
			continue
		for bar in range(1, ceili(s.info().bars) + 1):
			var t := s.at + bar * s.track.long
			if t < from or t > to or _on(t - 1) != s: # one that was left still has bars on paper
				continue
			var line := _end_of_bar(s, bar, now)
			line.cost = line.cost + WAIT * (t - from) / s.track.long + (JUST_BEGUN if bar < 3 else 0.0)
			if not best or line.cost < best.cost:
				best = line
	if best:
		return best
	var next := _next_bar(now + RATE / 4) # so that there is time to leave
	return {"at": next, "old": _on(next - 1), "how": "mid", "hush": -1}


## What it is like to leave `s` at the end of its `bar`.
func _end_of_bar(s: Sound, bar: int, now: int) -> Dictionary:
	var info := s.info()
	var t := s.at + bar * s.track.long
	var how: String = "free" if t >= s.end else info.lines[bar - 1]
	var hush := _hush_of(s, bar)
	var cost: float = COST[how]
	if how in ["up", "note"] and hush < now + _margin() + HUSH: # its upbeat is on already, so it leads over
		cost = COST.note
		hush = -1
	if s.rests and how in ["up", "held", "note"]:
		cost = 0.0
		hush = -1
	return {"at": t, "old": s, "how": how, "hush": hush, "cost": cost}


func _hush_of(s: Sound, bar: int) -> int:
	var hush: float = s.info().hush.get(str(bar), -1.0)
	return s.at + int(hush * s.track.long / 16.0) if hush >= 0.0 and s.at + bar * s.track.long < s.end else -1


## `s` ends on the line `t`. Is it over there anyway, its tune rings out. Else what it would say next is silent before
## its first note, and only a last long note rings on.
func _leave(s: Sound, t: int, how: String, hush: int) -> void:
	if t >= s.end:
		s.ramp(["mids"], t, _beat(), 0.0) # the held chord does the ringing, without the root
		if not s.track.ties: # or nothing does
			s.ramp(["mids"], t, s.track.long, 0.0)
		return
	if hush > 0:
		s.ramp(["tune"], hush - HUSH, HUSH, 0.0)
	elif how == "held":
		s.ramp(["tune"], t, RING, 0.0)
	else:
		s.ramp(["tune"], t - HUSH, HUSH, 0.0)
	if s.track.ties:
		s.ramp(["mids"], t - SOFT, SOFT, 0.0)
	else:
		s.ramp(["mids"], t, s.track.long / 2, 0.0)
	s.ramp(DRUMS, t - SHUT, SHUT, 0.0)
	s.out = t + s.track.long


## The chord that is on is held over the line, then dies away.
func _tie(s: Sound, t: int, now: int, level: float, rings: float, dies: float) -> Sound:
	var long := s.track.long
	var from := maxi(t - long, _next_beat(now))
	var chords: Array = s.info().chords
	var chord: String = chords[clampi((t - 1 - s.at) / long, 0, chords.size() - 1)] if chords else ""
	var tie := _bridge("tie", t, from, 0.0, s.track.ties.get(chord, ""), s.track)
	tie.ramp(["mids"], from, maxi(t - from, _beat()), level)
	tie.ramp(["mids"], t + int(rings * long), int(dies * long), 0.0)
	tie.out = t + int((rings + dies) * long)
	return tie


## The lows leave, a bar of lift and an upbeat, and on the line everything at once.
func _up(now: int, to: String, window: Array) -> void:
	var line := _line(now, window[0], window[1])
	var t: int = line.at
	var old: Sound = line.old
	_cut_after(t)
	var loud := state in LOUD
	var bar := track.long
	var beat := _beat()
	var soon := _next_beat(now)
	var room := t - soon
	var lift := mini(bar / 2 if loud else bar, room / beat * beat)
	var from := t - lift
	var made: Array[Sound] = []
	old.ramp(["low"], t - mini(lift, bar / 2), beat / 2, 0.0)
	var drive := _drive
	_drive = null
	if drive:
		if from - soon > beat:
			drive.ramp(["tops"], soon, from - soon, 0.62 if loud else 1.1)
		if drive.end < from: # it would stop before the lift is there
			var more := _bridge("drive", drive.end, drive.end, drive.level("tops", drive.end) if drive.stems else 0.0)
			more.ramp(["tops"], drive.end, from - drive.end, 0.62 if loud else 1.1)
			more.ramp(["tops"], from, STEP_ASIDE, 0.0)
			more.out = from + beat
			made.append(more)
		else:
			drive.ramp(["tops"], from, STEP_ASIDE, 0.0)
			drive.out = from + beat
	old.ramp(["tops"], from, STEP_ASIDE, 0.0)
	made.append(_bridge("lift", t, from, 1.1 if loud else 0.72))
	if room >= bar / 2:
		var upbeat := t - bar if room >= bar else maxi(soon, t - bar / 2 - STEP_ASIDE)
		made.append(_bridge("up_" + to, t, upbeat, 0.9 if loud else 0.62))
		if line.hush <= 0 and line.how in ["mid", "note"]: # two upbeats at once are none
			old.ramp(["tune"], t - bar / 2, 12000, 0.0)
	made.append(_tie(old, t, now, 0.5 if loud else 0.6, 0.5, 1.0))
	_leave(old, t, line.how, line.hush)
	var first := _first_of(to)
	var new := _section(line, to, false, made, first if to == "high" and first and not first in past.slice(-2) else "", {} if loud else {"low": 0.8, "tops": 0.7})
	_way.drive = drive
	if not loud: # from far below: it opens instead of standing there at once
		new.ramp(DRUMS, t, 2 * bar, 1.0)


## Kick and sub leave at once, the drums get dark and thin, and the new section begins without either: they open later.
## `at`: on this line, where the block that is on is over.
func _down(now: int, to: String, window: Array, at := 0) -> void:
	var line := _line(now, window[0], window[1]) if window else {"at": at, "old": _on(at - 1), "how": "free", "hush": -1}
	var t: int = line.at
	var old: Sound = line.old
	_cut_after(t)
	var bar := track.long
	var soon := maxi(_next_beat(now), t - 4 * bar)
	var made: Array[Sound] = []
	var back := maxi(soon, _back) # has something just been called off, it is only on its way back
	var way := t - back # kick and sub are most of the loudness, so they take all of it
	old.ramp(["low"], back, way / 2, 0.45)
	old.ramp(["low"], back + way / 2, way / 4, 0.2)
	old.ramp(["low"], back + way / 4 * 3, way / 4, 0.0)
	if state in LOUD: # a quiet one has nothing to fall from
		var fall := _bridge("fall", t, soon, 0.0)
		fall.ramp(["tops"], soon, bar, 1.6)
		fall.out = t + 4 * bar
		made.append(fall)
	old.ramp(["tops"], soon, bar, 0.0)
	if _drive:
		_drive.ramp(["tops"], soon, bar, 0.0)
		_drive.out = soon + bar
		_drive = null
	var from := maxi(soon, t - 2 * bar)
	if state == "high": # the big tune finishes, softer and softer
		old.ramp(["tune"], from, t - from, 0.55)
	if t < old.end:
		from = maxi(from, back)
		old.ramp(["mids"], from, t - from, 0.35)
	_leave(old, t, line.how, line.hush)
	made.append(_tie(old, t, now, 0.85, 1.5, 2.5))
	var new := _section(line, to, true, made, "", {"low": 0.0, "tops": 0.0, "mids": 0.7})
	_opened_softly(new)
	if new.info().bye:
		var bye := _version("bye")
		_way.made.append(_bridge("bye", t, t, 1.0, _version("bye") if bye in new.info().rubs else bye))


func _opened_softly(s: Sound) -> void:
	var bar := s.track.long
	s.ramp(["mids"], s.at, 2 * bar, 1.0)
	s.ramp(["low"], s.at + bar / 2, 2 * bar, 1.0)
	s.ramp(["tops"], s.at + 3 * bar, 2 * bar, 1.0)


func _section(line: Dictionary, to: String, down: bool, made: Array[Sound], name: String, levels: Dictionary) -> Sound:
	var new := _add(name if name else _choose(to, true), line.at, levels, true)
	_way = {"line": line.at, "to": to, "down": down, "old": line.old, "new": new, "made": made}
	for s in made:
		if s.name in new.info().rubs: # a note beside its first ones: that chord does not ring on
			s.ramp(s.stems, line.at, _beat(), 0.0)
			s.out = line.at + _beat()
	return new


## Other news before the line: the old section is still on and comes back. What has not begun is taken out, what is
## heard already leaves within a beat.
func _unplan(now: int) -> void:
	if not _way:
		return
	var way := _way
	_way = {}
	_say(now, "called off")
	_take_back(way.new)
	var drive: Sound = way.get("drive")
	if drive and drive.out > now + _margin() + _beat() and drive.end > now + AHEAD: # the drums that answered are still there
		drive.ramp(["tops"], _next_beat(now), _beat(), 0.4 if state in LOUD else 0.62)
		drive.out = NEVER
		_drive = drive
	elif drive:
		drive.ramp(["tops"], _next_beat(now), _beat(), 0.0)
	_restore(way.old, way.made, now)


func _restore(old: Sound, made: Array, now: int) -> void:
	var soon := _next_beat(now)
	for s: Sound in made:
		if s.from >= now + _margin():
			_take_back(s)
		else:
			s.ramp(s.stems, soon, _beat(), 0.0)
			s.out = soon + _beat()
	for stem: String in STEMS:
		if stem != "tops" or not _drive or state in LOUD:
			old.ramp([stem], soon, _beat() / 2, 1.0)
	old.out = NEVER
	_back = soon + _beat() / 2


# ---- the doors

func _pick(now: int) -> void:
	var soon := _next_beat(now)
	_feed(now + 6 * track.long, now)
	var at := _best_grid(now, soon, track, 0)
	if at < 0: # too near: it goes on as it is
		state = "pick"
		return
	var on := _on(soon)
	var pulse: Sound = null
	if not on.info().pulse: # something ticks from now on
		pulse = _bridge("drive", on.at + (soon - on.at) / track.long * track.long, soon, 0.0, _versions("drive")[0] if _versions("drive") else "")
		pulse.ramp(["tops"], soon, 3 * _beat(), 0.33)
	var line := _breathe(now, at, 1.0)
	if pulse:
		pulse.ramp(["tops"], line, 5760, 0.0)
		pulse.out = line + _beat()
	_add(_opening("pick"), at, {"tops": 0.4, "low": 0.55}, true).ramp(DRUMS, at, 2 * track.long, 1.0)
	_enter("pick", at)


## Which line of the doors' grid the pick begins on: the one with the best end of a phrase just before it, `rest`
## samples before at least. -1 if there is none.
func _best_grid(now: int, soon: int, grid: Tracks.Track, rest: int) -> int:
	var bars := (doors - soon) / grid.long
	var best := INF
	var out := -1
	for i in range(GRID[0], GRID[1] + 1):
		var at := doors - (bars - i + 1) * grid.long
		var old := _on(at - rest - 1)
		var bar := (at - rest - old.at) / old.track.long
		var line := old.at + bar * old.track.long
		if line < soon + _beat() or at > doors:
			continue
		var how: String = old.info().lines[bar - 1] if line < old.end and bar > 0 else "free"
		var cost: float = COST[how] + WAIT * i + _holding(at - rest - line) + _cut_short(old, line)
		if cost < best:
			best = cost
			out = at
	return out


## What it costs to hold a chord that long: less than a beat and a half is no breath but a stumble.
func _holding(gap: int) -> float:
	return gap / float(track.long) + (1.2 if gap > 960 and gap < 1.5 * _beat() else 0.0)


func _cut_short(s: Sound, t: int) -> float:
	return LAST_NOTE if s.info().state == "end" and t < s.end else 0.0


## From one grid to another: the old pulse stops at the end of a phrase, its chord is held `loud`, something is drawn in,
## and at `at` the new one begins. `drums`: they thin out before, and a pick-up on the new grid leads in. Gives back where
## the old one stopped.
func _breathe(now: int, at: int, loud: float, drums := false) -> int:
	var line := {}
	for back in 4 if track.ties else 0: # one without held chords plays on till then
		var old := _on(at - back * track.long - 1)
		if not old or old.track != track: # that of the track before is no way to begin with another
			continue
		var bar := (at - back * track.long - old.at) / old.track.long
		var t := old.at + bar * old.track.long
		if t < _next_beat(now) + _beat() or bar < 1:
			continue
		t = mini(t, maxi(old.end, _next_beat(now) + _beat()))
		var hush := _hush_of(old, bar)
		var how: String = "free" if t >= old.end else old.info().lines[bar - 1]
		if hush >= 0 and hush < now + _margin() + HUSH:
			hush = -1
			how = "note"
		var cost: float = COST[how] + _holding(at - t) + _cut_short(old, t) + (1.0 if t - old.at < 2.5 * track.long else 0.0) # not one that has only just begun
		if not line or cost <= line.cost:
			line = {"at": t, "old": old, "how": how, "hush": hush, "cost": cost}
	if not line:
		_cut_after(maxi(now + _margin(), at - (track.long if track.ties else _beat() / 2) + 1)) # nothing begins only to leave again
		line = {"at": at, "old": _on(at - 1), "how": "mid", "hush": -1}
	var t: int = line.at
	var old: Sound = line.old
	_cut_after(t)
	var made: Array[Sound] = []
	if old.track != track: # it is on its way out, and this is the first of the new one: see _pick_other
		_gone_by(at, now)
		_breath = {"old": old, "made": made, "line": now, "at": at, "tie": _bridge("tie", at, at, 0.0), "loud": loud}
		return at
	if t < at and drums:
		var thin := maxi(t - track.long, _next_beat(now))
		old.ramp(["low"], thin, t - thin, 0.6)
		old.ramp(["tops"], thin, t - thin, 0.7)
		var half := _beat() / 2
		var lead := (at - t - half) / half * half
		if lead >= _beat():
			var lift := _bridge("lift", at, at - lead, 0.8)
			lift.out = at + _beat()
			made.append(lift)
	_leave(old, t, line.how, line.hush)
	var tie: Sound
	if t < at:
		tie = _tie(old, t, now, 0.85 * loud, (at - t) / float(track.long), 1.0)
		tie.ramp(["mids"], t, at - t, loud)
		tie.ramp(["mids"], at, track.long, 0.0)
		_say(t, "a breath of %.2f s" % ((at - t) / float(RATE)))
	else:
		tie = _tie(old, t, now, 0.45, 0.0, 1.0)
	var from := maxi(at - 2 * track.long, _next_beat(now))
	if not _here(now): # the track before is still heard
		from = maxi(from, old.at)
	var swell := _bridge("swell", at, from, 0.0)
	swell.end = at
	swell.ramp(["mids"], from, _beat(), 0.4)
	made.append_array([tie, swell])
	_breath = {"old": old, "made": made, "line": t, "at": at, "tie": tie, "loud": loud}
	return t


## The longest one that begins two bars from now or later.
func _plan_build(now: int) -> void:
	_build = {}
	var some := track.of("build").duplicate()
	some.sort_custom(func(a: String, b: String) -> bool: return track.blocks[a].bars > track.blocks[b].bars)
	for name: String in some:
		var at := doors - int(track.blocks[name].bars * track.long)
		if at >= now + 2 * track.long:
			_build = {"name": name, "at": at}
			return


func _to_build(now: int) -> void:
	var at: int = _build.at if _build else doors
	if _build or not track.ties: # else the chord is held till then
		_feed(at, now)
	_breathe(now, at, 1.45, true)
	if _build:
		_breath.new = _add(_build.name, at, {}, true)
	_enter("build", at)


func _to_run() -> void:
	var old := _on(doors - 1)
	if old.end > doors and old.out == NEVER: # they have moved by a little, and it goes on
		_leave(old, doors, "mid", -1)
	_add(_opening("run"), doors, {}, true)
	_enter("run", doors)
	_runs = 1
	_build = {}


## Everybody is ready sooner, or the clocks have found out that they were wrong.
func _move(door: int, now: int) -> void:
	if absi(door - doors) <= SAME:
		return
	var by := door - doors
	_say(now, "doors moved by %.2f s, now in %.2f s" % [by / float(RATE), (door - now) / float(RATE)])
	if state == "run": # planned, but not heard yet
		_cut_after(doors)
		_enter("build", _newest().at)
	doors = door
	if state == "build":
		if _breath.has("new") and _breath.new.at <= now + _margin(): # it has begun
			if _breath.new.out < NEVER:
				_restore(_breath.new, [], now)
			if absi(by) < NUDGE:
				return
		elif _call_off_build(now) and state == "build":
			return
		_enter("pick", now)
	_plan_build(now)


## The way to the build, if one is on that has not come to it yet. The old block comes back; has it stopped already, a
## block of `to` begins where the build would have. True if it is that.
func _call_off_build(now: int, to := "pick") -> bool:
	var breath := _breath
	_breath = {}
	_build = {}
	if state != "build":
		return false
	state = "pick"
	if not breath or breath.at <= now + _margin():
		return false
	if breath.has("new"):
		_take_back(breath.new)
	if breath.line > now + _margin() + _beat():
		_restore(breath.old, breath.made, now)
		return false
	breath.old.end = mini(breath.old.end, breath.line)
	if to == "pick" and breath.tie.stems and doors < breath.at + 2 * track.long and doors <= breath.tie.end: # there is no more room than for holding on, and it can be held that long
		breath.tie.ramp(["mids"], _next_beat(now), maxi(_beat(), doors - _next_beat(now)), breath.loud)
		breath.tie.ramp(["mids"], doors, track.long, 0.0)
		breath.tie.out = doors + track.long
		breath.at = doors
		breath.erase("new")
		_breath = breath
		_enter("build", now)
		return true
	_opened_softly(_add(_choose(to, true), breath.at, {"low": 0.0, "tops": 0.0, "mids": 0.7}, true))
	_enter(to, breath.at)
	return true


# ---- another track

## Whether this is a new round with another track. It is then the one from here on.
func _changes(now: int) -> bool:
	if not _fresh:
		return false
	_fresh = false
	_cut_after(now + _margin()) # it may have been about to change by itself
	var next := tracks.for_round(track)
	if next == track:
		if _newest():
			_newest().last = false
		return false
	_take(next, now)
	return true


## Whether this track is on already, and not still the one before.
func _here(now: int) -> bool:
	return _on(_next_beat(now)).track == track


func _take(next: Tracks.Track, at: int) -> void:
	_taken = {"track": track, "past": past, "track_from": _track_from, "turns": _turns, "tune_at": _tune_at, "since_bare": _since_bare}
	track = next
	past = []
	_turns = {}
	_tune_at = -NEVER
	_since_bare = 0
	_track_from = at
	_stays = roundi(_rng.randf_range(STAYS[0], STAYS[1]) * RATE)
	_say(at, "TRACK " + track.name)


## The pick of a round with another track: the old one ends a phrase and is gone, then the new one begins on its own grid.
func _pick_other(now: int, before: Tracks.Track) -> void:
	var soon := _next_beat(now)
	var at := _best_grid(now, soon, track, before.long)
	if at < 0: # hardly any time: the old one goes at once, and the drop is all there is
		_hush(soon, GONE_IN)
		at = doors - maxi(0, (doors - soon - GONE_IN - 960) / track.long) * track.long
		_enter("pick", now)
		if at < doors:
			_add(_opening("pick"), at, {}, true)
		return
	var old := _on(at - before.long - 1)
	var bar := (at - before.long - old.at) / before.long
	_quit(_end_of_bar(old, bar, now), now, at)
	_add(_opening("pick"), at, {"tops": 0.4, "low": 0.55}, true).ramp(DRUMS, at, 2 * track.long, 1.0)
	_enter("pick", at)


func _pick_from_nothing(now: int) -> void:
	var soon := _soon(now)
	var bars := maxi(0, (doors - soon) / track.long)
	_enter("pick", now)
	_hush(now + _margin(), mini(GONE_IN, maxi(0, soon - now - _margin())))
	if bars > 0:
		_add(_opening("pick"), doors - bars * track.long, {}, true)
	else:
		doors = maxi(doors, soon)
		_add(_opening("run"), doors, {}, true)
		_enter("run", doors)
		_runs = 1


## A track leaves for good: at the end of a phrase, its chord held, and all of it gone by `gone`.
func _quit(line: Dictionary, now: int, gone: int) -> void:
	var t: int = line.at
	_cut_after(t)
	_leave(line.old, t, line.how, line.hush)
	_tie(line.old, t, now, 0.85, 0.0, 0.8)
	if _drive:
		_drive.ramp(["tops"], t, STEP_ASIDE, 0.0)
		_drive = null
	for s in plan:
		var from := maxi(t, _next_beat(now))
		s.ramp(s.stems, from, maxi(SHUT, gone - from - SHUT), 0.0)
		s.out = mini(s.out, gone)


## The track before was to have longer, but the new one begins at `at`.
func _gone_by(at: int, now: int) -> void:
	for s: Sound in plan.duplicate():
		if s.track == track or s.out <= at:
			continue
		if s.from >= at:
			_take_back(s)
			continue
		var from := maxi(_next_beat(now), at - s.track.long)
		s.ramp(s.stems, from, maxi(SHUT, at - from - SHUT), 0.0)
		s.out = at


## Everything goes from `t` on, and nothing is to come.
func _hush(t: int, fade: int) -> void:
	_cut_after(t)
	_drive = null
	for s: Sound in plan.duplicate():
		if s.from >= t:
			plan.erase(s)
		else:
			s.ramp(s.stems, t, fade, 0.0)
			s.out = mini(s.out, t + fade)
			s.end = mini(s.end, t + fade)


## What is on stops at `t`, which is now: nothing else can be done about it.
func _break_off(t: int) -> void:
	_cut_after(t)
	_drive = null
	for s: Sound in plan.duplicate():
		if s.from >= t:
			plan.erase(s)
			continue
		s.ramp(DRUMS, t, SHUT, 0.0)
		s.ramp(["mids", "tune"], t, SOFT, 0.0)
		s.out = mini(s.out, t + SOFT)
