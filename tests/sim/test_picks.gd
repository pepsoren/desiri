extends RefCounted
## The hero pick: one of each per crew, time running out, people leaving and coming late, bots giving
## way, refusals, and nothing about the other crew while the vote is on.

const Picks := preload("res://sim/pick_rules.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Binds := preload("res://player/binds.gd")
const LATE := 480
const T := 60


## Five against five: ids 1-5 and 6-10, the first `people` of each crew are people.
func _full(seed_value: int, people := 2) -> Picks:
	var p := Picks.new(5, LATE, seed_value)
	p.open_vote(0)
	for i in 10:
		p.add(i + 1, i / 5, i % 5 >= people, 0)
	return p


func _heroes(p: Picks, crew: int) -> Array:
	var out := []
	for id: int in p.picks:
		if p.picks[id].crew == crew:
			out.append(p.picks[id].hero)
	out.sort()
	return out


func _run_bots(p: Picks, from: int, to: int) -> void:
	for now in range(from, to, 10):
		p.step(now)


func run(c: RefCounted, _tree: SceneTree) -> void:
	c.group = "picks"
	_two_want_one(c)
	_time_out(c)
	_leave(c)
	_late(c)
	_bots(c)
	_roles(c)
	_cheats(c)
	_clothes(c)
	_secret(c)
	_heroes_md(c)


func _two_want_one(c: RefCounted) -> void:
	var p := _full(1)
	c.that(p.request(1, 2, false, 10) and p.request(2, 2, false, 10), "two may look at the same hero")
	c.that(p.request(1, 2, true, 20), "the first lock wins")
	c.that(not p.request(2, 2, true, 21) and not p.picks[2].locked and p.holder(0, 2) == 1, "the second is refused and nothing changes")
	c.that(p.request(6, 2, true, 22), "the other crew may have the same hero")
	c.that(p.request(2, 3, true, 23), "and the second takes another")


func _time_out(c: RefCounted) -> void:
	var p := _full(2)
	p.request(1, 4, false, 5)
	p.close()
	c.that(p.picks[1].locked and p.picks[1].hero == 4, "time out: you get what you last looked at")
	c.that(_heroes(p, 0) == [0, 1, 2, 3, 4] and _heroes(p, 1) == [0, 1, 2, 3, 4], "and everyone has one, each once per crew")
	var q := _full(3)
	q.request(1, 4, true, 5)
	q.request(2, 4, false, 6)
	q.close()
	c.that(q.picks[2].hero != 4 and q.picks[2].hero >= 0 and q.picks[2].locked, "looked at one that was taken: a free one")
	var same := _full(4)
	same.request(1, 1, false, 5)
	same.request(2, 1, false, 6)
	same.close()
	c.that(_heroes(same, 0) == [0, 1, 2, 3, 4], "two unlocked on one hero: one gets it, one another")


func _leave(c: RefCounted) -> void:
	var p := _full(5)
	p.request(1, 0, true, 5)
	p.remove(1)
	c.that(p.holder(0, 0) == 0, "leaving frees the hero")
	c.that(p.request(2, 0, true, 6), "and a crew mate takes it")
	c.that(not p.request(1, 1, true, 7), "the one who left is refused")
	p.add(11, 0, true, 8)
	p.close()
	c.that(_heroes(p, 0) == [0, 1, 2, 3, 4], "the bot in their place takes what is left")


func _late(c: RefCounted) -> void:
	var p := _full(6)
	p.request(1, 0, true, 5)
	p.close()
	p.remove(8) # a bot of crew 1 makes room
	var dealt := []
	p.decided.connect(func(id: int, hero: int) -> void: dealt.append([id, hero]))
	p.add(20, 1, false, 1000)
	var had: int = p.picks[20].hero
	c.that(had >= 0 and p.holder(1, had) == 0 and not p.picks[20].locked and dealt == [[20, had]], "joining late: a free hero at once, not yet locked")
	c.that(not p.request(20, (had + 1) % 5, true, 1001) or p.holder(1, (had + 1) % 5) == 20, "but not one a person holds")
	var q := _full(7, 1)
	q.close()
	q.remove(3)
	q.add(20, 0, false, 1000)
	var bot_has: int = q.picks[2].hero
	c.that(q.request(20, bot_has, true, 1100), "a late person may take a bot's hero")
	c.that(q.picks[2].hero != bot_has and q.picks[2].locked and _heroes(q, 0) == [0, 1, 2, 3, 4], "and the bot takes another")
	c.that(not q.request(20, q.picks[1].hero, false, 1101), "once locked there is no changing")
	var r := _full(8)
	r.close()
	r.remove(3)
	r.add(20, 0, false, 1000)
	c.that(not r.request(20, 1, true, 1000 + LATE), "after the window: refused")
	r.step(1000 + LATE)
	c.that(r.picks[20].locked, "and they keep what they were given")


func _bots(c: RefCounted) -> void:
	var p := _full(9)
	_run_bots(p, 0, 12 * T)
	var looking := 0
	var locked := 0
	for id: int in p.picks:
		var q: Dictionary = p.picks[id]
		if q.bot and q.crew == 0:
			looking += int(q.hero >= 0)
			locked += int(q.locked)
	c.that(looking == 3 and locked == 0, "bots look but do not lock while people are choosing (%d, %d)" % [looking, locked])
	var theirs: int = p.picks[3].hero
	c.that(p.request(1, theirs, true, 12 * T), "a person takes what a bot was looking at")
	_run_bots(p, 12 * T, 13 * T)
	c.that(p.picks[3].hero != theirs, "and the bot looks elsewhere")
	p.request(2, p.picks[4].hero, true, 13 * T)
	_run_bots(p, 13 * T, 20 * T)
	var all := true
	for id: int in p.picks:
		if p.picks[id].crew == 0:
			all = all and p.picks[id].locked
	c.that(all and _heroes(p, 0) == [0, 1, 2, 3, 4], "once the people have locked, the bots do")
	var alone := _full(10, 0)
	_run_bots(alone, 0, 12 * T)
	c.that(_heroes(alone, 0) == [0, 1, 2, 3, 4] and alone.picks.values().all(func(q: Dictionary) -> bool: return q.locked), "a crew of bots picks by itself")


## Bots fill up a crew: a front and a healer if there is none, no third of anything, whatever the people take.
func _roles(c: RefCounted) -> void:
	var roles := Heroes.list().map(func(h: Dictionary) -> String: return h.role)
	var bad := []
	for seed_value in 60:
		for people in 4:
			var p := Picks.new(roles.size(), LATE, seed_value)
			p.roles = roles
			p.open_vote(0)
			for i in 10:
				p.add(i + 1, i / 5, i % 5 >= people, 0)
			var own := [] # what the people take: any of the first heroes, the same role as often as not
			for i in 10:
				if i % 5 < people:
					p.request(i + 1, (seed_value + i % 5) % roles.size(), false, 0)
			_run_bots(p, 0, 9 * T)
			for i in 10: # they change their minds when the bots have chosen, and lock
				if i % 5 < people:
					p.request(i + 1, (seed_value * 3 + i % 5) % roles.size(), true, 9 * T)
			_run_bots(p, 9 * T, 14 * T)
			p.close()
			for crew in 2:
				own = _heroes(p, crew).map(func(h: int) -> String: return roles[h])
				var taken := range(people).map(func(i: int) -> String: return roles[(seed_value * 3 + i) % roles.size()])
				for role: String in ["front", "support", "damage", "flank"]:
					if own.count(role) > maxi(2, taken.count(role)) or role in ["front", "support"] and own.count(role) == 0:
						bad.append([seed_value, people, own])
	c.that(bad.is_empty(), "bots fill the roles that are missing: %s" % [bad.slice(0, 3)])


func _cheats(c: RefCounted) -> void:
	var p := _full(11)
	var before := str(p.picks)
	c.that(not p.request(1, 5, true, 1) and not p.request(1, -1, false, 1), "no hero by that number")
	c.that(not p.request(99, 1, true, 1), "nobody by that id")
	c.that(not p.request(3, 1, true, 1), "a bot's id cannot be asked for")
	c.that(str(p.picks) == before, "refusals change nothing")
	p.request(1, 0, true, 2)
	c.that(not p.request(1, 1, false, 3), "locked: looking elsewhere does nothing")
	c.that(not p.request(1, 1, true, 3) and p.picks[1].hero == 0, "nor locking another: one hero, once")
	p.request(2, 2, true, 3)
	p.close()
	c.that(not p.request(2, 1, false, 4) and not p.request(2, 1, true, 4), "no picking once the vote is over")
	p.open_vote(5000, true)
	c.that(p.picks[1].hero == 0 and p.picks[1].locked, "next round: the same hero, still locked")
	c.that(not p.request(1, 1, true, 5001) and not p.request(1, 1, false, 5001) and p.picks[1].hero == 0, "and a change is refused")
	p.close()
	p.open_vote(9000)
	c.that(p.picks[1].hero == 0 and not p.picks[1].locked, "a new match: last hero in view, free to change")
	c.that(p.request(1, 1, true, 9001), "and changed")


func _clothes(c: RefCounted) -> void:
	var p := _full(12)
	p.skin_there = func(hero: int, part: String, skin: String) -> bool: return skin == "" or hero == 1 and (skin == "winter" or skin == "rain" and part == "outfit")
	c.that(not p.dress(1, "winter", "", 1), "nothing to wear before they look at anybody")
	p.request(1, 1, false, 1)
	c.that(p.dress(1, "winter", "", 1) and p.view(0)[1].slice(3) == ["winter", ""], "an outfit alone")
	c.that(p.dress(1, "rain", "winter", 1) and p.view(0)[1].slice(3) == ["rain", "winter"], "and with another one's weapon")
	c.that(not p.dress(1, "winter", "rain", 1) and not p.dress(1, "../x", "", 1) and p.view(0)[1].slice(3) == ["rain", "winter"], "what there is not changes nothing")
	c.that(not p.dress(3, "", "", 1) and not p.dress(99, "", "", 1), "not for a bot, nor for nobody")
	p.request(1, 1, true, 2)
	c.that(p.view(0)[1].slice(3) == ["rain", "winter"] and p.dress(1, "winter", "winter", 3), "locked: still worn, and can still be changed")
	p.request(2, 1, false, 3)
	p.dress(2, "winter", "", 3)
	p.close()
	c.that(p.picks[2].hero != 1 and p.view(0)[2].slice(3) == ["", ""], "who gets another hero than they wanted wears nothing of the old one's")
	c.that(not p.dress(1, "", "", 4) and p.view(1)[1].slice(3) == ["winter", "winter"], "afterwards it stays, and everybody sees it")
	p.add(20, 0, false, 100)
	p.request(20, 0, false, 101)
	c.that(p.dress(20, "", "", 101) and not p.dress(20, "", "", 100 + LATE), "a late comer as long as they may choose")


func _secret(c: RefCounted) -> void:
	for seed_value in 30:
		var p := _full(100 + seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for now in range(0, 25 * T, 7):
			p.step(now)
			p.request(rng.randi_range(1, 10), rng.randi_range(0, 4), rng.randf() < 0.1, now)
			for crew in 2:
				for id: int in p.view(crew):
					c.that(p.picks[id].crew == crew, "seed %d: crew %d was told of %d during the vote" % [seed_value, crew, id])
				var held := {}
				for id: int in p.picks:
					var q: Dictionary = p.picks[id]
					if q.crew == crew and q.locked:
						c.that(not held.has(q.hero), "seed %d: a hero locked twice" % seed_value)
						held[q.hero] = true
		p.close()
		c.that(p.view(0).size() == 10 and p.view(1).size() == 10, "after the vote both crews are told everyone")


## The stand-in's names and keys are the design's.
func _heroes_md(c: RefCounted) -> void:
	var keys := {}
	for h: Dictionary in Heroes.list():
		keys[h.key] = h.abilities.map(func(a: Dictionary) -> String: return a.title + " " + Binds.key(h.key, a.slot))
		for a: Dictionary in h.abilities:
			c.that(ResourceLoader.exists("res://ui/icons/%s.png" % a.icon), "icon %s" % a.icon)
		c.that(ResourceLoader.exists(h.art), "art for %s" % h.key)
	c.that(keys.sunday == ["Clapper LMB", "Ring RMB", "Drop Q", "Toll E"], "Sunday's keys")
	c.that(keys.koshen == ["Claws LMB", "Rubble RMB", "Dig Q", "Listen F", "Cave-in E"], "Koshen's keys")
	c.that(keys.merjensy == ["Beam LMB", "Lamp RMB", "Overload Q", "Every light E"], "Merjensy's keys")
	c.that(keys.morra == ["Bolt LMB", "Stake RMB", "Ride Q", "Full cloth E"], "Morra's keys")
	c.that(keys.moda == ["Minigun LMB", "Shotgun RMB", "Shield Q", "Rally E"], "Moda's keys")
	c.that(keys.reva == ["Blade LMB", "Dash RMB", "Rush Q", "Unseen E"], "Reva's keys")
