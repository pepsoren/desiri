extends RefCounted
## Who plays which hero. No nodes; the server steps it with its tick number.
## Before a match, or during its first vote, everyone looks (live to their crew) and locks; a locked hero is that person's
## alone on their crew, and theirs for the whole match. When the vote ends whoever has not locked gets what they last looked at, or a free one.
## Bots only lock once every person on their crew has, and give way to a person who wants theirs.

const TICKS := 60
const NEEDED: Array[String] = ["front", "support"] ## A crew with bots has one of each, if it can.
const MOST := 2 ## Of one role a bot does not take a third.

signal decided(id: int, hero: int) ## The hero `id` is to be played with from now.

var count := 5 ## How many heroes there are.
var many := {} ## hero -> true: more than one of a crew may have it.
var roles: Array = [] ## Each hero's role, for the bots: they fill up a crew instead of being three of a kind. Empty: any.
var late_ticks := 0 ## For someone arriving after the vote.
var open := false ## The vote is on.
var revision := 0 ## Goes up whenever a view may have changed.
var picks := {} ## id -> {hero (-1 none), locked, bot, crew, until, at, outfit, weapon (skins of that hero, "" its own look)}
var skin_there := func(_hero: int, _part: String, skin: String) -> bool: return skin == "" ## Whether a hero has that skin for "outfit" or "weapon".

var _rng := RandomNumberGenerator.new()


func _init(heroes: int, late: int, seed_value := -1) -> void:
	count = heroes
	late_ticks = late
	if seed_value >= 0:
		_rng.seed = hash([seed_value, "picks"])
	else:
		_rng.randomize()


## `keep`: a later round of the same match, where everyone stays who they are.
func open_vote(now: int, keep := false) -> void:
	open = true
	revision += 1
	for id: int in picks:
		var p: Dictionary = picks[id]
		p.locked = keep and p.locked
		p.until = 0
		p.at = now + _rng.randi_range(TICKS, 7 * TICKS)


## The vote is over: everyone gets a hero. People first.
func close() -> void:
	open = false
	revision += 1
	var waiting := picks.keys().filter(func(id: int) -> bool: return not picks[id].locked)
	waiting.sort_custom(func(a: int, b: int) -> bool: return int(picks[a].bot) < int(picks[b].bot))
	for id: int in waiting:
		var p: Dictionary = picks[id]
		if p.hero < 0 or holder(p.crew, p.hero, id) != 0:
			_give(id)
		_lock(id)


## `hold`: ticks more for someone whose machine is still loading, see ready().
func add(id: int, crew: int, bot: bool, now: int, hold := 0) -> void:
	var p := {"hero": -1, "locked": false, "bot": bot, "crew": crew, "until": 0, "at": now + _rng.randi_range(TICKS, 7 * TICKS), "outfit": "", "weapon": ""}
	picks[id] = p
	revision += 1
	if open:
		return
	p.hero = _free(crew, id)
	if bot:
		_lock(id)
	else: # they have a hero at once, and a moment to take another
		p.until = now + late_ticks + hold
		decided.emit(id, p.hero)


## Their world is there: a late comer's time to choose counts from now.
func ready(id: int, now: int) -> void:
	var p: Variant = picks.get(id)
	if p != null and not open and not p.locked and p.until > now + late_ticks:
		p.until = now + late_ticks
		revision += 1


func remove(id: int) -> void:
	picks.erase(id)
	revision += 1


## A person's wish. False, and nothing changes, if it is not allowed.
func request(id: int, hero: int, lock: bool, now: int) -> bool:
	var p: Variant = picks.get(id)
	if p == null or p.bot or hero < 0 or hero >= count:
		return false
	if p.locked: # once a match
		return false
	if not open and now >= p.until:
		return false
	var held := holder(p.crew, hero, id)
	if lock and held != 0 and not picks[held].bot:
		return false
	var changed: bool = p.hero != hero
	p.hero = hero
	if changed:
		p.outfit = ""
		p.weapon = ""
	revision += 1
	if lock:
		_lock(id)
	elif changed and not open and held == 0:
		decided.emit(id, hero)
	return true


## What a person wants to wear as the hero they look at or have. Until the match, and later as long as they may choose.
func dress(id: int, outfit: String, weapon: String, now: int) -> bool:
	var p: Variant = picks.get(id)
	if p == null or p.bot or p.hero < 0 or not open and (p.locked or now >= p.until):
		return false
	if not skin_there.call(p.hero, "outfit", outfit) or not skin_there.call(p.hero, "weapon", weapon):
		return false
	if p.outfit != outfit or p.weapon != weapon:
		p.outfit = outfit
		p.weapon = weapon
		revision += 1
	return true


