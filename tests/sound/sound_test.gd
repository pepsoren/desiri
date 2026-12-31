extends Node
## Every ability of the heroes, used by you, by an enemy and by a mate, and which sound that made: for
## whom, how far off, when, and that nothing sounds twice. Silent: no screen and no sound card needed.
##   tests/sound/sounds.sh [hero ...]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Heroes := preload("res://heroes/list.gd")
const Sound := preload("res://ui/sound.gd")
const List := preload("res://ui/sound_list.gd")

const Ears := preload("res://ui/ears.gd")
const SCENES := ["sunday", "ines", "koshen", "merjensy", "morra", "reva", "moda", "azza", "sella", "korda", "anka", "mender", "bali", "lejen"]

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
var words := [] # {slot, line, at (ms)}: what the heroes said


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
		Session.set_hero(p, 0) # whoever they came in as: only the scenes count
	await _ticks(10)
	main.ui.sound.unknown.clear()
	foes = bots.filter(func(p: Player) -> bool: return p.crew != me.crew)
	mates = bots.filter(func(p: Player) -> bool: return p.crew == me.crew)
	check(main.ui.sound.enabled, "the test hears")
	for sound: String in List.ALL:
		if main.ui.sound._streams[sound].size() != List.ALL[sound][0]:
			missing.append(sound)
		for more: String in List.VERSIONS.get(sound, {}):
			if main.ui.sound._streams[sound + more].size() != List.VERSIONS[sound][more]:
				missing.append(sound + more)
	for sound: String in List.LOOPS:
		if main.ui.sound._streams[sound].is_empty():
			missing.append(sound)
	check(missing.is_empty(), "every file is there: %s" % [missing])
	_all_have_sounds(OS.get_cmdline_user_args())
	main.ui.sound.played.connect(_on_played)
	for n: Node in main.ui.find_children("*", "Node", true, false):
		if n.has_signal("said") and n.has_method("shout"): # ui/hero_voices.gd, not the announcer
			n.said.connect(func(p: Node, line: String, _text: String) -> void: words.append({slot = p.slot, line = line, at = Time.get_ticks_msec() - from}))
	var only := OS.get_cmdline_user_args()
	for hero: String in SCENES:
		if only and not hero in only:
			continue
		for role: String in ["you", "enemy", "mate"]:
			if only.has("you") or only.has("enemy") or only.has("mate"):
				if not role in only:
					continue
			await _scene(hero, role)
	if not only or "everybody" in only:
		await _others()
	check(main.ui.sound.unknown.is_empty(), "nothing asked for a sound that does not exist: %s" % [main.ui.sound.unknown.keys()])
	if not only:
		var never := List.ALL.keys().filter(func(s: String) -> bool: return not every.has(s))
		check(never.is_empty(), "every sound was heard; never: %s" % [never])
	print("%d passed, %d failed; the files missing: %s" % [passed, failed, missing])
	Session.leave()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(1 if failed else 0)


## Whatever a hero's abilities ask for must exist: a new hero without sounds fails here, scene or no scene.
func _all_have_sounds(only: PackedStringArray) -> void:
	var states := [0] # of Ability.shown(): nothing, each bit and each two of them
	for i in 12:
		states.append(1 << i)
		for j in i:
			states.append(1 << i | 1 << j)
	for h in Heroes.all():
		if h.key == "gunner" or only and not h.key in only:
			continue
		var asked := {"fall_" + h.key: true}
		for slot: int in h.used:
			var a: RefCounted = h.abilities[slot]
			for name: String in a.other_sounds():
				asked[name] = true
			if a.windup > 0:
				var name := Ears._name(a)
				if name: # else its own ears say it: Bali's blows
					asked[name] = true
				if Ears.LANDS.has(name):
					asked[Ears.LANDS[name]] = true
			if a.sound and a.sound != "none":
				asked[a.sound] = true
			for was: int in states:
				for now: int in states:
					for name: String in a.sounds(was, now):
						asked[name] = true
		var lacks := asked.keys().filter(func(name: String) -> bool: return not (main.ui.sound.has(name) or List.LOOPS.has(name)) or main.ui.sound._streams[name].is_empty())
		check(lacks.is_empty(), "%s: all %d sounds the abilities ask for exist%s" % [h.key, asked.size(), "" if lacks.is_empty() else "; NOT: %s" % [lacks]])


## No items or cards: every sound by the ability's own time. Before every scene, as a player's own hand of
## cards is sent to the server when it likes (a Long Ring lasts 0.3 s more).
func _strip() -> void:
	for hero in SCENES:
		main.game.shop.sets[hero] = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for worn: Dictionary in main.game.shop._worn.values(): # what you came in with, if you happen to be that hero already
		worn.cards = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for purse in main.game.shop.rules.purses.values():
		purse.items = PackedByteArray([0, 0, 0, 0])
		purse.scrap = -1e6
		for hero in SCENES:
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


## Did it sound: once (or `times`; -n: at least n), from `who`, `after` ms from the start, give or take.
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
	words.clear()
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
	await _ticks(62)
	_expect("ines_shot", p, 20)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	for i in 4:
		aims[p.id] = YARD + Vector3(-1.5 + i, 0.0, -9.0)
		await _ticks(4)
		await _hold(p, Command.FIRE)
		await _ticks(62)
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
	await _ticks(62)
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
		await _ticks(62)
	_start("full bore")
	p.kit.charge = p.hero.charge
	await _hold(p, Command.ULTIMATE)
	await _ticks(170)
	_expect("ines_bore_charge", p, 20)
	_expect("ines_bore", p, 1000, 3)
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
	await _ticks(120) # the next lamp takes 4 s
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


## Seconds between where two loops are.
func _loop_apart(a: String, b: String) -> float:
	var at := {}
	for n: Node in main.ui.find_children("*", "Node", true, false):
		if n.get_meta("name", "") in [a, b] and n.playing:
			at[n.get_meta("name")] = n.get_playback_position()
	return absf(at.get(a, 99.0) - at.get(b, -99.0))


func _loops(name: String) -> bool:
	return main.ui.find_children("*", "Node", true, false).any(func(n: Node) -> bool: return n.get_meta("name", "") == name and n.playing)


func _reva(p: Player, t: Player, role: String) -> void:
	_put(t, "", YARD + Vector3(0, 0, -5), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(5)
	_start("the blade, through somebody and back")
	await _hold(p, Command.FIRE)
	await _ticks(20)
	check(_loops("reva_blade_loop"), "reva_blade_loop: heard while it flies")
	await _ticks(70)
	check(not _loops("reva_blade_loop"), "and not once it is caught")
	_expect("reva_blade_throw", p, 20)
	_expect("reva_blade_hit", p, 320, 2, 200) # out and back
	_never("swing_hit")
	_expect("reva_blade_catch", p, -1)
	check(heard.filter(func(h: Dictionary) -> bool: return h.sound in ["reva_blade_turn", "reva_blade_wall"]).size() == 1, "it turns round, or strikes, once")
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -3)
	await _ticks(5)
	_start("the blade at the ground")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("reva_blade_wall", p, 260, 1, 200)
	_never("reva_blade_turn")
	aims[p.id] = YARD + Vector3(0, 40, -9)
	await _ticks(5)
	_start("the blade at the sky")
	await _hold(p, Command.FIRE)
	await _ticks(90)
	_expect("reva_blade_turn", p, 720, 1, 200)
	_never("reva_blade_wall")
	aims[p.id] = YARD + Vector3(0, 1.4, 9)
	await _ticks(5)
	_start("dash")
	await _hold(p, Command.ALT)
	await _ticks(40)
	_expect("reva_dash", p, 20)
	_never("reva_bump")
	await _set_up("reva", role)
	var face := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(YARD + Vector3(0, 1, 0), YARD + Vector3(-40, 1, 0), 1))
	var stop := Vector3(face.position.x, YARD.y, YARD.z)
	_put(p, "reva", stop + Vector3(0.8, 0, 0), stop + Vector3(-3, 1.4, 0))
	aims[p.id] = stop + Vector3(-3, 1.4, 0)
	await _ticks(10)
	_start("dash into a wall right before him")
	await _hold(p, Command.ALT)
	await _ticks(40)
	_expect("reva_bump", p, 40)
	await _set_up("reva", role)
	_start("rush")
	await _hold(p, Command.ABILITY_1 if p.hero.abilities[Kit.ONE] else Command.ABILITY_2)
	await _ticks(270)
	_expect("reva_rush", p, 20)
	_expect("reva_rush_end", p, 4020, 1, 250)
	_start("unseen, until he throws")
	aims[p.id] = YARD + Vector3(0, 40, -9)
	p.kit.charge = p.hero.charge
	await _hold(p, Command.ULTIMATE)
	await _ticks(70)
	_expect("reva_unseen_windup", p, 20)
	_never("reva_unseen_end")
	await _hold(p, Command.FIRE)
	await _ticks(20)
	_expect("reva_unseen_end", p, -1)
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_reva", p)
	check(not _loops("reva_blade_loop"), "the blade falls silent with him")


