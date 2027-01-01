extends "res://tests/main/shots.gd"
## Champ select and the screen with all ten, photographed with choices set by hand. Needs a window:
##   tests/motion/window.sh 120 <log> --audio-driver Dummy res://tests/look/champ_shots.tscn -- --out=<folder>
##   [--height=720] [--wide=2560] [--map=ring] [--only=pick,skins,late,gather] [--crews=2] [--nolevels]
## --only=frames prints the longest frame after each hero is clicked, three times round: nothing is photographed.

const Locker := preload("res://main/locker.gd")
const Skins := preload("res://main/skins.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const HEROES := ["ines", "korda", "moda", "sella", "mender"]
## --crews -> yours (without you), theirs, and you
const CREWS := {
	"1": [["sunday", "reva", "lejen", "mender"], ["moda", "bali", "korda", "azza", "morra"], "ines"],
	"2": [["anka", "sella", "koshen", "azza"], ["ines", "merjensy", "reva", "lejen", "sunday"], "merjensy"],
}
## What the bots of each line-up have on, [outfit, weapon], yours and theirs: skins are worn part by part.
const WORN := {
	"1": [{}, {}],
	"2": [{"sella": ["rain", ""]}, {"ines": ["winter", ""], "merjensy": ["white", ""]}],
}
## --only=skins: [hero, outfit, weapon] as champ select shows them.
const TRIED := [["ines", "winter", ""], ["ines", "", "winter"], ["merjensy", "white", ""], ["merjensy", "", "white"],
		["sella", "rain", ""], ["sella", "", "rain"]]

var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if not args.has("height"):
		args.height = "1080"
	super()
	var high := int(args.height)
	var wide := int(args.get("wide", str(high * 16 / 9)))
	screen.size = Vector2i(wide, high)
	screen.size_2d_override = Vector2i(roundi(1080.0 * wide / high), 1080)
	folder = str(args.out).path_join("")


func _run() -> void:
	main.options.loading = "1"
	main.ui.loading.quick = false
	await _wait(1.0)
	DirAccess.make_dir_recursive_absolute(folder)
	var only: PackedStringArray = str(args.get("only", "pick,late,gather")).split(",")
	main.game.locker.on = not args.has("nolevels") # as for somebody who plays without grapple
	var tag := "" if args.height == "1080" and not args.has("wide") else "-%dx%d" % [screen.size.x, screen.size.y]
	if args.has("nolevels"):
		tag += "-nolevels"
	main.ui.play(8861, "127.0.0.1")
	await _until(func() -> bool: return Session.local != null and main.ui._vote.visible, 30.0)
	var me: Player = Session.local
	var game: Node = main.game
	var rules: RoundRules = game.rules
	for one: Array in Skins.prizes():
		game.locker.won[Locker.name_of(one[0], one[1], one[2])] = true
	game.locker.wear("ines", "outfit", "winter")
	if args.get("crews", "1") == "2":
		game.locker.wear("merjensy", "weapon", "white")
	_rename(false)
	await _wait(0.3)
	rules.time_left = 44.9
	_mates(0)
	if "pick" in only:
		for key: String in HEROES:
			main.ui.look_at_hero(Heroes.find(key))
			await _settle()
			rules.time_left = 44.9
			await _wait(0.2)
			await _save("pick-%s-nobody%s" % [key, tag])
		_mates(2)
		_foes(2)
		main.ui.look_at_hero(Heroes.find("ines"))
		await _settle()
		await _save("pick-ines-half%s" % tag)
		PadMenu.keys = true
		main.ui._vote.doors[Heroes.find("anka")].grab_focus()
		await _wait(0.3)
		await _save("pick-focus%s" % tag)
		screen.gui_release_focus()
		PadMenu.keys = false
		main.ui.lock_hero(Heroes.find("ines"))
		_mates(4)
		_foes(5)
		await _wait(0.5)
		await _save("pick-ines-locked%s" % tag)
	if "skins" in only:
		for one: Array in TRIED:
			main.ui.look_at_hero(Heroes.find(one[0]))
			await _wait(0.2)
			main.ui._vote.choose_skin("outfit", one[1])
			main.ui._vote.choose_skin("weapon", one[2])
			await _settle()
			rules.time_left = 44.9
			await _wait(0.2)
			await _save("skin-%s-%s-%s%s" % [one[0], one[1] if one[1] else "own", one[2] if one[2] else "own", tag])
	if "frames" in only:
		await _frames()
	if "gather" in only:
		await _gather(tag)
	if "late" in only:
		await _late(tag)
	get_tree().quit()


## Through every hero, a click after another, as somebody in a hurry does.
func _frames() -> void:
	# --soon: at once, while their models are still being read
	if not args.has("soon"):
		await _wait(3.0)
	var idle := 0.0
	var last := Time.get_ticks_usec()
	for i in 200:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		idle = maxf(idle, now - last)
		last = now
	print("frames: nothing clicked, longest %.0f ms" % (idle / 1000.0))
	for round_of in 3:
		var longest := 0.0
		var slowest := ""
		var waited := 0.0
		for i in Heroes.list().size():
			main.ui.look_at_hero(i)
			var before := Time.get_ticks_usec()
			var since := before
			var there := 0.0
			while Time.get_ticks_usec() - since < 350000 or not main.ui._vote.figure.there():
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				if now - before > longest:
					longest = now - before
					slowest = Heroes.list()[i].key
				before = now
				if there == 0.0 and main.ui._vote.figure.there():
					there = now - since
				if now - since > 8000000:
					break
			waited = maxf(waited, there)
		print("frames: round %d, longest frame %.0f ms (%s), longest wait for a figure %.0f ms" % [round_of + 1, longest / 1000.0, slowest, waited / 1000.0])


## The figure asked for is standing there.
func _settle() -> void:
	await _wait(0.2)
	await _until(func() -> bool: return main.ui._vote.figure.there(), 10.0)
	await _wait(0.4)


## The crew mates in the pictures, the first `locked` of them locked.
func _mates(locked: int) -> void:
	var picks: RefCounted = main.game.picks.rules
	var mates := _others(Session.local.crew)
	var want: Array = CREWS[args.get("crews", "1")][0]
	for i in mates.size():
		picks.picks[mates[i].id].merge({"hero": Heroes.find(want[i]), "locked": i < locked, "at": 1 << 40}, true)
		var on: Array = WORN[args.get("crews", "1")][0].get(want[i], ["", ""])
		picks.picks[mates[i].id].merge({"outfit": on[0], "weapon": on[1]}, true)
	picks.revision += 1


func _foes(locked: int) -> void:
	var picks: RefCounted = main.game.picks.rules
	var foes := _others(1 - Session.local.crew)
	var want: Array = CREWS[args.get("crews", "1")][1]
	for i in foes.size():
		picks.picks[foes[i].id].merge({"hero": Heroes.find(want[i]), "locked": i < locked, "at": 1 << 40}, true)
		var on: Array = WORN[args.get("crews", "1")][1].get(want[i], ["", ""])
		picks.picks[foes[i].id].merge({"outfit": on[0], "weapon": on[1]}, true)
	picks.revision += 1


func _gather(tag: String) -> void:
	var game: Node = main.game
	var you: String = CREWS[args.get("crews", "1")][2]
	tag = "-crews%s%s" % [args.get("crews", "1"), tag]
	if game.state.phase == RoundRules.Phase.PICK and not game.picks.locked(Session.local.id):
		main.ui.lock_hero(Heroes.find(you))
		_mates(4)
		_foes(5)
	await _until(func() -> bool: return game.state.phase == RoundRules.Phase.GATHER and main.ui.loading.up, 12.0)
	var since := Time.get_ticks_msec()
	for at: float in [0.5, 1.5, 4.0]:
		await _until(func() -> bool: return Time.get_ticks_msec() - since > at * 1000.0, 20.0)
		await _save("gather-%.1fs%s" % [at, tag])


## Somebody who joins behind the doors: their hero is not locked yet.
func _late(tag: String) -> void:
	var game: Node = main.game
	var me: Player = Session.local
	if game.state.phase == RoundRules.Phase.PICK:
		main.ui.lock_hero(Heroes.find("ines"))
		_mates(4)
		_foes(5)
	await _until(func() -> bool: return game.state.phase == RoundRules.Phase.VOTE, 70.0)
	game.rules.debug_skip_vote()
	await _until(func() -> bool: return game.state.phase == RoundRules.Phase.PLAY, 10.0)
	var picks: RefCounted = game.picks.rules
	picks.picks[me.id].merge({"locked": false, "until": game.now + 20 * 60, "hero": Heroes.find("sella")}, true)
	picks.revision += 1
	await _wait(0.5)
	main.ui.look_at_hero(Heroes.find("sella"))
	await _settle()
	await _save("late-sella%s" % tag)
