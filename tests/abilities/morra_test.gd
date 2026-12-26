extends "res://tests/abilities/rules_test.gd"
## Morra's rules on the real map, one server and no network, ticked by hand. Each check states a number
## or a sentence of the Morra rules in work/kits/BUILD.md and HEROES.md.
##   tests/abilities/morra.sh            everything
##   tests/abilities/morra.sh ride       some parts

const HeroLink := preload("res://main/heroes_link.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Bolt := preload("res://abilities/morra_bolt.gd")
const Above := preload("res://abilities/morra_sky.gd")
const MorraBot := preload("res://heroes/morra_bot.gd")
const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")

const HALL := Vector3(-8, 0, -8) # open hall floor just outside the north balcony
const UNDER := Vector3(-8, 0, -12.5) # under that balcony
const ARCADE := Vector3(-40, 0, 0)
const ROOFS := Vector3(-40, 3, 20)
const EAST := Vector3(100, 0, 0)

var MORRA := Heroes.find("morra")


func _ready() -> void:
	rng.seed = 5
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 3
	game.bot_count = 0
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	map.doors_open = true
	var parts := ["numbers", "bolts", "kite", "heal", "roofs", "charge", "down", "stake", "cart", "ride", "cloth", "toll", "stops", "mirror", "replay", "walk", "bot", "pick"]
	var only := OS.get_cmdline_user_args()
	for part: String in parts:
		if only and part not in only:
			continue
		print("== ", part)
		fresh()
		await call("_" + part)
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


func fresh() -> void:
	Session.cart.clear()
	Session.drawn_flights.clear()
	super()


# ---- helpers

## Morra with their kite up and open.
func morra(crew: int, at: Vector3, look := Vector3.INF, wait := 75) -> Player:
	var p := someone(crew, at, MORRA, look)
	run(wait)
	return p


func kite(p: Player) -> RefCounted:
	return Kite.kite(Session.things, p.slot, tick)


func mode(p: Player) -> int:
	return Kite.mode(kite(p))


func peg(p: Player) -> RefCounted:
	return Session.things.of(p.slot, Kit.ONE, tick)


func said(what: String) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what)


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func hurt(p: Player, amount: int) -> void:
	Session.server.damage(p, amount)


func walk(p: Player, toward: Vector3, ticks: int) -> void:
	aims[p.id] = Vector3(toward.x, p.global_position.y + 1.62, toward.z)
	keys[p.id] = Command.FORWARD
	run(ticks)
	keys[p.id] = 0


## Puts them somewhere the way an ability that moves them at once would.
func jump(p: Player, at: Vector3) -> void:
	p.place(at + Vector3(0, 0.02, 0), p.yaw)


# ---- numbers

func _numbers() -> void:
	var h: RefCounted = Heroes.all()[MORRA]
	check(h.health == 200 and h.gun == null and h.title == "MORRA", "Morra: 200 health, no gun of the basic kind")
	check(h.abilities[Kit.WEAPON].recover == 36 and h.abilities[Kit.WEAPON].windup == 0, "a bolt every 0.6 s, at once on the click")
	check(Bolt.DAMAGE == 45 and Bolt.CHARGED == 58 and Bolt.SPEED == 60.0 and Bolt.REACH == 40.0 and Bolt.SPREAD == 0.5, "45 to 58 damage, 60 m/s, 40 m, 0.5 degrees")
	check(Bolt.damage_at(0) == 45 and Bolt.damage_at(300) == 52 and Bolt.damage_at(600) == 58 and Bolt.damage_at(900) == 58, "damage grows evenly over 10 s of flying")
	check(h.abilities[Kit.ONE].windup == 36 and h.abilities[Kit.ONE].wait == 480, "Stake: 0.6 s wind-up, 8 s wait")
	check(h.abilities[Kit.TWO].windup == 30 and h.abilities[Kit.TWO].wait == 600, "Ride: 0.5 s wind-up, 10 s wait")
	check(h.abilities[Kit.ULTIMATE].windup == 90 and h.abilities[Kit.ULTIMATE].active == 480 and h.abilities[Kit.ULTIMATE].cost == 9000, "Full cloth: 1.5 s wind-up, 8 s, 150 s of charge")


# ---- bolts

func _bolts() -> void:
	var m := morra(0, Vector3(-64, 0, 0), Vector3(-30, 1.1, 0), 3)
	var far := someone(1, Vector3(-44, 0, 0))
	var friend := someone(0, Vector3(-54, 0, 0))
	run(3)
	keys[m.id] = Command.FIRE
	var at := tick + 1
	var first_hit := 0
	for i in 110:
		run(1)
		if not first_hit and far.health < 200:
			first_hit = tick - at
	keys[m.id] = 0
	run(60)
	var fired := said("bolt")
	check(fired.size() == 4 and fired[1].tick - fired[0].tick == 36 and fired[2].tick - fired[1].tick == 36, "a bolt every 36 ticks while the button is held (%d in 110)" % fired.size())
	check(first_hit >= 18 and first_hit <= 22, "one takes its time: 20 m in %d ticks" % first_hit)
	var dealt := 0
	for a: Dictionary in fired:
		dealt += a.damage
	check(fired[0].damage == 45 and far.health == 200 - dealt and dealt <= 4 * 46, "45 damage each while the kite is new, no reload needed (%d left)" % far.health)
	check(friend.health == 200, "a bolt flies past a friend")
	var spread := 0.0
	for a: Dictionary in fired:
		spread = maxf(spread, rad_to_deg((a.direction as Vector3).angle_to((Vector3(-30, 1.1, 0) - a.from).normalized())))
	check(spread > 0.02 and spread <= 0.52, "spread within 0.5 degrees (%.2f at most)" % spread)
	# charged
	fresh()
	m = morra(0, Vector3(-64, 0, 0), Vector3(-30, 1.1, 0), 700)
	far = someone(1, Vector3(-44, 0, 0))
	run(3)
	check(Kite.count(kite(m)) == 600, "after ten seconds of flying the power is full")
	tap(m, Command.FIRE)
	run(30)
	check(far.health == 200 - 58, "and a bolt does 58 (%d left)" % far.health)
	# reach
	for d: float in [39.0, 41.5]:
		fresh()
		m = morra(0, Vector3(-64, 0, 0), Vector3(-10, 1.0, 0), 3)
		far = someone(1, Vector3(-64 + d, 0, 0))
		run(3)
		aims[m.id] = far.global_position + Vector3(0, 1.0, 0)
		tap(m, Command.FIRE)
		run(60)
		check((far.health < 200) == (d < 40.0), "%.1f m off: %s" % [d, "hit" if d < 40.0 else "out of reach"])
	# a wall in the way, and somebody who moves out of the way
	fresh()
	m = morra(0, Vector3(-58, 0, -12), Vector3(-48, 1.2, -12), 3)
	var hidden := someone(1, Vector3(-48, 0, -16))
	run(3)
	aims[m.id] = hidden.global_position + Vector3(0, 1.0, 0)
	tap(m, Command.FIRE)
	run(40)
	check(hidden.health == 200 and said("bolt_end").size() == 1 and said("bolt_end")[0].stopped == "wall", "a wall stops it")
	fresh()
	m = morra(0, Vector3(-64, 0, 0), Vector3(-30, 1.1, 0), 3)
	far = someone(1, Vector3(-30, 0, 0))
	run(3)
	tap(m, Command.FIRE)
	run(5)
	far.place(Vector3(-30, 0.02, 3), 0)
	run(50)
	check(far.health == 200, "whoever has stepped aside by the time it arrives is missed")
	tap(m, Command.FIRE)
	aims[m.id] = far.global_position + Vector3(0, 1.0, 0)
	run(40)
	var had := far.health
	tap(m, Command.FIRE)
	run(4)
	m.alive = false
	var ended := said("bolt_end").size()
	run(50)
	check(said("bolt_end").size() == ended + 1 and far.health == had - said("bolt")[-1].damage, "and one already in the air lands though Morra has fallen (%d to %d)" % [had, far.health])


