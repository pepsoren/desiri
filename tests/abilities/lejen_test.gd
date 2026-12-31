extends "res://tests/abilities/rules_test.gd"
## Lejen's rules on the real map, one server and no network, ticked by hand. Each check states a sentence of
## work/kits/LEJEN.md or one of our numbers.

const State := preload("res://abilities/lejen_state.gd")
const Walk := preload("res://abilities/lejen_walk.gd")
const Binds := preload("res://player/binds.gd")
const Cards := preload("res://abilities/cards.gd")
const Gun := preload("res://player/gun.gd")

const HEAD := Vector3(0, 1.2, 0)
var LEJEN := Heroes.find("lejen")
var MODA := Heroes.find("moda")


func _init() -> void:
	parts = ["pistol", "kill", "empty", "walk", "steady", "hands", "both", "ends", "cards", "replay", "bot"]


func lejen(look := Vector3.INF) -> Player:
	return someone(0, YARD, LEJEN, look)


## Somebody of the other crew who stands there and is aimed at.
func mark(p: Player, far: float, hero := 0) -> Player:
	var q := someone(1, YARD + Vector3(0, 0, -far), hero)
	run(3)
	aims[p.id] = q.global_position + HEAD
	return q


func heal(p: Player) -> void:
	Session.server._seats[p.id].hp = p.max_health()
	p.health = p.max_health()


## The ticks at which `p` shoots while `ticks` go by.
func shots(p: Player, ticks: int, each := Callable()) -> Array:
	var out := []
	for i in ticks:
		judged.clear()
		if each.is_valid():
			each.call(i)
		run(1)
		if judged.any(func(j: Dictionary) -> bool: return j.shooter == p.id):
			out.append(i)
	return out


func _pistol() -> void:
	var p := lejen()
	check(p.hero.title == "LEJEN" and p.health == 200 and p.ammo == 6, "200 health, six shots")
	check(Link.hero(Link.find("lejen")).role == "damage" and Link.game_index(Link.find("lejen")) == LEJEN, "a damage hero that can be picked")
	check(Binds.HEROES.lejen == {Kit.ALT: Binds.FIRST, Kit.ONE: Binds.SECOND, Kit.ULTIMATE: Binds.ULT}, "right click, Q and E")
	var q := mark(p, 12)
	keys[p.id] = Command.FIRE
	var hits := []
	var had := q.health
	for i in 240:
		run(1)
		if q.health != had:
			hits.append(had - q.health)
			had = q.health
		if not q.alive:
			break
	check(hits == [45, 45, 45, 45, 20], "five hits kill a normal hero (%s)" % [hits])
	keys[p.id] = 0
	fresh()
	p = lejen(YARD + Vector3(0, 30, -5))
	run(3)
	keys[p.id] = Command.FIRE
	var at := shots(p, 166)
	check(at.size() == 6 and at[5] - at[0] == 165, "a shot every 0.55 s, six of them (%s)" % [at])
	keys[p.id] = 0
	run(1)
	check(p.is_reloading(), "his other hands load it by themselves when it is empty")
	run(84)
	check(p.ammo == 6 and p._tick == tick, "in 1.4 s")
	fresh()
	p = lejen()
	var by_range := [5.0, 24.0, 35.0, 60.0].map(func(d: float) -> int: return Gun.damage_at(d, p.hero.gun_now(p)))
	check(by_range == [45, 45, 36, 27], "all of it up to 24 m, then less (%s)" % [by_range])


func _kill() -> void:
	var p := lejen()
	var q := mark(p, 10)
	p.ammo = 1
	Session.server._seats[q.id].hp = 30
	tap(p, Command.FIRE)
	check(not q.alive and p.ammo == 6 and not p.is_reloading(), "a kill fills the gun at once, with its last shot too")
	fresh()
	p = lejen()
	q = mark(p, 10)
	p.ammo = 0
	run(2)
	check(p.is_reloading(), "(loading)")
	Session.server.damage(q, 999, p.id)
	check(p.ammo == 6 and not p.is_reloading(), "and while they load")


