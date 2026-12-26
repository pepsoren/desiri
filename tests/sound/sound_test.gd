extends Node
## Every ability of all five heroes, used by you, by an enemy and by a mate, and which sound that made: for
## whom, how far off, when, and that nothing sounds twice. Silent: no screen and no sound card needed.
##   tests/sound/sounds.sh [hero ...]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Sound := preload("res://ui/sound.gd")
const List := preload("res://ui/sound_list.gd")

const YARD := Vector3(-62, 0, 0)
const FAR := YARD + Vector3(0, 0, -9)

var main: Node3D
var me: Player
var foes: Array
var mates: Array
var keys := {} # player id -> buttons held
var aims := {} # player id -> point looked at
var walks := {}
var heard := [] # {sound, who, metres, at (ms), db}
var slowest := 0.0
var last_frame := 0
var from := 0
var passed := 0
var failed := 0
var missing := []
var every := {} # sound -> true, all that ever played


func _ready() -> void:
	Sound.forced = true
	Engine.max_fps = 90
	main = MAIN.instantiate()
	main.options = {"map": "city", "hero": (OS.get_cmdline_user_args() + PackedStringArray([""]))[0].replace("everybody", ""), "scripted": "1", "name": "You", "test": "1", "skip-vote": "1"}
	add_child(main)
	Session.local_brain = _brain
	_run()


func _brain(p: Player, c: Command) -> void:
	c.yaw = p.yaw
	c.pitch = p.pitch
	if aims.has(p.id):
		c.aim_at(p.eye(), aims[p.id])
	c.buttons = keys.get(p.id, 0)
	if walks.has(p.id):
		var local: Vector3 = Basis(Vector3.UP, -c.yaw) * (walks[p.id] as Vector3)
		c.set_direction(Vector2(local.x, local.z))


func check(ok: bool, text: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("  ok    " if ok else "  FAIL  ") + text)


func _ticks(n: int) -> void:
	var to := NetworkTime.tick + n
	while NetworkTime.tick < to:
		await get_tree().process_frame


func _put(p: Player, hero: String, at: Vector3, look: Vector3) -> void:
	keys[p.id] = 0
	walks.erase(p.id)
	aims[p.id] = look
	Session.set_hero(p, Heroes.find(hero) if hero else 0)
	p.kit.reset()
	p.kit.charge = p.hero.charge
	if not p.alive:
		Session.server.respawn(p)
	p.place(at + Vector3(0, 0.03, 0), atan2(at.x - look.x, at.z - look.z))
	_heal(p)
	p.safe_until = 0
	p.from_room = false


func _heal(p: Player) -> void:
	Session.server._seats[p.id].hp = float(p.hero.health)
	p.health = p.hero.health


func _hold(p: Player, button: int, ticks := 2) -> void:
	keys[p.id] |= button
	await _ticks(ticks)
	keys[p.id] &= ~button


func _on_played(sound: String, who: int, _at: Vector3, db: float, metres: float) -> void:
	_gap()
	heard.append({sound = sound, who = who, at = Time.get_ticks_msec() - from, tick = Session.local._tick if Session.local else 0, db = db, metres = metres, frame = slowest})
	every[sound] = true


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	main.ui.play(8920 + OS.get_process_id() % 10)
	await get_tree().create_timer(1.5).timeout
	await _ticks(60)
	main.game.rules.time_left = 0.05
	await _ticks(60)
	main.game.rules.time_left = 100000.0
	me = Session.local
	_strip()
	var bots: Array = Session.players.values().filter(func(p: Player) -> bool: return p.id < 0)
	for p: Player in bots:
		p.brain = _brain
		keys[p.id] = 0
	foes = bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	mates = bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	check(main.ui.sound.enabled, "the test hears")
	for sound: String in List.ALL:
		if main.ui.sound._streams[sound].size() != List.ALL[sound][0]:
			missing.append(sound)
	check(missing.is_empty(), "every file is there")
	main.ui.sound.played.connect(_on_played)
	var only := OS.get_cmdline_user_args()
	for hero: String in ["sunday", "ines", "koshen", "merjensy", "morra"]:
		if only and not hero in only:
			continue
		for role: String in ["you", "enemy", "mate"]:
			await _scene(hero, role)
	if not only or "everybody" in only:
		await _others()
	if not only:
		var never := List.ALL.keys().filter(func(s: String) -> bool: return not every.has(s))
		check(never.is_empty(), "every sound was heard; never: %s" % [never])
	print("%d passed, %d failed; the files missing: %s" % [passed, failed, missing])
	Session.leave()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(1 if failed else 0)