# ---- the kite in the air

func _kite() -> void:
	var m := morra(0, YARD, Vector3.INF, 0)
	run(1)
	var t := kite(m)
	check(t != null and Kite.mode(t) == Kite.UNFURL, "a kite is there as soon as they are, unfurling")
	run(58)
	check(mode(m) == Kite.UNFURL, "for one second")
	run(3)
	t = kite(m)
	check(Kite.mode(t) == Kite.FULL and near(t.pos.y, 6.0, 0.05) and flat(t.pos, m.global_position) < 0.1, "then it flies full size 6 m over them (%.2f m)" % t.pos.y)
	check(t.health == 250, "250 health")
	# following
	var start: Vector3 = t.pos
	var was := start
	var fastest := 0.0
	aims[m.id] = YARD + Vector3(0, 1.62, 40)
	keys[m.id] = Command.FORWARD
	for i in 60:
		run(1)
		fastest = maxf(fastest, flat(t.pos, was))
		was = t.pos
	keys[m.id] = 0
	check(near(fastest * 60, 3.0, 0.4) and near(flat(start, t.pos), 3.0, 0.35), "it follows at 3 m/s (%.2f m in a second)" % flat(start, t.pos))
	run(120)
	check(flat(t.pos, m.global_position) < 0.6, "and comes to rest over them (%.2f m off)" % flat(t.pos, m.global_position))
	# far behind
	fresh()
	m = morra(0, Vector3(-64, 0, -23))
	t = kite(m)
	aims[m.id] = Vector3(-30, 1.62, -20)
	keys[m.id] = Command.FORWARD
	fastest = 0.0
	var hurried_below := 100.0
	was = t.pos
	for i in 240:
		run(1)
		var step := flat(t.pos, was) * 60
		var behind := flat(t.pos, m.global_position)
		fastest = maxf(fastest, step)
		if step > 4.5:
			hurried_below = minf(hurried_below, behind)
		was = t.pos
	keys[m.id] = 0
	check(near(fastest, 6.0, 0.5), "more than 12 m behind it flies at 6 m/s (%.1f)" % fastest)
	check(hurried_below > 11.0 and hurried_below < 13.5, "and only then (hurried down to %.1f m behind)" % hurried_below)
	# taken somewhere at once
	var id: int = kite(m).id
	jump(m, YARD)
	run(2)
	t = kite(m)
	check(t.id != id and flat(t.pos, YARD) < 0.1 and Kite.mode(t) == Kite.UNFURL, "after Dig travel or the like it is over them again at once, unfurling")
	run(62)
	check(mode(m) == Kite.FULL, "one second of it")
	# death and respawn
	t.health = 100
	hurt(m, 500)
	run(2)
	check(kite(m) == null, "if they die the kite goes at once")
	Session.server.respawn(m)
	run(2)
	t = kite(m)
	check(t != null and flat(t.pos, m.global_position) < 0.2 and Kite.mode(t) == Kite.UNFURL and t.health == 250, "after a respawn it unfurls over them again, whole")
	# changing hero takes it away
	Session.set_hero(m, 0)
	Session.server.refit(m)
	run(2)
	check(Session.things.of(m.slot, Kit.MOVE, tick) == null, "no kite for whoever plays somebody else")


# ---- healing

func _heal() -> void:
	var m := morra(0, YARD)
	var inside := someone(0, YARD + Vector3(3.9, 0, 0))
	var outside := someone(0, YARD + Vector3(0, 0, 4.2))
	var enemy := someone(1, YARD + Vector3(-2, 0, 0))
	run(3)
	for p: Player in [m, inside, outside, enemy]:
		hurt(p, 100)
	m.kit.charge = 0
	m.kit.bonus = 0
	run(60)
	check(inside.health == 115, "15 per second to a friend whose feet are within 4 m of the spot under it (%d)" % inside.health)
	check(outside.health == 100, "nothing at 4.2 m")
	check(enemy.health == 100, "nothing for the enemy")
	check(m.health in [107, 108], "they heal half from their own kite (%d)" % m.health)
	check(near(m.kit.bonus, 15 * 1.5, 1.0), "what they heal on others counts toward the ultimate: 40 points are a second (%.1f ticks)" % m.kit.bonus)
	check(near(m.kit.charge, 60 + 15 * 1.5, 2.0), "on top of the time that passes (%d)" % m.kit.charge)
	m.kit.bonus = m.hero.deed_cap - 5
	m.kit.charge = 0
	run(60)
	check(near(m.kit.charge, 65, 1.0), "and never more than 30 s of it in one charge (%d)" % m.kit.charge)
	hurt(inside, 5)
	run(60)
	check(inside.health == 140, "and goes on (%d)" % inside.health)
	inside.health = 200
	var seat = Session.server._seats[inside.id]
	seat.hp = 199.9
	run(10)
	check(seat.hp == 200.0 and inside.health == 200, "never past full")
	# two Morras: only the strongest
	fresh()
	m = morra(0, YARD)
	var other := morra(0, YARD + Vector3(1, 0, 0))
	inside = someone(0, YARD + Vector3(0, 0, 2))
	run(3)
	hurt(inside, 100)
	run(60)
	check(inside.health == 115, "two kites over someone still heal 15 a second (%d)" % inside.health)
	check(other.alive, "(both there)")
	# under a balcony
	fresh()
	m = morra(0, HALL)
	var under := someone(0, Vector3(-8, 0, -10.6))
	var open := someone(0, Vector3(-8, 0, -5.4))
	run(3)
	hurt(under, 100)
	hurt(open, 100)
	run(60)
	check(mode(m) == Kite.FULL and open.health == 115 and under.health == 100, "a balcony shelters you from it: same distance, %d in the open, %d under it" % [open.health, under.health])
	# a bell
	fresh()
	m = morra(0, YARD)
	var s := someone(1, YARD + Vector3(0, 0, 14), SUNDAY)
	inside = someone(0, YARD + Vector3(2.5, 0, 0))
	run(3)
	Session.things.add(s, Kit.TWO, inside.global_position, tick, tick + 1, tick + 241, 300)
	run(3)
	hurt(inside, 100)
	run(60)
	check(inside.health == 100, "nothing gets into a bell, healing neither (%d)" % inside.health)
	# a tunnel door
	check(Above.blocked(Vector3(-41, 1.5, -9.5), Vector3(-43, 1.5, -9.5)), "nor through a tunnel door")


# ---- roofs

