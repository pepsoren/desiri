extends Node3D
## Moda's rules on a real map, one server and no network, ticked by hand. Each check states a number or a
## rule from work/kits/TWO.md or the notes in heroes/ and abilities/.
##   tests/abilities/moda.sh                     everything
##   tests/abilities/moda.sh wall meets          some parts
##   tests/abilities/moda.sh --map=hill cart     on the other map (only the parts marked for it)

const Game := preload("res://main/game.gd")
const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Heroes := preload("res://heroes/list.gd")
const Kit := preload("res://abilities/kit.gd")
const Gun := preload("res://player/gun.gd")
const Ability := preload("res://abilities/ability.gd")
const Things := preload("res://abilities/things.gd")
const Cards := preload("res://abilities/cards.gd")
const Mods := preload("res://abilities/mods.gd")
const Cart := preload("res://sim/cart.gd")
const Minigun := preload("res://abilities/moda_minigun.gd")
const Shotgun := preload("res://abilities/moda_shotgun.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Rally := preload("res://abilities/moda_rally.gd")
const Shots := preload("res://abilities/ines_shots.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Ground := preload("res://abilities/ground.gd")
const MAP := preload("res://map/map.tscn")
const LOOK := preload("res://heroes/moda_look.gd")
const Phase := Ability.Phase

const GUNNER := 0
const CITY_PARTS := ["numbers", "spin", "fire", "range", "heat", "shell", "push", "wall", "stops", "swings", "drinks", "flights",
		"ines", "lamps", "cart", "rally", "faster", "cards", "mirror", "death", "state", "glow"]
const HILL_PARTS := ["cart", "slope", "fall"]

var MODA := 0
var SUNDAY := 0
var INES := 0
var KOSHEN := 0
var MERJENSY := 0
var MORRA := 0

var yard := Vector3(-62, 0, 0) # open floor between a base and the arcade
var where := "city"
var game: Game
var map: Node3D
var tick := 1000
var failed := 0
var passed := 0
var keys := {} # id -> buttons held
var aims := {} # id -> point looked at
var acted: Array = []
var judged: Array = []
var shots: Array = [] # [player id, from, to] of every tracer


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func near(a: float, b: float, by: float) -> bool:
	return absf(a - b) <= by


func _ready() -> void:
	MODA = Heroes.find("moda")
	SUNDAY = Heroes.find("sunday")
	INES = Heroes.find("ines")
	KOSHEN = Heroes.find("koshen")
	MERJENSY = Heroes.find("merjensy")
	MORRA = Heroes.find("morra")
	var args := Array(OS.get_cmdline_user_args())
	for a: String in args:
		if a.begins_with("--map="):
			where = a.trim_prefix("--map=")
	map = MAP.instantiate()
	add_child(map)
	game = Game.new()
	game.name = "Game"
	game.map = map
	game.seed_value = 3
	game.bot_count = 0
	game.bot_heroes = false
	game.map_wanted = where
	add_child(game)
	for i in 3:
		await get_tree().physics_frame
	game.use_map(where)
	map = game.map
	map.doors_open = true
	var only := args.filter(func(a: String) -> bool: return not a.begins_with("--"))
	for part: String in (CITY_PARTS if where == "city" else HILL_PARTS):
		if only and part not in only:
			continue
		print("== ", part)
		fresh()
		await call("_" + part)
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


# ---- helpers

func fresh() -> void:
	for id: int in Session.players.keys():
		Session._drop(id)
	Session.things.all.clear()
	Session.reveals.clear()
	Session.drawn_flights.clear()
	keys = {}
	aims = {}
	game.prepare()
	Session.server = Session.ServerSide.new(Session)
	Session.server._now = tick
	Session.server.acted.connect(func(i: Dictionary) -> void: acted.append(i))
	Session.server.judged.connect(func(i: Dictionary) -> void: judged.append(i))
	acted.clear()
	judged.clear()
	shots.clear()


func run(ticks: int, with_game := false) -> void:
	for i in ticks:
		tick += 1
		Session.server.tick(tick)
		if with_game:
			game.tick(tick)


func someone(crew: int, at: Vector3, hero := GUNNER, look := Vector3.INF) -> Player:
	var p := Session.add_bot(_brain, crew)
	Session.set_hero(p, hero)
	p.place(at + Vector3(0, 0.02, 0), 0)
	p.safe_until = 0
	p.from_room = false
	keys[p.id] = 0
	aims[p.id] = look if look != Vector3.INF else at + Vector3(0, p.hero.eye, -10 if crew == 0 else 10)
	p.shot.connect(func(from: Vector3, to: Vector3) -> void: shots.append([p.id, from, to]))
	return p


func moda(crew: int, at: Vector3) -> Player:
	return someone(crew, at, MODA)


func _brain(p: Player, c: Command) -> void:
	c.buttons = keys.get(p.id, 0)
	c.aim_at(p.eye(), aims.get(p.id, p.eye() + Vector3.FORWARD))


func tap(p: Player, button: int) -> void:
	keys[p.id] |= button
	run(1)
	keys[p.id] &= ~button
	run(1)


func ability(p: Player, slot: int) -> RefCounted:
	return p.hero.abilities[slot]


func memory(p: Player, word: int) -> int:
	return p.kit.memory[word]


func fired(p: Player) -> int:
	return judged.filter(func(j: Dictionary) -> bool: return j.shooter == p.id).size()


func said(what: String) -> Array:
	return acted.filter(func(a: Dictionary) -> bool: return a.ability == what)


## Puts his shield up, looking at what he looks at, and waits for it to stand. The Thing, or null.
func wall(p: Player) -> Things.Thing:
	tap(p, Command.ABILITY_1)
	run(24)
	return Session.things.of(p.slot, Kit.ONE, tick)


func full(p: Player) -> void:
	p.kit.charge = p.hero.charge


## Health back to full, as if never hit.
func mend(p: Player) -> void:
	Session.server.heal(p, 10000.0)


## Holds the button of `p` for `ticks`, and gives how much `whom` lost meanwhile.
func hold(p: Player, button: int, ticks: int, whom: Player = null) -> int:
	var was: int = whom.health if whom else 0
	keys[p.id] |= button
	run(ticks)
	keys[p.id] &= ~button
	return was - whom.health if whom else 0


## Ahead of someone of crew 0 is -z.
func ahead(metres: float, side := 0.0) -> Vector3:
	return yard + Vector3(side, 0, -metres)


# ---- numbers

func _numbers() -> void:
	var m := moda(0, yard)
	var h := m.hero
	var sunday: RefCounted = Heroes.all()[SUNDAY]
	check(h.key == "moda" and h.title == "MODA" and h.health == 450 and m.health == 450, "Moda, 450 health")
	check(h.speed < Tuning.RUN_SPEED and h.speed > Tuning.RUN_SPEED * 0.85, "a little slower than others: %.2f against %.1f m/s" % [h.speed, Tuning.RUN_SPEED])
	check(h.eye == sunday.eye and h.body_radius == sunday.body_radius and h.body_height == sunday.body_height, "body as Sunday's")
	check(h.charge == 9000, "150 s of charge")
	check(MODA == MORRA + 1, "in the list after Morra")
	var gun := h.gun
	check(gun.damage == 9 and gun.full_range == 16.0 and gun.falloff_range == 32.0 and gun.max_range == 45.0 and gun.mag == 0, "minigun: 9 a shot, full to 16 m, falls to 32 m, nothing past 45 m, no magazine")
	check(Gun.damage_at(16.0, gun) == 9 and Gun.damage_at(32.0, gun) == 4 and Gun.damage_at(40.0, gun) == 4, "9 up to 16 m, 4 from 32 m")
	var shotgun := ability(m, Kit.ALT)
	var shield := ability(m, Kit.ONE)
	var rally := ability(m, Kit.ULTIMATE)
	check(shotgun.windup == 15 and shotgun.wait == 300 and Shotgun.PELLETS == 9 and Shotgun.DAMAGE == 11 and Shotgun.CONE * 2 == 9.0 and Shotgun.REACH == 14.0, "shotgun: 0.25 s, 9 pellets of 11 in 9 degrees, nothing at 14 m, 5 s wait")
	check(Shotgun.PUSH == 3.5 and Shotgun.PUSH_FROM == 5, "5 pellets push 3.5 m")
	check(shield.windup == 21 and shield.active == 360 and shield.wait == 780 and Wall.HEALTH == 500 and Wall.WIDE == 4.5 and Wall.TALL == 2.4 and Wall.AHEAD == 2.0, "shield: 0.35 s, 6 s, 13 s, 500 health, 4.5 m by 2.4 m, 2 m ahead")
	check(near(2.0 * Wall.BEND * sin(Wall.HALF), 4.5, 0.01), "its curve is 4.5 m from end to end")
	check(rally.windup == 72 and rally.cost == 9000 and Rally.REACH == 15.0 and Rally.EXTRA == 75 and Rally.FASTER == 0.2 and Rally.LASTS == 480, "Rally: 1.2 s, 150 s, 15 m, 75 health, 20%, 8 s")


# ---- the spin

func _spin() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(8))
	run(3)
	aims[m.id] = e.center()
	keys[m.id] = Command.FIRE
	var first := -1
	for i in 60:
		run(1)
		if fired(m) and first < 0:
			first = i
	check(first == 35, "0.6 s to spin up: the first shot on the 36th tick of holding (%d)" % (first + 1))
	check(m.kit.shown() & 1 == 1, "everyone is told it spins")
	keys[m.id] = 0
	run(18) # 0.3 s
	var had := fired(m)
	keys[m.id] = Command.FIRE
	run(6)
	check(fired(m) > had, "let go for 0.3 s it still spins: fires at once")
	keys[m.id] = 0
	run(30) # 0.5 s
	check(m.kit.shown() & 1 == 0, "0.4 s after letting go it has stopped")
	had = fired(m)
	keys[m.id] = Command.FIRE
	run(35)
	check(fired(m) == had, "then it must spin up again")
	run(1)
	check(fired(m) == had + 1, "0.6 s of it")
	keys[m.id] = 0
	# walking: 65% while it spins
	var speeds := []
	for firing: bool in [false, true]:
		fresh()
		m = moda(0, yard)
		run(3)
		keys[m.id] = Command.BACK | (Command.FIRE if firing else 0)
		run(30)
		var from: Vector3 = m.global_position
		run(30)
		speeds.append(from.distance_to(m.global_position) * 2.0)
		keys[m.id] = 0
	check(near(speeds[0], m.hero.speed, 0.15) and near(speeds[1] / speeds[0], 0.65, 0.02), "walks at 65%% while it spins (%.2f then %.2f m/s)" % speeds)


# ---- firing

func _fire() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(8))
	run(3)
	aims[m.id] = e.center()
	keys[m.id] = Command.FIRE
	run(35)
	var had := fired(m)
	check(had == 0 and near(m.hero.gun_spread(m), 2.6, 0.001), "2.6 degrees when it starts")
	var health := e.health
	var hits := []
	for i in 60:
		run(1)
		if e.health < health:
			hits.append(health - e.health)
			health = e.health
	check(fired(m) == 11, "11 shots a second (%d)" % fired(m))
	check(hits.size() >= 8 and hits.all(func(d: int) -> bool: return d == 9), "9 damage each, at once (%d hits of %s)" % [hits.size(), hits.slice(0, 3)])
	mend(e)
	run(1)
	check(near(m.hero.gun_spread(m), 1.4, 0.001), "1.4 degrees after 1 s of firing")
	run(119)
	check(fired(m) == 33, "and on at 11 a second (%d in 3 s)" % fired(m))
	var wide := 0.0
	for s: Array in shots:
		if s[0] == m.id:
			wide = maxf(wide, rad_to_deg((s[2] - s[1]).angle_to(e.center() - s[1])))
	check(wide > 1.0 and wide < 3.2, "the shots spread and no wider than the cone (%.2f degrees)" % wide)
	keys[m.id] = 0