func _empty() -> void:
	var p := lejen()
	var q := mark(p, 3.0, MODA)
	run(1)
	keys[p.id] = Command.ALT
	var at := shots(p, 90)
	keys[p.id] = 0
	check(at.size() == 6 and at[-1] - at[0] == 50, "everything in it within a second (%s)" % [at])
	check(p.ammo == 0 and p.is_reloading(), "then it is empty")
	check(450 - q.health >= 28 * 5, "nearly all of it lands from 3 m (%d)" % (450 - q.health))
	check(p.kit.phase[Kit.ALT] == Phase.WAITING and p.kit.left[Kit.ALT] > 60 * 7, "and it waits 9 s")
	fresh()
	p = lejen()
	q = mark(p, 14)
	p.ammo = 3
	tap(p, Command.ALT)
	at = shots(p, 60)
	check(at.size() == 3, "only what is left in it (%d)" % at.size())
	check(q.health > 120, "far off it does little (%d)" % (200 - q.health))
	fresh()
	p = lejen()
	run(3)
	p.ammo = 0
	run(2)
	tap(p, Command.ALT)
	check(p.kit.phase[Kit.ALT] == Phase.READY and p.is_reloading(), "nothing with an empty gun, and it costs no wait")
	fresh()
	p = lejen()
	mark(p, 5)
	tap(p, Command.ALT)
	run(20)
	p.kit.affect(Kit.SILENCE, 60)
	at = shots(p, 40)
	check(at.size() <= 1 and p.ammo > 0, "a stagger stops it and leaves him the rest (%d)" % p.ammo)


func _walk() -> void:
	var p := lejen()
	var q := mark(p, 25)
	p.ammo = 2
	run(1)
	tap(p, Command.ABILITY_1)
	check(State.walking(p.kit) and p.kit.shown() & State.WALKS, "he walks, and everyone can see it")
	keys[p.id] = Command.FIRE
	var at := shots(p, 200, func(_i: int) -> void: heal(q))
	check(at.size() == 7 and p.ammo == 6, "the barrel never runs dry (%d shots, %d in it)" % [at.size(), p.ammo])
	keys[p.id] = 0
	run(60)
	check(not State.walking(p.kit), "it is over after 3.5 s")
	check(p.ammo == 6, "with a full gun")
	fresh()
	p = lejen()
	run(3)
	tap(p, Command.ABILITY_1)
	Session.server.damage(p, 80, 0)
	check(p.health == 160, "half the damage (%d of 80)" % (200 - p.health))
	seconds(4.1)
	var had := p.health
	Session.server.damage(p, 80, 0)
	check(had - p.health == 80, "all of it afterwards")
	fresh()
	p = lejen(YARD + Vector3(20, 1.6, 0))
	run(3)
	var usual := _pace_of(p)
	tap(p, Command.ABILITY_1)
	var slow := _pace_of(p)
	check(near(slow / usual, Walk.PACE, 0.02), "a bit over half his speed (%.2f of %.2f m/s)" % [slow, usual])
	keys[p.id] = Command.JUMP
	var high := 0.0
	for i in 20:
		run(1)
		high = maxf(high, p.global_position.y)
	check(high < 0.1, "no jumping")
	keys[p.id] = Command.ALT
	at = shots(p, 80)
	check(at.size() == 6, "Empty the gun in it is one barrel, not endless (%d)" % at.size())
	check(p.ammo == 6, "and takes nothing out of it")


func _pace_of(p: Player) -> float:

	walks[p.id] = true
	run(20)
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	walks.erase(p.id)
	run(12)
	return v


var walks := {} # id -> goes forward


func _brain(p: Player, c: Command) -> void:
	super(p, c)
	if walks.has(p.id):
		c.set_direction(Vector2(0, -1))