func _roofs() -> void:
	var m := morra(0, ARCADE)
	var t := kite(m)
	check(Kite.mode(t) == Kite.SMALL and near(t.pos.y, 4.4, 0.1), "under the arcade roof (5 m) it flies just under it, small (%.2f m)" % t.pos.y)
	var at22 := someone(0, ARCADE + Vector3(2.3, 0, 0))
	var at28 := someone(0, ARCADE + Vector3(0, 0, 2.8))
	run(3)
	hurt(at22, 100)
	hurt(at28, 100)
	run(60)
	check(Kite.circle(t) == 2.5 and at22.health == 115 and at28.health == 100, "with a 2.5 m circle")
	run(300)
	check(Kite.count(t) == 0, "no power builds up there")
	tap(m, Command.ABILITY_2)
	check(m.kit.phase[Kit.TWO] == Phase.READY, "no Ride")
	full(m)
	tap(m, Command.ULTIMATE)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.READY and m.kit.charge == m.hero.charge, "no ultimate, and the charge stays")
	# folded
	fresh()
	m = morra(0, UNDER)
	t = kite(m)
	var friend := someone(0, UNDER + Vector3(1, 0, 0))
	run(3)
	hurt(friend, 100)
	run(60)
	check(Kite.mode(t) == Kite.FOLDED and t.pos.y < 2.6 and friend.health == 100, "under a balcony it is folded and heals nobody (%.2f m)" % t.pos.y)
	check(Kite.circle(t) == 0.0 and Kite.count(t) == 0, "and builds nothing")
	tap(m, Command.ABILITY_2)
	check(m.kit.phase[Kit.TWO] == Phase.READY, "no Ride while folded")
	for at: Array in [[Vector3(-50, 0, -9.75), "in the north tunnel room"], [Vector3(-50, 0, 9), "in the south tunnel room"]]:
		fresh()
		m = morra(0, at[0])
		check(mode(m) == Kite.FOLDED, "folded %s" % at[1])
	# rooftops
	fresh()
	m = morra(0, ROOFS)
	t = kite(m)
	friend = someone(0, ROOFS + Vector3(3, 0, 0))
	run(3)
	hurt(friend, 100)
	run(60)
	check(Kite.mode(t) == Kite.FULL and near(t.pos.y, 9.0, 0.1) and friend.health == 115, "on the rooftops it flies 6 m above the roof (%.2f m)" % t.pos.y)
	for at: Vector3 in [Vector3(-36, 3, 6.3), Vector3(-30, 3, 7), Vector3(-49, 3, 16), Vector3(-44, 3, 11)]:
		fresh()
		m = morra(0, at)
		check(mode(m) == Kite.FULL and near(kite(m).pos.y, 9.0, 0.1), "full beside the invisible blockers at %s (%.2f m)" % [at, kite(m).pos.y])
	check(Above.clear_above(-40, 0, 0) == 5.0 and Above.clear_above(-40, 6.5, 3) == INF and Above.clear_above(-49.5, 13, 0) != INF, "the blockers are not roofs to it")
	# 6.5 m, the edge of full
	check(Kite.size_for(6.5) == Kite.FULL and Kite.size_for(6.49) == Kite.SMALL and Kite.size_for(4.5) == Kite.SMALL and Kite.size_for(4.49) == Kite.FOLDED, "6.5 m or more: full; 4.5 to 6.5: small; under 4.5: folded")
	# easing, not jumping, and no flicker at the edge
	fresh()
	m = morra(0, Vector3(-64, 0, 0))
	t = kite(m)
	aims[m.id] = Vector3(-30, 1.62, 0)
	keys[m.id] = Command.FORWARD
	var was: float = t.pos.y
	var biggest := 0.0
	var first_low := 0
	var began := 0
	var changes := []
	var last := Kite.mode(t)
	for i in 250:
		if t.pos.x > -56 or i > 85:
			keys[m.id] = 0 if m.global_position.x > -48 else Command.FORWARD
		run(1)
		biggest = maxf(biggest, absf(t.pos.y - was))
		if not began and t.pos.y < 5.98:
			began = tick
		if not first_low and t.pos.y < 4.5:
			first_low = tick
		was = t.pos.y
		if Kite.mode(t) != last:
			last = Kite.mode(t)
			changes.append(last)
	keys[m.id] = 0
	check(biggest <= 0.11 and first_low - began >= 12 and first_low - began <= 45, "it comes down over about half a second, %d ticks, never more than %.0f cm at once" % [first_low - began, biggest * 100])
	check(changes == [Kite.SMALL], "and changes size once going in (%s)" % [changes])
	jump(m, Vector3(-57.0, 0, 0))
	run(90)
	var sizes := {}
	for i in 120:
		run(1)
		sizes[mode(m)] = true
	check(sizes.size() == 1, "standing at a roof's edge it does not flicker (%s)" % [sizes.keys()])


# ---- the power

func _charge() -> void:
	var m := morra(0, YARD, Vector3.INF, 61)
	var t := kite(m)
	check(Kite.count(t) <= 4, "nothing while it unfurls")
	run(300)
	check(near(Kite.count(t), 302, 6), "it counts up while it flies full size (%d ticks after 300)" % Kite.count(t))
	run(400)
	check(Kite.count(t) == 600, "to 10 s")
	jump(m, UNDER)
	run(170)
	check(mode(m) == Kite.FOLDED and Kite.count(kite(m)) == 600, "folded for under 3 s: kept")
	run(15)
	check(Kite.count(kite(m)) == 0, "folded for 3 s: gone")
	jump(m, YARD)
	run(400)
	jump(m, ARCADE)
	run(75)
	var had := Kite.count(kite(m))
	run(400)
	check(had > 200 and Kite.count(kite(m)) == had, "under a low roof it neither grows nor is lost (%d)" % had)
	jump(m, YARD)
	run(200)
	hurt(m, 500)
	Session.server.respawn(m)
	run(2)
	check(Kite.count(kite(m)) == 0, "lost when they die")


# ---- shot down

func _down() -> void:
	var m := morra(0, YARD, Vector3.INF, 700)
	var gunner := someone(1, YARD + Vector3(12, 0, 0))
	var friend := someone(0, YARD + Vector3(0, 0, 2))
	run(3)
	var t := kite(m)
	aims[gunner.id] = t.pos
	hurt(friend, 150)
	keys[gunner.id] = Command.FIRE
	run(12)
	check(t.health < 250 and t.health > 0, "the gun damages it (%d)" % t.health)
	for i in 120:
		run(1)
		aims[gunner.id] = t.pos
		if t.health == 0:
			break
	keys[gunner.id] = 0
	var down_at := tick
	run(2)
	var was := friend.health
	check(t.health == 0 and Kite.mode(t) == Kite.DOWN and Kite.count(t) > 590, "at 0 it is shot down")
	run(60)
	check(friend.health == was and t.pos.y < 0.4, "it drops as cloth to the ground and healing stops at once (%.2f m)" % t.pos.y)
	aims[gunner.id] = t.pos
	var health := gunner.kit.charge
	tap(m, Command.ABILITY_2)
	tap(m, Command.ABILITY_1)
	check(m.kit.phase[Kit.TWO] == Phase.READY and m.kit.phase[Kit.ONE] == Phase.READY, "no Ride or Stake while it is down")
	check(health >= 0, "(nothing to shoot at)")
	run(down_at + 595 - tick)
	check(mode(m) == Kite.DOWN, "still down just before 10 s")
	run(8)
	t = kite(m)
	check(Kite.mode(t) == Kite.UNFURL and t.health == 250 and flat(t.pos, m.global_position) < 0.2 and Kite.count(t) <= 2, "after 10 s it returns, unfurling over them, whole, with nothing built up")
	# a bolt and a blow damage it too
	fresh()
	m = morra(0, YARD)
	var other := morra(1, YARD + Vector3(14, 0, 0))
	aims[other.id] = kite(m).pos
	tap(other, Command.FIRE)
	run(30)
	check(kite(m).health == 250 - 45, "a bolt damages it (%d)" % kite(m).health)
	var s := someone(1, YARD + Vector3(0.3, 0, 0), SUNDAY)
	run(3)
	aims[s.id] = kite(m).pos
	tap(s, Command.FIRE)
	run(20)
	check(kite(m).health == 250 - 45 - 55, "and so does Sunday's clapper from under it (%d)" % kite(m).health)
	var mate := someone(0, YARD + Vector3(10, 0, 3))
	aims[mate.id] = kite(m).pos
	keys[mate.id] = Command.FIRE
	run(30)
	keys[mate.id] = 0
	check(kite(m).health == 150, "their own crew cannot")


