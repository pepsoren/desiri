extends Node
## What the heroes say and when, from the server's choice (main/talk.gd) to the voice (ui/hero_voices.gd): the real game with ten of them, pushed from moment to moment. No screen, no sound card.
##   godot --headless --audio-driver Dummy --path . res://tests/sound/heroes_test.tscn

const MAIN := preload("res://main/main.tscn")
const Sound := preload("res://ui/sound.gd")
const Voices := preload("res://ui/hero_voices.gd")
const Talk := preload("res://main/talk.gd")
const Words := preload("res://ui/hero_words.gd")
const Heroes := preload("res://heroes/list.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")

var main: Node3D
var me: Player
var voices: Voices
var talk: Talk
var rules: RoundRules
var said := [] # [hero, line, whether of my crew]
var failed := 0
var passed := 0
var overlaps := 0


func _ready() -> void:
	Sound.forced = true
	Engine.max_fps = 90
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "test": "1", "host": "1", "port": str(9000 + OS.get_process_id() % 900), "hero": "moda"}
	add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _process(_dt: float) -> void:
	if voices and voices._small.filter(func(v: Node) -> bool: return v.playing).size() > 1:
		overlaps += 1


func _hold_still() -> void:
	for p: Player in Session.players.values():
		if p.has_meta("stay"):
			p.position = p.get_meta("stay")
			p.velocity = Vector3.ZERO


## A quiet moment, in which nothing has been said for a long time.
func _fresh() -> void:
	talk._when.clear()
	talk._crews = [Talk.Crew.new(), Talk.Crew.new()]
	voices._waiting.clear()
	voices._speaking = null
	voices._loud_until = 0.0
	for v: Node in voices._small + voices._big:
		v.stop()
	main.ui.announcer.clear()
	await get_tree().process_frame
	said.clear()


## `call` until the line comes: chance decides whether they feel like it.
func _until(line: Variant, call: Callable, tries := 12, wait := 1.0) -> bool:
	for i in tries:
		await _fresh()
		call.call()
		var end := Time.get_ticks_msec() + int(wait * 1000)
		while Time.get_ticks_msec() < end:
			await get_tree().process_frame
			if said.any(func(s: Array) -> bool: return s[1] in (line if line is Array else [line])):
				return true
	return false