## No items or cards: every sound by the ability's own time. Before every scene, as a player's own hand of
## cards is sent to the server when it likes (a Long Ring lasts 0.3 s more).
func _strip() -> void:
	for hero in ["sunday", "ines", "koshen", "merjensy", "morra"]:
		main.game.shop.sets[hero] = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for worn: Dictionary in main.game.shop._worn.values(): # what you came in with, if you happen to be that hero already
		worn.cards = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for purse in main.game.shop.rules.purses.values():
		purse.items = PackedByteArray([0, 0, 0, 0])
		purse.scrap = -1e6
		for hero in ["sunday", "ines", "koshen", "merjensy", "morra"]:
			purse.sets[hero] = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])


## Who does it, who suffers it, and where. The listener stands 9 m off unless it is their own.
func _set_up(hero: String, role: String) -> Array:
	var doer: Player = me if role == "you" else foes[0] if role == "enemy" else mates[0]
	var target: Player = mates[1] if role == "enemy" else foes[1]
	_strip()
	Session.things.all.clear() # nobody falls into the last scene's hole
	for i in Session.players.size():
		var p: Player = Session.players.values()[i]
		if p != me and p != doer and p != target:
			_put(p, "", Vector3(70, 0.1, -12 + i * 3), Vector3(90, 1, 0))
	_put(doer, hero, YARD, FAR)
	_put(target, "", YARD + Vector3(0, 0, -2.2), YARD + Vector3(0, 1, 30))
	if doer != me:
		_put(me, "", YARD + Vector3(7, 0, 5), YARD + Vector3(0, 1.2, 0))
	await _ticks(25)
	return [doer, target]


## Did it sound: once (or `times`), from `who`, `after` ms from the start, give or take.
func _expect(what: String, who: Player, after := -1.0, times := 1, slack := 130.0) -> void:
	var got := heard.filter(func(h: Dictionary) -> bool: return h.sound == what and (h.who == who.slot or h.who < 0))
	var text := "%s: %d time(s)" % [what, got.size()]
	if got:
		text += ", %.0f ms (tick %d), %.1f m, %.0f dB" % [got[0].at, got[0].tick, got[0].metres, got[0].db]
	var ok: bool = got.size() == times if times > 0 else got.size() >= -times
	if ok and after >= 0 and got:
		var late: float = got[0].at - after
		ok = late > -slack and late < slack + maxf(0.0, got[0].frame - 50.0) # a stutter of this PC is not the sound's fault
		if absf(late) >= slack:
			text += ", after a gap of %.0f ms" % got[0].frame
		text += " (due %.0f)" % after
	if got.size() > 1 and not ok:
		text += " at " + ", ".join(got.map(func(h: Dictionary) -> String: return str(h.at)))
	check(ok, text)


func _never(what: String) -> void:
	check(not heard.any(func(h: Dictionary) -> bool: return h.sound == what), "%s: not here" % what)


## The longest gap between frames before each sound, by the clock: nothing can sound in the middle of one.
func _process(_dt: float) -> void:
	_gap()
	last_frame = Time.get_ticks_msec()


func _gap() -> void:
	var gap := Time.get_ticks_msec() - last_frame
	if gap > 60 and last_frame:
		print("  a gap of %d ms, %d ms in" % [gap, last_frame - from])
	slowest = maxf(slowest, gap)


func _start(what: String) -> void:
	print("  - ", what)
	heard.clear()
	slowest = 0.0
	last_frame = Time.get_ticks_msec()
	from = Time.get_ticks_msec()