func step(now: int) -> void:
	for id: int in picks:
		var p: Dictionary = picks[id]
		if not open:
			if not p.locked and p.until > 0 and now >= p.until:
				if p.hero < 0 or holder(p.crew, p.hero, id) != 0:
					_give(id)
				_lock(id)
		elif p.bot and now >= p.at and not p.locked:
			if p.hero < 0 or _wanted_by_a_person(p.crew, p.hero) or holder(p.crew, p.hero, id) != 0:
				p.hero = _free(p.crew, id)
				revision += 1
			elif now % 10 == 0 and not _fitting(p.crew, id, _open_to(p.crew, id)).has(p.hero): # somebody changed, and the crew needs something else
				p.hero = _free(p.crew, id)
				revision += 1
			elif not _people_still_choosing(p.crew) and now >= p.at + 2 * TICKS:
				_lock(id)


## Who on `crew` has `hero` locked, other than `except`: 0 nobody.
func holder(crew: int, hero: int, except := 0) -> int:
	if many.has(hero):
		return 0
	for id: int in picks:
		var p: Dictionary = picks[id]
		if id != except and p.crew == crew and p.locked and p.hero == hero:
			return id
	return 0


## What `crew` may be told: during the vote only its own people, afterwards everyone.
## id -> [hero, locked, tick until which a late comer may still choose, outfit, weapon]
func view(crew: int) -> Dictionary:
	var out := {}
	for id: int in picks:
		var p: Dictionary = picks[id]
		if not open or p.crew == crew:
			# a late comer's own window is nobody else's business
			out[id] = [p.hero, p.locked, p.until if p.crew == crew else 0, p.outfit, p.weapon]
	return out


## Another hero than they wanted, so nothing they chose to wear.
func _give(id: int) -> void:
	var p: Dictionary = picks[id]
	p.hero = _free(p.crew, id)
	p.outfit = ""
	p.weapon = ""


func _lock(id: int) -> void:
	var p: Dictionary = picks[id]
	p.locked = true
	p.until = 0
	revision += 1
	decided.emit(id, p.hero)
	# a bot that had it takes another
	for other: int in picks:
		var q: Dictionary = picks[other]
		if other != id and q.bot and q.crew == p.crew and q.hero == p.hero and not many.has(p.hero):
			var had: bool = q.locked
			q.locked = false
			q.hero = -1
			q.hero = _free(q.crew, other)
			q.locked = had
			if had:
				decided.emit(other, q.hero)


## A hero nobody on the crew has locked, if it can be one that nobody is looking at and that the crew has use for.
func _free(crew: int, id: int) -> int:
	var from := _fitting(crew, id, _open_to(crew, id))
	return from[_rng.randi_range(0, from.size() - 1)] if from else 0


func _open_to(crew: int, id: int) -> Array:
	var open_ones := range(count).filter(func(h: int) -> bool: return holder(crew, h, id) == 0)
	var unwanted := open_ones.filter(func(h: int) -> bool:
		return many.has(h) or not picks.keys().any(func(o: int) -> bool: return o != id and picks[o].crew == crew and picks[o].hero == h))
	return unwanted if unwanted else open_ones


## Those of `from` in a role the crew still lacks; else those that make no third of a role; else all.
func _fitting(crew: int, id: int, from: Array) -> Array:
	if roles.is_empty():
		return from
	for role in NEEDED:
		if _in_role(crew, role, id) == 0:
			var lacking := from.filter(func(h: int) -> bool: return roles[h] == role)
			if lacking:
				return lacking
	var few := from.filter(func(h: int) -> bool: return _in_role(crew, roles[h], id) < MOST)
	return few if few else from


func _in_role(crew: int, role: String, except: int) -> int:
	return picks.keys().filter(func(o: int) -> bool: return o != except and picks[o].crew == crew and picks[o].hero >= 0 and roles[picks[o].hero] == role).size()


func _wanted_by_a_person(crew: int, hero: int) -> bool:
	return not many.has(hero) and picks.values().any(func(p: Dictionary) -> bool: return not p.bot and p.crew == crew and p.hero == hero)


func _people_still_choosing(crew: int) -> bool:
	return picks.values().any(func(p: Dictionary) -> bool: return not p.bot and p.crew == crew and not p.locked)