# ---- the peg

func _stake() -> void:
	var m := morra(0, YARD, Vector3(-62, 1.62, -10), 700)
	var at := tick
	tap(m, Command.ABILITY_1)
	var p := peg(m)
	check(p != null and m.kit.phase[Kit.ONE] == Phase.WINDUP and flat(p.pos, m.global_position) <= 1.5 and near(p.pos.y, 0.0, 0.05), "Q: a peg goes into the ground within 1.5 m (%.1f m)" % (flat(p.pos, m.global_position) if p else -1.0))
	check(p.health == 100, "100 health")
	run(32)
	check(Kite.is_staked(kite(m)) == false, "not before the 0.6 s wind-up is over")
	run(5)
	check(Kite.is_staked(kite(m)), "staked after it")
	var planted: Vector3 = p.pos
	run(30)
	walk(m, Vector3(-62, 0, 40), 120)
	var t := kite(m)
	check(flat(t.pos, planted) < 0.2 and near(t.pos.y, 6.0, 0.1), "the kite hovers over the peg though they walk %.0f m off" % flat(m.global_position, planted))
	full(m)
	check(Bolt.damage_of(m) == 45 and Kite.count(t) == 600, "bolts drop to 45 while it is staked, whatever had built up")
	var friend := someone(0, planted + Vector3(2, 0, 0))
	run(3)
	hurt(friend, 100)
	run(30)
	check(friend.health > 105, "and it heals round the peg")
	run(at + 37 + 590 - tick)
	check(Kite.is_staked(kite(m)) and not Kite.is_reeling(kite(m)), "for ten seconds")
	run(20)
	check(Kite.is_reeling(kite(m)), "then it is reeled in")
	var back := 0
	for i in 600:
		run(1)
		if peg(m) == null:
			break
		back += 1
	check(peg(m) == null and flat(kite(m).pos, m.global_position) < 2.0, "it flies back to them (%d ticks)" % back)
	run(1)
	check(m.kit.phase[Kit.ONE] == Phase.WAITING and m.kit.left[Kit.ONE] > 470, "the 8 s wait starts when it is back (%.1f s)" % (m.kit.left[Kit.ONE] / 60.0))
	run(482)
	check(m.kit.phase[Kit.ONE] == Phase.READY, "and then Q is ready")
	# early
	tap(m, Command.ABILITY_1)
	run(60)
	check(Kite.is_staked(kite(m)), "(staked again)")
	tap(m, Command.ABILITY_1)
	run(2)
	check(Kite.is_reeling(kite(m)) or peg(m) == null, "pressing Q again reels it in early")
	run(90)
	check(peg(m) == null and m.kit.phase[Kit.ONE] == Phase.WAITING, "and the wait starts")
	# taken away while it is pegged
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	tap(m, Command.ABILITY_1)
	run(60)
	planted = peg(m).pos
	jump(m, ROOFS)
	run(30)
	check(peg(m) != null and flat(kite(m).pos, planted) < 0.2, "taken away at once while it is pegged: peg and kite stay")
	tap(m, Command.ABILITY_1)
	run(90)
	check(peg(m) == null and flat(kite(m).pos, m.global_position) < 0.5, "reeled in with no way back to fly, it comes to them")
	# breaking the peg
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	var gunner := someone(1, YARD + Vector3(10, 0, -1.4))
	tap(m, Command.ABILITY_1)
	run(50)
	p = peg(m)
	aims[gunner.id] = p.pos + Vector3(0, 0.45, 0)
	m.place(YARD + Vector3(0, 0, 3), 0)
	keys[gunner.id] = Command.FIRE
	for i in 90:
		run(1)
		if p.health == 0:
			break
	keys[gunner.id] = 0
	run(2)
	check(p.health == 0 and mode(m) == Kite.DOWN, "a broken peg drops the kite, as if it were shot down")
	run(30)
	check(peg(m) == null and m.kit.phase[Kit.ONE] == Phase.WAITING, "and the peg is gone, the wait running")
	# death
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	tap(m, Command.ABILITY_1)
	run(60)
	hurt(m, 500)
	run(2)
	check(peg(m) == null and kite(m) == null, "if they die the peg and the kite go at once")
	Session.server.respawn(m)
	run(3)
	check(kite(m) != null and not Kite.is_staked(kite(m)), "and they come back with a free kite")
	# dying in the wind-up
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	tap(m, Command.ABILITY_1)
	run(10)
	hurt(m, 500)
	run(30)
	check(peg(m) == null and said("staked").is_empty(), "killed during the wind-up, no peg goes in")
	# where it cannot go
	for spot: Array in [[Vector3(-50, 0, -9.75), Vector3(-50, 0, -20), "in a tunnel room"], [Vector3(-79, 0, 0), Vector3(-70, 0, 0), "in a base's spawn room"]]:
		fresh()
		m = morra(0, spot[0], spot[1] + Vector3(0, 1.6, 0))
		tap(m, Command.ABILITY_1)
		check(m.kit.phase[Kit.ONE] == Phase.READY and peg(m) == null, "no peg %s" % spot[2])
	fresh()
	m = morra(0, Vector3(-40, 0, -24.9), Vector3(-40, 1.62, -35))
	tap(m, Command.ABILITY_1)
	p = peg(m)
	check(p != null and p.pos.z > -25.5, "facing a wall it goes in on this side of it (%s)" % (str(p.pos) if p else "none"))
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	var s := someone(1, YARD + Vector3(0, 0, 14), SUNDAY)
	Session.things.add(s, Kit.TWO, m.global_position, tick, tick + 1, tick + 300, 300)
	run(3)
	tap(m, Command.ABILITY_1)
	check(peg(m) == null and m.kit.phase[Kit.ONE] == Phase.READY, "nothing goes into or out of a bell: no peg from under one")
	# the bell cannot land on a peg
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	s = someone(1, YARD + Vector3(0, 0, -10), SUNDAY, YARD)
	tap(m, Command.ABILITY_1)
	run(60)
	aims[s.id] = peg(m).pos
	keys[s.id] = Command.ABILITY_2
	run(3)
	keys[s.id] = 0
	run(3)
	check(Session.things.of(s.slot, Kit.TWO, tick) == null and s.kit.phase[Kit.TWO] == Phase.READY, "a bell cannot be dropped on a kite peg")
	aims[s.id] = YARD + Vector3(4, 0, -4)
	drop(s, YARD + Vector3(4, 0, -4))
	check(Session.things.of(s.slot, Kit.TWO, tick) != null, "(beside it, it can)")
	# low roof
	fresh()
	m = morra(0, Vector3(-62, 0, 0), Vector3(-30, 1.62, 0))
	jump(m, Vector3(-40, 0, 0))
	run(90)
	tap(m, Command.ABILITY_1)
	run(80)
	check(Kite.is_staked(kite(m)) and near(kite(m).pos.y, 4.4, 0.15), "staked under the arcade it drops low like anywhere else (%.2f m)" % kite(m).pos.y)


# ---- on the cart