func _scene(hero: String, role: String) -> void:
	print("== %s, %s" % [hero, {"you": "yourself", "enemy": "an enemy", "mate": "a mate"}[role]])
	var who: Array = await _set_up(hero, role)
	await call("_" + hero, who[0], who[1], role)


func _sunday(p: Player, t: Player, role: String) -> void:
	_start("swing")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("swing", p, 20)
	_expect("swing_hit", p, 260)
	_start("ring, shot at")
	_put(t, "", FAR, p.center())
	_heal(p)
	await _ticks(20)
	from = Time.get_ticks_msec()
	await _hold(p, Command.ABILITY_1)
	await _ticks(40)
	await _hold(t, Command.FIRE, 50)
	await _ticks(90)
	_expect("ring_windup", p, 20)
	_expect("ring_up", p, 520)
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "ring_hit"), "ring_hit: shots stop at it")
	_expect("ring_down", p, 2520)
	await _set_up("sunday", role)
	aims[p.id] = YARD + Vector3(0, 0, -5)
	await _ticks(5)
	_start("drop")
	await _hold(p, Command.ABILITY_2, 3)
	await _ticks(60)
	_expect("bell_throw", p, 60)
	_expect("bell_fall", p, 450, 1, 200)
	_expect("bell_land", p, 750, 1, 200)
	aims[t.id] = YARD + Vector3(0, 1.2, -5)
	var bell: RefCounted = Session.things.of(p.slot, Kit.TWO, NetworkTime.tick)
	check(bell != null, "the bell stands")
	await _hold(p, Command.FIRE, 40) # the clapper at it does nothing; a gun does
	_put(t, "", YARD + Vector3(4, 0, -5), YARD + Vector3(0, 1.2, -5))
	await _ticks(5)
	await _hold(t, Command.FIRE, 60)
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "bell_hit"), "bell_hit: shots at it")
	if bell:
		bell.health = 1
	_put(t, "", YARD + Vector3(4, 0, -5), YARD + Vector3(0, 1.2, -5))
	await _ticks(5)
	await _hold(t, Command.FIRE, 40)
	await _ticks(20)
	_expect("bell_break", p)
	await _set_up("sunday", role)
	_start("toll")
	await _hold(p, Command.ULTIMATE)
	await _ticks(130)
	_expect("toll_windup", p, 20)
	_expect("toll", p, 1520)
	if role == "enemy":
		_expect("staggered", me, 1540, 1, 200)
	else:
		_never("staggered") # it rings in the ears of whoever is stunned
	await _set_up("sunday", role)
	_start("a toll broken off")
	await _hold(p, Command.ULTIMATE)
	await _ticks(30)
	Session.server.damage(p, 10000)
	await _ticks(120)
	_expect("toll_windup", p, 20)
	_never("toll")
	_expect("fall_sunday", p, 540, 1, 150)