func _steady() -> void:
	var p := lejen()
	run(3)
	p.kit.affect(Kit.HELD, 120)
	p.kit.affect(Kit.SLOW, 120, 40)
	tap(p, Command.ABILITY_1)
	check(State.walking(p.kit) and p.kit.status[Kit.HELD] == 0 and p.kit.status[Kit.SLOW] == 0, "he walks out of a hold and a slow")
	p.kit.affect(Kit.HELD, 60)
	p.kit.affect(Kit.SLOW, 60, 40)
	p.kit.affect(Kit.SILENCE, 60)
	check(p.kit.status[0] + p.kit.status[1] + p.kit.status[2] == 0, "nothing holds, slows or staggers him")
	var from := p.global_position
	p.pull(from + Vector3(6, 0, 0), 14.0)
	run(20)
	check(p.global_position.distance_to(from) < 0.05, "nothing shoves him")
	seconds(4)
	p.kit.affect(Kit.SLOW, 60, 40)
	p.pull(from + Vector3(3, 0, 0), 14.0)
	run(20)
	check(p.kit.status[Kit.SLOW] > 0 and p.global_position.distance_to(from) > 2.0, "afterwards both work again")
	# a real shove
	fresh()
	p = lejen()
	var m := someone(1, YARD + Vector3(0, 0, -3), MODA)
	aims[m.id] = p.global_position + HEAD
	run(3)
	tap(p, Command.ABILITY_1)
	from = p.global_position
	tap(m, Command.ALT)
	run(60)
	check(p.health < 200 and p.global_position.distance_to(from) < 0.05, "Moda's shotgun hurts him and does not move him (%d)" % p.health)


func _hands() -> void:
	var p := lejen()
	var q := mark(p, 12, MODA)
	full(p)
	p.ammo = 2
	keys[p.id] = Command.ULTIMATE
	run(1)
	keys[p.id] = 0
	run(35)
	check(not State.all_hands(p.kit), "0.6 s until the guns are out")
	run(2)
	check(State.all_hands(p.kit) and p.kit.memory[State.LEFT] == 6 and State.left_shown(p.kit.shown()) == 6, "then six clicks, and everyone can see how many")
	check(p.hero.shoots(p.kit.shown()) == "lejen_all", "its shots are drawn as three")
	keys[p.id] = Command.FIRE
	var at := shots(p, 90)
	check(at.size() == 1, "holding the key fires once: he has to click (%d)" % at.size())
	check(q.health == 450 - 135, "three bullets at once, all to the crosshair (%d)" % (450 - q.health))
	keys[p.id] = 0
	at = shots(p, 300, func(i: int) -> void:
		heal(q)
		keys[p.id] = Command.FIRE if i % 10 < 5 else 0
		if not State.all_hands(p.kit):
			keys[p.id] = 0)
	check(at.size() == 5 and not State.all_hands(p.kit), "six in all and it is over (%d more)" % at.size())
	check(p.ammo == 6 and p.kit.charge < p.hero.charge / 4, "with a full pistol, and the charge is gone")
	fresh()
	p = lejen()
	q = mark(p, 12)
	full(p)
	tap(p, Command.ULTIMATE)
	run(40)
	tap(p, Command.ALT)
	check(p.kit.phase[Kit.ALT] == Phase.READY, "no Empty the gun in it")
	tap(p, Command.FIRE)
	Session.server.damage(q, 999, p.id)
	check(p.kit.memory[State.LEFT] == 5, "a kill puts no bullet back")
	run(60 * 12)
	check(not State.all_hands(p.kit) and p.kit.memory[State.LEFT] == 0, "unused it ends after 12 s")


func _both() -> void:
	for first: int in [Command.ABILITY_1, Command.ULTIMATE]:
		fresh()
		var p := lejen()
		var q := mark(p, 12, MODA)
		full(p)
		tap(p, first)
		run(40)
		tap(p, Command.ULTIMATE if first == Command.ABILITY_1 else Command.ABILITY_1)
		run(40)
		check(State.walking(p.kit) and State.all_hands(p.kit), "the walk and All hands together, %s first" % ("the walk" if first == Command.ABILITY_1 else "All hands"))
		var at := shots(p, 220, func(i: int) -> void:
			heal(q)
			keys[p.id] = Command.FIRE if State.all_hands(p.kit) and i % 8 < 4 else 0)
		keys[p.id] = 0
		check(at.size() == 6, "the walk's endless barrel adds nothing to its six (%d)" % at.size())