func _playing(names: Array) -> Array:
	return main.ui.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n.get_meta("name", "") in names and n.playing)


func _moda(p: Player, t: Player, role: String) -> void:
	var guns := ["moda_fire"] if role == "you" else ["moda_fire_near", "moda_fire_far"]
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 1.2, -9)
	await _ticks(5)
	var shots := []
	var on_shot := func(_a: Vector3, _b: Vector3) -> void: shots.append(Time.get_ticks_msec())
	p.shot.connect(on_shot)
	_start("minigun")
	keys[p.id] |= Command.FIRE
	await _ticks(20)
	check(_playing(guns).is_empty(), "no shots while it comes up to speed")
	var began := 0
	for i in 40:
		await _ticks(1)
		if _playing(guns):
			began = Time.get_ticks_msec()
			break
	check(_playing(guns).size() == guns.size() and shots and absi(began - shots[0]) < 130, "the shots are heard from the first: %d ms after it" % (began - shots[0] if shots else -1))
	await _ticks(130)
	check(_playing(["moda_barrels", "moda_heat"]).size() == 2, "its barrels turn, and glow")
	keys[p.id] &= ~Command.FIRE
	await _ticks(40)
	check(_playing(guns).is_empty(), "silent with the last shot")
	await _ticks(20)
	_expect("moda_spin_up", p, 20)
	_expect("moda_fire_end", p, -1, 1 if role == "you" else -1)
	_expect("moda_spin_down", p)
	_never("shot")
	check(_playing(["moda_barrels"]).is_empty(), "and the barrels stand still")
	_start("until it boils over")
	await _hold(p, Command.FIRE, 330)
	await _ticks(10)
	_expect("moda_overheat", p)
	_never("moda_spin_down")
	check(_playing(["moda_steam"]).size() == 1 and _playing(guns).is_empty(), "it steams and shoots no more")
	p.shot.disconnect(on_shot)
	await _set_up("moda", role)
	_start("shotgun")
	await _hold(p, Command.ALT)
	await _ticks(50)
	_expect("moda_shotgun_wind", p, 20)
	_expect("moda_shotgun", p, 270)
	await _set_up("moda", role)
	_start("shield")
	await _hold(p, Command.ABILITY_1)
	await _ticks(60)
	_expect("moda_wall_slam", p, 20)
	_expect("moda_wall_up", p, 370)
	_put(t if role != "enemy" else mates[1], "", YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1.2, 0))
	await _ticks(5)
	await _hold(t if role != "enemy" else mates[1], Command.FIRE, 40)
	check(heard.any(func(h: Dictionary) -> bool: return h.sound == "moda_wall_hit"), "moda_wall_hit: shots stop at it")
	await _ticks(330)
	_expect("moda_wall_gone", p, -1)
	await _set_up("moda", role)
	await _hold(p, Command.ABILITY_1)
	await _ticks(50)
	_start("the shield broken")
	for x: RefCounted in Session.things.all:
		if x.owner == p.slot and x.ability.sound == "moda_wall_slam":
			Session.server.hurt_thing(x, 100000, t)
	await _ticks(20)
	_expect("moda_wall_break", p)
	await _set_up("moda", role)
	_start("rally")
	await _hold(p, Command.ULTIMATE)
	await _ticks(110)
	_expect("moda_rally_roar", p, 20)
	_expect("moda_rally_on", p, 1220)
	Session.server.damage(p, 10000)
	await _ticks(20)
	_expect("fall_moda", p)