func _ines(p: Player, t: Player, role: String) -> void:
	_start("a hit and misses")
	aims[p.id] = t.center()
	await _ticks(5)
	from = Time.get_ticks_msec()
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("ines_shot", p, 20)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	for i in 4:
		aims[p.id] = YARD + Vector3(-1.5 + i, 0.0, -9.0)
		await _ticks(4)
		await _hold(p, Command.FIRE)
		await _ticks(48)
	_expect("ines_miss", p, -1, 4)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	_start("recall")
	await _hold(p, Command.ABILITY_1)
	await _ticks(80)
	_expect("ines_recall", p, 20)
	_expect("ines_line", p, -1, -1)
	_expect("ines_volley", p, 620)
	aims[p.id] = YARD + Vector3(1, 0.0, -10.0)
	await _ticks(4)
	await _hold(p, Command.FIRE)
	await _ticks(40)
	_start("reel")
	await _hold(p, Command.ABILITY_2)
	await _ticks(70)
	_expect("ines_reel", p, 20)
	await _set_up("ines", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	for i in 3:
		aims[p.id] = YARD + Vector3(-1.5 + i, 0.0, -9.0)
		await _ticks(4)
		await _hold(p, Command.FIRE)
		await _ticks(48)
	_start("everything at once")
	p.kit.charge = p.hero.charge
	await _hold(p, Command.ULTIMATE)
	await _ticks(130)
	_expect("ines_ult", p, 20)
	_expect("ines_ult_go", p, 1520)
	_start("reload and fall")
	await _hold(p, Command.RELOAD)
	await _ticks(20)
	_expect("ines_reload", p, 20)
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_ines", p)


func _koshen(p: Player, t: Player, role: String) -> void:
	aims[p.id] = t.center()
	await _ticks(5)
	_start("claws")
	await _hold(p, Command.FIRE)
	await _ticks(40)
	_expect("claw_swing", p, 20)
	_expect("claw_hit", p, 170)
	_never("swing_hit")
	_start("rubble")
	aims[p.id] = YARD + Vector3(3, 0, -9)
	await _ticks(5)
	from = Time.get_ticks_msec()
	await _hold(p, Command.ALT)
	await _ticks(90)
	_expect("rubble_lift", p, 20)
	_expect("rubble_throw", p, 320)
	_expect("rubble_hit", p, 640, 1, 300)
	await _set_up("koshen", role)
	_put(t, "", YARD + Vector3(4, 0, -4), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -8)
	await _ticks(10)
	_start("dig, and in")
	await _hold(p, Command.ABILITY_2, 3)
	await _ticks(70)
	_expect("dig_scrape", p, 60)
	_expect("dig_under", p, 60, 1, 200)
	_expect("hole_open", p, 960, 2, 200) # both ends
	var hole: Vector3 = p.global_position
	for x: RefCounted in Session.things.all:
		if x.owner == p.slot and x.extra == 0:
			hole = x.pos
	_put(p, "koshen", hole + Vector3(1.5, 0, 0), hole + Vector3(-5, 1.4, 0)) # beside it, then onto it
	await _ticks(20)
	_start("down the hole")
	walks[p.id] = Vector3(-1, 0, 0)
	await _ticks(20)
	walks.erase(p.id)
	await _ticks(60)
	print("      ", heard.map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
	_expect("hole_in", p)
	_expect("hole_out", p)
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "hole_knock"), "hole_knock: before he comes out")
	await _set_up("koshen", role)
	_put(t, "", YARD + Vector3(3, 0, -10), YARD + Vector3(0, 1, 30))
	_start("listen")
	walks[t.id] = Vector3(0, 0, 1) # the long way: there is a wall close by
	await _hold(p, Command.ABILITY_1)
	await _ticks(100)
	walks.erase(t.id)
	_expect("listen_plant", p, 20)
	if role == "enemy":
		check(heard.any(func(h: Dictionary) -> bool: return h.sound == "listen_ping"), "listen_ping: you hear that you are listened for")
	else:
		check(heard.any(func(h: Dictionary) -> bool: return h.sound == "ripple"), "ripple: steps felt through the floor")
	await _set_up("koshen", role)
	_put(t, "", YARD + Vector3(0, 0, -8), YARD + Vector3(0, 1, 30))
	if role == "enemy":
		_put(me, "", YARD + Vector3(2, 0, -8), YARD + Vector3(0, 1.2, 0))
	aims[p.id] = YARD + Vector3(0, 0, -8)
	await _ticks(10)
	_start("cave-in")
	await _hold(p, Command.ULTIMATE, 3)
	await _ticks(170)
	_expect("cave_start", p, 60)
	_expect("cave_rumble", p, 60, 1, 300)
	_expect("cave_drop", p, 2060, 1, 250)
	_expect("held", me if role == "enemy" else t, 2080, 1, 300)
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_koshen", p)