# ---- range

func _range() -> void:
	for case: Array in [[15.0, 9], [33.0, 4]]:
		var m := moda(0, yard + Vector3(0, 0, 14))
		var e := someone(1, yard + Vector3(0, 0, 14 - case[0]), MODA)
		run(3)
		check(not MapData.segment_blocked(m.eye(), e.center()), "(a clear line at %.0f m)" % case[0])
		aims[m.id] = e.center()
		keys[m.id] = Command.FIRE
		var health := e.health
		var hits := []
		for i in 240:
			run(1)
			if e.health < health:
				hits.append(health - e.health)
				health = e.health
		check(hits.size() >= 3 and hits.all(func(d: int) -> bool: return d == case[1]), "at %.0f m each hit is %d (%d hits, %s)" % [case[0], case[1], hits.size(), hits.slice(0, 4)])
		fresh()
	var m := moda(0, yard)
	aims[m.id] = m.eye() + Vector3(0, 30, -1)
	keys[m.id] = Command.FIRE
	run(60)
	var far := 0.0
	for j: Dictionary in judged:
		far = maxf(far, j.from.distance_to(j.to))
	check(near(far, 45.0, 0.01), "nothing goes past 45 m (%.2f)" % far)
	keys[m.id] = 0


# ---- heat

func _heat() -> void:
	var m := moda(0, yard)
	run(3)
	aims[m.id] = ahead(30) + Vector3(0, 3, 0)
	keys[m.id] = Command.FIRE
	run(35 + 120)
	check(near(memory(m, Minigun.HEAT), 121, 2), "2 s of firing is 2 s of heat (%d ticks)" % memory(m, Minigun.HEAT))
	keys[m.id] = 0
	run(70)
	check(memory(m, Minigun.HEAT) == 0, "it cools at twice the speed: gone a second later")
	keys[m.id] = Command.FIRE
	var over := -1
	var first := -1
	for i in 500:
		var had := fired(m)
		run(1)
		if fired(m) > had and first < 0:
			first = i
		if memory(m, Minigun.STEAM) > 0:
			over = i
			break
	check(over >= 0 and near(over - first, 300, 3), "5 s of firing overheats it (%d ticks after the first shot)" % (over - first))
	check(m.kit.shown() & 4 == 4 and m.kit.shown() & 1 == 0, "everyone sees the steam, and it stops")
	var had := fired(m)
	run(119)
	check(fired(m) == had and memory(m, Minigun.STEAM) > 0, "2 s of steam and no minigun")
	run(1)
	check(memory(m, Minigun.STEAM) == 0 and memory(m, Minigun.HEAT) == 0, "then it is cold again")
	run(36)
	check(fired(m) > had, "and fires after a new spin-up")
	keys[m.id] = 0
	# tapping between shots cools nothing
	fresh()
	m = moda(0, yard)
	run(3)
	aims[m.id] = ahead(30) + Vector3(0, 3, 0)
	var steamed := false
	for i in 800:
		keys[m.id] = Command.FIRE if i < 40 or i % 6 < 3 else 0
		run(1)
		steamed = steamed or memory(m, Minigun.STEAM) > 0
	check(steamed, "letting go between every two shots does not keep it cool (%d shots)" % fired(m))
	keys[m.id] = 0
	# everything else works while it steams
	fresh()
	m = moda(0, yard)
	var e := someone(1, ahead(5))
	run(3)
	aims[m.id] = e.center()
	m.kit.memory[Minigun.STEAM] = 120
	m.kit.memory[Minigun.HEAT] = 300
	tap(m, Command.ALT)
	run(16)
	check(e.health < 200, "the shotgun works while it steams")
	check(wall(m) != null, "and so does the shield")