func _azza(p: Player, t: Player, role: String) -> void:
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(5)
	_start("a fireball at somebody")
	await _hold(p, Command.FIRE)
	await _ticks(75)
	_expect("azza_fire_draw", p, 20)
	_expect("azza_fire", p, 120)
	_expect("azza_fire_hit", p, 300, 1, 200)
	_never("azza_fire_burst")
	if role == "you":
		_expect("azza_core", p, 1020, 1, 200)
	else:
		_never("azza_core")
	aims[p.id] = YARD + Vector3(0, 0, -5)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	await _ticks(5)
	_start("a fireball at the ground")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("azza_fire_burst", p, 280, 1, 200)
	_never("azza_fire_hit")
	if role == "enemy":
		await _ticks(20)
		aims[p.id] = me.global_position + Vector3(0.9, 1.5, -0.9)
		await _ticks(5)
		_start("a fireball past your head")
		await _hold(p, Command.FIRE)
		await _ticks(40)
		_expect("azza_fire_pass", p)
	await _set_up("azza", role)
	aims[p.id] = YARD + Vector3(0, 0, -7)
	_put(t, "", YARD + Vector3(0, 0, -13.5), YARD + Vector3(0, 1, 30))
	if role == "enemy": # near enough to hear it lie there, and you step in
		_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
		_put(me, "", YARD + Vector3(0, 0, -13.5), YARD + Vector3(0, 1, 30))
	await _ticks(10)
	_start("the cold field")
	await _hold(p, Command.ALT, 3)
	await _ticks(60)
	var steps_in: Player = me if role == "enemy" else t
	walks[steps_in.id] = Vector3(0, 0, 1)
	await _ticks(50)
	walks.erase(steps_in.id)
	check(_loops("azza_frost_loop"), "azza_frost_loop: heard while it lies there")
	await _ticks(210)
	_expect("azza_frost_windup", p, 60)
	_expect("azza_frost_creep", p, 460, 1, 200)
	_expect("azza_frost_step", steps_in)
	_expect("azza_frost_thaw", p, 4560, 1, 250)
	check(not _loops("azza_frost_loop"), "and not once it has thawed")
	await _set_up("azza", role)
	_put(t, "", YARD + Vector3(0, 0, -9), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(10)
	_start("drain")
	await _hold(p, Command.ABILITY_1)
	await _ticks(28)
	check(_loops("azza_drain_hum"), "azza_drain_hum: heard while the orb flies")
	await _ticks(38)
	check(_loops("azza_drain_light"), "azza_drain_light: heard while the life flies home")
	await _ticks(60)
	_expect("azza_drain_windup", p, 20)
	_expect("azza_drain", p, 320)
	_expect("azza_drain_hit", p, 850, 1, 200)
	_never("azza_drain_gone")
	_expect("azza_drain_back", p, 1400, 1, 300)
	check(not _loops("azza_drain_hum") and not _loops("azza_drain_light"), "and both fall silent")
	await _set_up("azza", role)
	aims[p.id] = YARD + Vector3(0, 0, -4)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	await _ticks(10)
	_start("drain at the ground")
	await _hold(p, Command.ABILITY_1)
	await _ticks(60)
	_expect("azza_drain_gone", p)
	_never("azza_drain_hit")
	await _set_up("azza", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -9)
	await _ticks(10)
	_start("Blackfire")
	await _hold(p, Command.ULTIMATE)
	await _ticks(110)
	check(_loops("azza_black_hum"), "azza_black_hum: heard from the orb")
	await _ticks(90)
	check(not _loops("azza_black_hum"), "and not once it has burst")
	check(_loops("azza_flames"), "azza_flames: the ground burns")
	await _ticks(230)
	check(not _loops("azza_flames"), "and is out")
	_expect("azza_black_windup", p, 20)
	_expect("azza_black", p, 1320)
	_expect("azza_black_burst", p, 2400, 1, 350)
	_expect("azza_flames_end", p, 6100, 1, 500)
	await _set_up("azza", role)
	_start("Blackfire broken off, a jump, and her fall")
	await _hold(p, Command.JUMP)
	await _ticks(50)
	if role != "mate": # your own crew's feet are not heard from here
		_expect("azza_cape", p)
	await _hold(p, Command.ULTIMATE)
	await _ticks(20)
	Session.server.damage(p, 10000)
	await _ticks(90)
	_expect("azza_black_windup", p)
	_never("azza_black")
	_expect("fall_azza", p)


func _count(what: String) -> int:
	return heard.filter(func(h: Dictionary) -> bool: return h.sound == what).size()


## The things of this player's that stand there now.
func _stands(p: Player, slot: int) -> Array:
	return Session.things.all.filter(func(x: RefCounted) -> bool: return x.owner == p.slot and x.slot == slot and x.health > 0 and x.gone > NetworkTime.tick)


func _sella(p: Player, t: Player, role: String) -> void:
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(5)
	_start("a pod at somebody")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("sella_toss", p, 20)
	_expect("sella_pod_fly", p, 120, 1 if role == "enemy" else 0)
	_expect("sella_pod_hit", p, 400, 1, 200)
	_never("sella_pod_stick")
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -6)
	await _ticks(5)
	_start("a pod on the ground grows ripe; harvest")
	await _hold(p, Command.FIRE)
	await _ticks(215)
	_expect("sella_pod_stick", p, 400, 1, 200)
	_expect("sella_pod_ripe", p, 3400, 1, 250)
	_never("sella_pod_swell")
	_start("harvest")
	await _hold(p, Command.ALT)
	await _ticks(50)
	_expect("sella_harvest", p, 20)
	_expect("sella_pod_swell", p, 40, 1, 200)
	_expect("sella_pod_pop_big", p, 480, 1, 200)
	_never("sella_pod_pop")
	_never("sella_pod_wither")
	await _set_up("sella", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	_start("four pods at once, the first one ripe")
	for i in 4:
		aims[p.id] = YARD + Vector3(-2 + i, 0, -6)
		await _ticks(3)
		await _hold(p, Command.FIRE)
		await _ticks(42)
	check(_count("sella_toss") == 4, "each throw is heard (%d)" % _count("sella_toss"))
	_start("harvest of four")
	await _hold(p, Command.ALT)
	await _ticks(50)
	check(_count("sella_pod_swell") == 2 and _count("sella_pod_pop") == 0 and _count("sella_pod_pop_big") == 1 and _count("sella_pod_pop_run") == 3,
			"two swells speak for all, and of the four bursts, all big, those after the first are short: %d swell, %d big, %d short" % [_count("sella_pod_swell"), _count("sella_pod_pop_big"), _count("sella_pod_pop_run")])
	aims[p.id] = YARD + Vector3(0, 0, -5)
	for i in 2:
		await _hold(p, Command.FIRE)
		await _ticks(45)
	_start("one shot, one that withers, and the bag filled again")
	var pods := _stands(p, Kit.WEAPON)
	check(pods.size() == 2, "two pods stand (%d)" % pods.size())
	if pods.size() == 2:
		Session.server.hurt_thing(pods[0], 1000, t)
		pods[1].gone = int(NetworkTime.tick) + 5
	await _ticks(100)
	_expect("sella_pod_break", p)
	_expect("sella_pod_wither", p)
	_expect("sella_full", p)
	await _set_up("sella", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	for i in 3:
		aims[p.id] = YARD + Vector3(-1 + i, 0, -6)
		await _ticks(3)
		await _hold(p, Command.FIRE)
		await _ticks(42)
	await _ticks(180)
	_start("harvest of three ripe ones")
	await _hold(p, Command.ALT)
	await _ticks(60)
	check(_count("sella_pod_pop_big") == 1 and _count("sella_pod_pop_run") == 2 and _count("sella_pod_pop") == 0, "one big, the next ones short: %d big, %d short, %d small" % [_count("sella_pod_pop_big"), _count("sella_pod_pop_run"), _count("sella_pod_pop")])
	await _set_up("sella", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	p.kit.memory[0] = 6
	_start("an empty bag")
	await _ticks(100)
	_expect("sella_fill", p, 20)
	_expect("sella_full", p, 1420)
	aims[p.id] = YARD + Vector3(0, 0, -5)
	await _ticks(5)
	_start("the sling")
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(130)
	_expect("sella_sling", p, 60)
	_expect("sella_sling_throw", p, 740, 1, 200)
	_expect("sella_sling_burst", p, 1000, 1, 500)
	check(_count("sella_pod_stick") == 3, "its three pieces take hold (%d)" % _count("sella_pod_stick"))
	await _set_up("sella", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -7)
	await _ticks(5)
	_start("the seed head, torn")
	await _hold(p, Command.ULTIMATE)
	await _ticks(170)
	check(_loops("sella_seed_hum"), "sella_seed_hum: heard while she floats")
	_heal(p)
	Session.server.damage(p, 30)
	await _ticks(20)
	_heal(p)
	Session.server.damage(p, 100)
	await _ticks(150)
	_expect("sella_seed_windup", p, 20)
	_expect("sella_seed_open", p, 1020)
	_expect("sella_rain_pod", p, -1, 0 if role == "mate" else -1)
	_expect("sella_rain_pop", p, -1, -3)
	_expect("sella_seed_hit", p, -1, -1)
	_expect("sella_seed_tear", p)
	_expect("sella_seed_land", p)
	check(not _loops("sella_seed_hum"), "and falls silent")
	await _set_up("sella", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	_start("the seed head, let go")
	await _hold(p, Command.ULTIMATE)
	await _ticks(110)
	await _hold(p, Command.ULTIMATE)
	await _ticks(160)
	_expect("sella_seed_down", p)
	_expect("sella_seed_land", p)
	_never("sella_seed_tear")
	await _set_up("sella", role)
	_start("a wind-up broken off, a jump, and her fall")
	await _hold(p, Command.JUMP)
	await _ticks(50)
	if role != "mate": # your own crew's feet are not heard from here
		_expect("sella_coat", p)
	await _hold(p, Command.ULTIMATE)
	await _ticks(20)
	Session.server.damage(p, 10000)
	await _ticks(60)
	_expect("sella_seed_windup", p)
	_never("sella_seed_open")
	_expect("fall_sella", p)
	check(not _loops("sella_seed_hum"), "no hum")


func _korda(p: Player, t: Player, role: String) -> void:
	var away := func() -> void: _put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	var turn := func() -> void:
		p.kit.phase[Kit.ALT] = 0
		p.kit.left[Kit.ALT] = 0
		await _hold(p, Command.ALT)
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(5)
	_start("needles into somebody, six a second; the fourth ties")
	await _hold(p, Command.FIRE, 45)
	await _ticks(125)
	check(_count("korda_needle") == 5, "each needle is heard, and none twice (%d)" % _count("korda_needle"))
	check(_count("korda_needle_hit") == 5, "and each that meets (%d)" % _count("korda_needle_hit"))
	_expect("korda_tie", p, 640, 1, 250)
	_expect("korda_tie_off", p, -1)
	_never("korda_tied")
	_never("korda_needle_wall")
	away.call()
	aims[p.id] = YARD + Vector3(0, 0, -6)
	await _ticks(5)
	_start("into the ground, and the tape is wound back")
	await _hold(p, Command.FIRE)
	await _ticks(15)
	await _hold(p, Command.RELOAD)
	await _ticks(100)
	_expect("korda_needle_wall", p)
	_expect("korda_rewind", p, 290, 1, 160)
	_expect("korda_rewound", p, 1700, 1, 200)
	_start("turned over")
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await turn.call()
	await _ticks(40)
	_expect("korda_flip_wind", p, 30)
	_expect("korda_flip_far", p, 230)
	_never("korda_flip_first")
	_start("two lashes at somebody")
	await _hold(p, Command.FIRE, 50)
	await _ticks(60)
	check(_count("korda_lash_wind") == 2 and _count("korda_lash") == 2 and _count("korda_lash_hit") == 2, "each with its wind-up and its hit: %d, %d, %d" % [_count("korda_lash_wind"), _count("korda_lash"), _count("korda_lash_hit")])
	_expect("korda_lash", p, 150, 2)
	_expect("korda_tear", p, -1)
	_never("korda_needle")
	away.call()
	aims[p.id] = YARD + Vector3(0, 0, -6)
	await _ticks(5)
	_start("a lash into the ground")
	await _hold(p, Command.FIRE)
	await _ticks(40)
	_expect("korda_lash_wall", p)
	_never("korda_lash_hit")
	_put(t, "", YARD + Vector3(0, 0, -7), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(190) # they have to have stood there three seconds ago
	_heal(t)
	_start("playback: the echo stands, is shot, and is over")
	await _hold(p, Command.ABILITY_2)
	await _ticks(60)
	_expect("korda_playback_wind", p, 20)
	_expect("korda_playback", p, 330)
	_expect("korda_echo_on", p, -1)
	check(_loops("korda_echo_hum"), "korda_echo_hum: heard while it stands")
	var echo := _stands(p, Kit.TWO)
	check(echo.size() == 1, "one echo (%d)" % echo.size())
	if echo:
		Session.server.hurt_thing(echo[0], 30, p)
		await _ticks(15)
		_expect("korda_echo_hit", p)
		_expect("korda_echo_sent", p)
	await _ticks(235)
	_expect("korda_echo_off", p)
	check(not _loops("korda_echo_hum"), "and falls silent")
	away.call()
	aims[p.id] = YARD + Vector3(0, 0, -6)
	p.kit.reset()
	p.kit.memory[0] = 1
	await _ticks(5)
	_start("playback into the ground")
	await _hold(p, Command.ABILITY_2)
	await _ticks(50)
	_expect("korda_playback_wall", p)
	await _ticks(20)
	_start("turned back: the guard goes round them, is struck, and falls")
	await turn.call()
	await _ticks(20)
	Session.server.damage(p, 10)
	await _ticks(255)
	_expect("korda_flip_first", p, 230)
	_never("korda_flip_far")
	_expect("korda_guard", p)
	_expect("korda_guard_hit", p)
	_expect("korda_guard_off", p)
	await _set_up("korda", role)
	aims[p.id] = YARD + Vector3(0, 0, -5)
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	await _ticks(5)
	_start("the small machine catches somebody, is shot, and breaks")
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(85)
	_expect("korda_loop_throw", p, 60)
	_expect("korda_loop_land", p, 370, 1, 180)
	_expect("korda_loop_wind", p, 370, 1, 180)
	_expect("korda_loop_start", p, 970, 1, 200)
	_expect("korda_caught", p)
	check(_loops("korda_loop_play"), "korda_loop_play: heard while it plays")
	var machine := _stands(p, Kit.ONE)
	check(machine.size() == 1, "it stands")
	if machine:
		Session.server.hurt_thing(machine[0], 30, t)
		await _ticks(12)
		_expect("korda_loop_hit", p)
		Session.server.hurt_thing(machine[0], 1000, t)
		await _ticks(20)
		_expect("korda_loop_break", p)
		_never("korda_loop_end")
		check(not _loops("korda_loop_play"), "and falls silent")
	await _set_up("korda", role)
	away.call()
	aims[p.id] = YARD + Vector3(0, 0, -5)
	await _ticks(5)
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(80)
	_start("one that runs out")
	for x: RefCounted in _stands(p, Kit.ONE):
		x.gone = int(NetworkTime.tick) + 32
	await _ticks(60)
	_expect("korda_loop_end", p)
	_never("korda_loop_break")
	await _set_up("korda", role)
	away.call()
	if p != me:
		_put(me, "", YARD + Vector3(0, 0, 16), YARD + Vector3(0, 1.2, 0)) # outside it
	_start("the last reel")
	await _hold(p, Command.ULTIMATE)
	await _ticks(130)
	_expect("korda_reel_wind", p, 20)
	_expect("korda_reel_open", p, 1520)
	check(_loops("korda_reel_play"), "korda_reel_play: heard while it stands")
	check(_loops("korda_reel_man") == (p == me), "korda_reel_man: nobody hears him from outside")
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	if p != me:
		_put(me, "", YARD + Vector3(4, 0, 3), YARD + Vector3(0, 1.2, 0))
	for x: RefCounted in Session.things.all: # nobody can shoot it: it has no health
		if x.owner == p.slot and x.slot == Kit.ULTIMATE:
			x.gone = int(NetworkTime.tick) + 70
	await _ticks(20)
	check(_loops("korda_reel_man"), "korda_reel_man: heard in it, whichever crew you are")
	check(_loop_apart("korda_reel_man", "korda_reel_play") < 0.12, "and in step with the noise round him (%.2f s)" % _loop_apart("korda_reel_man", "korda_reel_play"))
	await _ticks(80)
	_expect("korda_reel_end", p)
	if role == "enemy":
		check(_count("korda_grey") == 1, "korda_grey: once, for you who stand in it (%d)" % _count("korda_grey"))
	else:
		_never("korda_grey")
	check(not _loops("korda_reel_play") and not _loops("korda_reel_man"), "and falls silent")
	if role == "enemy":
		await _korda_on_you(p)
	await _set_up("korda", role)
	_start("a wind-up broken off, a jump, and their fall")
	await _hold(p, Command.JUMP)
	await _ticks(50)
	if role != "mate": # your own crew's feet are not heard from here
		_expect("korda_coat", p)
	await _hold(p, Command.ULTIMATE)
	await _ticks(20)
	Session.server.damage(p, 10000)
	await _ticks(60)
	_expect("korda_reel_wind", p)
	_never("korda_reel_open")
	_expect("fall_korda", p)


## What an enemy Korda leaves on you, and what goes past your head.
func _korda_on_you(p: Player) -> void:
	var who := await _set_up("korda", "enemy")
	_put(who[1], "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	_put(me, "", YARD + Vector3(0, 0, -7), YARD + Vector3(0, 1.2, 0))
	aims[p.id] = me.center() + Vector3(1.0, 0.5, 0)
	await _ticks(10)
	_start("on you: needles past your head, then into you")
	await _hold(p, Command.FIRE, 12)
	await _ticks(20)
	_expect("korda_needle_by", p, -1, -1)
	aims[p.id] = me.center()
	await _hold(p, Command.FIRE, 45)
	await _ticks(30)
	_heal(me)
	_expect("korda_tied", me)
	_never("korda_tie")
	await _ticks(100)
	_heal(me)
	p.kit.memory[0] = 1
	aims[p.id] = me.center() + Vector3(1.0, 0.5, 0)
	await _ticks(5)
	_start("a lash past your head, then you are marked and your echo is shot")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("korda_lash_by", p)
	aims[p.id] = me.center()
	await _ticks(5)
	await _hold(p, Command.ABILITY_2)
	await _ticks(50)
	_expect("korda_marked", me)
	for x: RefCounted in _stands(p, Kit.TWO):
		Session.server.hurt_thing(x, 30, p)
	await _ticks(15)
	_expect("korda_echo_sent", me)
	_heal(me)


func _anka(p: Player, t: Player, role: String) -> void:
	var away := func() -> void: _put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	var fresh := func() -> void:
		p.kit.reset()
		p.kit.charge = 0
		_heal(p)
		_heal(t)
	_start("three swings into somebody, one a second")
	await _hold(p, Command.FIRE, 130)
	await _ticks(60)
	check(_count("anka_swing") == 3 and _count("anka_sweep") == 3 and _count("anka_hit") == 3, "each drawn back, swung and met once: %d, %d, %d" % [_count("anka_swing"), _count("anka_sweep"), _count("anka_hit")])
	_expect("anka_swing", p, 20, 3)
	_expect("anka_sweep", p, 400, 3)
	_expect("anka_hit", p, 400, 3)
	_never("swing_hit")
	_never("anka_wall")
	_never("anka_hit_built")
	away.call()
	aims[p.id] = FAR + Vector3(0, 1.7, 0)
	await _ticks(20)
	_start("into the air, then into the ground")
	await _hold(p, Command.FIRE)
	await _ticks(58)
	_expect("anka_sweep", p, 400)
	_never("anka_hit")
	_never("anka_wall")
	aims[p.id] = YARD + Vector3(0, 0, -1)
	await _ticks(5)
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("anka_wall", p)
	_never("anka_hit")
	await _set_up("anka", role)
	_put(t, "sunday", YARD + Vector3(0, 0, -2.6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	aims[t.id] = YARD + Vector3(0, 0, -2.0)
	await _ticks(3)
	await _hold(t, Command.ABILITY_2, 3)
	await _ticks(70)
	check(Session.things.of(t.slot, Kit.TWO, NetworkTime.tick) != null, "a bell stands before her")
	_start("into something built")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("anka_hit_built", p)
	await _set_up("anka", role)
	fresh.call()
	_put(t, "", FAR, p.center())
	aims[p.id] = FAR + Vector3(0, 1.2, 0)
	await _ticks(20)
	_start("the magnet up, empty, let go; and again before it is back")
	await _hold(p, Command.ALT, 40)
	check(_loops("anka_magnet_hum") and not _loops("anka_magnet_load"), "it hums, and nothing strains on it")
	await _ticks(25)
	_expect("anka_magnet_up", p, 20)
	_expect("anka_puff", p, 850, 1, 200)
	_never("anka_blast")
	_never("anka_dropped")
	check(not _loops("anka_magnet_hum"), "and falls silent")
	await _hold(p, Command.ALT, 8)
	await _ticks(5)
	if p == me:
		_expect("anka_magnet_dead", p)
	else:
		_never("anka_magnet_dead")
	fresh.call()
	await _ticks(10)
	_start("shot at with the magnet up, and a little blown out")
	keys[p.id] |= Command.ALT
	await _ticks(20)
	await _hold(t, Command.FIRE, 40)
	print("       load %.2f" % (p.kit.memory[1] / 160.0))
	check(_loops("anka_magnet_load"), "what it holds strains on it")
	keys[p.id] &= ~Command.ALT
	await _ticks(30)
	_expect("anka_caught", p, -1, -2)
	check(_count("anka_blast") + _count("anka_blast_full") == 1, "one blast (%d small, %d great)" % [_count("anka_blast"), _count("anka_blast_full")])
	_never("anka_puff")
	fresh.call()
	await _ticks(10)
	_start("full, and all of it let go")
	keys[p.id] |= Command.ALT
	await _ticks(20)
	p.kit.memory[1] = 150
	await _hold(t, Command.FIRE, 40)
	keys[p.id] &= ~Command.ALT
	await _ticks(30)
	_expect("anka_magnet_full", p)
	_expect("anka_blast_full", p)
	_never("anka_blast")
	fresh.call()
	await _ticks(10)
	_start("broken off with half of it full")
	keys[p.id] |= Command.ALT
	await _ticks(20)
	p.kit.memory[1] = 80
	await _ticks(20)
	p.kit.affect(Kit.SILENCE, 30)
	await _ticks(20)
	keys[p.id] &= ~Command.ALT
	await _ticks(20)
	_expect("anka_dropped", p)
	_never("anka_blast")
	_never("anka_puff")
	await _set_up("anka", role)
	away.call()
	aims[p.id] = YARD + Vector3(0, 1.7, -40)
	fresh.call()
	await _ticks(10)
	_start("a charge into nothing")
	await _hold(p, Command.ABILITY_1)
	await _ticks(90)
	_expect("anka_charge_wind", p, 20)
	_expect("anka_charge", p, 320)
	_expect("anka_charge_stop", p, 1050, 1, 200)
	_never("anka_slam")
	_never("anka_slam_bare")
	await _anka_into_a_wall(p, t, role, true)
	await _anka_into_a_wall(p, t, role, false)
	var who: Array = await _set_up("anka", role)
	var third: Player = Session.players.values().filter(func(q: Player) -> bool: return q.crew == t.crew and q != t and q != me)[0]
	_put(t, "", YARD + Vector3(0, 0, -4), YARD + Vector3(0, 1, 30))
	_put(third, "", YARD + Vector3(0.7, 0, -6.5), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 1.7, -40)
	fresh.call()
	await _ticks(20)
	_start("one taken along, another brushed aside")
	await _hold(p, Command.ABILITY_1)
	await _ticks(90)
	_expect("anka_grab", p)
	_expect("anka_aside", p)
	if role != "you":
		_never("anka_slam_bare")
	await _anka_again(p, role)


## Her charge along the yard to where a wall stands, with somebody before her or alone.
func _anka_into_a_wall(p: Player, t: Player, role: String, taken: bool) -> void:
	await _set_up("anka", role)
	var space := p.get_world_3d().direct_space_state
	var wall := {}
	var way := Vector3.ZERO
	for i in 16:
		way = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var ray := PhysicsRayQueryParameters3D.create(YARD + Vector3(0, 1, 0), YARD + Vector3(0, 1, 0) + way * 40.0, 1)
		wall = space.intersect_ray(ray)
		if wall and absf(wall.normal.y) < 0.1 and wall.normal.dot(way) < -0.95:
			var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(YARD + Vector3(0, 0.15, 0), YARD + Vector3(0, 0.15, 0) + way * 40.0, 1))
			if low and absf(low.position.distance_to(wall.position) - 0.85) < 0.1: # and no kerb before it
				break
		wall = {}
	check(not wall.is_empty(), "there is a wall to run into")
	if not wall:
		return
	var at: Vector3 = wall.position * Vector3(1, 0, 1) - way * 6.0
	_put(p, "anka", at, at + way * 20.0 + Vector3(0, 1.7, 0))
	if taken:
		_put(t, "", at + way * 2.5, at)
	else:
		_put(t, "", FAR + Vector3(20, 0, 3), YARD)
	if p != me:
		_put(me, "", at + way.cross(Vector3.UP) * 5.0, at + Vector3(0, 1.2, 0))
	await _ticks(25)
	_start("a charge into a wall, %s" % ("with somebody" if taken else "alone"))
	await _hold(p, Command.ABILITY_1)
	await _ticks(80)
	_expect("anka_charge", p, 320)
	_expect("anka_slam" if taken else "anka_slam_bare", p)
	_never("anka_slam_bare" if taken else "anka_slam")
	_never("anka_charge_stop")
	if taken:
		_expect("anka_grab", p)


## Restart: ready, the dull click alive, killed, the heart, pressed, up again; and once more with nobody pressing.
func _anka_again(p: Player, role: String) -> void:
	await _set_up("anka", role)
	main.game.rules.phase = RoundRules.Phase.PLAY # only then can she get up
	p.kit.charge = 0
	await _ticks(20)
	_start("Restart: charged, pressed alive, killed, pressed dead")
	p.kit.charge = p.hero.charge
	await _ticks(20)
	if role == "you":
		_never("anka_ready")
	else:
		_expect("anka_ready", p)
	await _hold(p, Command.ULTIMATE)
	await _ticks(15)
	if role == "you":
		_expect("anka_click", p)
	else:
		_never("anka_click")
	_never("anka_restart")
	Session.server.damage(p, 10000)
	await _ticks(100)
	check(not p.alive, "she lies there")
	_expect("fall_anka", p)
	if role == "you":
		check(_count("anka_beat") == 2, "her heart, for her alone (%d)" % _count("anka_beat"))
	else:
		_never("anka_beat")
	check(words.filter(func(w: Dictionary) -> bool: return w.line.begins_with("ult")).is_empty(), "she says nothing of it yet")
	heard.clear()
	words.clear()
	from = Time.get_ticks_msec()
	await _hold(p, Command.ULTIMATE)
	await _ticks(20)
	var line := "ult_foe" if role == "enemy" else "ult"
	var said := words.filter(func(w: Dictionary) -> bool: return w.slot == p.slot and w.line == line)
	check(not p.alive and said.size() == 1 and said[0].at < 200, "dead, and she says '%s' as she presses it: %s" % [line, words])
	await _ticks(130)
	_expect("anka_restart", p, 20)
	_expect("anka_rise", p, 2020, 1, 160)
	_never("anka_beat")
	_never("ines_recall")
	check(p.alive, "and she stands")
	await _ticks(70)
	check(not words.any(func(w: Dictionary) -> bool: return w.line == "back"), "and does not say 'I'm back' on top of it")
	main.game.rules.phase = RoundRules.Phase.RESULT
	await _set_up("anka", role)
	_start("a jump, and killed with the magnet full; nobody presses")
	await _hold(p, Command.JUMP)
	await _ticks(55)
	if role != "mate":
		_expect("anka_coat", p)
	keys[p.id] |= Command.ALT
	await _ticks(20)
	p.kit.memory[1] = 120
	await _ticks(10)
	Session.server.damage(p, 10000)
	keys[p.id] &= ~Command.ALT
	await _ticks(40)
	_expect("fall_anka", p)
	_expect("anka_dropped", p)
	_never("anka_restart")
	check(not _loops("anka_magnet_hum") and not _loops("anka_magnet_load"), "the magnet is silent")


## Jubal and Pinto: the spit, the quill, the leap, Fetch, the small noises, the fall.
func _mender(p: Player, t: Player, role: String) -> void:
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center() + Vector3(0, 0.15, 0)
	await _ticks(5)
	_start("three gobs at somebody, one a second")
	await _hold(p, Command.FIRE, 130)
	await _ticks(50)
	_expect("mender_spit", p, 20, 3)
	_expect("mender_spit_hit", p, 320, 3, 170)
	_never("mender_spit_wall")
	_never("ines_recall")
	_put(t, "", FAR + Vector3(20, 0, 3), YARD)
	aims[p.id] = YARD + Vector3(0, 0, -4)
	await _ticks(20)
	_start("one into the ground")
	await _hold(p, Command.FIRE)
	await _ticks(50)
	_expect("mender_spit", p, 20)
	_expect("mender_spit_wall", p, 270, 1, 170)
	_never("mender_spit_hit")
	# a friend of his: for a mate of yours that is you
	var friend: Player = mates[0] if role == "you" else foes[1] if role == "enemy" else me
	p.kit.reset()
	_put(friend, "", YARD + Vector3(0, 0, -7), YARD + Vector3(0, 1, 30))
	Session.server._seats[friend.id].hp = 40.0
	aims[p.id] = friend.center()
	await _ticks(20)
	_start("a quill in a friend who is hurt")
	await _hold(p, Command.ALT)
	await _ticks(50)
	_expect("mender_quill", p, 20)
	_expect("mender_quill_in", me if friend == me else p, 310, 1, 200)
	_never("mender_quill_wall")
	_never("mender_pierced")
	_never("ines_recall")
	check(_loops("mender_mend") == (friend == me), "the warm bed, for whom it mends alone")
	if friend == me:
		_heal(me)
		await _ticks(50)
		check(not _loops("mender_mend"), "and silent once there is nothing to mend")
	await _set_up("mender", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD)
	aims[p.id] = YARD + Vector3(0, 0, -4)
	await _ticks(20)
	_start("a quill into the ground, and the next one")
	await _hold(p, Command.ALT)
	await _ticks(150)
	_expect("mender_quill", p, 20)
	_expect("mender_quill_wall", p, 260, 1, 170)
	_never("mender_quill_in")
	if role == "you":
		_expect("mender_take", p)
	else:
		_never("mender_take")
	aims[p.id] = FAR + Vector3(0, 1.7, 0)
	await _set_up("mender", role)
	_put(t, "", FAR + Vector3(20, 0, 3), YARD)
	await _ticks(20)
	_start("the leap")
	await _hold(p, Command.ABILITY_1)
	await _ticks(110)
	_expect("mender_leap", p, 20)
	_expect("mender_bound", p, 420, 1, 170)
	_expect("mender_down", p, 1230, 1, 250)
	_never("land_rags")
	_never("jump")
	_never("mender_coat")
	await _mender_fetch(p, t, role)
	await _set_up("mender", role)
	_start("a jump, a quiet while, and the fall")
	await _hold(p, Command.JUMP)
	await _ticks(55)
	if role != "mate":
		_expect("mender_coat", p)
	var ears: Node = main.ui.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n.get("_runs") != null and n.get("_bed") != null)[0]
	_never("mender_idle")
	ears._all[p.slot].calm = 10.0
	ears._all[p.slot].next = 0.1
	await _ticks(60)
	if role == "mate":
		_never("mender_idle")
	else:
		_expect("mender_idle", p)
	Session.server.damage(p, 10000)
	await _ticks(40)
	_expect("fall_mender", p)


## Sent, off, running, in the air, the burst, who has it in them, home; at somebody, and at you.
func _mender_fetch(p: Player, t: Player, role: String) -> void:
	for at_me: bool in ([false, true] if role == "enemy" else [false]):
		await _set_up("mender", role)
		var victim: Player = me if at_me else t
		_put(victim, "", YARD + Vector3(0, 0, -12), YARD + Vector3(0, 1, 30))
		if at_me:
			_put(t, "", FAR + Vector3(20, 0, 3), YARD)
		aims[p.id] = YARD + Vector3(0, 0.1, -12)
		p.kit.charge = p.hero.charge
		await _ticks(20)
		_start("Fetch, at %s" % ("you" if at_me else "somebody"))
		await _hold(p, Command.ULTIMATE)
		await _ticks(58) # on the ground 0.3 s after he left the arm
		check(_loops("mender_run"), "his claws while he runs")
		await _ticks(132)
		_expect("mender_send", p, 20)
		_expect("mender_off", p, 520)
		_expect("mender_pounce", p, 1120, 1, 250)
		_expect("mender_burst", p, 1520, 1, 250)
		_expect("mender_opened" if at_me else "mender_pierced", me if at_me else p, 1540, 1, 300)
		_never("mender_pierced" if at_me else "mender_opened")
		_expect("mender_home", p, 2320, 1, 300)
		_never("ines_recall")
		check(not _loops("mender_run"), "and silent once he is home")


## Bali: the thrust and what stops it, the leap, the vault, the spear and both ways back, empty hands, the fall.
func _bali(p: Player, t: Player, role: String) -> void:
	aims[p.id] = t.center()
	await _ticks(5)
	_start("three thrusts into somebody, one in 0.6 s")
	await _hold(p, Command.FIRE, 80)
	await _ticks(40)
	_expect("bali_thrust", p, 20, 3)
	_expect("bali_thrust_hit", p, 135, 3)
	for what: String in ["ines_recall", "swing_hit", "bali_thrust_wall", "bali_thrust_built", "bali_fist"]:
		_never(what)
	await _bali_alone(p, t)
	_start("a thrust into the ground, and one into the air")
	aims[p.id] = YARD + Vector3(0, 0, -1)
	await _ticks(3)
	await _hold(p, Command.FIRE)
	await _ticks(20)
	aims[p.id] = FAR + Vector3(0, 8, 0)
	await _ticks(25)
	await _hold(p, Command.FIRE)
	await _ticks(40)
	_expect("bali_thrust", p, 70, 2)
	_expect("bali_thrust_wall", p, 190)
	_never("bali_thrust_hit")
	await _set_up("bali", role)
	_put(t, "sunday", YARD + Vector3(0, 0, -2.6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	aims[t.id] = YARD + Vector3(0, 0, -2.0)
	await _ticks(3)
	await _hold(t, Command.ABILITY_2, 3)
	await _ticks(70)
	_start("into something built")
	await _hold(p, Command.FIRE)
	await _ticks(30)
	_expect("bali_thrust_built", p, 135)
	_never("bali_thrust_hit")
	# the leap
	await _set_up("bali", role)
	_put(t, "", YARD + Vector3(0, 0, -6), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center() + Vector3(0, 0.4, 0)
	await _ticks(10)
	_start("the leap, into somebody")
	await _hold(p, Command.ALT)
	await _ticks(75)
	_expect("bali_sink", p, 20)
	_expect("bali_leap", p, 205)
	_expect("bali_leap_hit", p, 450, 1, 200)
	for what: String in ["bali_leap_land", "land_linen", "jump", "bali_coat", "bali_thrust_built"]:
		_never(what)
	await _set_up("bali", role)
	await _bali_alone(p, t)
	aims[p.id] = FAR + Vector3(0, 1.64, 0)
	await _ticks(10)
	_start("the leap, past everybody")
	await _hold(p, Command.ALT)
	await _ticks(90)
	_expect("bali_leap", p, 205)
	_expect("bali_leap_land", p, 780, 1, 300)
	for what: String in ["bali_leap_hit", "land_linen", "jump", "bali_coat"]:
		_never(what)
	await _bali_vault(p, t, role)
	await _bali_spear(p, t, role)
	await _bali_ends(p, t, role)


func _bali_alone(p: Player, t: Player) -> void:
	p.kit.reset()
	p.kit.charge = p.hero.charge
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	await _ticks(10)


func _bali_vault(p: Player, t: Player, role: String) -> void:
	for met: bool in [true, false]:
		await _set_up("bali", role)
		if met:
			_put(t, "", YARD + Vector3(0, 0, -11), YARD + Vector3(0, 1, 30))
		else:
			await _bali_alone(p, t)
		aims[p.id] = YARD + Vector3(0, 0.3, -11 if met else -18)
		await _ticks(10)
		_start("the vault, down on %s" % ("somebody" if met else "the ground"))
		await _hold(p, Command.ULTIMATE)
		await _ticks(150)
		print("       ", heard.filter(func(h: Dictionary) -> bool: return h.sound.contains("bali")).map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
		_expect("bali_plant", p, 20)
		_expect("bali_rise", p, 270)
		check(_count("bali_dive") + _count("bali_dive_short") == 1, "one dive (%d long, %d short)" % [_count("bali_dive"), _count("bali_dive_short")])
		_expect("bali_dive_hit" if met else "bali_dive_ground", p, 1450 if met else 1650, 1, 250)
		_never("bali_dive_ground" if met else "bali_dive_hit")
		if met: # then nothing holds him there
			_never("bali_pull_free")
		else:
			check(_count("bali_dive") == 1, "from so far off it is the long one")
			_expect("bali_pull_free", p, 1950, 1, 300)
		for what: String in ["land_linen", "jump", "bali_coat", "bali_leap_land", "bali_thrust"]:
			_never(what)
		check(not heard.any(func(h: Dictionary) -> bool: return h.sound.begins_with("step_linen") and h.at < 1500), "no feet in the air")


func _bali_spear(p: Player, t: Player, role: String) -> void:
	await _set_up("bali", role)
	_put(t, "", YARD + Vector3(0, 0, -8), YARD + Vector3(0, 1, 30))
	aims[p.id] = t.center()
	await _ticks(10)
	_start("thrown into somebody, three blows with bare hands, torn back after 6 s")
	keys[p.id] |= Command.ABILITY_1
	await _ticks(2)
	keys[p.id] &= ~Command.ABILITY_1
	var rushed := false
	for i in 50:
		await _ticks(1)
		rushed = rushed or _loops("bali_spear_rush")
	check(rushed, "it is heard in the air")
	check(not _loops("bali_spear_rush") and _loops("bali_cord_hold"), "then it stands, and the cord is tight")
	_expect("bali_throw_wind", p, 20)
	_expect("bali_throw", p, 470)
	_expect("bali_spear_in", p, 640, 1, 200)
	_never("bali_spear_wall")
	var foe: Player = foes[2] if p.crew == me.crew else mates[2]
	_put(foe, "", p.global_position + Vector3(0, 0, -1.6), YARD + Vector3(0, 1, 30))
	aims[p.id] = foe.center()
	await _ticks(10)
	_start("right, left, kick")
	await _hold(p, Command.FIRE, 44)
	await _ticks(30)
	_expect("bali_fist", p, 20, 2)
	_expect("bali_kick", p, 690)
	_expect("bali_fist_hit", p, 120, 2)
	_expect("bali_kick_hit", p, 790)
	for what: String in ["bali_thrust", "bali_thrust_hit", "swing_hit", "ines_recall"]:
		_never(what)
	await _bali_alone_foe(foe)
	aims[p.id] = YARD + Vector3(0, 0, -1)
	await _ticks(10)
	_start("a fist into the ground, and the time runs out")
	await _hold(p, Command.FIRE)
	await _ticks(330)
	_expect("bali_fist_wall", p, 120)
	_expect("bali_cord", p)
	_expect("bali_home", p)
	_never("bali_spear_out")
	_never("bali_grip")
	var torn: Array = heard.filter(func(h: Dictionary) -> bool: return h.sound == "bali_cord")
	var home: Array = heard.filter(func(h: Dictionary) -> bool: return h.sound == "bali_home")
	check(torn and home and absf(home[0].at - torn[0].at - 350) < 130, "in his hand 0.35 s after it is torn loose")
	check(not _loops("bali_cord_hold") and not _loops("bali_spear_rush"), "and the cord is silent")
	# into the ground, and by hand
	await _set_up("bali", role)
	_put(t, "", YARD + Vector3(0, 0, -7.5), YARD + Vector3(0, 1, 30))
	aims[p.id] = YARD + Vector3(0, 0, -4.5)
	await _ticks(10)
	_start("thrown into the ground, a flying kick, pulled out by hand")
	await _hold(p, Command.ABILITY_1)
	await _ticks(45)
	_expect("bali_spear_wall", p, 560, 1, 200)
	_never("bali_spear_in")
	aims[p.id] = t.center() + Vector3(0, 0.4, 0)
	await _ticks(5)
	await _hold(p, Command.ALT)
	await _ticks(60)
	_expect("bali_flying_kick", p)
	_expect("bali_flying_kick_hit", p)
	_never("bali_leap")
	_never("bali_leap_hit")
	await _bali_alone_foe(t)
	p.place(YARD + Vector3(0, 0.03, -3.4), 0.0)
	aims[p.id] = YARD + Vector3(0, 0.2, -4.5)
	await _ticks(20)
	_start("pulled out by hand")
	await _hold(p, Command.ABILITY_1, 3)
	await _ticks(50)
	_expect("bali_grip", p, 20)
	_expect("bali_spear_out", p, 290)
	_never("bali_home")
	_never("bali_cord")
	if role != "enemy":
		return
	await _set_up("bali", role)
	await _bali_alone(p, t)
	_put(me, "", YARD + Vector3(1.2, 0, -10), YARD)
	aims[p.id] = YARD + Vector3(0, 1.7, -14)
	await _ticks(10)
	_start("thrown past your head")
	await _hold(p, Command.ABILITY_1)
	await _ticks(70)
	_expect("bali_spear_fly", p, 600, 1, 200)
	await _set_up("bali", role)
	await _bali_alone(p, t)
	_put(me, "", YARD + Vector3(0, 0, -8), YARD)
	aims[p.id] = me.center()
	await _ticks(10)
	_start("thrown into you")
	await _hold(p, Command.ABILITY_1)
	await _ticks(60)
	_expect("bali_spear_in", me, 640, 1, 200) # at your own ear
	check(_loops("bali_cord_hold"), "you hear the cord you hang on")


func _bali_alone_foe(q: Player) -> void:
	_put(q, "", FAR + Vector3(20, 0, 8), YARD + Vector3(0, 1, 30))
	await _ticks(3)


## Jumping, broken off, and killed in the middle of it: nothing goes on.
func _bali_ends(p: Player, t: Player, role: String) -> void:
	await _set_up("bali", role)
	await _bali_alone(p, t)
	_start("a jump")
	await _hold(p, Command.JUMP)
	await _ticks(55)
	if role != "mate":
		_expect("bali_coat", p)
		_expect("land_linen", p)
	var his := ["bali_throw_wind", "bali_throw", "bali_rise", "bali_plant", "bali_dive", "bali_dive_short", "bali_leap", "bali_sink", "bali_cord", "bali_grip"]
	for how: Array in [["throw", Command.ABILITY_1, 14], ["the vault", Command.ULTIMATE, 30], ["the dive", Command.ULTIMATE, 78], ["the leap", Command.ALT, 20], ["the spear in the ground", Command.ABILITY_1, 60]]:
		await _set_up("bali", role)
		await _bali_alone(p, t)
		aims[p.id] = YARD + Vector3(0, 0.3, -8)
		p.kit.charge = p.hero.charge
		await _ticks(10)
		_start("killed in %s" % how[0])
		await _hold(p, how[1])
		await _ticks(how[2])
		Session.server.damage(p, 10000)
		await _ticks(12) # what is cut fades for 0.13 s
		var on: Array = _playing(his)
		check(not p.alive and on.is_empty() and not _loops("bali_cord_hold") and not _loops("bali_spear_rush"), "nothing of his goes on: %s" % [on])
		heard = heard.filter(func(h: Dictionary) -> bool: return h.sound == "fall_bali")
		await _ticks(70)
		_expect("fall_bali", p)
		var after := heard.filter(func(h: Dictionary) -> bool: return h.sound.begins_with("bali_"))
		check(after.is_empty(), "and nothing comes after it: %s" % [after.map(func(h: Dictionary) -> String: return h.sound)])
	await _set_up("bali", role)
	await _bali_alone(p, t)
	p.kit.charge = p.hero.charge
	await _ticks(10)
	_start("staggered in the throw")
	await _hold(p, Command.ABILITY_1)
	await _ticks(12)
	p.kit.affect(Kit.SILENCE, 30)
	await _ticks(60)
	_expect("bali_throw_wind", p, 20)
	_never("bali_throw")
	check(_playing(his).is_empty() and not _loops("bali_spear_rush"), "broken off, and silent")


## Lejen: the pistol, his other hands loading it, the gun emptied, the walk and its steps, all hands, the fall.
func _lejen(p: Player, t: Player, role: String) -> void:
	var mine := role == "you"
	await _lejen_alone(p, t)
	_start("six shots, and the gun loads itself")
	await _hold(p, Command.FIRE, 175)
	await _ticks(110)
	_expect("lejen_shot", p, 20, 6)
	for what: String in ["shot", "ines_shot", "empty", "reload", "lejen_burst", "lejen_filled"]:
		_never(what)
	if mine:
		var shut: Array = heard.filter(func(h: Dictionary) -> bool: return h.sound == "lejen_shut")
		_expect("lejen_open", p)
		_expect("lejen_round", p, -1.0, 3)
		_expect("lejen_shut", p)
		check(shut and absf(shut[0].at - heard.filter(func(h: Dictionary) -> bool: return h.sound == "lejen_open")[0].at - 1170) < 130, "shut 1.17 s after it is opened")
		_never("lejen_load")
	else:
		_expect("lejen_load", p)
		_never("lejen_round")
	p.kit.reset()
	_start("the gun emptied, and nothing left to empty")
	await _hold(p, Command.ALT)
	await _ticks(75)
	p.kit.reset() # only the empty gun says no
	await _ticks(5)
	await _hold(p, Command.ALT)
	await _ticks(20)
	print("       ", heard.map(func(h: Dictionary) -> String: return "%s@%d" % [h.sound, h.at]))
	_expect("lejen_cock", p, 20)
	_expect("lejen_burst", p, 150, 6)
	_never("lejen_shot")
	if mine:
		_expect("lejen_dry", p, -1.0, -1)
	else:
		_never("lejen_dry")
	# somebody falls to him while he loads
	await _set_up("lejen", role)
	aims[p.id] = t.center()
	p.ammo = 2
	await _ticks(10)
	_start("a kill in the middle of a loading")
	await _hold(p, Command.RELOAD)
	await _ticks(35)
	Session.server.damage(t, 10000, p.id)
	await _ticks(14)
	check(_playing(["lejen_open", "lejen_round", "lejen_shut", "lejen_load"]).is_empty(), "the loading stops")
	await _ticks(70)
	check(p.ammo == 6, "the gun is full")
	_never("lejen_shut")
	if mine:
		_expect("lejen_filled", p, 620, 1, 200)
	else:
		_never("lejen_filled")
	await _lejen_walk(p, t, role)
	await _lejen_hands(p, t, role)
	await _lejen_ends(p, t, role)


func _lejen_alone(p: Player, t: Player) -> void:
	_put(t, "", FAR + Vector3(20, 0, 3), YARD + Vector3(0, 1, 30))
	aims[p.id] = FAR + Vector3(0, 1.6, 0)
	await _ticks(10)


func _lejen_walk(p: Player, t: Player, role: String) -> void:
	await _set_up("lejen", role)
	await _lejen_alone(p, t)
	if role != "you": # further than any other step is heard
		_put(me, "", YARD + Vector3(27, 0, 0), YARD + Vector3(0, 1.2, 0))
		await _ticks(10)
	_start("the walk, %s" % ("" if role == "you" else "27 m off"))
	walks[p.id] = Vector3(1 if role == "enemy" else -1, 0, 0) # an enemy comes at you
	await _hold(p, Command.ABILITY_1)
	await _ticks(215)
	walks.clear()
	_expect("lejen_walk", p, 20)
	_expect("lejen_walk_end", p, 3520)
	var steps := heard.filter(func(h: Dictionary) -> bool: return h.sound.begins_with("lejen_tread_"))
	print("       ", steps.map(func(h: Dictionary) -> String: return "%s@%d %.0f m %.0f dB" % [h.sound, h.at, h.metres, h.db]))
	if role == "mate":
		check(steps.is_empty(), "his own crew does not hear his steps from there")
	else:
		check(steps.size() in [4, 5], "a slow heavy step for every stride (%d)" % steps.size())
	check(not heard.any(func(h: Dictionary) -> bool: return h.sound.begins_with("step_spurs") and h.who == p.slot and h.at > 100 and h.at < 3450), "and no other")
	_never("lejen_filled")


func _lejen_hands(p: Player, t: Player, role: String) -> void:
	await _set_up("lejen", role)
	await _lejen_alone(p, t)
	if role != "you": # heard everywhere
		_put(me, "", YARD + Vector3(60, 0, 0), YARD + Vector3(0, 1.2, 0))
		await _ticks(10)
	_start("all hands%s" % ("" if role == "you" else ", 60 m off"))
	await _hold(p, Command.ULTIMATE)
	await _ticks(45)
	for i in 6:
		await _hold(p, Command.FIRE)
		await _ticks(33)
	await _ticks(20)
	_expect("lejen_hands", p, 20)
	_expect("lejen_all", p, 800, 6, 200)
	if role == "you":
		_expect("lejen_hands_end", p)
	else:
		_never("lejen_hands_end") # nobody needs that from so far off
	for what: String in ["lejen_shot", "lejen_filled"]:
		_never(what)


## A jump, broken off, and killed in the middle of it: nothing goes on.
func _lejen_ends(p: Player, t: Player, role: String) -> void:
	await _set_up("lejen", role)
	await _lejen_alone(p, t)
	_start("a jump")
	await _hold(p, Command.JUMP)
	await _ticks(55)
	if role != "mate":
		_expect("lejen_coat", p)
		_expect("land_spurs", p)
	var his := ["lejen_cock", "lejen_open", "lejen_round", "lejen_shut", "lejen_load", "lejen_walk", "lejen_hands"]
	for how: Array in [["loading", Command.RELOAD, 30], ["the walk", Command.ABILITY_1, 12], ["the wind-up of all hands", Command.ULTIMATE, 15]]:
		await _set_up("lejen", role)
		await _lejen_alone(p, t)
		p.kit.charge = p.hero.charge
		p.ammo = 1
		await _ticks(10)
		_start("killed in %s" % how[0])
		await _hold(p, how[1])
		await _ticks(how[2])
		check(heard.any(func(h: Dictionary) -> bool: return h.sound in his), "it had begun")
		Session.server.damage(p, 10000)
		await _ticks(12) # what is cut fades for 0.13 s
		var on: Array = _playing(his)
		check(not p.alive and on.is_empty(), "nothing of his goes on: %s" % [on.map(func(n: Node) -> String: return n.get_meta("name", ""))])
		heard = heard.filter(func(h: Dictionary) -> bool: return h.sound == "fall_lejen")
		await _ticks(70)
		_expect("fall_lejen", p)
		var after := heard.filter(func(h: Dictionary) -> bool: return h.sound.begins_with("lejen_"))
		check(after.is_empty(), "and nothing comes after it: %s" % [after.map(func(h: Dictionary) -> String: return h.sound)])


## Feet, near misses, small blows, the heart, the ready ultimate, the plain gun.
func _others() -> void:
	print("== everybody")
	for hero: String in ["", "sunday", "ines", "koshen", "merjensy", "azza", "sella", "korda", "anka", "mender", "bali", "lejen"]:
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
	for hero: String in ["", "sunday", "ines", "koshen", "merjensy", "azza", "sella", "korda", "anka", "mender", "bali", "lejen"]: # every floor and landing there is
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