func _merjensy(p: Player, t: Player, role: String) -> void:
	aims[p.id] = t.center()
	await _ticks(5)
	_start("beam")
	await _hold(p, Command.FIRE, 60)
	await _ticks(30)
	_expect("beam_on", p, 20)
	_expect("beam_off", p, 1100, 1, 250)
	aims[p.id] = YARD + Vector3(-3, 0, -6)
	await _ticks(5)
	_start("lamp")
	await _hold(p, Command.ABILITY_2, 3)
	await _ticks(60)
	_expect("lamp_throw", p, 60)
	_expect("lamp_on", p, 560, 1, 250)
	aims[p.id] = YARD + Vector3(-3, 0.5, -6)
	await _ticks(5)
	_start("overload")
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(80)
	_expect("overload_start", p, 20)
	_expect("overload_whine", p, 60, 1, 200)
	_expect("overload_burst", p, 820, 1, 200)
	aims[p.id] = YARD + Vector3(-3, 0, -6)
	await _ticks(20)
	await _hold(p, Command.ABILITY_2, 3)
	await _ticks(50)
	_start("a lamp shot out")
	var lamp: RefCounted = null
	for x in Session.things.all:
		if x.owner == p.slot and x.health > 0:
			lamp = x
	check(lamp != null, "a lamp stands")
	if lamp:
		_put(t, "", lamp.pos + Vector3(0, 0, -4), lamp.pos + Vector3(0, 0.6, 0))
		await _ticks(5)
		await _hold(t, Command.FIRE, 50)
		await _ticks(20)
		_expect("lamp_break", p)
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	_start("every light")
	p.kit.charge = p.hero.charge
	await _hold(p, Command.ULTIMATE)
	await _ticks(130)
	_expect("every_light_buzz", p, 20)
	_expect("every_light_on", p, 1520)
	if role == "enemy":
		_put(me, "", YARD + Vector3(2, 0, -5), YARD + Vector3(0, 1.2, 0))
		await _ticks(40)
		check(heard.any(func(h: Dictionary) -> bool: return h.sound == "seen_through"), "seen_through: they see you through walls")
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_merjensy", p)