# ---- the shotgun

func _shell() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(3), MODA)
	run(3)
	aims[m.id] = e.center()
	var aim: Vector3 = (e.center() - m.eye()).normalized() # before it moves them
	keys[m.id] = Command.ALT
	var at := -1
	for i in 30:
		run(1)
		if said("shotgun") and at < 0:
			at = i
	keys[m.id] = 0
	check(at == 15, "0.25 s after the key it goes off (%d ticks)" % at)
	var mine := shots.filter(func(s: Array) -> bool: return s[0] == m.id)
	check(mine.size() == 9, "9 pellets")
	var wide := 0.0
	for s: Array in mine:
		wide = maxf(wide, rad_to_deg((s[2] - s[1]).angle_to(aim)))
	check(wide <= 4.6 and wide > 2.0, "in a 9 degree cone (%.2f to a side)" % wide)
	check(e.health == 450 - 99, "all nine at close range: 99 damage (%d)" % (450 - e.health))
	check(said("shotgun")[0].pellets == [9], "all nine hit")
	check(m.kit.phase[Kit.ALT] == Phase.WAITING and near(m.kit.left[Kit.ALT], 300, 20), "then 5 s of waiting")
	mend(e)
	tap(m, Command.ALT)
	run(20)
	check(said("shotgun").size() == 1, "nothing until then")
	run(280)
	tap(m, Command.ALT)
	run(20)
	check(said("shotgun").size() == 2, "and again after it")
	# falling off to nothing: what was lost is what the pellets that hit were worth, each at its own distance
	for metres: float in [4.0, 9.5, 14.8]:
		fresh()
		m = moda(0, yard + Vector3(0, 0, 9))
		e = someone(1, yard + Vector3(0, 0, 9 - metres), MODA)
		run(3)
		aims[m.id] = e.center()
		var stood := e.global_position
		tap(m, Command.ALT)
		run(20)
		var worth := 0.0
		var hits := 0
		for line: Array in shots:
			var off := Vector2(line[2].x - stood.x, line[2].z - stood.z).length()
			if line[0] == m.id and off < e.hero.body_radius + 0.05:
				hits += 1
				worth += Shotgun.damage_at(line[1].distance_to(line[2]))
		if metres < 14.0:
			check(hits > 0 and e.health == 450 - roundi(worth), "at %.1f m, %d pellets take %d: %.1f each" % [metres, hits, 450 - e.health, worth / maxi(1, hits)])
		else:
			check(e.health == 450, "nothing past 14 m")
	check(Shotgun.damage_at(5.0) == 11.0 and Shotgun.damage_at(9.5) == 5.5 and Shotgun.damage_at(14.0) == 0.0, "a pellet: 11 to 5 m, 5.5 at 9.5 m, 0 at 14 m")
	# works without a spin-up and with the minigun hot
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(4))
	run(3)
	aims[m.id] = e.center()
	m.kit.memory[Minigun.HEAT] = 290
	tap(m, Command.ALT)
	run(20)
	check(e.health < 200 and memory(m, Minigun.SPIN) == 0, "no spin-up, and a hot minigun does not matter")
	# the minigun is quiet while it winds up
	fresh()
	m = moda(0, yard)
	run(3)
	aims[m.id] = ahead(20) + Vector3(0, 2, 0)
	hold(m, Command.FIRE, 50)
	var had := fired(m)
	keys[m.id] = Command.FIRE | Command.ALT
	run(14)
	check(fired(m) - had <= 9 + 0 and judged.size() == had, "the minigun holds its fire for the wind-up")
	keys[m.id] = 0


func _push() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(4))
	run(3)
	aims[m.id] = e.center()
	var from: Vector3 = e.global_position
	tap(m, Command.ALT)
	run(50)
	var went := Vector2(e.global_position.x - from.x, e.global_position.z - from.z)
	check(near(went.length(), 3.5, 0.15) and went.y < -3.0, "pushed 3.5 m straight back (%.2f m)" % went.length())
	# fewer than five pellets: not moved. Aim further and further aside until only a few clip them
	var from_at := from
	var few := 0
	var moved := 0.0
	for aside: float in [0.45, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75]:
		fresh()
		m = moda(0, yard)
		e = someone(1, ahead(4))
		run(3)
		aims[m.id] = e.center() + Vector3(aside, 0, 0)
		from_at = e.global_position
		tap(m, Command.ALT)
		run(50)
		var pellets: Array = said("shotgun")[0].pellets
		few = pellets[0] if pellets else 0
		moved = e.global_position.distance_to(from_at)
		if few > 0 and few < 5:
			break
	check(few > 0 and few < 5 and moved < 0.05, "%d pellets move nobody (%.2f m)" % [few, moved])
	# never through a wall
	fresh()
	var space := get_world_3d().direct_space_state
	var face := Vector3.ZERO
	for i in 24: # a piece of the yard's wall with nothing standing at its foot
		var x := yard.x + 0.5 * (i / 2 + 1) * (1 if i % 2 else -1)
		var ends := [] # how far south it is open, low and high, a body wide
		for aside: float in [-0.6, 0.0, 0.6]:
			for up: float in [0.3, 1.0]:
				var hit := Ground.ray(space, Vector3(x + aside, up, 18), Vector3(x + aside, up, 40))
				ends.append(hit.position.z if hit else INF)
		if ends.max() < 30.0 and ends.min() > 25.4:
			face = Vector3(x, 1, ends[0])
			break
	m = moda(0, Vector3(face.x, 0, face.z - 5.5))
	e = someone(1, Vector3(face.x, 0, face.z - 1.2))
	run(3)
	aims[m.id] = e.center()
	tap(m, Command.ALT)
	run(50)
	check(e.health < 200 and e.global_position.z < face.z - 0.3 and e.global_position.z > face.z - 1.2, "a wall stops the push (%.2f m from it, x %.1f)" % [face.z - e.global_position.z, face.x])
	# nor somebody who cannot be harmed
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(4))
	run(3)
	e.safe_until = tick + 600
	run(1)
	aims[m.id] = e.center()
	from = e.global_position
	tap(m, Command.ALT)
	run(50)
	check(e.health == 200 and e.global_position.distance_to(from) < 0.05, "a protected player is not moved or hurt")


