extends Node3D
## A server nobody touches: twenty matches in a row, ten places, people coming and going at random in
## every phase, choosing, not choosing, saying Again or nothing. Ticked by hand, no network; rounds are
## ended for them after a while so it fits in a few minutes.

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const MAP := preload("res://map/map.tscn")
const OVERTIME_LONGEST := 240.0 # seconds: a fight over the cart ends some time

var MATCHES := 20 # fewer: --matches=3
var SEED := 11 # another: --seed=12

var game: Game
var map: Node3D
var tick := 0
var passed := 0
var failed := 0
var rng := RandomNumberGenerator.new()

var next_id := 100
var people: Array[int] = []
var matches := 0
var rounds := 0
var joined := 0
var left_again := 0
var joins_in := {0: 0, 1: 0, 2: 0, 3: 0} # phase -> people who arrived then
var leaves_in := {0: 0, 1: 0, 2: 0, 3: 0}
var hurried := 0 # votes cut short because every person had chosen
var rematches := 0 # match ends cut short because every person said Again
var best_seen := {}
var wrong := {} # what -> times
var phase := -1
var phase_at := 0
var end_play_at := 0
var cut_vote_at := 0
var theft_until := 0 # while a cart theft is being staged
var thefts := 0
var overtimes := 0
var overtime_from := -1
var longest_overtime := 0.0
var most_things := 0
var wait_left := -1.0