func _morra(p: Player, t: Player, _role: String) -> void:
	aims[p.id] = t.center()
	_start("the kite goes up")
	await _ticks(80)
	print("      ", heard.map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
	_start("charges")
	await _hold(p, Command.FIRE)
	await _ticks(30)
	_expect("bolt_fire", p, 20)
	_expect("bolt_hit", p, 60)
	aims[p.id] = YARD + Vector3(1, 0, -4)
	await _ticks(5)
	_start("stake")
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(60)
	_expect("stake_windup", p, 20, 1, 150)
	_expect("stake_in", p, 640, 1, 200)
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(40)
	print("      ", heard.map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
	await _set_up("morra", _role)
	await _ticks(120)
	_start("ride")
	await _hold(p, Command.ABILITY_2)
	await _ticks(80)
	_expect("ride_windup", p, 20)
	_expect("ride_up", p, 520)
	await _ticks(150)
	_start("full cloth")
	p.kit.charge = p.hero.charge
	await _hold(p, Command.ULTIMATE)
	await _ticks(150)
	_expect("sail_crack", p, 20)
	_expect("sail_open", p, 1520, 1, 200)
	check(main.ui.find_children("*", "Node", true, false).any(func(n: Node) -> bool: return n.get_meta("name", "") == "sail_hum" and n.playing), "sail_hum: heard under it")
	_start("the kite shot down")
	for x in Session.things.all:
		if x.owner == p.slot and x.ability.get_script().resource_path.ends_with("morra_kite.gd"):
			Session.server.hurt_thing(x, 100000, t) if Session.server.has_method("hurt_thing") else x.set("health", 0)
	await _ticks(20)
	_expect("kite_snap", p)
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_morra", p)


## Feet, near misses, small blows, the heart, the ready ultimate, the plain gun.
func _others() -> void:
	print("== everybody")
	for hero: String in ["", "sunday", "ines", "koshen", "merjensy"]:
		var who: Array = await _set_up(hero, "enemy")
		_start("steps, %s" % (hero if hero else "plain"))
		walks[who[0].id] = Vector3(-1, 0, 0)
		walks[me.id] = Vector3(-1, 0, 0)
		await _ticks(80)
		walks.clear()
		await _ticks(10)
		print("      ", heard.map(func(h: Dictionary) -> String: return "%s@%d/%d" % [h.sound, h.at, h.who]))
		var feet := Sound.feet(hero, "stone").trim_suffix("stone")
		check(heard.any(func(h: Dictionary) -> bool: return h.sound.begins_with(feet) and h.who == who[0].slot), "their steps: %s" % feet)
	for hero: String in ["", "sunday", "ines", "koshen", "merjensy"]: # every floor and landing there is
		for what: String in ["stone", "wood", "water", "land"]:
			main.ui.sound.play(Sound.feet(hero, what))
	var w: Array = await _set_up("", "enemy")
	_start("shot at and missed, hit, nearly dead")
	_put(me, "", YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.2, 0))
	_put(w[1], "", YARD + Vector3(20, 0, 3), YARD)
	aims[w[0].id] = me.center() + Vector3(1.0, 0.6, 0)
	await _ticks(20)
	await _hold(w[0], Command.FIRE, 40)
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "near_miss"), "near_miss")
	var ears: Node = main.ui.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n.get("_heart") != null)[0]
	Session.server.damage(me, 150)
	for i in 30:
		await _ticks(1)
		if ears._heart.playing:
			break
	check(ears._heart.playing and ears._heart.get_playback_position() < 0.1 and ears._thump > 5.0 and ears._beat > 0.95, "low_health: its first beat is heard at once, and hard")
	await _ticks(20)
	_heal(me)
	_burn_and_blow()
	await _they_begin()
	me.kit.charge = 0
	await _ticks(10)
	me.kit.charge = me.hero.charge
	await _ticks(10)
	print("      ", heard.map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
	Session.server.damage(w[0], 10000)
	await _ticks(20)
	_expect("fall_gun", w[0])
	w = await _set_up("ines", "enemy")
	_put(w[0], "ines", YARD + Vector3(0, 0, -12), YARD + Vector3(9, 1, -9))
	await _ticks(10)
	await _hold(w[0], Command.FIRE)
	await _ticks(20)
	_expect("ines_shot", w[0], -1.0, 2) # near and far, mixed
	await _set_up("sunday", "you")
	me.kit.charge = 0
	await _ticks(20)
	_start("the ultimate is ready")
	var told := func() -> int: return heard.filter(func(h: Dictionary) -> bool: return h.sound == "ult_ready").size()
	me.kit.charge = me.hero.charge
	await _ticks(40)
	check(told.call() == 1, "ult_ready: told once (%d)" % told.call())
	me.kit.charge = 0
	await _ticks(20)
	Session.server.damage(me, 10000)
	await _ticks(10)
	check(not me.alive, "dead")
	me.kit.charge = me.hero.charge # it fills while you lie there
	await _ticks(20)
	check(told.call() == 1, "not while you are dead (%d)" % told.call())
	Session.server.respawn(me)
	await _ticks(50)
	check(me.alive and told.call() == 2, "but as you get up (%d)" % told.call())


## They set foot on the point: heard once, and nothing of the kind when it is us.
func _they_begin() -> void:
	var foley: Node = main.ui.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n.get("_capture_was") != null)[0]
	var was: Dictionary = foley.game.state
	var now := {phase = RoundRules.Phase.PLAY, holder = -1, capture = 0.05, capture_crew = me.crew, steal = 0.0}
	var count := func() -> int: return heard.filter(func(h: Dictionary) -> bool: return h.sound == "claim").size()
	foley.game.state = now
	foley._capture(0.05)
	check(count.call() == 0, "we take the point: no alarm")
	now.capture_crew = 1 - me.crew
	for i in 5:
		now.capture += 0.01
		foley._capture(0.05)
	check(count.call() == 1, "they take the point: one alarm (%d)" % count.call())
	foley.game.state = was


## Being burnt is one sound that goes on, a blow is one of its own.
func _burn_and_blow() -> void:
	var before := heard.filter(func(h: Dictionary) -> bool: return h.sound == "hurt").size()
	for i in 4:
		me.hurt.emit(9)
	check(heard.filter(func(h: Dictionary) -> bool: return h.sound == "hurt").size() == before, "nine at a time is no blow")
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "sear"), "but it sears")
	me.hurt.emit(40)
	var blows := heard.filter(func(h: Dictionary) -> bool: return h.sound == "hurt").size() - before
	check(blows in [1, 2], "forty is: once at your ear, and once from their side if anybody comes to mind (%d)" % blows)