## The hill only: the city has no edge to fall off.
func _fall() -> void:
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var pose: Transform3D = Session.cart.at(tick)
	var m := moda(0, pose * Vector3(2.6, 0.3, 4.0))
	var e := someone(1, pose * Vector3(2.6, 0.3, 0.0))
	run(10)
	aims[m.id] = e.center()
	tap(m, Command.ALT)
	run(18)
	check(said("shotgun") and said("shotgun")[0].pellets[0] >= 5, "(pushed: %s pellets)" % [said("shotgun")[0].pellets if said("shotgun") else []])
	var died := []
	var note := func(id: int, by: int) -> void: died.append([id, by])
	Session.player_died.connect(note)
	e.place(Vector3(e.global_position.x, MapData.low() - 2.0, e.global_position.z), 0)
	run(2)
	Session.player_died.disconnect(note)
	check(died == [[e.id, m.id]], "over the edge after his push: his kill %s" % [died])


# ---- the shield

func _wall() -> void:
	var m := moda(0, yard)
	run(3)
	aims[m.id] = ahead(10) + Vector3(0, 1.7, 0)
	keys[m.id] = Command.ABILITY_1
	run(1)
	keys[m.id] = 0
	var t: Things.Thing = Session.things.of(m.slot, Kit.ONE, tick)
	check(t != null and t.lands - tick == 21 and not t.stands(tick), "0.35 s before it stands")
	run(21)
	check(t.stands(tick) and t.health == 500 and t.gone - t.lands == 360, "500 health for 6 s")
	check(near(t.pos.z, yard.z - 2.0, 0.05) and near(t.pos.x, yard.x, 0.05) and absf(t.pos.y) < 0.05, "its middle 2 m in front of him, on the floor (%s)" % [t.pos])
	var cart: RefCounted = Session.cart
	var through := func(x: float, y: float) -> float: return t.ability.screen_hit(t, yard + Vector3(x, y, -6), yard + Vector3(x, y, 0), cart, tick)
	check(near(through.call(0.0, 1.0), 4.0, 0.05), "a line from in front meets it 2 m ahead of him")
	check(through.call(2.2, 1.0) > 0.0 and through.call(-2.2, 1.0) > 0.0 and through.call(2.3, 1.0) < 0.0 and through.call(-2.3, 1.0) < 0.0, "4.5 m wide")
	check(through.call(0.0, 2.35) > 0.0 and through.call(0.0, 2.45) < 0.0, "2.4 m high")
	var edge: float = through.call(2.2, 1.0)
	check(edge > 4.4, "and curved round him: at its ends it is %.2f m nearer" % (edge - 4.0))
	check(t.ability.screen_hit(t, yard + Vector3(0, 1, 0), yard + Vector3(0, 1, -6), cart, tick) > 0.0, "it has two sides")
	# one at a time
	tap(m, Command.ABILITY_1)
	check(Session.things.all.size() == 1 and m.kit.phase[Kit.ONE] == Phase.ACTIVE, "one at a time")
	var gone := t.gone
	while tick < gone:
		run(1)
	run(1)
	check(m.kit.phase[Kit.ONE] == Phase.WAITING and near(m.kit.left[Kit.ONE], 780, 3), "13 s wait from when it is gone (%d ticks)" % m.kit.left[Kit.ONE])
	# broken: the wait starts then
	run(780)
	t = wall(m)
	check(t != null, "and again after that")
	Session.server.hurt_thing(t, 499, someone(1, ahead(8)))
	check(t.health == 1 and t.gone > tick + 60, "499 damage leaves it standing")
	Session.server.hurt_thing(t, 1, Session.players.values()[-1])
	run(20)
	check(not t.stands(tick) and m.kit.phase[Kit.ONE] == Phase.WAITING and near(m.kit.left[Kit.ONE], 772, 8), "500 breaks it, and the wait starts (%d left)" % m.kit.left[Kit.ONE])
	# people walk through
	fresh()
	m = moda(0, yard)
	var e := someone(1, ahead(5))
	run(3)
	wall(m)
	aims[e.id] = ahead(-5) + Vector3(0, 1.6, 0)
	keys[e.id] = Command.FORWARD
	run(50)
	keys[e.id] = 0
	check(e.global_position.z > yard.z - 1.5, "people walk through it (%.1f m past)" % (e.global_position.z - yard.z + 2.0))
	# dead, he leaves it standing
	fresh()
	m = moda(0, yard)
	run(3)
	t = wall(m)
	Session.server.damage(m, 1000)
	run(30)
	check(t.stands(tick), "it stands on when he falls")


## Shots of every kind against it, from the other crew and from his.
func _stops() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(10))
	var friend := someone(0, yard + Vector3(1.0, 0, 0.3))
	run(3)
	aims[m.id] = e.center()
	var t := wall(m)
	aims[e.id] = m.center()
	var lost := hold(e, Command.FIRE, 60, m)
	check(lost == 0 and t.health < 500, "their gun stops on it (%d of it gone, none of him)" % (500 - t.health))
	var charge: int = m.kit.charge
	var health: int = t.health
	m.kit.charging = true
	hold(e, Command.FIRE, 30)
	check(m.kit.charge >= charge + 30 + int((health - t.health) * 0.5), "what it stops charges him, half a tick a point")
	aims[friend.id] = e.center()
	var had: int = t.health
	lost = hold(friend, Command.FIRE, 40, e)
	check(lost > 0 and t.health == had, "his own crew shoots through it (%d damage)" % lost)
	mend(e)
	lost = hold(m, Command.FIRE, 60, e)
	check(lost > 0, "and so does he")
	# round its end
	fresh()
	m = moda(0, yard)
	e = someone(1, yard + Vector3(9, 0, -0.2))
	run(3)
	wall(m)
	aims[e.id] = m.center()
	check(hold(e, Command.FIRE, 40, m) > 0, "from the side they get round it")
	# the gun's rewind: a shot fired before it stood on their screen goes through
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(10))
	run(3)
	aims[e.id] = m.center()
	tap(m, Command.ABILITY_1)
	lost = hold(e, Command.FIRE, 10, m)
	check(lost > 0, "shots go through until it stands (%d)" % lost)


