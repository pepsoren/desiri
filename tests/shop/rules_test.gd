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
	parts = ["data", "plain", "waits", "salt", "crowbar", "dye", "hobnails", "coat", "mending", "pack", "battery",
			"sunday", "ines", "koshen", "merjensy", "morra", "plan", "again", "pay", "buying", "bots", "flow", "sets", "secret"]


# ---- helpers

func hero(key: String, crew := 0, at := YARD, look := Vector3.INF) -> Player:
	return someone(crew, at, Heroes.find(key), look)


## They own these items, {key: level}, at once.
func own(p: Player, what: Dictionary) -> void:
	var items := PackedByteArray([0, 0, 0, 0])
	for key: String in what:
		var at := Items.find(key)
		items[at[0]] = Items.code(at[1], what[key])
	p.kit.mods.own(items, p.kit.mods.cards)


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
	for category in Items.ALL.size():
		ok = ok and Items.ALL[category].size() >= 2 and Items.ALL[category].size() <= 3
		for kind: int in Items.ALL[category].size():
			var it: Dictionary = Items.ALL[category][kind]
			ok = ok and it.steps.size() == 3 and it.steps[0] < it.steps[1] and it.steps[1] < it.steps[2] and not keys_seen.has(it.key)
			keys_seen[it.key] = true
			for level in range(1, 4):
				var code := Items.code(kind, level)
				ok = ok and Items.kind_of(code) == kind and Items.level_of(code) == level and Items.price(category, kind, level) == it.price * level and code <= 9
	check(ok and keys_seen.size() == 11, "11 items in four categories, three levels each, prices once, twice and three times")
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
	check(Items.number(Items.ALL[0][0], 2) == "30%" and Items.number(Items.ALL[0][2], 2) == "1.5 s", "levels read 30%, 1.5 s")
	check(Cards.says(Cards.list("sunday")[0], 3) == "Ring holds 0.3 s longer", "and a card: " + Cards.says(Cards.list("sunday")[0], 3))


