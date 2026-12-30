extends "res://tests/main/bots_test.gd"
## Whole matches with ten bots, ticked by hand, measured for how they play: how many come to a fight, who dies
## alone, what is used and what it does, who stands about, what it costs. Started by watch.py, which reads RESULT.
##   --level=normal or --level=easy:hard (blue:red)   --track=FILE  where everybody was, for path pictures
##   --views=FILE  where everybody looks, every tick
##   --cart=1  13 s into every round one crew, in turn, gets the cart
##   --map=hill  the other map
##   --people=N  N of blue are the scripted average person of person.gd: other heroes every minute, each as often

const Kit := preload("res://abilities/kit.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const BotsBase := preload("res://bots/bots.gd")

const NEAR := 15.0 # metres: together
const AGAINST := 20.0 # metres: against them
const REST := 360 # ticks without dealing or taking damage until the next is a new fight


class Server extends "res://net/server_side.gd":
	var watcher: Node

	func damage(p: Node, amount: int, by := 0, area := false, weapon := false, at_most := INF) -> float:
		var was: int = p.health
		var taken := super.damage(p, amount, by, area, weapon, at_most)
		if p.health < was:
			watcher.hurt(p, was - p.health, by, amount)
		return taken


class Bots extends "res://bots/bots.gd":
	var usec := 0

	func step(rules: RoundRules, tick: int) -> void:
		var from := Time.get_ticks_usec()
		super.step(rules, tick)
		usec += Time.get_ticks_usec() - from


var w := {uses = {}, met = {}, damage = {}, kills = {}, deaths = {}, alive = {}, healed = {}, fights = 0, fight_own = 0, fight_foes = 0,
	fight_under = 0, alone = 0, all_deaths = 0, cover_damage = 0, open_damage = 0, idle = 0.0, idle_where = "", idle_times = 0, idle_seconds = 0.0,
	bot_usec = 0.0, bot_worst = 0, shots = 0, shot_hits = 0, ring_stops = 0, tolled = 0, caught = 0, saved = 0.0, bells = 0, focus = [0, 0, 0, 0, 0, 0],
	round_wins = [0, 0], person_kills = 0, person_won = {}, person_lost = {}, person_deaths = 0, person_damage = 0, crew_kills = [0, 0], lives_seconds = 0.0, capture_at = [],
	reasons = {}, idle_jobs = {}, room_wait = 0.0, idle_hurt = 0.0, play = 0.0, slow_thoughts = 0, worst_who = "", still = {}, still_times = {}, still_long = []}
## The pace of it: samples in seconds, and the seconds of all players by what they were spent on.
var pace := {ttk = [], contact = [], fights = [], fight_deaths = [], lulls = [], spent = {fight = 0.0, quiet = 0.0, dead = 0.0}, objective = 0.0,
	held = {}, rounds = [], first_blood = [0, 0], scrap = [], ult = {}, ult_wait = {}, ult_kills = {}}
var _pain := {} # victim -> [tick the pain began, last tick, killer's hits]
var _out := {} # id -> tick they could first walk out
var _clash := [0, 0, 0] # began, last blow, deaths in it
var _round_ticks := 0
var _blood := -1 # crew with the first kill of the round
var _ult_at := {} # id -> tick of the last one
var _brain_usec := 0
var _worst := 0
var _last_fight := {} # id -> tick
var _hits := {} # victim id -> {attacker id: tick}
var _spot := {} # id -> [place, tick it began to count, tick]
var _slow := {}
var _caught := {}
var _acts := {}
var _track := []
var _views: FileAccess
var _track_events := []
var _rounds_seen := 0
var people := {} # id -> its brain


func _ready() -> void:
	await super._ready()
	var server := Server.new(Session)
	server.watcher = self
	server.judged.connect(_on_shot)
	server.acted.connect(_on_acted)
	server.healed.connect(func(i: Dictionary) -> void:
		var p: Player = Session.players.get(i.healer)
		if p and i.healer != i.target:
			w.healed[p.hero.key] = w.healed.get(p.hero.key, 0.0) + i.amount)
	Session.server = server
	game.bots = Bots.new(Session, game.map.get_world_3d().direct_space_state, int(args.seed))
	if args.has("level"):
		var names: PackedStringArray = args.level.split(":")
		game.set("bot_level", names[0])
		if game.bots.has_method("set_level"):
			game.bots.set_level(names[0], 0)
			game.bots.set_level(names[-1], 1)
	Session.player_died.connect(_on_died)
	Session.player_added.connect(_wrap)


## Times what every bot thinks, and lets a person play some of blue.
func _wrap(p: Player) -> void:
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var think := p.brain
	if p.crew == 0 and int(args.get("people", "0")) > 0:
		var person: RefCounted = load("res://tests/bots/person.gd").new()
		person.setup(game.bots.brains[p.id], int(args.seed) * 100 + p.slot)
		people[p.id] = person
		var bot := think
		think = func(q: Player, c: RefCounted) -> void: (person.think if _person(q.id) else bot).call(q, c)
	p.brain = func(q: Player, c: RefCounted) -> void:
		var from := Time.get_ticks_usec()
		think.call(q, c)
		var took := Time.get_ticks_usec() - from
		_brain_usec += took
		if took > 5000:
			w.slow_thoughts += 1
		if took > _worst:
			_worst = took
			w.worst_who = "%s %s at tick %d" % [q.hero.key, game.bots.brains[q.id].crew_job if game.bots.brains.has(q.id) else "", tick]


## Whether a person plays them now.
func _person(id: int) -> bool:
	return people.has(id) and posmod(Session.players[id].hero.index * 2 + int(args.seed) + tick / 3600, 5) < int(args.people)


func _playing() -> bool:
	return game.rules.phase == RoundRules.Phase.PLAY


func _count(crew: int, at: Vector3, within: float) -> int:
	var n := 0
	for q: Player in Session.players.values():
		n += int(q.crew == crew and q.alive and q.global_position.distance_to(at) <= within)
	return n


func hurt(p: Player, told: int, by: int, amount: int) -> void:
	var k: Player = Session.players.get(by)
	if not k or not _playing():
		return
	var key: String = k.hero.key
	w.damage[key] = w.damage.get(key, 0) + told
	if _person(by):
		w.person_damage += told
	if key == "ines" and amount == 40:
		w.met.recall = w.met.get("recall", 0) + 1
	for q: Player in [p, k]:
		if tick - _last_fight.get(q.id, -9999) > REST:
			w.fights += 1
			var own := _count(q.crew, q.global_position, NEAR)
			var foes := _count(1 - q.crew, q.global_position, AGAINST)
			w.fight_own += own
			w.fight_foes += foes
			w.fight_under += int(foes - own >= 2)
		_last_fight[q.id] = tick
	# hit with something to stand behind a step away?
	var pain: Array = _pain.get(p.id, [tick, tick])
	if tick - pain[1] > 240: # healed or forgotten: a new one
		pain[0] = tick
	pain[1] = tick
	_pain[p.id] = pain
	for q: Player in [p, k]:
		if _out.has(q.id):
			pace.contact.append(snappedf((tick - _out[q.id]) / 60.0, 0.1))
			_out.erase(q.id)
	if tick - _clash[1] > 300:
		_end_clash()
		_clash = [tick, tick, 0]
	_clash[1] = tick
	var near := false
	for i in 8:
		var step: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 1.7
		var at := p.global_position + step + Vector3(0, 1.2, 0)
		if not _open(p.global_position + Vector3(0, 0.7, 0), p.global_position + step + Vector3(0, 0.7, 0)):
			continue
		if not _open(k.eye(), at):
			near = true
			break
	w["cover_damage" if near else "open_damage"] += told
	if not _hits.has(p.id):
		_hits[p.id] = {}
	_hits[p.id][by] = tick
	var n := 0
	for id: int in _hits[p.id]:
		n += int(tick - _hits[p.id][id] <= 120)
	w.focus[mini(n, 5)] += 1


func _end_clash() -> void:
	if _clash[1] > _clash[0] and _clash[0] > 0:
		pace.fights.append(snappedf((_clash[1] - _clash[0]) / 60.0, 0.1))
		pace.fight_deaths.append(_clash[2])
		pace.lulls.append(snappedf((tick - _clash[1]) / 60.0, 0.1))


func _pace(p: Player) -> void:
	if not p.alive:
		pace.spent.dead += 1.0 / 60.0
		_out[p.id] = tick + 1
		_pain.erase(p.id)
		return
	if not _out.has(p.id) and not _last_fight.has(p.id):
		_out[p.id] = tick
	pace.spent["fight" if tick - _last_fight.get(p.id, -9999) < 180 else "quiet"] += 1.0 / 60.0
	var rules := game.rules
	var at := p.global_position
	if (absf(at.x) <= Tuning.POINT_REACH and absf(at.z) <= Tuning.POINT_REACH) if rules.holder < 0 \
			else Vector2(at.x - rules.cart_pos.x, at.z - rules.cart_pos.z).length() <= Tuning.CART_REACH:
		pace.objective += 1.0 / 60.0
	for kind in Kit.KINDS:
		if p.kit.status[kind] > 0:
			var name: String = ["slow", "silence", "held"][kind]
			pace.held[name] = pace.held.get(name, 0.0) + 1.0 / 60.0
	if p.kit.phase[Kit.ULTIMATE] > 0 and tick - _ult_at.get(p.id, -9999) > 1200:
		_ult_at[p.id] = tick
		pace.ult[p.hero.key] = pace.ult.get(p.hero.key, 0) + 1


func _open(a: Vector3, b: Vector3) -> bool:
	return Session.cart.blocks(a, b, tick) < 0.0 and not game.bots.nav.blocked(a, b)


func _on_died(victim: int, killer: int) -> void:
	if not _playing():
		return
	var v: Player = Session.players[victim]
	var k: Player = Session.players.get(killer)
	w.all_deaths += 1
	_clash[2] += 1
	if _pain.has(victim):
		pace.ttk.append(snappedf((tick - _pain[victim][0]) / 60.0, 0.01))
	if k and _blood < 0:
		_blood = k.crew
	if k and tick - _ult_at.get(killer, -9999) < 480:
		pace.ult_kills[k.hero.key] = pace.ult_kills.get(k.hero.key, 0) + 1
	w.deaths[v.hero.key] = w.deaths.get(v.hero.key, 0) + 1
	w.person_deaths += int(_person(victim))
	if _person(victim):
		w.person_lost[v.hero.key] = w.person_lost.get(v.hero.key, 0) + 1
	if k:
		w.kills[k.hero.key] = w.kills.get(k.hero.key, 0) + 1
		w.crew_kills[k.crew] += 1
		w.person_kills += int(_person(killer))
		if _person(killer):
			w.person_won[k.hero.key] = w.person_won.get(k.hero.key, 0) + 1
	if _count(v.crew, v.global_position, NEAR) == 0 and _count(1 - v.crew, v.global_position, AGAINST) >= 3:
		w.alone += 1
	_hits.erase(victim)
	_track_events.append([tick, "death", v.crew, v.global_position.x, v.global_position.z])


func _on_shot(i: Dictionary) -> void:
	stats.shots += 1
	w.shots += 1
	w.shot_hits += int(i.victim != 0)
	w.ring_stops += int(i.stopped == "ring")
	_acts[i.shooter] = tick


func _on_acted(i: Dictionary) -> void:
	_acts[i.player] = tick
	if i.ability == "caved" and not i.get("by"):
		return
	w.uses[i.ability] = w.uses.get(i.ability, 0) + 1
	var hit: Variant = i.get("hit")
	if hit is Array and not hit.is_empty() or hit is int and hit != 0:
		w.met[i.ability] = w.met.get(i.ability, 0) + 1
	w.ring_stops += int(str(i.get("met", "")) == "ring" or str(i.get("what", "")) == "ring")
	if i.ability in ["toll", "cavein", "light", "cloth", "bore", "drop", "dig"]:
		var p: Player = Session.players.get(i.player)
		if p:
			_track_events.append([tick, i.ability, p.crew, p.global_position.x, p.global_position.z])


func _watch() -> void:
	super._watch()
	if not _playing():
		_spot.clear()
		_slow.clear()
		_last_fight.clear()
		_still.clear()
		_out.clear()
		_pain.clear()
		if _clash[1] > 0:
			_end_clash()
		_clash = [0, 0, 0]
		return
	w.play += 1.0 / 60.0
	_round_ticks += 1
	if args.has("cart") and tick - _play_from == 13 * 60 and game.rules.holder < 0: # straight to the half with the cart
		game.rules.debug_set_cart((_rounds_seen + int(args.seed)) % 2, 0.03)
	for t in Session.things.walls(tick):
		if t.lands == tick:
			w.bells += 1
	for p: Player in Session.players.values():
		var key: String = p.hero.key
		_pace(p)
		if not p.alive:
			_spot.erase(p.id)
			_still.erase(p.id)
			continue
		w.alive[key] = w.alive.get(key, 0) + 1
		var over = Session.things.over(p.global_position, tick)
		if over and p.crew == over.crew:
			w.saved += 1.0 / 60.0
		if over and p.crew != over.crew and not _caught.has([over.id, p.id, over.lands]):
			_caught[[over.id, p.id, over.lands]] = true
			w.caught += 1
		var slow: bool = p.kit.status[Kit.SILENCE] > 0
		w.tolled += int(slow and not _slow.get(p.id, false))
		_slow[p.id] = slow
		_idle(p, over != null)
		_still_spell(p, over)
	if tick % 60 == 0:
		stats.watch = w
		w.pace = pace
		w.bot_usec = float(_brain_usec + game.bots.usec) / maxi(1, tick)
		w.bot_worst = _worst
		w.ticks = tick
	if args.has("views"): # where everybody looks, every tick: slot, yaw, pitch, sees somebody
		if not _views:
			_views = FileAccess.open(args.views, FileAccess.WRITE)
		for p: Player in Session.players.values():
			if p.alive and game.bots.brains.has(p.id):
				_views.store_line("%d %d %.5f %.5f %d %.2f %.2f" % [tick, p.slot, game.bots.brains[p.id]._yaw, game.bots.brains[p.id]._pitch, int(game.bots.brains[p.id]._target != null), p.global_position.x, p.global_position.z])
	if args.has("track") and tick % 15 == 0:
		var line := [tick, snappedf(game.rules.cart_pos.x, 0.1), snappedf(game.rules.cart_pos.z, 0.1), game.rules.holder]
		for p: Player in Session.players.values():
			line.append([p.slot, p.crew, p.hero.key, snappedf(p.global_position.x, 0.1), snappedf(p.global_position.y, 0.1), snappedf(p.global_position.z, 0.1), int(p.alive), str(game.bots.brains[p.id].crew_job)])
		_track.append(line)


## Standing in one place, not on the point, at the cart or rooted, doing nothing and with nobody in sight.
func _idle(p: Player, shut: bool) -> void:
	var at := p.global_position
	var rules := game.rules
	var place: bool = absf(at.x) <= Tuning.POINT_REACH and absf(at.z) <= Tuning.POINT_REACH if rules.holder < 0 \
			else Vector2(at.x - rules.cart_pos.x, at.z - rules.cart_pos.z).length() <= Tuning.CART_REACH + 1.0
	var room := MapData.in_own_room(p.crew, at)
	var hurt_here := p.health < p.hero.health * 3 / 4
	if _spot.has(p.id) and (room or hurt_here): # waiting for company or getting well: counted apart
		var kind := "room_wait" if room else "idle_hurt"
		w[kind] = maxf(w[kind], (tick - _spot[p.id][2]) / 60.0)
		_spot[p.id][1] = tick
	if not _spot.has(p.id) or at.distance_to(_spot[p.id][0]) > 0.7 or shut or place or p.kit.rooted() or p.kit.under > 0 \
			or tick - _acts.get(p.id, -999) < 60 or tick - _last_fight.get(p.id, -999) < 60 or _sees_someone(p):
		if _spot.has(p.id):
			var was: float = (tick - _spot[p.id][1]) / 60.0
			if was > 2.0:
				w.idle_times += 1
				w.idle_seconds += was
				var job: String = game.bots.brains[p.id].crew_job
				w.idle_jobs[job] = w.idle_jobs.get(job, 0) + 1
		_spot[p.id] = [at, tick, tick]
		return
	var for_now: float = (tick - _spot[p.id][1]) / 60.0
	if for_now > w.idle:
		w.idle = for_now
		w.idle_where = "%s %s at (%.1f, %.1f, %.1f)" % [p.hero.key, game.bots.brains[p.id].crew_job, at.x, at.y, at.z]


## Every spell of more than 2.5 s within a metre, whatever it is good for, by what it was mostly spent on.
var _still := {} # id -> [place, since, {why: ticks}]
func _still_spell(p: Player, over: Variant) -> void:
	var b = game.bots.brains.get(p.id)
	if not b:
		return
	if not _still.has(p.id) or p.global_position.distance_to(_still[p.id][0]) > 1.0 or not p.alive or MapData.in_own_room(p.crew, p.global_position):
		if _still.has(p.id) and tick - _still[p.id][1] > 150:
			var why: Dictionary = _still[p.id][2]
			var most: String = why.keys().reduce(func(a: String, k: String) -> String: return a if why[a] >= why[k] else k)
			most = p.hero.key + " " + most
			w.still[most] = w.still.get(most, 0.0) + (tick - _still[p.id][1]) / 60.0
			w.still_times[most] = w.still_times.get(most, 0) + 1
			w.still_long.append([snappedf((tick - _still[p.id][1]) / 60.0, 0.1), most, b.crew_job, tick, why])
		_still[p.id] = [p.global_position, tick, {}]
	var now := ""
	if over:
		now = "own bell" if over.crew == p.crew else "their bell"
	elif p.kit.under > 0:
		now = "under"
	elif p.kit.rooted():
		now = "rooted %d%d%d%d" % [int(p.kit.phase[Kit.ONE] > 0), int(p.kit.phase[Kit.TWO] > 0), int(p.kit.phase[Kit.ULTIMATE] > 0), int(p.kit.status[Kit.HELD] > 0)]
	elif p.kit.phase[Kit.TWO] == 2 and p.hero.key == "morra":
		now = "ride"
	elif tick < b._retreat_until:
		now = "retreat"
	elif tick < b._duck_until:
		now = "duck"
	elif b._target and tick - b._last_seen < 30:
		now = "fight near" if b._flat(p.global_position, b._last_at) < 5.0 else "fight"
	else:
		now = "nothing"
	_still[p.id][2][now] = _still[p.id][2].get(now, 0) + 1


func _sees_someone(p: Player) -> bool:
	if (tick + p.slot) % 10:
		return false
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.alive and q.global_position.distance_to(p.global_position) < 40.0 and _open(p.eye(), q.eye()):
			return true
	return false


func _on_event(e: Dictionary) -> void:
	super._on_event(e)
	if e.type == "captured":
		pace.first_blood[0] += int(_blood == e.crew)
		pace.first_blood[1] += 1
		w.capture_at.append(snappedf(_round_ticks / 60.0, 0.1))
		_track_events.append([tick, "captured", e.crew, 0, 0])
	if e.type == "stolen":
		_track_events.append([tick, "stolen", e.crew, game.rules.cart_pos.x, game.rules.cart_pos.z])
	if e.type == "round_end":
		_blood = -1
		var sums := [0.0, 0.0]
		for id: int in game.shop.rules.purses:
			var purse = game.shop.rules.purses[id]
			sums[purse.crew] += purse.earned
		pace.rounds.append([matches, e.winner, game.rules.scores[0], game.rules.scores[1], roundi(_round_ticks / 60.0), roundi(sums[0]), roundi(sums[1]), e.reason])
		_round_ticks = 0
		w.reasons[e.reason] = w.reasons.get(e.reason, 0) + 1
		if e.winner >= 0:
			w.round_wins[e.winner] += 1
		_track_events.append([tick, "round_end", e.winner, 0, 0])
	if e.type in ["round_end", "match_end"] and args.has("track"):
		var f := FileAccess.open(args.track, FileAccess.WRITE)
		var solids := MapData.solids().map(func(b: AABB) -> Array: return [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z])
		f.store_string(JSON.stringify({track = _track, events = _track_events, solids = solids}))