func _swings() -> void:
	for case: Array in [[SUNDAY, 55, 4.0], [KOSHEN, 50, 2.9]]:
		var m := moda(0, yard)
		var e := someone(1, ahead(case[2]), case[0])
		run(3)
		aims[m.id] = e.center()
		var t := wall(m)
		e.place(ahead(2.75 if case[0] == KOSHEN else 3.0) + Vector3(0, 0.02, 0), 0)
		m.place(ahead(0.75) + Vector3(0, 0.02, 0), 0) # both right at it, on their own sides
		aims[e.id] = m.center()
		var lost := hold(e, Command.FIRE, 40, m)
		var name: String = Heroes.all()[case[0]].title
		check(lost == 0 and t.health < 500, "%s's blows do not reach through it, and wear it (%d)" % [name, 500 - t.health])
		var had: int = t.health
		e.place(ahead(1.0) + Vector3(0, 0.02, 0), 0)
		run(30)
		aims[e.id] = m.center()
		check(hold(e, Command.FIRE, 40, m) > 0, "%s on his side of it hits him" % name)
		fresh()
	# his own crew's clapper goes through
	var m := moda(0, yard)
	var s := someone(0, ahead(0.8), SUNDAY)
	var e := someone(1, ahead(3.2))
	run(3)
	wall(m)
	aims[s.id] = e.center()
	check(hold(s, Command.FIRE, 40, e) > 0, "a friend's clapper reaches through it")


func _drinks() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(11), KOSHEN)
	run(3)
	Session.server.damage(m, 200)
	Session.server.damage(e, 60, m.id, false, true)
	check(near(m.health, 250, 0.1), "without his shield his hits give him nothing")
	var t := wall(m)
	Session.server.damage(e, 60, m.id, false, true)
	check(near(m.health, 265, 0.1), "while it stands a quarter of the damage comes back to him (%d of 60)" % (m.health - 250))
	Session.server.hurt_thing(t, 1000, e)
	run(40)
	Session.server.damage(e, 60, m.id, false, true)
	check(near(m.health, 265, 0.1), "broken, no more")


func _flights() -> void:
	# Koshen's rubble
	var m := moda(0, yard)
	var e := someone(1, ahead(11), KOSHEN)
	run(3)
	aims[m.id] = e.center()
	var t := wall(m)
	aims[e.id] = m.center()
	tap(e, Command.ALT)
	run(60)
	check(m.health == 450 and t.health == 450, "thrown rubble stops on it (%d)" % t.health)
	# Morra's bolt
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(11), MORRA)
	run(3)
	aims[m.id] = e.center()
	t = wall(m)
	aims[e.id] = m.center()
	tap(e, Command.FIRE)
	run(60)
	check(m.health == 450 and t.health < 500, "her bolts stop on it (%d)" % t.health)
	# a friend's bolt flies through
	var friend := someone(0, yard + Vector3(0.5, 0, 0.5), MORRA)
	aims[friend.id] = e.center()
	var had: int = t.health
	tap(friend, Command.FIRE)
	run(60)
	check(e.health < e.hero.health and t.health == had, "a friend's bolt flies through it")
	# Merjensy's beam
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(10), MERJENSY)
	run(3)
	aims[m.id] = e.center()
	t = wall(m)
	aims[e.id] = m.center()
	var lost := hold(e, Command.FIRE, 60, m)
	check(lost == 0 and t.health <= 500 - 9 * 9, "Merjensy's beam stops on it (%d)" % t.health)
	# Sunday's Toll and the cave-in are not stopped
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(6), SUNDAY)
	run(3)
	aims[m.id] = e.center()
	wall(m)
	full(e)
	tap(e, Command.ULTIMATE)
	run(115)
	check(m.kit.status[Kit.SILENCE] > 0, "the Toll goes through it")
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(10), KOSHEN)
	run(3)
	aims[m.id] = e.center()
	wall(m)
	full(e)
	aims[e.id] = m.global_position
	tap(e, Command.ULTIMATE)
	run(150)
	check(m.health == 350, "the cave-in takes him behind it (%d)" % m.health)
	# Sunday's ring and his bell stand by themselves
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(12), SUNDAY)
	run(3)
	aims[m.id] = e.center()
	t = wall(m)
	tap(e, Command.ABILITY_1)
	run(40)
	had = t.health
	lost = hold(m, Command.FIRE, 70, e)
	check(lost == 0 and t.health == had, "Sunday's ring still takes his own shots")


func _ines() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(12), INES)
	run(3)
	aims[m.id] = e.center()
	var t := wall(m)
	aims[e.id] = m.center()
	tap(e, Command.FIRE)
	run(20)
	check(m.health == 450 and t.health == 430, "Ines's shot stops on it (%d)" % t.health)
	check(Shots.marks(e, tick).is_empty(), "and leaves no hanging shot")
	# Recall: her hanging shots fly back into it
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(12), INES)
	run(3)
	aims[e.id] = ahead(-8, 2.0) + Vector3(0, 1.2, 0) # past Moda: it hangs behind her
	tap(e, Command.FIRE)
	run(10)
	check(Shots.marks(e, tick).size() == 1, "(a miss hangs behind where the wall will be)")
	aims[m.id] = e.center()
	t = wall(m)
	tap(e, Command.ABILITY_1)
	run(90)
	check(m.health == 450 and t.health < 500, "Recall stops on it on the way back (%d)" % t.health)
	# Reel pulls her through it: it is light, not a wall
	fresh()
	m = moda(0, yard)
	e = someone(1, ahead(12), INES)
	run(3)
	aims[e.id] = ahead(1.0, 0.6) + Vector3(0, 0.02, 0)
	tap(e, Command.FIRE)
	run(10)
	aims[m.id] = e.center()
	wall(m)
	var marks := Shots.marks(e, tick)
	if marks:
		aims[e.id] = marks[0].at
		tap(e, Command.ABILITY_2)
		run(80)
	check(marks.size() == 1 and e.global_position.z > yard.z - 2.0, "Reel takes her through it (%.1f m past)" % (e.global_position.z - yard.z + 2.0))