func _cart() -> void:
	game.rules.debug_skip_vote()
	run(1, true)
	game.rules.debug_set_cart(0, 0.02)
	run(1, true)
	var start := game.rules.cart_pos
	var m := someone(0, start + Vector3(0, 0, 2.6), MORRA, start + Vector3(0, 1.0, 0))
	run(75, true)
	var route: int = game.rules.routes[0]
	var path := MapData.route_path(0, route)
	var total := MapData.path_length(path)
	var stakes := 0
	var off_peg := 0.0
	var off_kite := 0.0
	var staked_ticks := 0
	var low := 0
	var was_kite := Vector3.INF
	var jumped := 0.0
	var was_cart := game.rules.cart_s
	var slowed := 0
	var ticks := 0
	while game.rules.cart_s < total - 0.5 and ticks < Tuning.HAUL_TIME * 120 and game.rules.phase == RoundRules.Phase.PLAY:
		ticks += 1
		var cart: Transform3D = Session.cart.at(tick)
		var beside := cart * Vector3(2.4, 0.05, 0.4)
		m.place(beside, m.yaw)
		m.safe_until = 0
		if m.kit.phase[Kit.ONE] == Phase.READY:
			aims[m.id] = cart.origin + Vector3(0, 1.0, 0)
			keys[m.id] = Command.ABILITY_1
		else:
			keys[m.id] = 0
		run(1, true)
		slowed += int(game.rules.cart_s < was_cart)
		was_cart = game.rules.cart_s
		var p := peg(m)
		var t := kite(m)
		if not t:
			continue
		if p and tick >= p.lands and p.extra & 1 and Kite.is_staked(t) and not Kite.is_reeling(t):
			staked_ticks += 1
			var want: Vector3 = (Session.cart.at(tick) * (p.get_meta("offset") as Vector3))
			off_peg = maxf(off_peg, p.pos.distance_to(want))
			if tick > p.lands + 30:
				off_kite = maxf(off_kite, flat(t.pos, p.pos))
			low += int(Kite.mode(t) == Kite.SMALL)
		if p and tick == p.lands:
			stakes += int(p.extra & 1)
	check(game.rules.cart_s >= total - 0.5, "with a kite staked on it the cart makes the whole haul, %.0f m in %.0f s (route %d)" % [total, ticks / 60.0, route])
	check(stakes >= 2 and staked_ticks > 600, "the peg went into the cart %d times, %.0f s staked" % [stakes, staked_ticks / 60.0])
	check(off_peg < 0.08, "the peg rides it all the way, at most a tick behind (%.1f cm off at worst)" % (off_peg * 100))
	check(off_kite < 1.0, "and the kite stays over it (%.2f m at worst)" % off_kite)
	check(slowed == 0, "nor does the peg change who moves the cart")
	if route == 1:
		check(low > 60, "under the arcade roof it drops low there too (%d ticks)" % low)
	# a steal
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(1, true)
	start = game.rules.cart_pos
	m = someone(0, start + Vector3(0, 0, 2.6), MORRA, start + Vector3(0, 1.0, 0))
	run(75, true)
	var cart: Transform3D = game.rules.public_state(0).cart_xform
	m.place(cart * Vector3(2.4, 0.05, 0.4), 0)
	aims[m.id] = cart.origin + Vector3(0, 1, 0)
	keys[m.id] = Command.ABILITY_1
	run(2, true)
	keys[m.id] = 0
	run(40, true)
	check(peg(m) != null and peg(m).extra & 1, "(a peg in the cart, at %s)" % str(m.global_position))
	m.place(Vector3(40, 0, 0), 0)
	var thief := someone(1, game.rules.cart_pos + Vector3(0, 0, 3))
	var holder := game.rules.holder
	var off := 0.0
	var stolen := -1
	for i in 420:
		var at: Transform3D = game.rules.public_state(0).cart_xform
		thief.place(at * Vector3(-2.6, 0.05, 0), 0)
		run(1, true)
		var p := peg(m)
		if p:
			off = maxf(off, p.pos.distance_to(Session.cart.at(tick) * (p.get_meta("offset") as Vector3)))
		if stolen < 0 and game.rules.holder != holder:
			stolen = i
	check(stolen > 0 and game.rules.holder == 1 and off < 0.06, "it rides through a steal too (stolen after %.1f s, %.1f cm off)" % [stolen / 60.0, off * 100])


# ---- riding the line

func _ride() -> void:
	var m := morra(0, YARD, Vector3(-62, 1.62, -10))
	var t := kite(m)
	var at := tick
	tap(m, Command.ABILITY_2)
	check(m.kit.phase[Kit.TWO] == Phase.WINDUP, "E with a full kite: Ride")
	run(26)
	check(m.global_position.y < 0.1, "after a 0.5 s wind-up")
	walk(m, Vector3(-62, 0, -40), 0)
	var top := 0.0
	var arrived := 0
	for i in 90:
		run(1)
		if not arrived and not m.pulled() and m.global_position.y > 2.0:
			arrived = tick
	check(arrived > 0 and near(m.global_position.y, t.pos.y - 1.0 - m.hero.body_height, 0.05) and flat(m.global_position, t.pos) < 0.05, "they are pulled to 1 m under it (feet %.2f, kite %.2f)" % [m.global_position.y, t.pos.y])
	var here := m.global_position
	aims[m.id] = Vector3(-30, 1.0, 0)
	keys[m.id] = Command.FORWARD | Command.LEFT
	run(60)
	var went := flat(m.global_position, here)
	check(went > 1.6 and went < 2.5, "they glide the way they steer, slowly (%.2f m in a second)" % went)
	check(near(here.y - m.global_position.y, 0.4, 0.05), "and sink a little (%.2f m)" % (here.y - m.global_position.y))
	check(m.global_position.distance_to(t.pos - Vector3(0, 1.0 + m.hero.body_height, 0)) < 0.06, "the kite goes with them (%.2f m off)" % m.global_position.distance_to(t.pos - Vector3(0, 1.0 + m.hero.body_height, 0)))
	keys[m.id] = 0
	run(30)
	here = m.global_position
	keys[m.id] = Command.FIRE
	run(40)
	keys[m.id] = 0
	check(said("bolt").size() >= 1 and flat(m.global_position, here) < 0.05, "with no key held they stay over one spot, and can turn and shoot")
	hurt(m, 100)
	run(3)
	check(m.kit.phase[Kit.TWO] == Phase.ACTIVE, "damage does not drop them")
	var hung := 0
	while m.kit.phase[Kit.TWO] == Phase.ACTIVE and hung < 400:
		run(1)
		hung += 1
	check(near(tick - arrived, 240, 2), "they glide for 4 s (%d ticks)" % (tick - arrived))
	run(60)
	check(m.global_position.y < 0.1 and m.health > 0, "then fall, unhurt by the fall")
	check(m.kit.phase[Kit.TWO] == Phase.WAITING and near(m.kit.left[Kit.TWO], 600 - 60, 3), "and wait 10 s")
	# into a wall
	for turn in 8:
		fresh()
		m = morra(0, Vector3(-62, 0, -12.5), Vector3(-62, 1.62, 0))
		tap(m, Command.ABILITY_2)
		run(70)
		var hangs := m.kit.memory[0] == 1
		aims[m.id] = m.eye() + Vector3.FORWARD.rotated(Vector3.UP, turn * PI / 4) * 50.0
		keys[m.id] = Command.FORWARD
		var stuck := false
		for i in 230:
			run(1)
			t = kite(m)
			if m.kit.phase[Kit.TWO] == Phase.ACTIVE and Above.inside(t.pos):
				stuck = true
		keys[m.id] = 0
		run(60)
		check(hangs and not stuck and m.grounded, "gliding %d degrees: the kite goes into nothing solid, and they come down (%s)" % [turn * 45, m.global_position])
	# dropping early
	for how: Array in [[Command.ABILITY_2, "E again"], [Command.JUMP, "jump"]]:
		fresh()
		m = morra(0, YARD, Vector3(-62, 1.62, -10))
		tap(m, Command.ABILITY_2)
		run(70)
		check(m.global_position.y > 3.0, "(up)")
		tap(m, how[0])
		run(20)
		check(m.global_position.y < 2.6 and m.kit.phase[Kit.TWO] != Phase.ACTIVE, "%s drops them" % how[1])
	# the key held through it does not drop
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	keys[m.id] = Command.ABILITY_2 | Command.JUMP
	run(100)
	keys[m.id] = 0
	check(m.kit.phase[Kit.TWO] == Phase.ACTIVE, "(keys held down from before are not a new press)")
	# held
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	m.kit.status[Kit.HELD] = 60
	tap(m, Command.ABILITY_2)
	check(m.kit.phase[Kit.TWO] == Phase.READY, "someone held in place cannot Ride")
	# not while staked
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	tap(m, Command.ABILITY_1)
	run(60)
	tap(m, Command.ABILITY_2)
	check(m.kit.phase[Kit.TWO] == Phase.READY, "no Ride while it is staked")
	# the kite shot down while they hang
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	var gunner := someone(1, YARD + Vector3(10, 0, 0))
	tap(m, Command.ABILITY_2)
	run(70)
	Session.server.hurt_thing(kite(m), 400, gunner)
	run(20)
	check(m.kit.phase[Kit.TWO] != Phase.ACTIVE and m.global_position.y < 3.0, "a kite shot down lets go of them")
	# something solid in the way
	fresh()
	m = morra(0, HALL, Vector3(-8, 1.62, -20))
	m.global_position = Vector3(-8, 0.02, -9.9)
	run(1)
	m.global_position = Vector3(-8, 0.02, -11.0)
	run(1)
	tap(m, Command.ABILITY_2)
	run(80)
	check(m.kit.phase[Kit.TWO] == Phase.ACTIVE and m.global_position.y < 2.0 and not m.pulled(), "anything solid stops the pull: a balcony over them, they stay under it (%s)" % str(m.global_position))