## With nothing owned nothing differs from the plain numbers, and not a byte more is sent.
func _plain() -> void:
	for key: String in HEROES:
		fresh()
		var p := hero(key)
		var m: Mods = p.kit.mods
		var same := not m.any() and m.run(p.kit) == 1.0 and m.healed(tick) == 1.0 and m.blast() == 1.0 and m.regen() == 1.0 \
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
					var want := roundi(a.wait * (1.0 - [0.03, 0.06, 0.09][level - 1]))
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
		check(near(plain, 10.0, 0.01) and near(cut, 10.0 * (1.0 - level * 0.15), 0.01) and near(after, 10.0, 0.01),
				"Salt %d: a lamp gives %.1f instead of %.1f in half a second, and all of it again 2 s after the hit (%.1f)" % [level, cut, plain, after])
	fresh()
	var p := someone(0, YARD)
	p.kit.mods.salted(45, tick)
	p.kit.mods.salted(15, tick + 60)
	check(near(p.kit.mods.cut(tick + 100), 0.45, 0.001) and near(p.kit.mods.cut(tick + 150), 0.15, 0.001) and p.kit.mods.cut(tick + 181) == 0.0,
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


func _dye() -> void:
	for level in [1, 2, 3]:
		fresh()
		var p := someone(0, YARD)
		var q := someone(1, YARD + Vector3(0, 0, -9))
		own(p, {"dye": level})
		run(2)
		Session.server.damage(q, 5, p.id)
		var ticks := 0
		while Session.reveals.shows(0, q.slot) and ticks < 300:
			run(1)
			ticks += 1
		check(near(ticks, [60, 90, 120][level - 1], 2) and not Session.reveals.shows(1, p.slot), "Dye %d: their crew is shown who was hit for %.1f s" % [level, ticks / 60.0])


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


func _coat() -> void:
	for level in [1, 2, 3]:
		fresh()
		var foe := someone(1, YARD + Vector3(0, 0, 9))
		var p := someone(0, YARD)
		own(p, {"coat": level})
		run(1)
		Session.server.damage(p, 100, foe.id, true)
		var burst := 200 - hp(p)
		set_health(p, 200)
		Session.server.damage(p, 100, foe.id)
		check(near(burst, 100 - 5 * level, 0.01) and near(200 - hp(p), 100, 0.01), "Thick coat %d: a burst of 100 does %.0f, a shot of 100 does 100" % [level, burst])
	# what counts as a burst or an ultimate, from the real things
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
	check(near(200 - hp(q), 90 * 0.85, 0.01), "an Overload is one (%.1f of 90)" % (200 - hp(q)))
	fresh()
	var k := hero("koshen", 1, YARD + Vector3(0, 0, 12))
	q = someone(0, YARD)
	own(q, {"coat": 3})
	full(k)
	aims[k.id] = YARD
	tap(k, Command.ULTIMATE)
	run(125)
	check(near(200 - hp(q), 100 * 0.85, 0.01), "a Cave-in too (%.1f of 100)" % (200 - hp(q)))


func _mending() -> void:
	for level in [1, 2, 3]:
		fresh()
		var m := hero("merjensy", 0)
		var p := someone(0, YARD + Vector3(1, 0, 0))
		own(p, {"bandage": level})
		run(1)
		set_health(p, 50)
		for i in 60:
			Session.server.healing.offer(p, 20.0, m)
			run(1)
		check(near(hp(p) - 50, 20 * (1.0 + 0.1 * level), 0.05), "Bandage %d: a lamp's 20 a second are %.1f" % [level, hp(p) - 50])
	for level in [1, 2, 3]:
		fresh()
		var p := someone(0, YARD)
		var mate := someone(0, YARD + Vector3(2, 0, 0))
		var late := someone(0, YARD + Vector3(4, 0, 0))
		var foe := someone(1, YARD + Vector3(0, 0, -9))
		for q: Player in [p, mate, late]:
			own(q, {"flask": level})
			set_health(q, 50)
		Session.server.damage(foe, 10, late.id)
		run(365)
		for q: Player in [p, mate, late]:
			set_health(q, 50)
		Session.server.damage(foe, 10, mate.id)
		Session.server.damage(foe, 300, p.id)
		check(hp(p) == 50 + 10 * level and hp(mate) == 50 + 10 * level and hp(late) == 50, "Flask %d: %d health for the kill and for a part in it, none for a hit six seconds old" % [level, 10 * level])
	for level in [1, 2, 3]:
		fresh()
		var p := someone(0, YARD)
		own(p, {"rations": level})
		run(300)
		set_health(p, 50)
		Session.server._seats[p.id].hurt_at = tick - 300
		run(60)
		check(near(hp(p) - 50, 30 * (1.0 + 0.15 * level), 0.05), "Rations %d: %.1f health a second out of a fight" % [level, hp(p) - 50])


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
		check(near(v, 7.0 * (1.0 + 0.015 * level), 0.02) and far < 6.8, "Light pack %d: %.2f m/s, and a jump still carries %.2f m" % [level, v, far])


func _battery() -> void:
	for level in [1, 2, 3]:
		fresh()
		var s := hero("sunday")
		own(s, {"battery": level})
		s.kit.charging = true
		var want := roundi(9000 * (1.0 - [0.04, 0.07, 0.1][level - 1]))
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
	check(got == [[10, 20, 45], [11, 20, 47], [12, 20, 48], [13, 20, 50], [14, 20, 51]], "Own Light and Strong Feed: a second heals [her, a friend, a friend by a fed lamp] %s" % [got])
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
	var items := PackedByteArray([0, 0, 0, 3])
	p.kit.mods.plan(tick + 12, items, PackedByteArray([1, 0, 0, 4, 2, 2, 3, 0]))
	run(11)
	var before := p.kit.mods.any()
	run(1)
	check(not before and p.kit.mods.items == items, "a change counts from exactly the command it was announced for")
	var bytes: PackedByteArray = p.kit.save()
	var q := hero("sunday", 0, YARD + Vector3(3, 0, 0))
	q.kit.load_state(bytes)
	check(q.kit.mods.items == items and q.kit.mods.cards == p.kit.mods.cards and q.kit.save() == bytes and q.kit.mods.item("pack") == 4.5, "it travels with the state, and comes out the same")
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
	check(p.kit.mods.items[0] == 3, "it reaches the dead too")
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
		var watch := PackedByteArray([0, Items.code(0, 2), 0, Items.code(1, 2)])
		var pack := PackedByteArray([0, Items.code(0, 2), 0, Items.code(0, 3)])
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
			states.append(p.save())
			commands.append(c)
			if i == 80:
				p.kit.affect(Kit.SLOW, 60, 50)
				states[-1] = p.save()
			p.step(c)
		var end := p.save()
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
			same += int(p.save()[8] == end[8] and p.save()[3] == end[3] and p.save()[5] == end[5])
		check(worst < 0.003 and same == 90 and p.kit.mods.items == pack, "%s, with two things bought on the way, ends the same from any moment (%.2f cm off at worst, %d of 90)" % [key, worst * 100, same])


## Five cards that touch prediction, where the hero has them.
func _some(key: String) -> Dictionary:
	return {"sunday": {"long_ring": 4, "quick_ring": 3, "ring_walk": 3, "light_back": 1, "quick_bell": 1},
			"ines": {"fast_hands": 4, "quick_recall": 2, "quick_reel": 1, "loaded_reel": 2, "running_start": 3},
			"koshen": {"quick_dig": 3, "up_and_out": 4, "quick_ear": 3, "open_holes": 1, "wide_ear": 1},
			"merjensy": {"spare_parts": 4, "long_throw": 3, "quick_overload": 3, "long_watch": 1, "thick_glass": 1},
			"morra": {"quick_stake": 4, "long_ride": 4, "quick_ride": 2, "strong_cloth": 1, "fast_kite": 1},
			"moda": {"quick_shell": 4, "quick_wall": 4, "long_wall": 2, "cold_barrels": 1, "quick_vent": 1},
			"reva": {"quick_dash": 4, "clean_catch": 3, "quick_rush": 3, "long_rush": 1, "fast_blade": 1}}[key]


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
	check(r.purses.values().all(func(p: Rules.Purse) -> bool: return p.scrap == Rules.START and p.items == PackedByteArray([0, 0, 0, 0])), "a new match starts from nothing")


func _buying() -> void:
	var r := Rules.new()
	r.add(1, 0, false)
	var p: Rules.Purse = r.purses[1]
	p.scrap = 1000
	check(r.next_price(1, 0, 0) == 300 and r.buy(1, 0, 0) and p.scrap == 700, "Salt for 300")
	check(not r.buy(1, 0, 1) and p.scrap == 700, "no second thing in the same category")
	check(r.next_price(1, 0, 0) == 600 and r.buy(1, 0, 0) and p.scrap == 100 and Items.level_of(p.items[0]) == 2, "its second level for twice that")
	check(not r.buy(1, 0, 0) and not r.buy(1, 1, 0) and p.scrap == 100, "nothing without the scrap for it")
	check(r.undo(1) and p.scrap == 700 and Items.level_of(p.items[0]) == 1 and r.undo(1) and p.scrap == 1000 and p.items[0] == 0 and not r.undo(1), "undo gives it all back, step by step")
	r.buy(1, 3, 1)
	r.leave(1)
	check(not r.undo(1) and p.items[3] == Items.code(1, 1), "but not after leaving the shop")
	p.scrap = 9999
	r.buy(1, 3, 1)
	r.buy(1, 3, 1)
	check(not r.buy(1, 3, 1) and p.items[3] == Items.code(1, 3) and near(p.scrap, 9999 - 700 - 1050, 0.1), "three levels and no more")
	var bad := 0
	for at: Array in [[-1, 0], [4, 0], [0, 3], [1, 2], [0, -1], [99999, 99999]]:
		bad += int(r.buy(1, at[0], at[1]))
	check(bad == 0 and not r.buy(77, 0, 0), "nothing that does not exist, and nobody who does not")


func _bots() -> void:
	for key: String in HEROES:
		var r := Rules.new()
		r.add(1, 0, true)
		r.purses[1].scrap = 100000
		r.bot_buys(1, key, true)
		var levels := 0
		for has in r.purses[1].items:
			levels += Items.level_of(has)
		check(levels == 12 and r.wish(1, key, true).is_empty(), "a bot playing %s ends with a full set" % key)
	var r := Rules.new()
	r.add(1, 0, true)
	r.bot_buys(1, "ines", false)
	check(Items.item(0, r.purses[1].items[0]).key == "crowbar", "no Salt where nobody heals")
	r.bot_buys(1, "ines", true)
	r.purses[1].scrap = 5000
	r.bot_buys(1, "ines", true)
	check(Items.item(0, r.purses[1].items[0]).key == "crowbar", "and it goes on with what it chose")


## The node in a running game.
func _flow() -> void:
	var a := someone(0, Vector3(-79, 0, 0), SUNDAY)
	var b := someone(1, Vector3(79, 0, 0), SUNDAY)
	run(2, true)
	var shop: Node = game.shop
	var purse: Rules.Purse = shop.rules.purses[a.id]
	check(game.rules.phase == RoundRules.Phase.VOTE and shop.may_buy(a, game.rules.phase) and is_equal_approx(purse.scrap, Rules.START), "the shop is open during the vote, and nobody earns yet")
	shop._buy_for(a, 3, 0)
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
	shop._buy_for(a, 3, 0)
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
	shop._buy_for(a, 0, 0)
	shop._undo_for(a)
	check(purse.items == had, "asking from the yard does nothing, not even undo")
	Session.server.damage(a, 1000, b.id)
	run(1, true)
	shop._buy_for(a, 0, 0)
	check(Items.level_of(purse.items[0]) == 1, "dead one may")
	run(20, true)
	check(a.kit.mods.item("salt") == 15.0, "and has it before coming back")
	run(400, true)
	a.place(Vector3(3, 0.5, 3), 0)
	var before := purse.scrap
	run(60, true)
	check(near(purse.scrap - before, Rules.TRICKLE + Rules.PRESENCE, 0.2), "on the point a second is worth %.1f" % (purse.scrap - before))
	before = purse.scrap
	game._tell({"type": "captured", "crew": 0})
	game._tell({"type": "round_end", "winner": 1, "points": [0, 1], "reason": "time"})
	check(near(purse.scrap - before, Rules.OBJECTIVE + Rules.ROUND_LOST, 0.01), "a capture and a lost round pay %d" % (Rules.OBJECTIVE + Rules.ROUND_LOST))
	game._tell({"type": "match_start"})
	run(15, true)
	check(purse.items == PackedByteArray([0, 0, 0, 0]) and not a.kit.mods.item("salt"), "a new match takes everything back")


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
	shop._take_set(a, "sunday", other)
	run(20, true)
	check(a.kit.mods.cards == mine and shop.rules.cards(a.id, "sunday") == other, "a change in the round waits for the next one")
	shop._take_set(a, "sunday", PackedByteArray([4, 4, 4, 4, 4, 0, 0, 0]))
	shop._take_set(a, "sunday", PackedByteArray([200, 0, 0, 0, 0, 0, 0, 0]))
	shop._take_set(a, "ghost", mine)
	check(shop.rules.cards(a.id, "sunday") == other, "sets that nobody may play are thrown away")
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
	shop._buy_for(b, 0, 0)
	run(20, true)
	var v: Dictionary = shop._view_for(0, a.id)
	check(v[b.id] == [-1, PackedByteArray([0, 0, 0, 0]), PackedByteArray(NONE), false], "during the vote the others' purchase is not in what we are sent")
	check(shop._view_for(1, b.id)[b.id][3] and not shop._view_for(1, a.id)[b.id][3], "only they themselves are told that they can undo it")
	game.rules.debug_skip_vote()
	run(3, true)
	v = shop._view_for(0, a.id)
	check(v[b.id][1][0] == Items.code(0, 1) and v[b.id][0] == -1 and v[a.id][0] >= 0, "in play it is, and still not their scrap")