## Morra's kite and Merjensy's lamps.
func _lamps() -> void:
	var m := moda(0, yard)
	var e := someone(1, ahead(9), MERJENSY)
	run(3)
	aims[m.id] = e.center()
	var t := wall(m)
	aims[e.id] = ahead(0.3, 0.3)
	tap(e, Command.ABILITY_2)
	run(40)
	var lamp: Things.Thing = Session.things.of(e.slot, Kit.TWO, tick)
	check(lamp != null and lamp.pos.z > yard.z - 2.0, "Merjensy's lamp is thrown over to his side of it (%s)" % [lamp.pos if lamp else null])
	if not lamp:
		return
	# the other crew's lamp behind her wall is safe from nobody of her own, but hers is safe behind it
	aims[e.id] = lamp.pos + Vector3(0, 0.35, 0)
	lamp.mark = -1
	hold(e, Command.FIRE, 30)
	check(lamp.mark < 0 and t.health < 500, "she cannot feed it through the wall")
	# a lamp of Moda's crew behind the wall cannot be shot
	fresh()
	m = moda(0, yard)
	var mate := someone(0, yard + Vector3(3, 0, 0), MERJENSY)
	e = someone(1, ahead(10))
	run(3)
	aims[mate.id] = ahead(0.2)
	tap(mate, Command.ABILITY_2)
	run(40)
	lamp = Session.things.of(mate.slot, Kit.TWO, tick)
	aims[m.id] = e.center()
	t = wall(m)
	if lamp:
		aims[e.id] = lamp.pos + Vector3(0, 0.35, 0)
		hold(e, Command.FIRE, 40)
	check(lamp != null and lamp.health == 75 and t.health < 500, "a friend's lamp behind it cannot be shot (%d)" % (lamp.health if lamp else -1))


# ---- the cart

func _cart() -> void:
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	var cart: Vector3 = game.rules.cart_pos
	var pose: Transform3D = Session.cart.at(tick)
	var along := -pose.basis.z
	# set beside it, facing along it
	var m := moda(0, cart - along * 3.0 + pose.basis.x * 2.6)
	var holder := someone(0, cart - along * 3.6)
	run(3, true)
	aims[m.id] = m.global_position + along * 10.0 + Vector3(0, 1.7, 0)
	keys[m.id] = Command.ABILITY_1
	run(1, true)
	keys[m.id] = 0
	run(24, true)
	var t: Things.Thing = Session.things.of(m.slot, Kit.ONE, tick)
	check(t != null and t.extra & Wall.RIDES != 0, "set within 2 m of the cart it rides")
	if not t:
		return
	var was: Vector3 = Wall.pose(t, Session.cart, tick).origin
	var cart_was: Vector3 = Session.cart.at(tick).origin
	var from: float = game.rules.cart_s
	for i in 200:
		holder.place(game.rules.cart_pos - (-Session.cart.at(tick).basis.z) * 3.2 + Vector3(0, 0.05, 0), 0)
		run(1, true)
	var now_at: Vector3 = Wall.pose(t, Session.cart, tick).origin
	var cart_now: Vector3 = Session.cart.at(tick).origin
	check(game.rules.cart_s > from + 1.0 and now_at.distance_to(was) > 1.0, "as the cart goes it goes along (%.1f m, the cart %.1f m)" % [now_at.distance_to(was), cart_now.distance_to(cart_was)])
	check(near(now_at.distance_to(cart_now), was.distance_to(cart_was), 0.15), "and keeps its place by it (%.2f then %.2f m)" % [was.distance_to(cart_was), now_at.distance_to(cart_now)])
	# it stops shots where it is now
	var pose_now: Transform3D = Wall.pose(t, Session.cart, Session.cart.picture(_command(tick)))
	var front: Vector3 = pose_now.origin - pose_now.basis.z * 3.0
	var behind: Vector3 = pose_now.origin + pose_now.basis.z * 1.0
	var e := someone(1, front)
	var target := someone(0, behind)
	run(3, true)
	aims[e.id] = target.center()
	var had: int = t.health
	var lost := hold(e, Command.FIRE, 20, target)
	check(lost == 0 and t.health < had, "and stops shots where it has got to (%d)" % (had - t.health))
	# set further off it stays
	fresh()
	game.rules.debug_set_cart(0, 0.4)
	run(3, true)
	m = moda(0, game.rules.cart_pos - (-Session.cart.at(tick).basis.z) * 9.0)
	holder = someone(0, game.rules.cart_pos - (-Session.cart.at(tick).basis.z) * 3.5)
	run(3, true)
	aims[m.id] = m.global_position + Session.cart.at(tick).basis.z * 10.0 + Vector3(0, 1.7, 0) # away from it
	keys[m.id] = Command.ABILITY_1
	run(1, true)
	keys[m.id] = 0
	run(24, true)
	t = Session.things.of(m.slot, Kit.ONE, tick)
	check(t != null and t.extra & Wall.RIDES == 0, "further than 2 m from the cart it stays where it was set")


func _command(at: int) -> Command:
	var c := Command.new()
	c.tick = at
	c.frac = 1.0
	return c


## The hill only: the cart on a slope, the shield riding it tilted.
func _slope() -> void:
	var best := -1.0
	var tilt := 0.0
	for i in 19:
		var part := 0.03 + i * 0.05
		game.rules.debug_set_cart(0, part)
		run(14, true)
		var up := Session.cart.at(tick).basis.y
		if up.angle_to(Vector3.UP) > tilt:
			tilt = up.angle_to(Vector3.UP)
			best = part
	check(best >= 0.0 and tilt > 0.02, "(the cart's way has a slope of %.0f degrees at %.2f)" % [rad_to_deg(tilt), best])
	fresh()
	game.rules.debug_set_cart(0, best)
	run(14, true)
	var pose: Transform3D = Session.cart.at(tick)
	var along := -pose.basis.z
	var m := moda(0, pose * Vector3(2.6, 0.3, 1.5))
	var holder := someone(0, pose * Vector3(0, 0.3, 3.6))
	run(10, true)
	aims[m.id] = m.global_position + along * 10.0 + Vector3(0, 1.7, 0) # beside it, facing along
	keys[m.id] = Command.ABILITY_1
	run(1, true)
	keys[m.id] = 0
	run(24, true)
	var t: Things.Thing = Session.things.of(m.slot, Kit.ONE, tick)
	check(t != null and t.extra & Wall.RIDES != 0, "set beside the cart on the slope it rides")
	if not t:
		return
	var local := []
	var tilted := 0.0
	for i in 150:
		holder.place(Session.cart.at(tick) * Vector3(0, 0.05, 3.2), 0)
		run(1, true)
		var at := Wall.pose(t, Session.cart, tick)
		local.append(Session.cart.at(tick).affine_inverse() * at.origin)
		tilted = maxf(tilted, at.basis.y.angle_to(Vector3.UP))
	var drift := 0.0
	for p: Vector3 in local:
		drift = maxf(drift, p.distance_to(local[0]))
	check(drift < 0.1 and tilted > 0.02, "it keeps its place by the cart and leans with it (%.2f m, %.0f degrees)" % [drift, rad_to_deg(tilted)])
	var at_now: Transform3D = Wall.pose(t, Session.cart, tick - 1.0)
	var from := at_now * Vector3(0, 1.2, -2.5)
	var to := at_now * Vector3(0, 1.2, 1.5)
	check(near(t.ability.screen_hit(t, from, to, Session.cart, tick - 1.0), 2.5, 0.05), "a line through it on the slope meets it where it leans to")


# ---- Rally