func _ends() -> void:
	var p := lejen()
	full(p)
	tap(p, Command.ABILITY_1)
	tap(p, Command.ULTIMATE)
	run(40)
	Session.server.damage(p, 9999, 0)
	run(2)
	check(not p.alive and not State.walking(p.kit) and not State.all_hands(p.kit) and p.kit.shown() == 0, "death ends both")
	check(Array(p.kit.memory) == [0, 0, 0, 0, 0], "and leaves nothing over")
	fresh()
	p = lejen()
	full(p)
	tap(p, Command.ULTIMATE)
	run(10)
	p.kit.affect(Kit.SILENCE, 30)
	run(1)
	check(p.kit.phase[Kit.ULTIMATE] == Phase.READY and near(p.kit.charge, p.hero.charge / 2, 5), "a stagger while the guns come out costs half")
	fresh()
	p = lejen()
	full(p)
	tap(p, Command.ABILITY_1)
	tap(p, Command.ULTIMATE)
	run(10)
	p.kit.affect(Kit.SILENCE, 30)
	run(40)
	check(State.all_hands(p.kit), "but not while he walks")


func _cards() -> void:
	check(Cards.list("lejen").size() == 8 and Cards.legal("lejen", Cards.ready_made("lejen")), "eight cards and a set that may be played")
	var p := lejen()
	var none := p.kit.mods.items.duplicate()
	var plain := [p.kit.mods.reload(p.hero.gun), p.hero.gun_now(p).full_range, p.kit.mods.wait(p.hero.abilities[Kit.ALT]), p.hero.abilities[Kit.ALT].scatter(p.kit),
			p.kit.mods.active(p.hero.abilities[Kit.ONE]), p.kit.mods.wait(p.hero.abilities[Kit.ONE])]
	p.kit.mods.own(none, PackedByteArray([4, 4, 4, 4, 4, 4, 4, 4]))
	var now := [p.kit.mods.reload(p.hero.gun), p.hero.gun_now(p).full_range, p.kit.mods.wait(p.hero.abilities[Kit.ALT]), p.hero.abilities[Kit.ALT].scatter(p.kit),
			p.kit.mods.active(p.hero.abilities[Kit.ONE]), p.kit.mods.wait(p.hero.abilities[Kit.ONE])]
	check(now[0] < plain[0] and now[1] > plain[1] and now[2] < plain[2] and now[3] < plain[3] and now[4] > plain[4] and now[5] < plain[5], "six of them change their number (%s to %s)" % [plain, now])
	p.kit.charging = true
	var had: int = p.kit.charge
	p.hero.on_kill(Session.server, p, null)
	check(p.kit.charge - had == 240, "a kill charges All hands")
	run(3)
	tap(p, Command.ABILITY_1)
	check(near(p.kit.pace(), Walk.PACE * 1.16, 0.001), "and he walks faster in The walk")


## The owner's machine runs the same commands from the server's state: the same must come out.
func _replay() -> void:
	var p := lejen()
	full(p)
	var log := []
	var plan := {5: Command.ABILITY_1, 30: Command.ALT, 120: Command.ULTIMATE, 170: Command.FIRE, 178: Command.FIRE, 200: Command.FIRE, 260: Command.ABILITY_1}
	var truth: Array = []
	for i in 400:
		keys[p.id] = plan.get(i, Command.FIRE if i > 300 or i < 25 else 0)
		if i == 100:
			truth = p.save()
		if i >= 100:
			log.append(keys[p.id])
		run(1)
	var end := p.save()
	var kit := [p.kit.phase.duplicate(), p.kit.left.duplicate(), p.kit.memory.duplicate(), p.kit.status.duplicate(), p.kit.charge]
	var last := tick
	p._tick = last - 300
	p.load_state(truth)
	for i in 300:
		var c := Command.new()
		c.tick = last - 299 + i
		c.buttons = log[i]
		c.aim_at(p.eye(), aims[p.id])
		p.step(c)
	var again := p.save()
	check(again.slice(3, 6) == end.slice(3, 6) and kit == [p.kit.phase, p.kit.left, p.kit.memory, p.kit.status, p.kit.charge], "commands run again from a saved state come out the same (%s)" % [end.slice(3, 6)])
	check(end[8] == again[8], "to the byte")


func _bot() -> void:
	const Bots := preload("res://bots/bots.gd")
	var bot: Object = load(Heroes.all()[LEJEN].bot).new()
	check(bot.has_method("step") and bot.suits.x < bot.suits.y, "a bot can play him")