func _run() -> void:
	while not Session.local or main.game.state.is_empty() or Session.players.size() < 10:
		await get_tree().process_frame
	me = Session.local
	voices = main.ui.voices
	talk = main.game.talk
	rules = main.game.rules
	voices.said.connect(func(p: Player, line: String, text: String) -> void:
		said.append([p.hero.key, line, p.crew == me.crew, text]))
	var lines: Array = Words.WORDS.moda.keys()
	lines = lines.filter(func(l: String) -> bool: return not (l.ends_with("2") and l != "kill2" and l != "skill2" and l != "start2" and l != "pick2" or l.begins_with("answer") or l.begins_with("more") or l.begins_with("talk") and l != "talk"))
	var gone := []
	for hero: String in Words.WORDS:
		for line: String in Words.WORDS[hero]:
			if not voices._streams.has(hero + "_" + line):
				gone.append(hero + "_" + line)
		for line: String in lines:
			if not Words.WORDS[hero].get(line) or not voices._streams.has(hero + "_" + line):
				gone.append(hero + "_" + line)
	check(gone.is_empty() and Words.WORDS.size() == Heroes.all().size() - 1 and lines.size() == 20, "every hero has every line, written and recorded %s" % [gone])
	check(Heroes.all().all(func(h: RefCounted) -> bool: return h.index == 0 or Words.WORDS.has(h.key)), "nobody is without a voice")

	for c: Array in Words.CHATS:
		for i in range(0, c.size(), 2):
			if not Words.WORDS[c[i]].has(c[i + 1]) or i > 0 and c[i] == c[i - 2]:
				gone.append(c)
	check(gone.is_empty() and Words.CHATS.size() >= 16, "every chat has all its lines %s" % [gone])

	# before the doors
	await _fresh()
	rules.time_left = 10.0
	await _wait(3.5)
	check(said.size() >= 1 and said[0][1] in ["start1", "start2", "talk"] and said[0][2], "one of my crew speaks before the doors %s" % [said])
	rules.debug_skip_vote()
	await _wait(1.0)
	get_tree().physics_frame.connect(_hold_still)
	for p: Player in Session.players.values():
		p.brain = func(_p: Player, _c: Command) -> void: pass
	var n := 0
	for p: Player in Session.players.values():
		p.set_meta("stay", Vector3(-62 if p.crew == me.crew else 62, 0, -6 + 3 * (n % 5)))
		n += 1
	await _wait(0.5)

	# two who know each other
	var crew: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew)
	var worn := crew.map(func(p: Player) -> int: return p.hero.index)
	for i in 5:
		Session.set_hero(crew[i], Heroes.find(["moda", "anka", "ines", "korda", "merjensy"][i]))
	await _wait(0.3)
	await _fresh()
	_say("korda", "talk2")
	await _wait(6.5)
	check(said.map(func(s: Array) -> Array: return s.slice(0, 2)) == [["korda", "talk2"], ["merjensy", "answer1"]], "one says it and the other answers %s" % [said])
	await _fresh()
	_say("ines", "talk2")
	await _wait(9.0)
	check(said.map(func(s: Array) -> Array: return s.slice(0, 2)) == [["ines", "talk2"], ["anka", "answer1"], ["ines", "more1"]], "and the first has the last word %s" % [said])
	Session.set_hero(crew[0], Heroes.find("mender"))
	Session.set_hero(crew[1], Heroes.find("lejen"))
	await _fresh()
	_say("mender", "talk3")
	await _wait(21.0)
	check(said.map(func(s: Array) -> String: return s[0]) == ["mender", "lejen", "mender", "lejen", "mender"], "Jubal meets Lejen, five lines in turn %s" % [said])
	for i in 5:
		Session.set_hero(crew[i], worn[i])
		crew[i].kit.reset()
	await _wait(0.6)

	# ultimates: everyone's, at once, over anything
	var mates: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == me.crew and p != me)
	var foes: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew != me.crew)
	for who: Array in [[me, "ult"]] + mates.map(func(p: Player) -> Array: return [p, "ult"]) + foes.map(func(p: Player) -> Array: return [p, "ult_foe"]):
		await _fresh()
		var p: Player = who[0]
		if p.hero.key == "anka": # hers is pressed lying there
			p.kit.charge = 999999
			await _wait(0.1)
			Session.server.damage(p, 9999, (foes if p.crew == me.crew else mates)[0].id)
			await _wait(0.6)
			said.clear()
		_act(p)
		var t := 0.0
		while said.is_empty() and t < 0.7: # half a second for a slow machine
			await _wait(0.05)
			t += 0.05
		check(said.size() == 1 and said[0][0] == p.hero.key and said[0][1] == who[1], "%s, %s: %s at once %s" % ["you" if p == me else "mate" if p.crew == me.crew else "enemy", p.hero.key, who[1], [said, p.alive, p.kit.phase, p.kit.charge, p.position]])
	await _fresh()
	voices.shout(foes[1])
	Session.server.damage(foes[1], 5000, me.id)
	await _wait(0.8)
	check(voices._big.any(func(v: AudioStreamPlayer) -> bool: return v.playing), "and it is said to the end though they fall")
	await _fresh()
	voices.shout(mates[0])
	voices.shout(foes[2])
	voices.shout(mates[1])
	check(voices._big.filter(func(v: AudioStreamPlayer) -> bool: return v.playing and v.volume_db < -3.0).size() == 2, "an enemy's comes before those of my crew")
	await _fresh()
	talk.want(me, "cart")
	await _wait(0.2)
	voices.shout(foes[2])
	await _wait(0.3)
	check(said.size() == 2 and voices._duck < -3.0, "small talk steps back for it")
	await _fresh()
	voices.shout(foes[2])
	main.ui.announcer.say("theirs", 0.2)
	await _wait(1.0)
	check(main.ui.announcer._speaking == "", "the announcer waits for it")
	await _wait(4.5)
	check(main.ui.announcer._said.has("theirs"), "and still says what is true after it")

	# what is seldom said, until it is
	check(await _until(["kill1", "kill2", "kill3"], func() -> void: Session.player_died.emit(foes[3].id, me.id)), "a kill of yours")
	var last: String = said[0][1]
	check(await _until(["kill1", "kill2", "kill3"], func() -> void: Session.player_died.emit(foes[3].id, me.id)) and said[0][1] != last, "and never the same words twice running")
	await _fresh()
	for i in 12:
		Session.player_died.emit(me.id, foes[3].id)
		talk._skill(foes[4], "ring_windup")
	await _wait(0.8)
	check(not said.any(func(x: Array) -> bool: return x[0] == foes[3].hero.key and x[1].begins_with("kill") or x[0] == foes[4].hero.key and x[1].begins_with("skill")), "an enemy keeps quiet about kills and abilities %s" % [said]) # two of my own crew may be talking
	for sound: String in Talk.SKILLS:
		check(main.ui.sound.has(sound), "there is a sound %s to speak on" % sound)
	check(await _until("skill1", func() -> void: talk._skill(me, "moda_wall_up")), "an ability")
	var was_hero := me.hero
	me.hero = Heroes.all()[Heroes.find("lejen")]
	var ways := {}
	for i in 40:
		var way: String = talk._another("lejen", "skill", ["skill2", "skill2b", "skill2c"])
		if way == talk._last.get(["lejen", "skill"], ""):
			check(false, "never the same one twice")
		talk._last[["lejen", "skill"]] = way
		ways[way] = true
	check(ways.size() == 3, "Lejen has three ways to begin the walk %s" % [ways.keys()])
	check(await _until("skill3", func() -> void: talk._skill(me, "lejen_walk_end")), "and a word when it is over")
	me.hero = was_hero
	check(await _until("low", func() -> void: _health(me, 0.2)), "nearly dead")
	_health(me, 1.0)
	await _wait(0.2)
	mates[1].hero = Heroes.all()[Heroes.find("morra")]
	check(await _until("healed", func() -> void:
		_health(me, 0.8)
		for i in 10:
			Session.server.healed.emit({healer = mates[1].id, target = me.id, amount = 8.0})), "mended by a friend")
	check(await _until(["back", "back2"], func() -> void:
		Session.server.damage(me, 5000, foes[4].id)
		await _wait(0.2)
		Session.server.respawn(me), 12, 2.5), "back on their feet")
	check(await _until(["pick1", "pick2"], func() -> void:
		talk._locked.erase(me.id)
		talk._picks = -1
		main.game.picks.rules.picks[me.id].locked = true, 1), "a hero is taken")

	# the round
	check(await _until("cart", func() -> void: main.game.happened.emit({"type": "captured", "crew": me.crew}), 2, 5.0), "we have the cart, after the announcer")
	check(await _until("steal", func() -> void: main.game.happened.emit({"type": "stolen", "crew": me.crew}), 2, 5.0), "we stole it")
	await _fresh()
	main.game.happened.emit({"type": "captured", "crew": 1 - me.crew})
	await _wait(4.0)
	check(said.is_empty(), "nobody cheers for theirs %s" % [said])
	check(await _until(["won", "won2"], func() -> void: main.game.happened.emit({"type": "round_end", "winner": me.crew, "reason": "delivered"}), 2, 6.0), "round won")
	check(await _until(["lost", "lost2"], func() -> void: main.game.happened.emit({"type": "round_end", "winner": 1 - me.crew, "reason": "delivered"}), 2, 6.0), "round lost")
	check(await _until("match", func() -> void: main.game.happened.emit({"type": "match_end", "winner": me.crew}), 2, 8.0), "match won")
	check(overlaps == 0, "small talk is one at a time")
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(int(failed > 0))


## Two of my crew talk: it begins with that line.
func _say(hero: String, line: String) -> void:
	talk._say_next(me.crew, Words.CHATS.filter(func(c: Array) -> bool: return c[0] == hero and c[1] == line)[0], 0, 0.0)


func _health(p: Player, share: float) -> void:
	p.health = int(p.max_health() * share)


## Their ultimate, for real: loaded, and the key pressed.
func _act(p: Player) -> void:
	p.kit.charge = p.hero.charge
	p.brain = func(who: Player, c: Command) -> void:
		c.yaw = 0.0
		c.pitch = -0.5
		# Koshen's is aimed while the key is down and starts when it is let go
		c.buttons = Command.ULTIMATE if who.kit.charge >= who.hero.charge and (who._tick % 8 < 4 or not who.hero.abilities[5].on_release) else 0