# ---- Full cloth

func _cloth() -> void:
	var m := morra(0, YARD, Vector3(-62, 1.62, -10))
	var t := kite(m)
	var gunner := someone(1, YARD + Vector3(0, 0, 20))
	var near8 := someone(0, YARD + Vector3(8, 0, 0))
	var out9 := someone(0, YARD + Vector3(0, 0, -9.6))
	run(3)
	Session.server.hurt_thing(t, 50, gunner)
	full(m)
	tap(m, Command.ULTIMATE)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.WINDUP, "X with a full charge and a full kite")
	run(84)
	check(not Kite.is_ult(t) and t.health == 200, "1.5 s wind-up")
	run(6)
	check(Kite.is_ult(t) and Kite.circle(t) == 9.0 and t.health == 500, "then a 9 m circle and a kite of 500 health")
	check(m.kit.charge < 60, "the charge is spent")
	hurt(near8, 150)
	hurt(out9, 150)
	var had := near8.health
	run(60)
	check(near(near8.health - had, 25, 1) and out9.health == 50, "25 a second within 9 m (%d), nothing at 9.6 m" % (near8.health - had))
	had = near8.health
	Session.server.damage(near8, 20)
	check(had - near8.health == 17, "friends in it take 15%% less damage (%d of 20)" % (had - near8.health))
	had = out9.health
	Session.server.damage(out9, 20)
	check(had - out9.health == 20, "friends outside it do not")
	Session.server.hurt_thing(t, 320, gunner)
	check(t.health == 180, "(shot down to 180)")
	var left := 0
	while Kite.is_ult(t) and left < 600:
		run(1)
		left += 1
	check(near(left + 61, 480, 6) and t.health == 200, "8 s later it is back to what it was, 200 (%d ticks, %d)" % [left + 61, t.health])
	# carried under a roof
	fresh()
	m = morra(0, YARD, Vector3(-30, 1.62, 0))
	full(m)
	tap(m, Command.ULTIMATE)
	run(95)
	var began := tick
	jump(m, ARCADE)
	run(100)
	t = kite(m)
	check(m.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE and Kite.circle(t) == 2.5 and Kite.is_ult(t), "carried under a low roof it shrinks as ever")
	var friend := someone(0, ARCADE + Vector3(2, 0, 0))
	run(3)
	hurt(friend, 100)
	var before := friend.health
	run(60)
	check(near(friend.health - before, 25, 1), "(still the stronger healing inside what circle there is)")
	while m.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE:
		run(1)
	check(near(tick - began, 476, 6), "and the timer keeps running (%d ticks)" % (tick - began))
	# staked
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	tap(m, Command.ABILITY_1)
	run(60)
	full(m)
	tap(m, Command.ULTIMATE)
	run(95)
	check(Kite.is_ult(kite(m)) and Kite.is_staked(kite(m)) and Kite.circle(kite(m)) == 9.0, "staked and Full cloth at once is allowed")
	# interrupted
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	full(m)
	tap(m, Command.ULTIMATE)
	run(30)
	hurt(m, 500)
	check(near(m.kit.charge, m.hero.charge / 2, 3), "killed during the wind-up: half the charge is spent (%d)" % m.kit.charge)
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	gunner = someone(1, YARD + Vector3(0, 0, 20))
	full(m)
	tap(m, Command.ULTIMATE)
	run(30)
	Session.server.hurt_thing(kite(m), 250, gunner)
	run(70)
	check(m.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE and near(m.kit.charge, m.hero.charge / 2, 90), "shot down during the wind-up: it does not come, half is left (%d)" % m.kit.charge)
	# shot down while it is out
	fresh()
	m = morra(0, YARD, Vector3(-62, 1.62, -10))
	gunner = someone(1, YARD + Vector3(0, 0, 20))
	full(m)
	tap(m, Command.ULTIMATE)
	run(100)
	Session.server.hurt_thing(kite(m), 600, gunner)
	run(5)
	check(mode(m) == Kite.DOWN and m.kit.phase[Kit.ULTIMATE] != Phase.ACTIVE, "500 damage brings it down, and that ends it")
	run(610)
	check(kite(m).health == 250, "it comes back with 250")


# ---- Toll

func _toll() -> void:
	for at: Array in [[Command.ABILITY_1, Kit.ONE, "Stake"], [Command.ABILITY_2, Kit.TWO, "Ride"], [Command.ULTIMATE, Kit.ULTIMATE, "Full cloth"]]:
		fresh()
		var m := morra(0, YARD, Vector3(-62, 1.62, -10))
		var s := someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
		run(3)
		full(s)
		full(m)
		tap(s, Command.ULTIMATE)
		run(78)
		tap(m, at[0])
		run(30)
		var slot: int = at[1]
		check(m.kit.status[Kit.SILENCE] > 0 and m.kit.phase[slot] != Phase.WINDUP and m.kit.phase[slot] != Phase.ACTIVE, "Toll stops %s winding up" % at[2])
		if slot == Kit.ULTIMATE:
			check(near(m.kit.charge, m.hero.charge / 2, 90), "and spends half the charge (%d)" % m.kit.charge)
		else:
			check(m.kit.phase[slot] == Phase.WAITING and m.kit.left[slot] > m.hero.abilities[slot].wait - 60, "which then waits its normal time (%.1f s)" % (m.kit.left[slot] / 60.0))
		if slot == Kit.ONE:
			run(30)
			check(peg(m) == null and said("staked").is_empty(), "no peg goes in")
	# hanging
	fresh()
	var m := morra(0, YARD, Vector3(-62, 1.62, -10))
	var s := someone(1, YARD + Vector3(0, 0, -8), SUNDAY)
	tap(m, Command.ABILITY_2)
	run(60)
	check(m.global_position.y > 3.0, "(hanging)")
	full(s)
	tap(s, Command.ULTIMATE)
	run(150)
	check(m.kit.phase[Kit.TWO] != Phase.ACTIVE and m.global_position.y < 0.2, "Toll drops them from the line (%.2f m)" % m.global_position.y)


