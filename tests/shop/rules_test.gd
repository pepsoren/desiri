extends "res://tests/abilities/rules_test.gd"
## Every item at every level and every card, measured in the running game; then the shop's own rules: who may
## buy, what it costs, what others are told. One server, no network, ticked by hand.
##   tests/shop/rules.sh            everything
##   tests/shop/rules.sh cards      one part

const Items := preload("res://abilities/items.gd")
const Cards := preload("res://abilities/cards.gd")
const Mods := preload("res://abilities/mods.gd")
const Rules := preload("res://sim/shop_rules.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Reel := preload("res://abilities/ines_reel.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Reveals := preload("res://net/reveals.gd")
const Wire := preload("res://net/wire.gd")

const NONE := [0, 0, 0, 0, 0, 0, 0, 0]
const Built := preload("res://heroes/list.gd")

var HEROES: Array = Built.all().map(func(h: RefCounted) -> String: return h.key).filter(func(k: String) -> bool: return k != "gun") # the basic gun has no cards


func _init() -> void:
	parts = ["data", "plain", "waits", "salt", "crowbar", "damage", "armour", "steal", "stew", "mending", "weapons", "hobnails", "pack", "battery",
			"sunday", "ines", "koshen", "merjensy", "morra", "plan", "again", "pay", "buying", "bots", "flow", "sets", "secret"]


# ---- helpers

func hero(key: String, crew := 0, at := YARD, look := Vector3.INF) -> Player:
	return someone(crew, at, Heroes.find(key), look)


## They own these items, {key: level}, at once.
func own(p: Player, what: Dictionary) -> void:
	p.kit.mods.own(slots(what), p.kit.mods.cards)


## Six slots holding {key: level}.
func slots(what: Dictionary) -> PackedByteArray:
	var items := Items.none()
	var at := 0
	for key: String in what:
		items[at] = Items.code(Items.find(key), what[key])
		at += 1
	return items


func item_of(owned: int) -> String:
	return Items.item(owned).get("key", "")


## Holds the trigger against somebody who is made whole every tick: [ticks since, damage] of every hit.
func swings(key: String, what: Dictionary, away: float, ticks: int) -> Array:
	fresh()
	var p := hero(key, 0, YARD + Vector3(0, 0, away))
	var q := hero("sunday", 1, YARD)
	own(p, what)
	run(75 if key == "morra" else 10)
	var out := []
	var from := tick
	var note := func(by: int, who: int, amount: float) -> void:
		if by == p.id and who == q.id:
			out.append([tick - from, amount])
	Session.server.harmed.connect(note)
	aims[p.id] = YARD + Vector3(0, 1.0, 0)
	keys[p.id] = Command.FIRE
	for i in ticks:
		set_health(q, q.max_health())
		run(1)
	keys[p.id] = 0
	Session.server.harmed.disconnect(note)
	return out


## They play these cards, {key: points}.
func play(p: Player, what: Dictionary) -> void:
	var points := PackedByteArray(NONE)
	var list := Cards.list(p.hero.key)
	for i in list.size():
		points[i] = what.get(list[i].key, 0)
	p.kit.mods.own(p.kit.mods.items, points)


## And no healing by themselves for the next four seconds.
func set_health(p: Player, hp: float) -> void:
	Session.server._seats[p.id].hp = hp
	Session.server._seats[p.id].hurt_at = tick
	p.health = ceili(hp)


func hp(p: Player) -> float:
	return Session.server._seats[p.id].hp


## Ticks this slot waits after use, counted in the running game.
func waited(p: Player, slot: int) -> int:
	p.kit._enter(p.hero.abilities[slot], slot, Phase.WAITING)
	var n := 0
	while p.kit.phase[slot] == Phase.WAITING and n < 3000:
		run(1)
		n += 1
	return n


## Metres a second somebody runs flat out.
func pace(p: Player, before := Callable()) -> float:
	keys[p.id] = Command.FORWARD
	run(20)
	if before.is_valid():
		before.call()
		run(8)
	var from := p.global_position
	run(15)
	keys[p.id] = 0
	return from.distance_to(p.global_position) * 4.0


# ---- the lists

func _data() -> void:
	var keys_seen := {}
	var ok := true
	for index in Items.ALL.size():
		var it: Dictionary = Items.ALL[index]
		ok = ok and it.steps.size() == 3 and it.steps[0] < it.steps[1] and it.steps[1] < it.steps[2] and not keys_seen.has(it.key)
		ok = ok and it.title.split(" ").size() <= 2 and it.text.length() <= 50
		keys_seen[it.key] = true
		for level in range(1, 4):
			var code := Items.code(index, level)
			ok = ok and Items.index_of(code) == index and Items.level_of(code) == level and Items.price(index, level) == it.price * level and code <= 255
		ok = ok and Items.worth(Items.code(index, 3)) == it.price * 6 and Items.find(it.key) == index
	check(ok and keys_seen.size() == 20 and Items.ALL.size() == Items.HEADINGS.size() * Items.SHELF,
			"20 items, five under each of four headings, three levels each, prices once, twice and three times")
	check(Items.item(0).is_empty() and Items.item(255).is_empty() and Items.find("dye") < 0, "nothing is nothing, and so is a byte that means no item")
	ok = true
	for key: String in HEROES:
		var names := {}
		for card: Dictionary in Cards.list(key):
			names[card.key] = true
			ok = ok and card.text.contains("%s") and card.step > 0.0
		ok = ok and names.size() == 8 and Cards.legal(key, Cards.ready_made(key))
		var sum := 0
		for n in Cards.ready_made(key):
			sum += n
		ok = ok and sum == 12 and Array(Cards.ready_made(key)).count(0) in [3, 4] # five cards at most
	check(ok, "eight cards for every hero, and a ready-made set of four or five cards and twelve points")
	check(not Cards.legal("ines", PackedByteArray([4, 4, 4, 1, 0, 0, 0, 0])), "thirteen points are too many")
	check(not Cards.legal("ines", PackedByteArray([2, 2, 2, 2, 2, 2, 0, 0])), "six cards are too many")
	check(not Cards.legal("ines", PackedByteArray([5, 4, 3, 0, 0, 0, 0, 0])), "five points on one card are too many")
	check(not Cards.legal("ines", PackedByteArray([4, 4])) and not Cards.legal("nobody", PackedByteArray(NONE)), "nor a short list or a hero who is not there")
	var says := func(key: String) -> String: return Items.number(Items.ALL[Items.find(key)], 2)
	check(says.call("salt") == "-20%" and says.call("stew") == "+12%" and says.call("thermos") == "8/s" and says.call("hose") == "14%", "levels read -20%, +12%, 8/s, 14%")
	check(Cards.says(Cards.list("sunday")[0], 3) == "Ring holds 0.3 s longer", "and a card: " + Cards.says(Cards.list("sunday")[0], 3))


## With nothing owned nothing differs from the plain numbers, and not a byte more is sent.
func _plain() -> void:
	for key: String in HEROES:
		fresh()
		var p := hero(key)
		var m: Mods = p.kit.mods
		var same := not m.any() and m.run(p.kit) == 1.0 and m.healed(tick) == 1.0 and m.hurts(true, tick) == 1.0 and m.hurts(false, tick) == 1.0 \
				and m.taken(true, true) == 1.0 and m.taken(false, true) == 1.0 and m.steals(true) == 0.0 and m.steals(false) == 0.0 and m.haste() == 0.0 \
				and m.stew() == 0 and m.warmth() == 0.0 and p.max_health() == p.hero.health and p.kit.rate() == 1.0 \
				and m.against_things() == 1.0 and m.charge_full(p.hero) == p.hero.charge and m.held_for(77) == 77 and m.sturdy() == 0
		for slot: int in p.hero.used:
			var a: Ability = p.hero.abilities[slot]
			same = same and m.wait(a) == a.wait and m.active(a) == a.active and m.cost(a) == a.cost
		var size: int = p.kit.save().size()
		own(p, {"pack": 1})
		check(same and p.kit.save().size() == size + Mods.BYTES, "%s with nothing is exactly the hero of before; owning something is %d bytes" % [key, Mods.BYTES])


func _waits() -> void:
	var cards := 0
	var bad := []
	for key: String in HEROES:
		fresh()
		var p := hero(key)
		run(70 if key == "morra" else 3)
		var list := Cards.list(key)
		for card: Dictionary in list:
			if not card.has("wait"):
				continue
			cards += 1
			for points in range(1, 5):
				play(p, {card.key: points})
				var want: int = p.hero.abilities[card.wait].wait - roundi(card.step * points * 60)
				var got := waited(p, card.wait)
				if got != want:
					bad.append([card.key, points, got, want])
		play(p, {})
		for level in range(1, 4):
			own(p, {"watch": level})
			for slot: int in p.hero.used:
				var a: Ability = p.hero.abilities[slot]
				if a.wait >= 120:
					var want := roundi(a.wait * (1.0 - [0.04, 0.08, 0.12][level - 1]))
					var got := waited(p, slot)
					if got != want:
						bad.append(["watch", key, slot, level, got, want])
				elif p.kit.mods.wait(a) != a.wait:
					bad.append(["short pause", key, slot])
	check(cards >= HEROES.size() and bad.is_empty(), "%d cards and Old watch at every level take exactly their share off the waits %s" % [cards, bad])
	fresh()
	var s := hero("sunday")
	play(s, {"quick_ring": 4})
	own(s, {"watch": 3})
	var least := waited(s, Kit.ONE)
	check(least >= roundi(720 * 0.75), "together they never take more than a quarter (%.1f s of 12)" % (least / 60.0))


func _salt() -> void:
	for level in [1, 2, 3]:
		fresh()
		var m := hero("merjensy", 0)
		var friend := someone(0, YARD + Vector3(2, 0, 0))
		var foe := someone(1, YARD + Vector3(0, 0, 12))
		own(foe, {"salt": level})
		aims[m.id] = YARD + Vector3(1, 0, -3)
		tap(m, Command.ABILITY_2)
		run(40)
		Session.things.all[0].pos = YARD + Vector3(1, 0, -1)
		set_health(friend, 50)
		run(1)
		set_health(friend, 50)
		run(30)
		var plain := hp(friend) - 50
		Session.server.damage(friend, 1, foe.id)
		set_health(friend, 50)
		run(30)
		var cut := hp(friend) - 50
		run(91)
		set_health(friend, 50)
		run(30)
		var after := hp(friend) - 50
		check(near(plain, 12.5, 0.01) and near(cut, 12.5 * (1.0 - level * 0.1), 0.01) and near(after, 12.5, 0.01),
				"Salt %d: a lamp gives %.1f instead of %.1f in half a second, and all of it again 2 s after the hit (%.1f)" % [level, cut, plain, after])
	fresh()
	var p := someone(0, YARD)
	p.kit.mods.salted(30, tick)
	p.kit.mods.salted(10, tick + 60)
	check(near(p.kit.mods.cut(tick + 100), 0.3, 0.001) and near(p.kit.mods.cut(tick + 150), 0.1, 0.001) and p.kit.mods.cut(tick + 181) == 0.0,
			"of two the strongest counts, for as long as it lasts, and they never add up")


func _crowbar() -> void:
	for level in [1, 2, 3]:
		fresh()
		var p := hero("koshen", 1, YARD + Vector3(0, 0, 6))
		var s := hero("sunday", 0)
		own(p, {"crowbar": level})
		var bell = Session.things.add(s, Kit.TWO, YARD, tick, tick + 1, tick + 300, 300)
		run(2)
		Session.server.hurt_thing(bell, 50, p)
		var person := s.health
		Session.server.damage(s, 50, p.id)
		check(300 - bell.health == roundi(50 * (1.0 + level * 0.2)) and person - s.health == 50, "Crowbar %d: a blow of 50 takes %d off a bell, and still 50 off a person" % [level, 300 - bell.health])
		run(1)


func _damage() -> void:
	fresh()
	var p := someone(0, YARD)
	var q := someone(1, YARD + Vector3(0, 0, -9))
	run(2)
	var does := func(weapon: bool, amount := 100) -> float:
		set_health(q, q.max_health())
		return Session.server.damage(q, amount, p.id, false, weapon)
	for level in [1, 2, 3]:
		own(p, {"whetstone": level})
		check(near(does.call(true), 100 + 6 * level, 0.01) and near(does.call(false), 100, 0.01), "Whetstone %d: +%d%% with the weapon, nothing with an ability" % [level, 6 * level])
		own(p, {"fuse": level})
		check(near(does.call(false), 100 + 6 * level, 0.01) and near(does.call(true), 100, 0.01), "Fuse %d: +%d%% with an ability, nothing with the weapon" % [level, 6 * level])
	own(p, {"chalk": 3})
	check(near(does.call(true), 100, 0.01), "Chalk does nothing before a takedown")
	set_health(q, 200)
	Session.server.damage(q, 999, p.id)
	check(not q.alive, "(down)")
	q.alive = true
	run(1)
	check(near(does.call(true), 115, 0.01) and near(does.call(false), 115, 0.01), "after one it hurts 15%% more (%.1f)" % does.call(true))
	run(362)
	check(near(does.call(true), 100, 0.01), "and 6 s later no more")
	own(p, {"matches": 3})
	p.kit.mods.came_out(tick)
	check(near(does.call(true), 118, 0.01), "Matches: 18% for 6 s out of a room")
	run(362)
	check(near(does.call(true), 100, 0.01), "and then no more")
	own(p, {"whetstone": 3, "chalk": 3, "matches": 3})
	p.kit.mods.came_out(tick)
	p.kit.mods.took_down(tick)
	check(near(does.call(true), 119, 0.01), "all of them together stop at +19%% (%.1f)" % does.call(true))
	var s := hero("sella", 1, YARD + Vector3(3, 0, -9))
	own(p, {"whetstone": 3})
	run(2)
	check(near(Session.server.damage(s, 175, p.id, false, true), 179, 0.01) and s.alive, "no item makes one hit of what was two: 175 on 180 health takes 179")
	set_health(s, 180)
	Session.server.damage(s, 180, p.id, false, true)
	check(not s.alive, "and a hit that was one stays one")
	own(q, {"whetstone": 3})
	set_health(p, 200)
	check(near(Session.server.damage(p, 100, p.id, false, true), 100, 0.01), "nobody sharpens what they do to themselves")


func _armour() -> void:
	fresh()
	var foe := someone(1, YARD + Vector3(0, 0, 9))
	var p := someone(0, YARD)
	run(1)
	var does := func(weapon: bool, at := 200.0) -> float:
		set_health(p, at)
		return Session.server.damage(p, 50, foe.id, false, weapon)
	for level in [1, 2, 3]:
		own(p, {"plate": level})
		check(near(does.call(true), 50 * (1.0 - 0.05 * level), 0.01) and near(does.call(false), 50, 0.01), "Tin plate %d: a shot does %.1f of 50, an ability all of it" % [level, does.call(true)])
		own(p, {"coat": level})
		check(near(does.call(false), 50 * (1.0 - 0.06 * level), 0.01) and near(does.call(true), 50, 0.01), "Thick coat %d: an ability does %.1f of 50, a shot all of it" % [level, does.call(false)])
		own(p, {"tourniquet": level})
		check(near(does.call(true, 69.0), 50, 0.01) and near(does.call(true, 68.0), 50 * (1.0 - 0.1 * level), 0.01) and near(does.call(false, 60.0), 50 * (1.0 - 0.1 * level), 0.01),
				"Tourniquet %d: %d%% less at and below 68 of 200, not at 69" % [level, 10 * level])
	own(p, {"plate": 3, "tourniquet": 3})
	check(near(does.call(true, 40.0), 35, 0.01), "together never more than 30%% off (%.1f of 50)" % does.call(true, 40.0))
	# what counts as an ability, from the real things
	fresh()
	var m := hero("merjensy", 1, YARD + Vector3(0, 0, 6))
	var q := someone(0, YARD + Vector3(0, 0, 2))
	own(q, {"coat": 3})
	aims[m.id] = YARD + Vector3(0, 0, 2.6)
	tap(m, Command.ABILITY_2)
	run(40)
	aims[m.id] = Session.things.all[0].pos + Vector3(0, 0.35, 0)
	tap(m, Command.ABILITY_1)
	run(60)
	check(near(200 - hp(q), 90 * 0.82, 0.01), "an Overload is one (%.1f of 90)" % (200 - hp(q)))
	fresh()
	var k := hero("koshen", 1, YARD + Vector3(0, 0, 12))
	q = someone(0, YARD)
	own(q, {"coat": 3})
	full(k)
	aims[k.id] = YARD
	tap(k, Command.ULTIMATE)
	run(125)
	check(near(200 - hp(q), 100 * 0.82, 0.01), "a Cave-in too (%.1f of 100)" % (200 - hp(q)))


func _steal() -> void:
	fresh()
	var p := someone(0, YARD)
	var q := someone(1, YARD + Vector3(0, 0, -9))
	var r := someone(1, YARD + Vector3(3, 0, -9))
	run(2)
	var back := func(weapon: bool, victim: Player, amount: int, area := false) -> float:
		set_health(p, 50)
		Session.server.damage(victim, amount, p.id, area, weapon)
		return hp(p) - 50
	for level in [1, 2, 3]:
		var share: float = [0.08, 0.14, 0.2][level - 1]
		own(p, {"hose": level})
		set_health(q, 200)
		check(near(back.call(true, q, 100), 100 * share, 0.01) and near(back.call(false, q, 50), 0, 0.01), "Hose %d: %.0f back from 100 with the weapon, nothing from an ability" % [level, 100 * share])
		own(p, {"cup": level})
		set_health(q, 200)
		check(near(back.call(false, q, 100), 100 * share, 0.01) and near(back.call(true, q, 50), 0, 0.01), "Tin cup %d: the same for abilities only" % level)
	own(p, {"hose": 3, "cup": 3})
	set_health(q, 10)
	check(near(back.call(true, q, 100), 2, 0.01), "only health that was there: 2 from somebody at 10")
	q.alive = true
	set_health(q, 200)
	set_health(r, 200)
	run(1)
	set_health(p, 50)
	Session.server.damage(q, 60, p.id, true, false)
	var first := hp(p) - 50
	Session.server.damage(r, 60, p.id, true, false)
	var second := hp(p) - 50 - first
	check(near(first, 12, 0.01) and near(second, 4, 0.01), "a blast that reaches two: %.0f from the first, a third of that from the second" % first)
	run(1)
	set_health(q, 200)
	check(near(back.call(false, q, 60, true), 12, 0.01), "and the next blast starts afresh")
	p.kit.mods.salted(30, tick)
	set_health(q, 200)
	check(near(back.call(true, q, 100), 20 * 0.7, 0.01), "Salt cuts it like any healing (%.1f)" % (hp(p) - 50))
	p.kit.mods.forget()
	set_health(q, 200)
	set_health(p, 200)
	Session.server.damage(q, 100, p.id, false, true)
	check(hp(p) == 200, "never past full")
	# not from things, and not from a shield
	var s := hero("sunday", 1, YARD + Vector3(6, 0, -9))
	var bell = Session.things.add(s, Kit.TWO, YARD + Vector3(6, 0, -5), tick, tick + 1, tick + 300, 300)
	run(2)
	set_health(p, 50)
	Session.server.hurt_thing(bell, 100, p)
	check(hp(p) == 50 and bell.health < 300, "nothing from a bell")


func _stew() -> void:
	fresh()
	var p := someone(0, YARD)
	run(3)
	for level in [1, 2, 3]:
		own(p, {})
		run(1)
		set_health(p, 200)
		own(p, {"stew": level})
		run(1)
		check(p.max_health() == 200 + 12 * level and near(hp(p), 200 + 12 * level, 0.01), "Stew %d: %d health, and it comes filled" % [level, p.max_health()])
	set_health(p, 100)
	own(p, {})
	run(1)
	check(near(hp(p), 64, 0.01), "sold, it takes its 36 with it")
	own(p, {"stew": 3})
	run(1)
	check(near(hp(p), 100, 0.01), "and buying it again gives back what it took, no more")
	set_health(p, 10)
	own(p, {})
	run(1)
	check(near(hp(p), 1, 0.01) and p.alive, "selling it never kills")
	own(p, {"stew": 3})
	Session.server.damage(p, 999)
	run(1)
	Session.server.respawn(p)
	check(near(hp(p), 236, 0.01) and p.health == 236, "back from the dead it is full, Stew and all")
	Session.server.heal(p, 100)
	check(near(hp(p), 236, 0.01), "healing stops at full")
	for key: String in HEROES:
		var h: RefCounted = Built.all()[Heroes.find(key)]
		check(ceili(h.health * 1.18 / float(h.health_step)) <= 255, "%s with Stew still fits the health byte" % key)


func _mending() -> void:
	var gets := func(mine: Dictionary, theirs: Dictionary) -> float:
		fresh()
		var m := hero("merjensy", 0)
		var p := someone(0, YARD + Vector3(1, 0, 0))
		own(p, mine)
		own(m, theirs)
		run(1)
		set_health(p, 50)
		for i in 60:
			Session.server.healing.offer(p, 20.0, m)
			run(1)
		return hp(p) - 50
	for level in [1, 2, 3]:
		var got: float = gets.call({"bandage": level}, {})
		check(near(got, 20 * (1.0 + 0.1 * level), 0.05), "Bandage %d: a lamp's 20 a second are %.1f" % [level, got])
		got = gets.call({}, {"ladle": level})
		check(near(got, 20 * (1.0 + 0.06 * level), 0.05), "Ladle %d: the healer's 20 a second are %.1f" % [level, got])
	var both: float = gets.call({"bandage": 3}, {"ladle": 3})
	check(near(both, 28, 0.05), "the two together stop at +40%% (%.1f of 20)" % both)


## Every hero's weapon counts as a weapon, and attack speed quickens every one of them without touching the
## first blow.
func _weapons() -> void:
	var many := {"sunday": 4, "ines": 4, "koshen": 4, "merjensy": 20, "morra": 4, "moda": 16, "reva": 6, "azza": 4, "sella": 4, "korda": 20, "anka": 4, "mender": 4, "bali": 4, "lejen": 4}
	for key: String in HEROES:
		var away: float = 12.0 if key == "reva" else 2.5
		var plain := swings(key, {}, away, 420)
		var sharp := swings(key, {"whetstone": 3}, away, 200)
		check(not plain.is_empty() and not sharp.is_empty() and near(sharp[0][1], plain[0][1] * 1.18, 0.01),
				"%s: the weapon hits for %.1f, with Whetstone for %.1f" % [key, plain[0][1] if plain else -1.0, sharp[0][1] if sharp else -1.0])
		var quick := swings(key, {"oil": 3}, away, 420)
		var n: int = many[key]
		if plain.size() <= n or quick.size() <= n:
			check(false, "%s: only %d and %d hits" % [key, plain.size(), quick.size()])
			continue
		var share: float = float(quick[n][0] - quick[0][0]) / (plain[n][0] - plain[0][0])
		check(quick[0][0] == plain[0][0] and near(share, 1.0 / 1.21, 0.03),
				"%s: Oil can 3 leaves the first blow at tick %d and does %d in %.0f%% of the time" % [key, quick[0][0], n, share * 100])


func _hobnails() -> void:
	for level in [1, 2, 3]:
		fresh()
		var s := hero("sunday", 1, YARD + Vector3(0, 0, 6))
		var p := someone(0, YARD)
		var plain := someone(0, YARD + Vector3(2, 0, 0))
		own(p, {"hobnails": level})
		full(s)
		tap(s, Command.ULTIMATE)
		run(100)
		var held := [0, 0]
		for i in 100:
			held[0] += int(p.kit.status[Kit.SLOW] > 0 and p.kit.status[Kit.SILENCE] > 0)
			held[1] += int(plain.kit.status[Kit.SLOW] > 0)
			run(1)
		var ratio := float(p.kit.mods.held_for(150)) / 150
		check(near(ratio, 1.0 - 0.12 * level, 0.01) and held[0] < held[1], "Hobnails %d: a Toll lasts %d ticks less, a hold of 2.5 s only %.2f s" % [level, held[1] - held[0], 2.5 * ratio])


func _pack() -> void:
	for level in [0, 1, 2, 3]:
		fresh()
		var p := someone(0, YARD + Vector3(0, 0, 8))
		own(p, {"pack": level} if level else {})
		var v := pace(p)
		var from := p.global_position
		keys[p.id] = Command.FORWARD | Command.JUMP
		run(1)
		keys[p.id] = Command.FORWARD
		while not p.grounded:
			run(1)
		var far := from.distance_to(p.global_position)
		check(near(v, 7.0 * (1.0 + 0.02 * level), 0.02) and far < 6.8, "Light pack %d: %.2f m/s, and a jump still carries %.2f m" % [level, v, far])


func _battery() -> void:
	for level in [1, 2, 3]:
		fresh()
		var s := hero("sunday")
		own(s, {"battery": level})
		s.kit.charging = true
		var want := roundi(9000 * (1.0 - [0.05, 0.1, 0.15][level - 1]))
		s.kit.charge = want - 5
		run(4)
		var early := s.kit.can_use(Kit.ULTIMATE)
		run(2)
		run(50)
		check(not early and s.kit.can_use(Kit.ULTIMATE) and s.kit.charge == want, "Battery %d: Toll after %.0f s of play instead of 150, and no more is stored" % [level, want / 60.0])


# ---- the cards that are not a wait

func _sunday() -> void:
	var ok := []
	for n in range(1, 5):
		fresh()
		var s := hero("sunday")
		play(s, {"long_ring": n})
		tap(s, Command.ABILITY_1)
		run(28)
		var up := 0
		while s.kit.phase[Kit.ONE] != Phase.WAITING:
			run(1)
			up += int(s.kit.shield() > 0.0)
		ok.append(up)
	check(near(ok[1] - ok[0], 6, 0) and near(ok[3] - ok[0], 18, 0) and near(ok[0], 126, 1), "Long Ring: up for %s ticks with 1 to 4 points" % [ok])
	for card: Array in [["ring_walk", Kit.ONE], ["light_back", Kit.TWO]]:
		var got := []
		for n in range(1, 5):
			fresh()
			var s := hero("sunday", 0, YARD + Vector3(0, 0, 8))
			play(s, {card[0]: n})
			var plain := pace(s)
			got.append(roundi((pace(s, func() -> void:
				s.kit.phase[card[1]] = Phase.ACTIVE
				s.kit.left[card[1]] = 100
				if card[1] == Kit.TWO: # it is over when the bell is, so there must be one
					Session.things.add(s, Kit.TWO, YARD + Vector3(15, 0, 0), tick, tick, tick + 200, 300)) / plain - 1.0) * 100))
		check(got == [2, 4, 6, 8], "%s: %s%% faster while it lasts, and only then" % [card[0], got])
	ok = []
	for n in range(1, 5):
		fresh()
		var s := hero("sunday")
		play(s, {"thick_bell": n})
		ok.append(drop(s, YARD + Vector3(0, 0, -5)).health)
	check(ok == [312, 324, 336, 348], "Thick Bell: %s health" % [ok])
	ok = []
	for n in range(1, 5):
		fresh()
		var s := hero("sunday")
		play(s, {"warm_bell": n})
		var under := someone(0, YARD + Vector3(0, 0, -5))
		var outside := someone(0, YARD + Vector3(4, 0, -5))
		Session.things.add(s, Kit.TWO, YARD + Vector3(0, 0, -5), tick, tick + 1, tick + 241, 300)
		run(2)
		for q: Player in [under, outside]:
			Session.server._seats[q.id].hurt_at = tick
			set_health(q, 50)
		run(60)
		ok.append(roundi(hp(under) - 50))
		ok.append(roundi(hp(outside) - 50))
	check(ok == [2, 0, 4, 0, 6, 0, 8, 0], "Warm Bell: %s health a second under it, none beside it" % [ok])
	ok = []
	for n in range(0, 5):
		fresh()
		var s := hero("sunday")
		play(s, {"loud": n} if n else {})
		s.kit.charging = true
		s.kit.earn(100)
		ok.append(s.kit.charge)
		s.kit.deed(100)
		ok.append(s.kit.charge)
	check(ok == [100, 200, 110, 210, 120, 220, 130, 230, 140, 240], "Loud: what is stopped charges 10%% more per point, damage as before %s" % [ok])


func _ines() -> void:
	var got := []
	for n in range(0, 5):
		fresh()
		var p := hero("ines")
		play(p, {"fast_hands": n} if n else {})
		p.ammo = 2
		tap(p, Command.RELOAD)
		var ticks := 1
		while p.ammo < 6:
			run(1)
			ticks += 1
		got.append(ticks)
	check(near(got[0], 109, 1) and got[4] < got[3] and near(got[0] - got[4], 108 * 0.12, 1.5), "Fast Hands: a reload takes %s ticks" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var p := hero("ines")
		play(p, {"slow_glow": n} if n else {})
		Shots.add_mark(Session.server, p, tick, YARD + Vector3(0, 1.5, -10))
		var ticks := 0
		while Shots.hanging(p, tick).size() > 0:
			run(1)
			ticks += 1
		got.append(ticks)
	check(got == [480, 516, 552, 588, 624], "Slow Glow: misses hang %s ticks" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var p := hero("ines")
		play(p, {"old_debts": n} if n else {})
		p.kit.charging = true
		var foe := someone(1, YARD + Vector3(0, 0, -6))
		Shots.add_mark(Session.server, p, tick, YARD + Vector3(0, 1.2, -12))
		run(3)
		p.kit._owed = 0.0
		tap(p, Command.ABILITY_1)
		var before := p.kit.charge
		var ticks := 0
		while foe.health == 200 and ticks < 90:
			run(1)
			ticks += 1
		got.append(p.kit.charge - before - ticks)
	check(got[0] > 0 and got[1] - got[0] == 12 and got[4] - got[0] == 48, "Old Debts: a Recall hit gives %s ticks of charge" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var p := hero("ines", 0, YARD + Vector3(0, 0, 14))
		play(p, {"long_reel": n} if n else {})
		run(2)
		var most := 0
		for far in range(18, 26):
			for t in Session.things.all:
				t.gone = tick - 100
			Session.things.all.clear()
			var at: Vector3 = p.eye() + Vector3(0, 0, -(far - 0.05))
			Shots.add_mark(Session.server, p, tick, at)
			if Reel.pick(p, tick, Vector3.FORWARD):
				most = far
		got.append(most)
	check(got == [20, 21, 22, 23, 24], "Long Reel: reaches %s m" % [got])
	got = []
	var ran := []
	for n in range(0, 5):
		fresh()
		var p := hero("ines", 0, YARD + Vector3(0, 0, 8))
		play(p, {"loaded_reel": n, "running_start": n} if n else {})
		p.ammo = 1
		Shots.add_mark(Session.server, p, tick, YARD + Vector3(0, 1.4, 2))
		aims[p.id] = YARD + Vector3(0, 1.4, 2)
		run(2)
		tap(p, Command.ABILITY_2)
		run(22)
		got.append(p.ammo)
		aims[p.id] = YARD + Vector3(0, 1.62, -30)
		while p.pulled():
			run(1)
		run(10)
		ran.append(pace(p))
		keys[p.id] = Command.FORWARD
		run(60)
		if n == 4:
			run(20)
			var from := p.global_position
			run(10)
			ran.append(from.distance_to(p.global_position) * 6.0)
	check(got == [1, 2, 3, 4, 5], "Loaded Reel: with one round left there are %s after it" % [got])
	check(near(ran[1] / ran[0], 1.02, 0.005) and near(ran[4] / ran[0], 1.08, 0.005) and near(ran[5], ran[0], 0.05), "Running Start: %.1f to %.1f m/s after it, and %.1f two seconds later" % [ran[1], ran[4], ran[5]])


func _koshen() -> void:
	var got := []
	for n in range(0, 5):
		fresh()
		var k := hero("koshen")
		play(k, {"open_holes": n} if n else {})
		aims[k.id] = YARD + Vector3(0, 0, -7)
		run(10) # to stand on the ground
		tap(k, Command.ABILITY_2)
		var ends := Dig.ends(Session.things, k.slot, Kit.TWO, tick)
		got.append(ends[0].gone - ends[0].lands if ends else -1)
		if n == 4 and ends:
			run(54 + 460)
			check(k.kit.phase[Kit.TWO] == Phase.WAITING, "(the wait starts once the longest holes are shut)")
	check(got == [360, 384, 408, 432, 456], "Open Holes: open for %s ticks" % [got])
	got = []
	var rest := []
	for n in range(0, 5):
		fresh()
		var k := hero("koshen", 0, YARD + Vector3(0, 0, 8))
		play(k, {"up_and_out": n, "burrow_rest": n} if n else {})
		var plain := pace(k)
		got.append(pace(k, func() -> void: k.kit.hole_rest = 55) / plain)
		set_health(k, 100)
		Session.server._seats[k.id].hurt_at = tick
		k.hero.abilities[Kit.TWO].on_reached(Session.server, null, k, YARD)
		rest.append(roundi(hp(k) - 100))
	check(near(got[0], 1.0, 0.002) and near(got[1], 1.03, 0.005) and near(got[4], 1.12, 0.005), "Up and Out: %s times as fast just out of a hole" % [got.map(func(x: float) -> float: return snappedf(x, 0.01))])
	check(rest == [0, 4, 8, 12, 16], "Burrow Rest: going down heals %s" % [rest])
	got = []
	for n in range(0, 5):
		fresh()
		var k := hero("koshen")
		play(k, {"blood_scent": n} if n else {})
		var foe := someone(1, YARD + Vector3(0, 0, -20))
		k.kit._enter(k.hero.abilities[Kit.TWO], Kit.TWO, Phase.WAITING)
		Session.server.damage(foe, 500, k.id)
		got.append(840 - k.kit.left[Kit.TWO])
	check(got == [0, 45, 90, 135, 180], "Blood Scent: a takedown takes %s ticks off Dig" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var k := hero("koshen")
		play(k, {"wide_ear": n} if n else {})
		var most := 0
		for far in range(17, 24):
			var foe := someone(1, YARD + Vector3(0, 0, far - 0.05))
			acted.clear()
			keys[foe.id] = 0
			foe.velocity = Vector3(3, 0, 0)
			foe.grounded = true
			k.kit.phase[Kit.ONE] = Phase.ACTIVE
			k.kit.left[Kit.ONE] = k.hero.abilities[Kit.ONE].active
			k.hero.abilities[Kit.ONE].while_active(Session.server, k, Command.new())
			if foe.id in acted[-1].heard:
				most = far
			Session._drop(foe.id)
		got.append(most)
	check(got == [18, 19, 20, 21, 22], "Wide Ear: hears %s m off" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var k := hero("koshen", 1, YARD + Vector3(0, 0, 8))
		play(k, {"stonebreaker": n} if n else {})
		var s := hero("sunday", 0, YARD + Vector3(20, 0, 0))
		var bell = Session.things.add(s, Kit.TWO, YARD, tick, tick + 1, tick + 600, 300)
		aims[k.id] = YARD + Vector3(0, 1.4, 0)
		run(2)
		tap(k, Command.ALT)
		run(50)
		got.append(300 - bell.health)
	check(got == [50, 55, 60, 65, 70], "Stonebreaker: rubble takes %s off a bell" % [got])


func lamp(m: Player, at: Vector3) -> RefCounted:
	aims[m.id] = at
	tap(m, Command.ABILITY_2)
	run(34)
	for t in Session.things.all:
		if t.owner == m.slot and t.gone > tick and t.slot == Kit.TWO:
			return t
	return null


func _merjensy() -> void:
	var got := []
	var glass := []
	for n in range(0, 5):
		fresh()
		var m := hero("merjensy")
		play(m, {"spare_parts": n, "thick_glass": n} if n else {})
		var t := lamp(m, YARD + Vector3(0, 0, -4))
		glass.append(t.health)
		var foe := someone(1, YARD + Vector3(0, 0, -20))
		Session.server.hurt_thing(t, 500, foe)
		run(1)
		var ticks := 0
		while Lamp.count(m.kit, Lamp.RACK) < 3 and ticks < 400:
			run(1)
			ticks += 1
		got.append(ticks)
	check(near(got[0], 360, 1) and got[0] - got[1] == 15 and got[0] - got[4] == 60, "Spare Parts: a lost lamp is back after %s ticks" % [got])
	check(glass == [75, 78, 81, 84, 87], "Thick Glass: %s health" % [glass])
	got = []
	for n in range(0, 5):
		fresh()
		var m := hero("merjensy", 0, YARD + Vector3(0, 0, 8))
		play(m, {"long_throw": n} if n else {})
		var t := lamp(m, YARD + Vector3(0, 0, -25))
		got.append(Vector2(t.pos.x - m.global_position.x, t.pos.z - m.global_position.z).length() if t else -1.0)
	check(near(got[0], 12.0, 0.3) and near(got[4] - got[0], 3.0, 0.1) and near(got[2] - got[0], 1.5, 0.1), "Long Throw: %s m" % [got.map(func(x: float) -> float: return snappedf(x, 0.1))])
	got = []
	for n in range(0, 5):
		fresh()
		var m := hero("merjensy")
		var friend := someone(0, YARD + Vector3(1.5, 0, 0))
		play(m, {"own_light": n, "strong_feed": n} if n else {})
		var t := lamp(m, YARD + Vector3(0, 0, -2))
		for q: Player in [m, friend]:
			Session.server._seats[q.id].hurt_at = tick
			set_health(q, 50)
		run(60)
		got.append([roundi(hp(m) - 50), roundi(hp(friend) - 50)])
		aims[m.id] = t.pos + Vector3(0, 0.35, 0)
		keys[m.id] = Command.FIRE
		run(20)
		set_health(friend, 50)
		Session.server._seats[friend.id].hurt_at = tick
		run(60)
		got[n].append(roundi(hp(friend) - 50))
	check(got == [[13, 25, 60], [14, 25, 62], [15, 25, 63], [16, 25, 65], [16, 25, 66]], "Own Light and Strong Feed: a second heals [her, a friend, a friend by a fed lamp] %s" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var m := hero("merjensy")
		play(m, {"afterglow": n} if n else {})
		var foe := someone(1, YARD + Vector3(0, 0, -3))
		lamp(m, YARD + Vector3(0, 0, -4))
		run(5)
		foe.place(YARD + Vector3(0, 0, -24), 0)
		var ticks := 0
		while Session.reveals.shows(0, foe.slot):
			run(1)
			ticks += 1
		got.append(ticks)
	check(near(got[0], 30, 1) and got[1] - got[0] == 15 and got[4] - got[0] == 60, "Afterglow: seen for %s ticks after the light" % [got])
	got = []
	for n in range(0, 5):
		fresh()
		var m := hero("merjensy")
		play(m, {"long_watch": n} if n else {})
		full(m)
		tap(m, Command.ULTIMATE)
		var ticks := 0
		for i in 700:
			ticks += int(m.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE)
			run(1)
		got.append(ticks)
	check(near(got[0], 480, 1) and got[1] - got[0] == 18 and got[4] - got[0] == 72, "Long Watch: All lights for %s ticks" % [got])


func _morra() -> void:
	var got := []
	var mend := []
	for n in range(0, 5):
		fresh()
		var p := hero("morra")
		play(p, {"strong_cloth": n, "quick_mend": n} if n else {})
		run(75)
		var t = Kite.kite(Session.things, p.slot, tick)
		if t.health == 250 and n: # it was up before the card was
			p.kit.mods._work_out()
		got.append(Kite.whole(p))
		t.health = 0
		run(1)
		var ticks := 0
		while Kite.mode(Kite.kite(Session.things, p.slot, tick)) == Kite.DOWN and ticks < 700:
			run(1)
			ticks += 1
		mend.append(ticks)
		got.append(Kite.kite(Session.things, p.slot, tick).health)
	check(got == [250, 250, 260, 260, 270, 270, 280, 280, 290, 290], "Strong Cloth: a new kite has %s health" % [got])
	check(near(mend[0], 600, 1) and mend[0] - mend[1] == 18 and mend[0] - mend[4] == 72, "Quick Mend: back after %s ticks" % [mend])
	got = []
	for n in range(0, 5):
		fresh()
		var p := hero("morra", 0, YARD + Vector3(0, 0, 6))
		play(p, {"fast_kite": n} if n else {})
		run(75)
		var t = Kite.kite(Session.things, p.slot, tick)
		keys[p.id] = Command.FORWARD
		run(35)
		var from: Vector3 = t.pos
		run(30)
		keys[p.id] = 0
		got.append(Vector2(t.pos.x - from.x, t.pos.z - from.z).length() * 2.0)
	check(near(got[0], 3.0, 0.05) and near(got[1], 3.18, 0.05) and near(got[4], 3.72, 0.05), "Fast Kite: %s m/s" % [got.map(func(x: float) -> float: return snappedf(x, 0.01))])
	got = []
	for n in range(0, 5):
		fresh()
		var p := hero("morra")
		play(p, {"quick_charge": n} if n else {})
		run(62)
		Kite.state(p).charge = 0
		var ticks := 0
		while Kite.state(p).charge < 600:
			run(1)
			ticks += 1
		got.append(ticks)
	check(near(got[0], 600, 0) and near(got[1], 582, 2) and near(got[4], 528, 2), "Quick Charge: full power after %s ticks" % [got])
	got = []
	var hung := []
	for n in range(0, 5):
		fresh()
		var p := hero("morra")
		play(p, {"long_stake": n, "long_ride": n} if n else {})
		run(75)
		tap(p, Command.ABILITY_2)
		run(30)
		while p.pulled():
			run(1)
		var ticks := 0
		while p.kit.phase[Kit.TWO] == Phase.ACTIVE:
			run(1)
			ticks += 1
		hung.append(ticks)
		run(120)
		acted.clear()
		tap(p, Command.ABILITY_1)
		ticks = 0
		var from := -1
		while ticks < 900:
			run(1)
			ticks += 1
			if from < 0 and acted.any(func(a: Dictionary) -> bool: return a.ability == "staked"):
				from = ticks
			if acted.any(func(a: Dictionary) -> bool: return a.ability == "reel"):
				break
		got.append(ticks - from)
	check(near(got[0], 600, 1) and got[1] - got[0] == 30 and got[4] - got[0] == 120, "Long Stake: holds %s ticks" % [got])
	check(near(hung[0], 240, 2) and hung[1] - hung[0] == 15 and hung[4] - hung[0] == 60, "Long Ride: glides %s ticks" % [hung])


# ---- as part of the predicted state

func _plan() -> void:
	var p := hero("sunday")
	run(3)
	var items := slots({"pack": 3})
	p.kit.mods.plan(tick + 12, items, PackedByteArray([1, 0, 0, 4, 2, 2, 3, 0]))
	run(11)
	var before := p.kit.mods.any()
	run(1)
	check(not before and p.kit.mods.items == items, "a change counts from exactly the command it was announced for")
	var bytes: PackedByteArray = p.kit.save()
	var q := hero("sunday", 0, YARD + Vector3(3, 0, 0))
	q.kit.load_state(bytes)
	check(q.kit.mods.items == items and q.kit.mods.cards == p.kit.mods.cards and q.kit.save() == bytes and q.kit.mods.item("pack") == 6.0, "it travels with the state, and comes out the same")
	p.kit.status[Kit.SLOW] = 9
	p.kit.under = 3
	p.kit.under_to = YARD
	q.kit.load_state(p.kit.save())
	check(q.kit.save() == p.kit.save(), "also with everything else in it")
	p.kit.under = 0
	own(q, {})
	play(q, {})
	var clean: PackedByteArray = q.kit.save()
	p.kit.load_state(clean)
	check(not p.kit.mods.any(), "and someone who owns nothing any more has nothing")
	p.kit.mods.plan(tick + 1, items, PackedByteArray(NONE))
	run(2)
	Session.set_hero(p, Heroes.find("ines"))
	check(p.kit.mods.items == items and p.kit.mods.cards == PackedByteArray(NONE), "another hero keeps the items, not the last one's cards")
	p.alive = false
	p.kit.mods.plan(tick + 1, PackedByteArray([3, 0, 0, 3]), PackedByteArray(NONE))
	run(2)
	check(p.kit.mods.items[3] == 3, "it reaches the dead too")
	p.alive = true


## Runs the same commands again from every moment, with things bought in the middle, for each hero.
func _again() -> void:
	for key: String in HEROES:
		fresh()
		var p := hero(key, 0, YARD + Vector3(0, 0, 8))
		p.kit.charging = true
		run(75 if key == "morra" else 5)
		play(p, _some(key))
		if key == "ines":
			for i in 3:
				Shots.add_mark(Session.server, p, tick - i, YARD + Vector3(i - 1, 1.4, -2))
		p.ammo = 3 if key == "ines" else p.ammo
		var watch := slots({"watch": 2, "pack": 2})
		var pack := slots({"watch": 2, "pack": 3, "oil": 3, "stew": 1})
		p.kit.mods.plan(tick + 40, watch, p.kit.mods.cards)
		p.kit.mods.plan(tick + 90, pack, p.kit.mods.cards)
		p.safe_until = 0
		var states := []
		var commands := []
		for i in 170:
			var c := Command.new()
			c.tick = tick + 1 + i
			c.yaw = 0.0
			c.pitch = -0.1
			c.buttons = Command.FORWARD if i < 60 or i > 100 else Command.BACK
			if i in range(4, 7):
				c.buttons |= Command.ABILITY_1
			if i in range(60, 63):
				c.buttons |= Command.ABILITY_2
			if i in [30, 31, 120]:
				c.buttons |= Command.JUMP
			if i == 100:
				c.buttons |= Command.RELOAD
			if i >= 104:
				c.buttons |= Command.FIRE
			states.append(p.save())
			commands.append(c)
			if i == 80:
				p.kit.affect(Kit.SLOW, 60, 50)
				states[-1] = p.save()
			p.step(c)
		var end := p.save()
		var held: PackedByteArray = p.kit.save()
		var worst := 0.0
		var same := 0
		for from in range(0, states.size()):
			if from <= 80 and from > 0:
				continue # the slow comes from outside the commands
			p._tick = commands[from].tick - 1
			p.load_state(states[from])
			for i in range(from, commands.size()):
				if i == 80 and from < 80:
					p.kit.affect(Kit.SLOW, 60, 50)
				p.step(commands[i])
			worst = maxf(worst, (end[0] as Vector3).distance_to(p.global_position))
			same += int(p.save()[8] == end[8] and p.save()[3] == end[3] and p.save()[5] == end[5] and p.kit.save() == held)
		check(worst < 0.003 and same == 90 and p.kit.mods.items == pack, "%s, with two things bought on the way, ends the same from any moment (%.2f cm off at worst, %d of 90)" % [key, worst * 100, same])


## Five cards that touch prediction, where the hero has them.
func _some(key: String) -> Dictionary:
	return {"sunday": {"long_ring": 4, "quick_ring": 3, "ring_walk": 3, "light_back": 1, "quick_bell": 1},
			"ines": {"fast_hands": 4, "quick_recall": 2, "quick_reel": 1, "loaded_reel": 2, "running_start": 3},
			"koshen": {"quick_dig": 3, "up_and_out": 4, "quick_ear": 3, "open_holes": 1, "wide_ear": 1},
			"merjensy": {"spare_parts": 4, "long_throw": 3, "quick_overload": 3, "long_watch": 1, "thick_glass": 1},
			"morra": {"quick_stake": 4, "long_ride": 4, "quick_ride": 2, "strong_cloth": 1, "fast_kite": 1},
			"moda": {"quick_shell": 4, "quick_wall": 4, "long_wall": 2, "cold_barrels": 1, "quick_vent": 1},
			"reva": {"quick_dash": 4, "clean_catch": 3, "quick_rush": 3, "long_rush": 1, "fast_blade": 1},
			"azza": {"quick_frost": 4, "quick_drain": 4, "long_frost": 2, "wide_frost": 1, "far_fire": 1},
			"sella": {"quick_harvest": 4, "quick_sling": 4, "quick_fill": 2, "long_float": 1, "far_lob": 1},
			"korda": {"quick_spool": 4, "quick_flip": 3, "quick_playback": 3, "spare_tape": 1, "long_play": 1},
			"anka": {"quick_lift": 4, "deep_iron": 2, "steady_walk": 3, "quick_charge": 2, "long_hold": 1},
			"mender": {"quick_gob": 4, "deep_quill": 3, "thick_sap": 3, "quick_leap": 1, "strong_legs": 1},
			"bali": {"quick_hands": 4, "long_dive": 3, "swift_feet": 3, "long_arm": 1, "quick_feet": 1},
			"lejen": {"fast_hands": 4, "quick_empty": 3, "good_boots": 3, "long_walk": 1, "tight_fan": 1}}[key]


# ---- the shop's rules

func _pay() -> void:
	var r := Rules.new()
	r.add(1, 0, false)
	r.add(2, 1, false)
	check(r.purses[1].scrap == Rules.START and Rules.START >= 300 and Rules.START < 600, "everyone starts with %d: one item, not two" % Rules.START)
	r.pay(1, "damage", 200)
	r.pay(1, "kill", 1)
	r.pay(1, "nonsense", 5)
	check(near(r.purses[1].scrap - Rules.START, 200 * Rules.DAMAGE + Rules.KILL, 0.01), "killing a healthy enemy alone is worth %d" % (200 * Rules.DAMAGE + Rules.KILL))
	r.pay_crew(0, 150)
	check(near(r.purses[2].scrap, Rules.START, 0.01), "a capture pays that crew only")
	r.add(3, 1, false)
	var mean: float = (r.purses[1].earned + r.purses[2].earned) / 2.0
	check(near(r.purses[3].scrap, Rules.START + mean, 0.01), "who comes in the middle starts with what the others earned on average")
	r.new_match()
	check(r.purses.values().all(func(p: Rules.Purse) -> bool: return p.scrap == Rules.START and p.items == Items.none()), "a new match starts from nothing")


func _buying() -> void:
	var r := Rules.new()
	r.add(1, 0, false)
	var p: Rules.Purse = r.purses[1]
	var salt := Items.find("salt")
	var stew := Items.find("stew")
	p.scrap = 1000
	check(r.next_price(1, salt) == 300 and r.buy(1, salt) and p.scrap == 700, "Salt for 300")
	check(r.next_price(1, salt) == 600 and r.buy(1, salt) and p.scrap == 100 and Items.level_of(p.items[0]) == 2 and p.items[1] == 0,
			"its second level for twice that, in the same slot: nothing is owned twice")
	check(not r.buy(1, salt) and not r.buy(1, stew) and p.scrap == 100, "nothing without the scrap for it")
	check(r.undo(1) and p.scrap == 700 and Items.level_of(p.items[0]) == 1 and r.undo(1) and p.scrap == 1000 and p.items[0] == 0 and not r.undo(1), "undo gives it all back, step by step")
	p.scrap = 1000
	r.buy(1, stew)
	check(r.refund(1, 0) == 300 and r.sell(1, 0) and p.scrap == 1000 and p.items[0] == 0, "sold on the same visit it comes back whole")
	check(r.undo(1) and p.scrap == 700 and item_of(p.items[0]) == "stew", "and the sale can be taken back")
	r.leave(1)
	check(not r.undo(1) and item_of(p.items[0]) == "stew", "not after leaving the shop")
	check(r.refund(1, 0) == 225, "after that it sells for three quarters")
	p.scrap = 5000
	r.buy(1, stew)
	check(r.refund(1, 0) == 225 + 600, "three quarters of the old level and all of the new one")
	check(r.sell(1, 0) and p.scrap == 5000 - 600 + 825, "(sold)")
	check(r.undo(1) and r.undo(1) and p.scrap == 5000 and Items.level_of(p.items[0]) == 1 and not r.undo(1), "both taken back, to the scrap exactly")
	r.sell(1, 0)
	r.buy(1, stew)
	r.sell(1, 0)
	check(p.scrap == 5225 and p.items[0] == 0, "sell, buy again, sell: no more than one sale's worth (%d)" % p.scrap)
	r.leave(1)
	p.scrap = 99999
	for key: String in ["salt", "stew", "coat", "plate"]:
		r.buy(1, Items.find(key))
	check(Array(p.items).count(0) == 0, "four slots, any mix")
	check(not r.buy(1, Items.find("hose")) and r.next_price(1, Items.find("hose")) == 0, "no fifth thing")
	check(r.buy(1, salt) and Items.level_of(p.items[0]) == 2, "but what is owned still goes up")
	check(r.buy(1, salt) and not r.buy(1, salt) and Items.level_of(p.items[0]) == 3, "three levels and no more")
	var had := p.scrap
	r.sell(1, 2)
	check(r.buy(1, Items.find("hose")) and item_of(p.items[2]) == "hose" and p.scrap == had + 300 - 350, "a sold slot takes the next thing")
	var bad := 0
	for at: int in [-1, 20, 99999, -99999]:
		bad += int(r.buy(1, at))
	for slot: int in [-1, 4, 99999, -99999]:
		bad += int(r.sell(1, slot))
	check(bad == 0 and not r.buy(77, 0) and not r.sell(77, 0), "nothing that does not exist, and nobody who does not")


func _bots() -> void:
	var foes := ["sunday", "merjensy", "ines", "azza", "koshen"]
	for key: String in HEROES:
		var known: bool = Rules.BUILDS.has(key) and Rules.BUILDS[key].all(func(w: String) -> bool: return w == "armour" or Items.find(w) >= 0)
		var r := Rules.new()
		r.add(1, 0, true)
		r.purses[1].scrap = 100000
		r.bot_buys(1, key, foes)
		var names := {}
		for has in r.purses[1].items:
			names[item_of(has)] = Items.level_of(has)
		check(known and r.wish(1, key, foes) < 0 and not names.has("") and names.size() == 4 and names.values().all(func(n: int) -> bool: return n >= 1 and n <= 3),
				"a bot playing %s knows its build and ends with four different things: %s" % [key, names])
	var r := Rules.new()
	r.add(1, 0, true)
	r.purses[1].scrap = 100000
	r.bot_buys(1, "ines", ["sunday", "ines"])
	check(Items.slot_of(r.purses[1].items, Items.find("salt")) < 0, "no Salt where nobody heals")
	r = Rules.new()
	r.add(1, 0, true)
	r.purses[1].scrap = 100000
	r.bot_buys(1, "ines", ["merjensy", "ines", "moda"])
	check(Items.slot_of(r.purses[1].items, Items.find("salt")) >= 0, "Salt against a healer")
	check(Rules.armour(["sunday", "ines", "azza"]) == "plate" and Rules.armour(["sella", "azza", "ines"]) == "coat", "a plate against weapons, a coat against abilities")
	# full, and the healers are gone: once play is on, the Salt is sold for something that works
	var p: Rules.Purse = r.purses[1]
	p.items = slots({"salt": 1, "whetstone": 3, "oil": 3, "plate": 3})
	p.scrap = 100000
	r.bot_buys(1, "ines", ["sunday", "ines"], false)
	check(Items.slot_of(p.items, Items.find("salt")) >= 0, "not while heroes are still being picked")
	r.bot_buys(1, "ines", ["sunday", "ines"], true)
	check(Items.slot_of(p.items, Items.find("salt")) < 0 and Items.slot_of(p.items, Items.find("chalk")) >= 0, "then it goes, and Chalk takes its slot")


## The node in a running game.
func _flow() -> void:
	var a := someone(0, Vector3(-79, 0, 0), SUNDAY)
	var b := someone(1, Vector3(79, 0, 0), SUNDAY)
	run(2, true)
	var shop: Node = game.shop
	var purse: Rules.Purse = shop.rules.purses[a.id]
	check(game.rules.phase == RoundRules.Phase.VOTE and shop.may_buy(a, game.rules.phase) and is_equal_approx(purse.scrap, Rules.START), "the shop is open during the vote, and nobody earns yet")
	var pack := Items.find("pack")
	var salt := Items.find("salt")
	shop._buy_for(a, pack)
	var from := tick
	var on := -1
	for i in 20:
		run(1, true)
		if a.kit.mods.item("pack") > 0.0 and on < 0:
			on = tick - from
	check(on == Session.things.notice, "bought, it counts from %d ticks later" % on)
	shop._undo_for(a)
	run(15, true)
	check(a.kit.mods.item("pack") == 0.0 and purse.scrap == Rules.START, "undone, it is gone again")
	shop._buy_for(a, pack)
	shop._sell_for(a, 0)
	run(15, true)
	check(a.kit.mods.item("pack") == 0.0 and purse.scrap == Rules.START, "and sold again during the vote, for all of it")
	shop._buy_for(a, pack)
	game.rules.debug_skip_vote()
	run(3, true)
	check(game.rules.phase == RoundRules.Phase.PLAY, "(the round is on)")
	a.place(Vector3(-79, 0.02, 0), 0)
	run(60, true)
	check(near(purse.scrap, Rules.START - 300 + Rules.TRICKLE * 61 / 60.0, 0.2), "a second of play is worth %.1f" % Rules.TRICKLE)
	var may := []
	for at: Vector3 in [Vector3(-79, 0, 0), YARD, Vector3(79, 0, 0), Vector3(0, 0, 0)]:
		a.place(at + Vector3(0, 0.02, 0), 0)
		may.append(shop.may_buy(a, game.rules.phase))
	check(may == [true, false, false, false], "in play one buys at home, not in the yard, at theirs or on the point %s" % [may])
	var room := Vector3.INF
	for r in 2:
		for at in MapData.tunnel_spots(1, r):
			if MapData.in_own_room(0, at):
				room = at
	if room != Vector3.INF:
		a.place(room + Vector3(0, 0.02, 0), 0)
		check(shop.may_buy(a, game.rules.phase) and not shop.may_buy(b, RoundRules.Phase.RESULT), "and in a tunnel room of one's own; nobody between rounds")
	a.place(YARD, 0)
	purse.scrap = 5000.0
	var had := purse.items.duplicate()
	run(1, true)
	shop._buy_for(a, salt)
	shop._sell_for(a, 0)
	shop._undo_for(a)
	check(purse.items == had and near(purse.scrap, 5000.0, 0.2), "asking from the yard does nothing: not buy, sell or undo")
	Session.server.damage(a, 1000, b.id)
	run(1, true)
	shop._buy_for(a, salt)
	check(Items.level_of(purse.items[1]) == 1, "dead one may")
	run(20, true)
	check(a.kit.mods.item("salt") == 10.0, "and has it before coming back")
	check(a.kit.mods.item("pack") == 2.0, "with what was bought before")
	run(400, true)
	a.place(Vector3(3, 0.5, 3), 0)
	var before := purse.scrap
	run(60, true)
	check(near(purse.scrap - before, Rules.TRICKLE + Rules.PRESENCE, 0.2), "on the point a second is worth %.1f" % (purse.scrap - before))
	before = purse.scrap
	game._tell({"type": "captured", "crew": 0})
	game._tell({"type": "round_end", "winner": 1, "points": [0, 1], "reason": "time"})
	check(near(purse.scrap - before, Rules.OBJECTIVE + Rules.ROUND_LOST, 0.01), "a capture and a lost round pay %d" % (Rules.OBJECTIVE + Rules.ROUND_LOST))
	# Thermos: at the point, fight or no fight
	a.kit.mods.own(slots({"thermos": 3}), a.kit.mods.cards)
	purse.items = slots({"thermos": 3})
	run(15, true)
	a.place(Vector3(3, 0.5, 3), 0)
	run(10, true)
	set_health(a, 100)
	run(60, true)
	check(near(hp(a) - 100, 12, 0.6), "Thermos 3: %.1f health in a second on the point, just hurt" % (hp(a) - 100))
	a.place(YARD, 0)
	run(10, true)
	set_health(a, 100)
	run(60, true)
	check(near(hp(a), 100, 0.01), "and none anywhere else")
	# Matches: out of a room
	if room != Vector3.INF:
		purse.items = slots({"matches": 2})
		run(20, true)
		a.place(room + Vector3(0, 0.02, 0), 0)
		run(10, true)
		check(a.kit.mods.hurts(true, tick) == 1.0, "Matches: nothing while inside")
		a.place(YARD, 0)
		run(2, true)
		check(near(a.kit.mods.hurts(true, tick), 1.12, 0.001), "and 12% more on coming out")
	game._tell({"type": "match_start"})
	run(15, true)
	check(purse.items == Items.none() and not a.kit.mods.item("salt"), "a new match takes everything back")


## Which cards count, and when they are locked.
func _sets() -> void:
	game.bot_heroes = true
	var a := someone(0, Vector3(-79, 0, 0), SUNDAY)
	run(2, true)
	var shop: Node = game.shop
	var mine := PackedByteArray([4, 4, 1, 1, 2, 0, 0, 0])
	run(700, true)
	Session.set_hero(a, SUNDAY) # by now they wear what they picked
	run(1, true)
	shop._take_set(a, "sunday", mine)
	run(20, true)
	check(a.kit.mods.cards == mine, "a set chosen during the vote counts at once, to try behind the doors")
	game.rules.debug_skip_vote()
	run(20, true)
	game._wear(a.id)
	Session.set_hero(a, SUNDAY)
	run(20, true)
	check(a.kit.mods.cards == mine, "and still when the round starts")
	var other := PackedByteArray([0, 0, 1, 1, 2, 4, 4, 0])
	check(not shop.rules.set_cards(a.id, "sunday", PackedByteArray([4, 4, 4, 4, 4, 0, 0, 0])) and not shop.rules.set_cards(a.id, "sunday", PackedByteArray([200, 0, 0, 0, 0, 0, 0, 0])), "sets that nobody may play are thrown away")
	shop._take_set(a, "sunday", other)
	run(20, true)
	check(a.kit.mods.cards == mine and shop.rules.cards(a.id, "sunday") == mine, "once the doors have opened a change is refused")
	shop._take_set(a, "sunday", PackedByteArray([4, 4, 4, 4, 4, 0, 0, 0]))
	shop._take_set(a, "sunday", PackedByteArray([200, 0, 0, 0, 0, 0, 0, 0]))
	shop._take_set(a, "ghost", mine)
	check(shop.rules.cards(a.id, "sunday") == mine, "and so are sets that nobody may play")
	Session.set_hero(a, Heroes.find("ines"))
	run(20, true)
	check(a.kit.mods.cards == Cards.ready_made("ines"), "someone who never chose any plays the ready-made ones")
	game.bot_heroes = false


## Theirs is never told before play, and their scrap never.
func _secret() -> void:
	var a := someone(0, Vector3(-79, 0, 0), SUNDAY)
	var b := someone(1, Vector3(79, 0, 0), SUNDAY)
	run(3, true)
	var shop: Node = game.shop
	shop._buy_for(b, Items.find("salt"))
	run(20, true)
	var v: Dictionary = shop._view_for(0, a.id)
	check(v[b.id] == [-1, Items.none(), PackedByteArray(NONE), false, []], "during the vote the others' purchase is not in what we are sent")
	check(shop._view_for(1, b.id)[b.id][3] and not shop._view_for(1, a.id)[b.id][3], "only they themselves are told that they can undo it")
	game.rules.debug_skip_vote()
	run(3, true)
	v = shop._view_for(0, a.id)
	check(v[b.id][1][0] == Items.code(Items.find("salt"), 1) and v[b.id][4].is_empty() and v[a.id][4].size() == 4 and v[b.id][0] == -1 and v[a.id][0] >= 0, "in play it is, and still not their scrap")