func note(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		return
	failed += 1
	wrong[what] = wrong.get(what, 0) + 1
	if wrong[what] == 1:
		print("  FAIL  %s (match %d, round %d, tick %d)" % [what, matches + 1, rounds, tick])


func check(ok: bool, what: String) -> void:
	note(ok, what)
	if ok:
		print("  ok    " + what)

var match_at := 0
var moved_at_start := 0
var totals := {} # of all tables


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--matches="):
			MATCHES = int(a.split("=")[1])
		if a.begins_with("--seed="):
			SEED = int(a.split("=")[1])
	rng.seed = SEED
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = SEED
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	game.happened.connect(_on_event)
	var rules := game.rules
	var began := Time.get_ticks_msec()
	run(1)
	var limit := 60 * 60 * 90 # a match that never ends is a failure, not a hang
	var said := 0
	while matches < MATCHES and tick < limit:
		var before := rules.phase
		run(1)
		if rules.phase != phase:
			_new_phase(before)
		if tick % 30 == 0:
			_invariants() # before anyone comes or goes: a freed place is filled on the next tick
			_people_act()
		if matches > said:
			said = matches
			print("  match %d done: %d rounds so far, %d people now, %d s simulated, %d s real" %
					[matches, rounds, people.size(), tick / 60, (Time.get_ticks_msec() - began) / 1000])
	print("tables: ", totals)
	print("%d rounds; %d joined, %d left; arrived in phases %s, left in %s" % [rounds, joined, left_again, joins_in.values(), leaves_in.values()])
	check(matches == MATCHES, "%d matches in a row, nobody touching the server" % MATCHES)
	check(joins_in.values().all(func(n: int) -> bool: return n > 0) and leaves_in.values().all(func(n: int) -> bool: return n > 0),
			"people arrived and left in every phase")
	check(hurried > 0, "votes were cut short when every person had chosen (%d)" % hurried)
	check(rematches > 0, "match ends were cut short when every person said Again (%d)" % rematches)
	check(thefts > 0, "carts were stolen (%d)" % thefts)
	print("overtimes: %d, the longest %.0f s" % [overtimes, longest_overtime])
	check(best_seen.size() == 4, "the best numbers covered all four: %s" % [best_seen.keys()])
	check(wrong.is_empty(), "nothing went wrong on the way %s" % wrong)
	check(most_things < 120, "nothing piles up in the world (most things at once %d)" % most_things)
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


# ---- people

func _join() -> void:
	if people.size() >= 9:
		return
	next_id += 1
	game._on_peer(next_id) # a bot makes room
	var crews := [0, 0]
	for p: Player in Session.players.values():
		crews[p.crew] += 1
	var slot: int = Session._next_slot # taken and moved on as Session._add() does, or a bot gets the same one
	Session._next_slot = (slot + 1) % 256
	while Session.by_slot(Session._next_slot):
		Session._next_slot = (Session._next_slot + 1) % 256
	Session._added(next_id, slot, 0 if crews[0] <= crews[1] else 1, Vector3.ZERO, 0)
	people.append(next_id)
	joined += 1
	joins_in[game.rules.phase] += 1


func _leave(id: int) -> void:
	Session.remove_player(id)
	people.erase(id)
	left_again += 1
	leaves_in[game.rules.phase] += 1


## Twice a second. The first three matches and every seventh have nobody at all.
func _people_act() -> void:
	var rules := game.rules
	if matches < 3 or matches % 7 == 6:
		while people:
			_leave(people[0])
		return
	var crowd := matches % 5 == 4
	if rng.randf() < (0.3 if crowd else 0.05):
		_join()
	if people and rng.randf() < 0.03:
		_leave(people[rng.randi_range(0, people.size() - 1)])
	var keen := matches % 3 != 0 # in some matches nobody gets round to choosing
	for id in people:
		var p: Player = Session.players.get(id)
		match rules.phase:
			RoundRules.Phase.VOTE:
				if keen and rng.randf() < 0.3:
					game.picks.rules.request(id, rng.randi_range(0, 4), rng.randf() < 0.7, game.now)
				if keen and rng.randf() < 0.2:
					rules.cast_vote(id, p.crew, rng.randi_range(0, 2))
			RoundRules.Phase.MATCH_END:
				if rng.randf() < (0.4 if matches % 2 == 0 else 0.02):
					game.flow.again[id] = true


# ---- what must hold

func _new_phase(before: int) -> void:
	var rules := game.rules
	var seconds := (tick - phase_at) / 60.0
	match before:
		RoundRules.Phase.VOTE:
			if rules.phase == RoundRules.Phase.PLAY and game.flow.everyone_chose() and seconds < Tuning.VOTE_TIME_LATER - 1.0 and cut_vote_at == 0:
				hurried += 1
		RoundRules.Phase.MATCH_END:
			if seconds < Tuning.MATCH_END_TIME - 1.0:
				rematches += 1
	phase = rules.phase
	phase_at = tick
	if phase == RoundRules.Phase.PLAY:
		rounds += 1
		end_play_at = tick + rng.randi_range(6, 40) * 60
		theft_until = 0
		if rounds % 4 == 1: # in some rounds the cart is taken and then stolen
			rules.debug_set_cart(rng.randi_range(0, 1), 0.5)
			theft_until = tick + int(Tuning.STEAL_TIME * 60) + 90
			end_play_at = theft_until + 60
	elif phase == RoundRules.Phase.VOTE:
		# some votes run their full time, the others are skipped through
		cut_vote_at = tick + rng.randi_range(2, 8) * 60 if rng.randf() < 0.5 else 0
	elif phase == RoundRules.Phase.MATCH_END:
		var s: Dictionary = game._state_for(0)
		note(s.has("best") and s.has("again") and s.people == people.size(), "the match end carries its numbers")
		for e: Dictionary in s.get("best", []):
			best_seen[e.key] = true
			note(e.value > 0 and Session.players.has(e.id) and e.name != "" and e.hero != "", "a best number names someone here %s" % e)


func _on_event(e: Dictionary) -> void:
	if e.type == "match_start":
		matches += 1
		match_at = tick
		moved_at_start = left_again + joined
	elif e.type == "match_end":
		var rows: Array = e.get("table", [])
		note(rows.size() == Session.players.size() and rows == game.flow.table and rows.all(func(r: Dictionary) -> bool: return r.name != "" and r.hero != "" and r.items.size() == 4),
				"the table has everyone in it, with a hero, a name and four places for items")
		var sums := [{}, {}]
		for r: Dictionary in rows:
			for key: String in game.flow.COLUMNS:
				note(r[key] >= 0, "no number is below nothing: %s" % key)
				sums[r.crew][key] = sums[r.crew].get(key, 0) + r[key]
			note(r.cart <= (tick - match_at) / 60.0 + 1.0, "nobody was longer at the cart than the match")
		for crew in 2: # (some left and took their numbers with them; a fall is nobody's kill)
			if left_again + joined == moved_at_start:
				note(sums[crew].kills <= sums[1 - crew].deaths, "one crew's kills are not more than the other's deaths")
				note(absf(sums[crew].damage - sums[1 - crew].taken) <= maxf(12.0, sums[1 - crew].taken * 0.02), "what one crew dealt is what the other took: %d, %d" % [sums[crew].damage, sums[1 - crew].taken])
		for key: String in game.flow.COLUMNS:
			totals[key] = totals.get(key, 0) + sums[0].get(key, 0) + sums[1].get(key, 0)
	elif e.type == "stolen":
		thefts += 1
		theft_until = 0


func _invariants() -> void:
	var rules := game.rules
	var ids := Session.players.keys()
	ids.sort()
	var crews := [0, 0]
	for p: Player in Session.players.values():
		crews[p.crew] += 1
	note(ids.size() == 10 and crews == [5, 5], "ten places, five a side")
	var slots := {}
	for p: Player in Session.players.values():
		slots[p.slot] = true
	note(slots.size() == Session.players.size(), "everyone has a slot of their own")
	for pair: Array in [["roster", game.roster], ["picks", game.picks.rules.picks], ["seats", Session.server._seats]]:
		var other: Array = pair[1].keys()
		other.sort()
		note(other == ids, "the %s holds exactly the players" % pair[0])
	var bots: Array = ids.filter(func(id: int) -> bool: return id < 0)
	var brains := game.bots.brains.keys()
	brains.sort()
	note(bots == brains, "every bot has a brain and no brain is left over")
	var shut := rules.phase == RoundRules.Phase.VOTE
	note(Session.server.veil.on == shut and map.doors_open != shut, "doors and veil follow the vote")
	var longest: float = [Tuning.VOTE_TIME, 60.0, Tuning.RESULT_TIME, Tuning.MATCH_END_TIME][rules.phase]
	if rules.overtime: # the clock ran out on its own with the holders at their cart: the round runs on
		if overtime_from < 0:
			overtimes += 1
			overtime_from = tick
		longest_overtime = maxf(longest_overtime, (tick - overtime_from) / 60.0)
		longest += OVERTIME_LONGEST
	else:
		overtime_from = -1
	note((tick - phase_at) / 60.0 <= longest + 1.0, "no phase overstays (%s)" % rules.phase)
	most_things = maxi(most_things, Session.things.all.size())
	for crew in 2:
		var held := {}
		var twice := false
		for p: Player in Session.players.values():
			var pick: Dictionary = game.picks.rules.picks.get(p.id, {})
			if p.crew == crew and pick.get("locked", false):
				twice = twice or held.has(pick.hero)
				held[pick.hero] = true
		note(not twice, "no hero locked twice in a crew")


func run(ticks: int) -> void:
	for i in ticks:
		tick += 1
		var rules := game.rules
		if rules.phase == RoundRules.Phase.PLAY and end_play_at and tick >= end_play_at:
			end_play_at = 0
			var roll := rng.randf()
			if roll < 0.7:
				rules._end_round(rng.randi_range(0, 1), Tuning.POINTS_DELIVERED, "delivered")
			elif roll < 0.85:
				rules._end_round(rng.randi_range(0, 1), 1, "time")
			else:
				rules.time_left = 0.05 # the clock runs out on its own
		elif rules.phase == RoundRules.Phase.VOTE and cut_vote_at and tick >= cut_vote_at:
			rules.time_left = minf(rules.time_left, 1.0)
		var was := rules.phase
		if rules.phase == RoundRules.Phase.PLAY and tick < theft_until and rules.holder >= 0:
			_stage_theft()
		Session.server.tick(tick)
		game.tick(tick)
		if was == RoundRules.Phase.VOTE and rules.phase == RoundRules.Phase.PLAY:
			_doors_opened()


## The holders are kept at home and one of the others stands at the cart, until it is theirs.
func _stage_theft() -> void:
	var rules := game.rules
	var holder := rules.holder
	var thief: Player
	for p: Player in Session.players.values():
		if p.crew == holder:
			p.place(MapData.base_spawns(holder)[p.slot % 5], p.yaw)
		elif not thief and p.alive:
			thief = p
	if thief:
		thief.place(rules.cart_pos + Vector3(0, 0.05, 3.0), thief.yaw)


## The first moment of play: everyone whole, one of each hero in each crew, nothing left from the base.
func _doors_opened() -> void:
	var whole := true
	var heroes := [{}, {}]
	for p: Player in Session.players.values():
		whole = whole and p.alive and p.health >= p.hero.health
		heroes[p.crew][p.hero.key] = true
	note(whole, "everyone starts a round alive and whole")
	note(heroes[0].size() == 5 and heroes[1].size() == 5, "each crew starts with five different heroes %s" % [[heroes[0].keys(), heroes[1].keys()]])