# ---- ring and bell against bolts, kite and peg

func _stops() -> void:
	var m := morra(0, YARD + Vector3(0, 0, 14), YARD + Vector3(0, 1.2, 0))
	var s := someone(1, YARD, SUNDAY)
	run(3)
	tap(s, Command.ABILITY_1)
	run(35)
	var charge := s.kit.charge
	tap(m, Command.FIRE)
	run(40)
	var ends := said("bolt_end")
	check(s.health == 350 and ends.size() == 1 and ends[0].stopped == "ring" and near(flat(ends[0].at, s.global_position), 5.0, 0.4), "Sunday's ring stops a bolt at 5 m")
	check(s.kit.charge - charge > 40, "and they are paid for it")
	# the ring does not protect a kite inside it
	fresh()
	var theirs := morra(1, YARD, Vector3(-62, 1.62, 10))
	s = someone(1, YARD + Vector3(1, 0, 0), SUNDAY)
	m = morra(0, YARD + Vector3(0, 0, 16))
	full(s)
	tap(s, Command.ABILITY_1)
	run(35)
	var t := kite(theirs)
	aims[m.id] = t.pos
	var inside: float = t.pos.distance_to(s.global_position + Vector3(0, 1, 0))
	tap(m, Command.FIRE)
	run(40)
	check(t.health == (250 if inside > 5.0 else 205), "the kite is %.1f m from Sunday: %s" % [inside, "outside the ring" if inside > 5.0 else "the ring does not protect it"])
	tap(s, Command.ABILITY_1) # down again
	seconds(13)
	tap(theirs, Command.ABILITY_1)
	run(50)
	full(s)
	tap(s, Command.ABILITY_1)
	run(35)
	var p := peg(theirs)
	m.place(p.pos + Vector3(0, 0, 9), 0)
	aims[m.id] = p.pos + Vector3(0, 0.45, 0)
	run(2)
	tap(m, Command.FIRE)
	run(30)
	check(s.kit.shield() > 0.0 and p.health < 100 and p.pos.distance_to(s.global_position) < 5.0, "nor a peg inside it (%d)" % p.health)
	# a bell
	fresh()
	m = morra(0, YARD + Vector3(0, 0, 14), YARD + Vector3(0, 1.2, 0))
	s = someone(1, YARD + Vector3(8, 0, 0), SUNDAY)
	var victim := someone(1, YARD)
	Session.things.add(s, Kit.TWO, victim.global_position, tick, tick + 1, tick + 300, 300)
	run(3)
	tap(m, Command.FIRE)
	run(40)
	var bell := Session.things.of(s.slot, Kit.TWO, tick)
	check(victim.health == 200 and bell.health == 300 - 45, "a bell stops a bolt, and takes the damage (%d)" % bell.health)


# ---- both crews with one

func _mirror() -> void:
	var a := morra(0, YARD, Vector3(-62, 1.62, -10), 3)
	var b := morra(1, YARD + Vector3(0, 0, 11), Vector3(-62, 1.62, 40))
	var af := someone(0, YARD + Vector3(0, 0, 3))
	var bf := someone(1, YARD + Vector3(0, 0, 14))
	run(3)
	hurt(af, 100)
	hurt(bf, 100)
	run(60)
	check(kite(a) != kite(b) and kite(a).crew == 0 and kite(b).crew == 1, "each has a kite of their own")
	check(af.health == 115 and bf.health == 115, "each heals only their own crew, 15 a second (%d, %d)" % [af.health, bf.health])
	tap(a, Command.ABILITY_1)
	tap(b, Command.ABILITY_1)
	run(60)
	check(peg(a) != peg(b) and Kite.is_staked(kite(a)) and Kite.is_staked(kite(b)), "two pegs")
	var bk := kite(b)
	a.place(YARD + Vector3(-1, 0, 5), 0)
	aims[a.id] = bk.pos
	tap(a, Command.FIRE)
	run(30)
	check(bk.health == 205 and kite(a).health == 250, "each can shoot the other's kite")
	tap(b, Command.ABILITY_1)
	run(90)
	check(not Kite.is_staked(kite(b)) and Kite.is_staked(kite(a)), "and reels in only their own")


# ---- going back in time

## Records a ride, then goes back to each tick of it and runs the rest again, as a client does when the
## server knows better. It has to end the same from everywhere.
func _replay() -> void:
	var m := morra(0, YARD, Vector3(-62, 1.62, -10))
	var states := []
	var commands := []
	for i in 130:
		var c := Command.new()
		c.tick = tick + i
		c.yaw = 0.0
		if i == 2:
			c.buttons = Command.ABILITY_2
		if i == 100:
			c.buttons = Command.JUMP
		states.append(m.save())
		commands.append(c)
		m.step(c)
	var end := m.save()
	var worst := 0.0
	var same := 0
	var highest := 0.0
	for from in states.size():
		m.load_state(states[from])
		for i in range(from, commands.size()):
			m.step(commands[i])
			highest = maxf(highest, m.global_position.y)
		worst = maxf(worst, (end[0] as Vector3).distance_to(m.global_position))
		same += int(m.save()[8] == end[8])
	check(highest > 3.0, "(a run up the line and off it)")
	check(worst < 0.003 and same == states.size(), "run again from any moment of it, it ends in the same place (%.1f cm off at worst)" % (worst * 100))


# ---- who plays what

func _pick() -> void:
	game.bot_heroes = true
	game.bot_count = 10
	run(3, true)
	var ids: Array = game.bots.brains.keys().filter(func(id: int) -> bool: return Session.players[id].crew == 0)
	var people: Array[Player] = []
	game.bot_count = 8
	for i in 2:
		game.bots.brains.erase(ids[i])
		Session._drop(ids[i])
		game.picks.remove(ids[i])
		people.append(Session._add(100 + i, 0))
		people[i].brain = _brain
	run(2, true)
	var ask := func(who: int) -> bool: return game.picks.rules.request(people[who].id, HeroLink.find("morra"), true, tick)
	check(ask.call(0), "a person can pick Morra in the vote")
	check(not ask.call(1), "not two on one crew")
	game.rules.debug_skip_vote()
	run(3, true)
	check(people[0].hero.index == MORRA and people[0].health == 200, "and plays them when the round starts")
	game.bot_heroes = false


# ---- the kite along all three routes of the real map

## The first solid over a point, asked of the map's own collision, with the invisible blockers left out.
func _ray_up(x: float, z: float, floor: float) -> float:
	var space := get_world_3d().direct_space_state
	var from := Vector3(x, floor + 0.15, z)
	if Above.inside(from):
		return INF
	var at := from
	for i in 6:
		var query := PhysicsRayQueryParameters3D.create(at, Vector3(x, floor + 20.0, z), 1)
		var hit := space.intersect_ray(query)
		if not hit:
			return INF
		var p: Vector3 = hit.position
		var invisible := MapData.solid_items().any(func(item: Dictionary) -> bool:
			return item.kind == "blocker" and (item.box as AABB).grow(0.02).has_point(p))
		if not invisible:
			return p.y - floor
		at = p + Vector3(0, 0.05, 0)
	return INF