func _rally() -> void:
	var m := moda(0, yard)
	var mate := someone(0, yard + Vector3(10, 0, 0))
	var far := someone(0, yard + Vector3(16.5, 0, 0))
	var foe := someone(1, ahead(14))
	run(3)
	full(m)
	keys[m.id] = Command.ULTIMATE
	run(1)
	keys[m.id] = 0
	run(70)
	check(said("rally").is_empty(), "he roars for 1.2 s first")
	run(2)
	check(said("rally") and Session.things.extra_health(m, tick + 12) == 75, "then 75 extra health")
	run(14)
	check(Session.things.extra_health(m, tick) == 75 and Session.things.extra_health(mate, tick) == 75, "for him and a friend 10 m off")
	check(Session.things.extra_health(far, tick) == 0 and Session.things.extra_health(foe, tick) == 0, "not one 16.5 m off, nor the other crew")
	check(m.kit.hurry == 0.2 and m.kit.quick == 0.2 and mate.kit.hurry == 0.2 and far.kit.hurry == 0.0 and foe.kit.hurry == 0.0, "20% faster, and only they")
	check(m.kit.charge < 200, "the charge is spent")
	var t: Things.Thing = Rally.on(Session.things, m, tick)
	check(t != null and t.gone - t.lands == 480, "for 8 s")
	# a second one (only a test can charge that fast) replaces the first
	full(m)
	tap(m, Command.ULTIMATE)
	run(100)
	check(Session.things.extra_health(m, tick) == 75 and Session.things.extra_health(mate, tick) == 75, "a second Rally over the first is still 75, not 150")
	t = Rally.on(Session.things, m, tick)
	# lost first, and not healed
	var had: int = m.health
	Session.server.damage(m, 50)
	check(m.health == had and Session.things.extra_health(m, tick) == 25, "damage takes the extra first")
	Session.server.damage(m, 40)
	check(m.health == had - 15 and Session.things.extra_health(m, tick) == 0, "then his own")
	mend(m)
	check(m.health == 450 and Session.things.extra_health(m, tick) == 0, "healing gives it back to full, never the extra")
	check(m.kit.hurry == 0.2, "the speed stays when the extra is gone")
	while tick < t.gone:
		run(1)
	run(1)
	check(m.kit.hurry == 0.0 and mate.kit.quick == 0.0 and Session.things.extra_health(mate, tick) == 0, "after 8 s it is over")
	# through walls: the first pair of spots, outside every room, with something solid between
	var pair := []
	var space := get_world_3d().direct_space_state
	for i in 3000:
		var here := Vector3(-50.0 + (i % 40), 0, -14.0 + (i / 40 % 29))
		var there := here + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 7.0
		var floored := [here, there].all(func(q: Vector3) -> bool:
			var down := Ground.ray(space, q + Vector3(0, 0.4, 0), q + Vector3(0, -0.4, 0))
			return down.size() > 0 and MapData.room_of(0, q + Vector3(0, 0.1, 0)) < 0)
		if floored and MapData.segment_blocked(here + Vector3(0, 1.72, 0), there + Vector3(0, 1.0, 0)):
			fresh()
			m = moda(0, here)
			mate = someone(0, there)
			run(3)
			if m.global_position.distance_to(here) < 0.2 and mate.global_position.distance_to(there) < 0.2:
				pair = [here, there]
				break
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	check(pair and MapData.segment_blocked(m.eye(), mate.center()) and Session.things.extra_health(mate, tick) == 75, "a friend behind a wall hears it (%.1f m off, %s)" % [m.global_position.distance_to(mate.global_position), pair])
	# but not one in a tunnel room of their own, however near
	fresh()
	m = moda(0, yard)
	mate = someone(0, Vector3(-55.7, 0, 6.0))
	run(3)
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	check(MapData.room_of(0, mate.global_position) >= 0 and mate.global_position.distance_to(m.global_position) < 15.0 and Session.things.extra_health(mate, tick) == 0, "not one shut in a tunnel room")
	# interrupted
	fresh()
	m = moda(0, yard)
	var sunday := someone(1, ahead(6), SUNDAY)
	run(3)
	full(m)
	full(sunday)
	tap(sunday, Command.ULTIMATE)
	run(60)
	tap(m, Command.ULTIMATE)
	run(90)
	check(said("rally").is_empty() and near(m.kit.charge, 4500, 200), "interrupted in the roar half the charge is lost (%d left)" % m.kit.charge)
	# it dies with them
	fresh()
	m = moda(0, yard)
	mate = someone(0, yard + Vector3(4, 0, 0))
	run(3)
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	Session.server.damage(mate, 1000)
	Session.server.respawn(mate)
	run(20)
	check(Session.things.extra_health(mate, tick) == 0 and mate.kit.hurry == 0.0, "a friend who falls comes back without it")


func _faster() -> void:
	var m := moda(0, yard)
	var mate := someone(0, yard + Vector3(3, 0, 0), INES)
	var sunday := someone(0, yard + Vector3(-3, 0, 0), SUNDAY)
	run(3)
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	var from: Vector3 = mate.global_position
	keys[mate.id] = Command.BACK
	run(30)
	from = mate.global_position
	run(30)
	keys[mate.id] = 0
	var speed := from.distance_to(mate.global_position) * 2.0
	check(near(speed / mate.hero.speed, 1.2, 0.02), "a friend runs 20%% faster (%.2f m/s)" % speed)
	aims[m.id] = ahead(20) + Vector3(0, 3, 0)
	keys[m.id] = Command.FIRE
	run(36)
	var had := fired(m)
	run(100)
	keys[m.id] = 0
	check(near(fired(m) - had, 22, 1), "the minigun fires 13.2 a second (%d in 100 ticks)" % (fired(m) - had))
	# a reload: Ines's 1.8 s becomes 1.5
	mate.ammo = 1
	aims[mate.id] = ahead(20) + Vector3(0, 3, 0)
	keys[mate.id] = Command.RELOAD
	run(1)
	keys[mate.id] = 0
	check(mate.reload_end - mate._tick == 90, "a reload takes 1.5 s for 1.8 (%d ticks)" % (mate.reload_end - mate._tick))
	# a blow: the clapper every 0.9 s becomes 0.75
	var landed := []
	var i := 0
	keys[sunday.id] = Command.FIRE
	var was: int = sunday.kit.phase[Kit.WEAPON]
	for n in 150:
		run(1)
		var now: int = sunday.kit.phase[Kit.WEAPON]
		if was == Phase.WINDUP and now != Phase.WINDUP:
			landed.append(n)
		was = now
	keys[sunday.id] = 0
	check(landed.size() >= 3 and near(landed[2] - landed[1], 45, 1), "Sunday swings every 0.75 s for 0.9 (%s)" % [landed])
	check(ability(m, Kit.ALT).wait == 300 and m.kit.mods.wait(ability(m, Kit.ALT)) == 300, "waits are not shortened")


# ---- cards, mirror, death, state

