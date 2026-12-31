extends Node3D
## What the heroes say in whole matches, and how often (main/talk.gd). Ten bots, ticked by hand, no network, no sound.
##   godot --headless --fixed-fps 60 --path . res://tests/main/talk_test.tscn -- [minutes=12] [seed=4] [map=city] [say] [heroes=azza,lejen: these are played]

const Game := preload("res://main/game.gd")
const Talk := preload("res://main/talk.gd")
const Player := preload("res://player/player.gd")
const Words := preload("res://ui/hero_words.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Heroes := preload("res://heroes/list.gd")
const MAP := preload("res://map/map.tscn")

class Counts: ## which abilities would be worth a word
	extends Talk
	var asked := {}
	func _skill(p: Player, sound: String) -> void:
		if SKILLS.has(sound):
			asked[sound] = asked.get(sound, 0) + 1
		super(p, sound)


var args := {minutes = "12", seed = "4", map = "city"}
var game: Game
var talk: Counts
var tick := 0
var passed := 0
var failed := 0
var said: Array = [] # {tick, crew, id, hero, line, kind, round, phase, left, match}
var matches := 0


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var map: Node3D = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.talk.free()
	game.talk = Counts.new()
	game.map = map
	game.seed_value = int(args.seed)
	game.map_wanted = args.map
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	talk = game.talk
	talk._rng.seed = int(args.seed)
	game.happened.connect(func(e: Dictionary) -> void: matches += int(e.type == "match_end"))
	talk.told.connect(func(crew: int, id: int, hero: String, line: String, kind: String) -> void:
		said.append({tick = tick, crew = crew, id = id, hero = hero, line = line, kind = kind, round = game.rules.round_number, phase = game.rules.phase, left = game.rules.time_left, match = matches})
		if args.has("say"):
			print("%6.1f crew %d r%d %s %5.1f  %s: %s" % [tick / 60.0, crew, game.rules.round_number, ["vote", "play", "result", "end"][game.rules.phase], game.rules.time_left, hero, Words.WORDS[hero][line]]))
	while tick < float(args.minutes) * 3600.0:
		for i in 60:
			tick += 1
			Session.server.tick(tick)
			game.tick(tick)
		if args.has("heroes") and game.rules.phase == RoundRules.Phase.PLAY:
			var all: Array = Session.players.values()
			for key: String in args.heroes.split(","):
				Session.set_hero(all.pop_front(), Heroes.find(key))
			args.erase("heroes")
		await get_tree().physics_frame
	_judge()
	_moments()
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(int(failed > 0))


## Everything that was said in those minutes.
func _judge() -> void:
	var over := 0
	var kinds := {}
	var talks := {} # [match, crew, talk] -> times
	var broken := 0
	var meetings := 0
	var play := 0
	for crew in 2:
		var own := said.filter(func(s: Dictionary) -> bool: return s.crew == crew)
		for i in own.size():
			var s: Dictionary = own[i]
			kinds[s.kind] = kinds.get(s.kind, 0) + 1
			if i and s.tick < own[i - 1].tick + Words.SECS[own[i - 1].hero][own[i - 1].line] * 60 - 2 and s.kind != "pick":
				over += 1
			if s.kind == "talk":
				var key := [s.match, crew, s.hero, s.line]
				talks[key] = talks.get(key, 0) + 1
				play += int(s.phase == RoundRules.Phase.PLAY)
				if [s.hero, s.line] in Words.FIRST:
					meetings += 1
					broken += int(s.round != 1 or s.phase != RoundRules.Phase.VOTE)
	var rounds := {}
	for s: Dictionary in said:
		rounds[[s.match, s.round]] = true
	print("  --    %.0f minutes, %d matches over, %d rounds: %d lines, %s" % [tick / 3600.0, matches, rounds.size(), said.size(), kinds])
	print("  --    a talk every %.0f s for each crew, %d of %d while they play" % [tick / 60.0 * 2 / maxi(1, talks.size()), play, talks.size()])
	print("  --    abilities: %s" % [talk.asked])
	check(said.size() > tick / 3600.0 * 8, "they speak")
	check(over == 0, "one at a time (%d over another)" % over)
	check(talks.size() > 0 and talks.values().max() == 1, "no crew has the same talk twice in a match")
	check(broken == 0, "meeting somebody (%d times) is before the first doors and never later" % meetings)
	check(play > 0, "two talk while they play")


## Single moments, pushed.
func _moments() -> void:
	var crew: Array = Session.players.values().filter(func(p: Player) -> bool: return p.crew == 0)
	for i in 5:
		Session.set_hero(crew[i], Heroes.find(["mender", "lejen", "moda", "anka", "ines"][i]))
	talk._watch(crew[2])
	crew[2].kit.memory[Minigun.STEAM] = 60
	talk._watch(crew[2])
	check(talk.asked.get("moda_overheat", 0) > 0, "Moda has a word for a gun that is too hot")
	var rules := game.rules
	# the match's first doors
	rules._start_vote()
	rules.round_number = 1
	rules.phase = RoundRules.Phase.VOTE
	rules.time_left = 30.0
	talk._crews = [Talk.Crew.new(), Talk.Crew.new()]
	for p: Player in crew:
		talk._locked[p.id] = p.hero.index
	talk._phase = [1, rules.phase]
	said.clear()
	var before := func(secs: float) -> void:
		for i in int(secs * 60):
			tick += 1
			rules.time_left -= 1.0 / 60.0
			game.now = tick
			talk._before(0, rules.time_left, rules.round_number == 1)
			talk._speak(0)
	before.call(24.0)
	var order := said.filter(func(s: Dictionary) -> bool: return s.kind in ["talk", "answer"]).map(func(s: Dictionary) -> String: return s.hero)
	check(order.slice(0, 5) == ["mender", "lejen", "mender", "lejen", "mender"], "Jubal meets Lejen before the first doors, all five lines %s" % [order])
	# a later round: not that one again, but another
	rules.round_number = 2
	rules.time_left = 20.0
	talk._crews[0] = Talk.Crew.new()
	talk._phase = [2, rules.phase]
	said.clear()
	before.call(13.0)
	check(said.size() >= 2 and said[0].kind == "talk" and said[0].left > 10.0 and not [said[0].hero, said[0].line] in Words.FIRST, "and in a later round two others talk, never that again %s" % [said.map(func(s: Dictionary) -> String: return s.hero + " " + s.line)])
	# while they play
	rules.phase = RoundRules.Phase.PLAY
	talk._phase = [2, rules.phase]
	talk._opened = tick - 6000
	var during := func(secs: float) -> void:
		for i in int(secs * 60):
			tick += 1
			game.now = tick
			talk._during(0) if tick % 30 == 0 else null
			talk._speak(0)
	for p: Player in crew:
		p.alive = true
		p.position = Vector3(-60, 1, crew.find(p))
	talk._crews[0] = Talk.Crew.new()
	talk._fought.clear()
	said.clear()
	during.call(12.0)
	check(said.size() >= 2 and said[0].kind == "talk", "in a quiet moment two who walk together talk %s" % [said.map(func(s: Dictionary) -> String: return s.hero + " " + s.line)])
	for p: Player in crew:
		talk._fought[p.id] = tick
	talk._crews[0] = Talk.Crew.new()
	said.clear()
	during.call(5.0)
	check(said.is_empty(), "nobody does for a while after a fight")
	talk._fought.clear()
	talk._crews[0] = Talk.Crew.new()
	var chat: Array = Words.CHATS.filter(func(c: Array) -> bool: return c.slice(0, 2) == ["ines", "talk2"])[0]
	talk._say_next(0, chat, 0, 0.0)
	during.call(0.5)
	talk._on_harmed(0, crew[4].id, 10.0)
	during.call(8.0)
	check(said.size() == 1, "and they stop when one of them is hurt %s" % [said.map(func(s: Dictionary) -> String: return s.hero + " " + s.line)])