## What the ceiling table says for the kite where it is: FULL, SMALL or FOLDED.
func _table(floor_at: Vector3, heading: Vector3) -> int:
	var clear := _ray_up(floor_at.x, floor_at.z, floor_at.y)
	var side := Vector3(-heading.z, 0, heading.x).normalized() * 1.2
	var middle := floor_at + Vector3(0, 1.5, 0)
	for way: Vector3 in [side, -side]:
		if not Above.blocked(middle, middle + way):
			clear = minf(clear, _ray_up(floor_at.x + way.x, floor_at.z + way.z, floor_at.y))
	return 0 if clear >= 6.5 else (1 if clear >= 4.5 else 2)


func _walk() -> void:
	for route in 3:
		var path := MapData.route_path(0, route)
		var points := Array(path)
		var back := points.duplicate()
		back.reverse()
		points.append_array(back.slice(1))
		fresh()
		var m := morra(0, path[0], path[1] + Vector3(0, 1.6, 0))
		var t := kite(m)
		var id: int = t.id
		var was: Vector3 = t.pos
		var next := 1
		var ticks := 0
		var bigger := 0
		var late := 0
		var longest := 0
		var jump := 0.0
		var in_roof := 0
		var through := 0
		var seen := [0, 0, 0]
		var behind := 0.0
		var changes := 0
		var last := Kite.mode(t)
		var quickest := 10000
		var changed_at := 0
		keys[m.id] = Command.FORWARD
		while next < points.size() and ticks < 6000:
			ticks += 1
			var goal: Vector3 = points[next]
			if flat(m.global_position, goal) < 0.6:
				next += 1
				continue
			aims[m.id] = Vector3(goal.x, m.global_position.y + 1.62, goal.z)
			run(1)
			m.health = 200
			t = kite(m)
			if not t or t.id != id:
				break
			var st := Kite.state(m)
			var how := Kite.mode(t)
			var floor_at := Vector3(st.at.x, st.floor, st.at.z)
			var want := _table(floor_at, st.heading)
			seen[how] += 1
			if how < want: # bigger than the room for it
				bigger += 1
			if how > want:
				late += 1
				longest = maxi(longest, late)
			else:
				late = 0
			jump = maxf(jump, t.pos.distance_to(was))
			behind = maxf(behind, flat(t.pos, m.global_position))
			var over := _ray_up(t.pos.x, t.pos.z, st.floor)
			if over < INF and t.pos.y > st.floor + over + 0.05:
				in_roof += 1
			if Above.blocked(was, t.pos):
				through += 1
			if how != last:
				quickest = mini(quickest, tick - changed_at)
				changed_at = tick
				changes += 1
				last = how
			was = t.pos
		keys[m.id] = 0
		var name: String = ["canal", "arcade", "rooftops"][route]
		check(next >= points.size() and t != null and t.id == id, "%s: walked there and back with the same kite, %.0f s" % [name, ticks / 60.0])
		check(bigger == 0, "%s: never bigger than the ceiling allows (%d ticks)" % [name, bigger])
		check(longest <= 16, "%s: and smaller than it could be for a quarter second at most (%d ticks)" % [name, longest])
		check(jump < 0.15, "%s: no jumping about, %.0f cm at most in a tick" % [name, jump * 100])
		check(in_roof == 0 and through == 0, "%s: never up in a roof (%d) or through a wall (%d)" % [name, in_roof, through])
		check(changes == 0 or quickest >= 10, "%s: changes size %d times, never flickering (%d ticks apart at least); full %d, small %d, folded %d ticks, %.1f m behind at most" % [name, changes, quickest, seen[0], seen[1], seen[2], behind])


# ---- what the bot presses

## One idea of the bot's, on a tick on which it thinks.
func _idea(p: Player, brain: RefCounted) -> Command:
	var c := Command.new()
	c.tick = tick + (12 - (tick + p.slot) % 12) % 12
	c.yaw = p.yaw
	MorraBot.new().step(p, c, brain, Vector3.ZERO)
	return c


func _mind() -> RefCounted:
	var brain := Brain.new()
	brain.nav = Nav.new(get_world_3d().direct_space_state)
	return brain


func _bot() -> void:
	# Ride: an enemy within 6 m, and none further off has a clear shot
	var m := morra(0, YARD, Vector3(-62, 1.62, -10))
	var close := someone(1, YARD + Vector3(0, 0, -5))
	var further := someone(1, YARD + Vector3(0, 0, 20))
	run(3)
	further.yaw = PI # looking the other way
	check(_idea(m, _mind()).buttons & Command.ABILITY_2, "the bot rides up when an enemy is within 6 m")
	further.yaw = 0.0
	check(not _idea(m, _mind()).buttons & Command.ABILITY_2, "not when one further off has a clear shot")
	further.place(YARD + Vector3(40, 0, 0), 0)
	close.place(YARD + Vector3(0, 0, -9), 0)
	run(3)
	check(not _idea(m, _mind()).buttons & Command.ABILITY_2, "nor when nobody is that close")
	# Full cloth: three friends within 9 m and two below 60%
	fresh()
	m = morra(0, YARD)
	var friends := [someone(0, YARD + Vector3(3, 0, 0)), someone(0, YARD + Vector3(0, 0, 6)), someone(0, YARD + Vector3(0, 0, -7))]
	run(3)
	full(m)
	hurt(friends[0], 90)
	run(2)
	check(not _idea(m, _mind()).buttons & Command.ULTIMATE, "no Full cloth with one of them hurt")
	hurt(friends[1], 90)
	run(2)
	check(_idea(m, _mind()).buttons & Command.ULTIMATE, "Full cloth with three friends within 9 m and two below 60%")
	friends[1].place(YARD + Vector3(0, 0, 20), 0)
	friends[2].place(YARD + Vector3(0, 0, -20), 0)
	run(3)
	check(not _idea(m, _mind()).buttons & Command.ULTIMATE, "not when they are spread out")
	# Stake on the cart when escorting and no enemy can see the peg
	fresh()
	game.rules.debug_skip_vote()
	run(1, true)
	game.rules.debug_set_cart(0, 0.02)
	run(1, true)
	var cart: Transform3D = game.rules.public_state(0).cart_xform
	m = someone(0, cart * Vector3(2.4, 0, 0.4), MORRA)
	var mate := someone(0, cart * Vector3(-2.4, 0, 0.4))
	run(75, true)
	var brain := _mind()
	brain.cart_at = game.rules.public_state(0).cart_xform.origin
	m.place(game.rules.public_state(0).cart_xform * Vector3(2.4, 0.05, 0.4), 0)
	mate.place(game.rules.public_state(0).cart_xform * Vector3(-2.4, 0.05, 0.4), 0)
	run(3)
	check(_idea(m, brain).buttons & Command.ABILITY_1, "it stakes the cart while escorting it with a friend")
	var watcher := someone(1, game.rules.public_state(0).cart_xform * Vector3(0, 0, 12))
	run(3)
	brain.ken.see(watcher, tick) # one of the crew has seen them: it does not know what nobody does
	check(not _idea(m, brain).buttons & Command.ABILITY_1, "not while an enemy can see where the peg would go (%.0f m off)" % watcher.global_position.distance_to(brain.cart_at))
	# where it stands: over whoever is hurt, out in the open
	fresh()
	m = morra(0, YARD + Vector3(0, 0, 8))
	var hale := someone(0, YARD + Vector3(0, 0, -10))
	var bad := someone(0, YARD + Vector3(-2, 0, 18))
	run(3)
	hurt(bad, 140)
	var bot := MorraBot.new()
	var post: Vector3 = bot._best_post(m, _mind(), [hale, bad], [])
	check(flat(post, bad.global_position) < 4.0, "it goes to cover the friend who is hurt (%.1f m from them)" % flat(post, bad.global_position))