func _cards() -> void:
	var list := Cards.list("moda")
	check(list.size() == 8 and Cards.legal("moda", Cards.ready_made("moda")), "eight cards and a legal ready-made set")
	var keys_of := list.map(func(c: Dictionary) -> String: return c.key)
	var m := moda(0, yard)
	var own := func(m: Player, key: String, points: int) -> void:
		var p := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
		p[keys_of.find(key)] = points
		m.kit.mods.own(PackedByteArray([0, 0, 0, 0]), p)
	own.call(m, "cold_barrels", 4)
	check(Minigun.full(m.kit) == 360, "Cold Barrels: overheats 1 s later at four points")
	own.call(m, "quick_vent", 4)
	check(Minigun.steam(m.kit) == 84, "Quick Vent: 0.6 s less steam")
	own.call(m, "quick_shell", 4)
	check(m.kit.mods.wait(ability(m, Kit.ALT)) == 240, "Quick Shell: the shotgun back 1 s sooner")
	own.call(m, "thick_wall", 4)
	run(3)
	aims[m.id] = ahead(10) + Vector3(0, 1.7, 0)
	var t := wall(m)
	check(t.health == 580, "Thick Light: the shield has 80 more health (%d)" % t.health)
	own.call(m, "long_wall", 4)
	check(m.kit.mods.active(ability(m, Kit.ONE)) == 420, "Long Light: it stands 1 s longer")
	own.call(m, "quick_wall", 4)
	check(m.kit.mods.wait(ability(m, Kit.ONE)) == 708, "Quick Light: back 1.2 s sooner")
	own.call(m, "long_roar", 4)
	full(m)
	run(300)
	Session.things.clear(-1, tick)
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	t = Rally.on(Session.things, m, tick)
	check(t != null and t.gone - t.lands == 480 + 72, "Long Roar: 1.2 s longer (%d)" % (t.gone - t.lands if t else 0))
	fresh()
	m = moda(0, yard)
	run(3)
	own.call(m, "thick_skin", 4)
	full(m)
	tap(m, Command.ULTIMATE)
	run(90)
	check(Session.things.extra_health(m, tick) == 95, "Thick Skin: 95 extra health (%d)" % Session.things.extra_health(m, tick))


func _mirror() -> void:
	var a := moda(0, yard)
	var b := moda(1, ahead(12))
	run(3)
	aims[a.id] = b.center()
	aims[b.id] = a.center()
	var mine := wall(a)
	var theirs := wall(b)
	var lost := hold(a, Command.FIRE, 70, b)
	check(lost == 0 and theirs.health < 500 and mine.health == 500, "mirrored, his shots stop on the other's shield and pass his own")
	lost = hold(b, Command.FIRE, 70, a)
	check(lost == 0 and mine.health < 500, "and the other way round")
	full(a)
	tap(a, Command.ULTIMATE)
	run(90)
	check(Session.things.extra_health(a, tick) == 75 and Session.things.extra_health(b, tick) == 0, "a Rally is for its own crew only")


func _death() -> void:
	var m := moda(0, yard)
	run(3)
	aims[m.id] = ahead(20) + Vector3(0, 3, 0)
	hold(m, Command.FIRE, 100)
	check(memory(m, Minigun.HEAT) > 0 and memory(m, Minigun.SPIN) > 0, "(hot and spinning)")
	Session.server.damage(m, 1000)
	run(2)
	check(not m.alive and m.kit.memory == PackedInt32Array([0, 0, 0, 0, 0, 0]) and m.kit.shown() == 0, "dead, the gun is cold and still")


func _state() -> void:
	var m := moda(0, yard)
	run(3)
	aims[m.id] = ahead(20) + Vector3(0, 3, 0)
	hold(m, Command.FIRE, 100)
	var saved := m.kit.save()
	var words := m.kit.memory.duplicate()
	m.kit.memory.fill(0)
	m.kit.load_state(saved)
	check(m.kit.memory == words and saved[0] == MODA, "spin and heat are part of the predicted state")
	check(m.hero.health_step == 3, "his health is told in steps of 3")


## The red of his barrels: what it follows, and that it is gone when he dies.
func _glow() -> void:
	var m := moda(0, yard)
	run(3)
	aims[m.id] = ahead(30) + Vector3(0, 3, 0)
	var look := LOOK.new()
	look.player = m
	m.view.add_child(look)
	var told := func() -> float: # what another machine would have of him now
		m.track.put(tick, m.global_position, m.yaw, m.pitch, m.alive, m.life, m.kit.act(), m.kit.shown())
		m.track.sample(tick)
		return Minigun.glow_shown(m.track.shown)
	var drawn := func() -> float:
		told.call()
		for i in 90: # a second and a half of frames at the same moment: it comes to rest
			look._clock = tick - 1.0
			look.show_act(m.kit.act(), tick)
		return look._body._heat
	check(Minigun.glow(m.kit) == 0.0 and told.call() == 0.0 and drawn.call() == 0.0, "cold iron to begin with")
	keys[m.id] = Command.FIRE
	for part: float in [0.25, 0.5, 0.75]:
		while memory(m, Minigun.HEAT) < int(part * Minigun.full(m.kit)):
			run(1)
		check(near(Minigun.glow(m.kit), part, 0.01) and near(told.call(), part, 0.03) and near(drawn.call(), part, 0.03),
				"at %d%% heat the barrels are that red, for him (%.2f) and for others (%.2f)" % [int(part * 100), Minigun.glow(m.kit), drawn.call()])
	keys[m.id] = 0
	var was: float = told.call()
	run(30)
	check(told.call() < was - 0.1 and near(told.call(), Minigun.glow(m.kit), 0.02), "letting go it cools with the heat (%.2f to %.2f)" % [was, told.call()])
	keys[m.id] = Command.FIRE
	while memory(m, Minigun.STEAM) == 0:
		run(1)
	check(Minigun.glow(m.kit) == 1.0 and told.call() == 1.0 and near(drawn.call(), 1.0, 0.01), "overheated it is full red")
	keys[m.id] = 0
	run(Minigun.steam(m.kit) / 2)
	check(near(Minigun.glow(m.kit), 0.5, 0.01) and near(told.call(), 0.5, 0.03), "halfway through the steam it is halfway back (%.2f)" % told.call())
	run(Minigun.steam(m.kit) / 2 + 1)
	check(Minigun.glow(m.kit) == 0.0 and told.call() == 0.0 and drawn.call() == 0.0, "and iron again when the steam is gone")
	keys[m.id] = Command.FIRE
	run(200)
	check(drawn.call() > 0.4, "(hot again)")
	Session.server.damage(m, 1000)
	keys[m.id] = 0
	run(2)
	check(not m.alive and Minigun.glow(m.kit) == 0.0 and told.call() == 0.0, "dead, it is iron")
	told.call()
	look.show_act(m.kit.act(), tick)
	check(look._body._heat == 0.0, "on the body too, at once")
	Session.server.respawn(m)
	run(3)
	check(Minigun.glow(m.kit) == 0.0 and drawn.call() == 0.0, "and iron when he is back")
	look.queue_free()
