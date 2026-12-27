extends "res://main/practice.gd"
## The tutorial: the practice yard's game, led. One thing at a time, each done by doing it, as Azza, whose
## four abilities all show plainly on what they hit. The players, abilities, the capture, the haul, the score
## and the shop are the match's own; this node only says what is next and sees that it happened.
## A child of the game node while it runs; `game.practice` is this, as in practice. ui/tutorial.gd draws it.

const Sunday := preload("res://heroes/sunday.gd")

const HERO := "azza"
const STEPS: Array[String] = ["walk", "jump", "wall", "shoot", "frost", "drain", "ult", "capture", "haul", "thief", "shop", "end"]
## Per step: the line, and the plainer one for somebody who is stuck. {name} is that action's key.
const WORDS := {
	"walk": ["{move_forward} {move_left} {move_back} {move_right} walk to the ring", "Turn with the mouse, hold {move_forward}"],
	"jump": ["{jump} jump the gap", "Up the slope, {jump} at the edge"],
	"wall": ["Jump against a wall, then jump again", "Face the ledge: {jump} , then {jump} again"],
	"shoot": ["{fire} shoot all three", "Aim at a red one, hold {fire}"],
	"frost": ["Hold {ability_1} , let go on the runner", "Aim at the ground ahead of it, release {ability_1}"],
	"drain": ["{ability_2} take its health", "Aim at the dummy, press {ability_2}"],
	"ult": ["{ultimate} Blackfire on the group", "Aim at them, press {ultimate} once"],
	"capture": ["Stand by the cart to take it", "Walk up to the cart and stay"],
	"haul": ["Stay with it: it goes home", "Walk beside the cart"],
	"thief": ["Stop them taking it", "{fire} shoot the red one"],
	"shop": ["{shop} buy something", "Press {shop} , then click one"],
	"end": ["", ""],
}
const STUCK := 12 * 60 ## ticks without getting on

const WALK_TO := Vector3(-20, 0, 5.5)
const JUMP_TO := Vector3(-10, Yard.RUN_TOP, 21)
const WALL_TO := Vector3(20.6, Yard.STEP_UP, 19)
const TARGETS: Array[Vector3] = [Vector3(13, 0, 9), Vector3(17.5, 0, 6)]
const MOVING := [15.0, 1.0, 11.0] ## x, z from and to
const RUNNER := [9.5, -7.0, 7.0]
const DRAINED := Vector3(14, 0, 6)
const HOME := Vector3(-18, 0, 0) ## Where the cart is hauled to.
const THIEF_FROM := Vector3(11, 0, 0.6)
const THIEF_HEALTH := 150
const HELD := 0.45 ## How far along the way home the cart stands when they come for it.

signal won ## A step is done.
signal finished ## The last one is.

var step := -1
var ticks := 0 ## In this step.
var due := -1 ## Ticks until the next step, once this one is done.
var targets: Array[int] = [] ## The ids of this step's dummies.
var cart_out := false ## The cart stands in the yard.

var _burst_at := -1
var _cast_at := -1
var _drained := false
var _waiting := {} # slot -> ticks its ability has been waiting


func enter(_hero := HERO) -> void:
	allows_panel = false
	super.enter(HERO)


func step_name() -> String:
	return STEPS[step] if step >= 0 else ""


func stuck() -> bool:
	return ticks >= STUCK and due < 0 and step_name() != "end"


## The line for now, "" at the end.
func words() -> String:
	return WORDS[step_name()][1 if stuck() else 0] if step >= 0 else ""


## Spots to mark: where to go, or whom to hit.
func goals() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if due >= 0:
		return out
	match step_name():
		"walk":
			out.append(WALK_TO)
		"jump":
			out.append(JUMP_TO)
		"wall":
			out.append(WALL_TO)
		_:
			for id in targets:
				var p: Player = Session.players.get(id)
				if p and p.alive:
					out.append(p.global_position + Vector3(0, p.hero.body_height + 0.5, 0))
	return out


## Whether the marked spots are places to walk to.
func goal_is_place() -> bool:
	return step_name() in ["walk", "jump", "wall"]


## On to the next step, whether this one was done or not.
func skip() -> void:
	if here():
		_advance()


## Nothing stands about to begin with: each step brings its own.
func _put_up() -> void:
	var yard: Yard = MapData.terrain
	yard.use_route(PackedVector3Array([Vector3.ZERO, HOME]))
	_retrack()
	rules = RoundRules.new(0)
	rules.debug_skip_vote()
	rules.cart_pos = Vector3.ZERO
	cart_out = true # it stands in the middle from the start, solid, as in a match
	_server.acted.connect(_on_acted)
	_publish()
	_advance()


func _retrack() -> void:
	if DisplayServer.get_name() != "headless":
		load("res://map/yard/look.gd").retrack(game.map)


func _on_left(why: String) -> void:
	if game.practice == self:
		_close_shop()
		var yard: Yard = MapData.terrain
		yard.use_loop()
		_retrack()
	super._on_left(why)


# ---- steps

func _advance() -> void:
	if step >= STEPS.size() - 1:
		return
	_clear_away()
	step += 1
	ticks = 0
	due = -1
	_waiting = {}
	_set_up()
	changed.emit()


func _clear_away() -> void:
	for id in targets:
		dummies.erase(id)
		Session.remove_player(id)
	targets.clear()
	_server.respawn_ticks = GONE_FOR
	if step_name() == "shop":
		_close_shop()


func _close_shop() -> void:
	if step_name() != "shop":
		return
	var yard: Yard = MapData.terrain
	yard.base_radius = 0.0
	game.rules = null


func _set_up() -> void:
	var me: Player = Session.local
	_burst_at = -1
	_cast_at = -1
	_drained = false
	match step_name():
		"shoot":
			_server.respawn_ticks = 1 << 30 # down is down
			for at in TARGETS:
				_target("still", at, 150)
			_walker("walk", MOVING, 150)
		"frost":
			_walker("run", RUNNER, 600, 4.5)
		"drain":
			_target("still", DRAINED, 250)
			_server.bleed(me, me.health - 80.0, 80.0) # something to take back
		"ult":
			_server.respawn_ticks = 1 << 30
			for offset in Yard.GROUP:
				_target("still", Yard.PIT + Vector3(offset.x, 0, offset.y), 80) # too close for the orb to slip between
			fill_ultimate()
		"capture":
			shows_match = true
		"haul":
			_hold_cart(0.0, 1)
		"thief":
			shows_match = true
			_hold_cart(HELD, 2)
			_thief()
		"shop":
			shows_match = false
			allows_shop = true
			var yard: Yard = MapData.terrain
			yard.base_radius = 500.0 # all of the yard is home for this
			game.rules = rules
		"end":
			allows_shop = false
			shows_match = false
			finished.emit()


## The cart in your crew's hands, `along` its way home, with `score` on the board. As the steps before
## would have left it, and so for someone who skipped them.
func _hold_cart(along: float, score: int) -> void:
	shows_match = true
	if along > 0.0 or rules.holder != 0:
		rules = RoundRules.new(0)
		rules.debug_set_cart(0, along)
	rules.scores = [score, 0]
	rules.gained = [score, 0]


func _figure(at: Vector3, faces: Vector3) -> Dummy:
	var d := Dummy.new()
	d.home = at
	var to := faces - at
	d.yaw = atan2(-to.x, -to.z)
	return d


func _sack_hero(health: int, speed := 0.0) -> Hero:
	var h: Hero = Gunner.make()
	h.health = health
	h.ready(0)
	if speed > 0.0:
		h.speed = speed
	return h


func _target(kind: String, at: Vector3, health: int) -> void:
	var d := _figure(at, at + Vector3(0, 0, 10))
	d.kind = kind
	var p := _add_dummy(d, _sack_hero(health))
	if p:
		targets.append(p.id)


## `way`: x, then z from and to.
func _walker(kind: String, way: Array, health: int, speed := 0.0) -> void:
	var d := _figure(Vector3(way[0], 0, way[1]), Vector3(way[0], 0, way[2]))
	d.kind = kind
	d.ends = Vector2(way[1], way[2])
	var p := _add_dummy(d, _sack_hero(health, speed if speed > 0.0 else SPEEDS[kind]))
	if p:
		targets.append(p.id)


## One of the other crew, a figure like any in a match, walking slowly for the cart. They do not shoot.
func _thief() -> void:
	var d := _figure(THIEF_FROM, Vector3.ZERO)
	d.kind = "thief"
	var index := Heroes.find("sunday")
	var h: Hero = Sunday.make()
	h.health = THIEF_HEALTH
	h.speed = 2.0
	h.ready(index)
	_server.respawn_ticks = 1 << 30
	_coming = d
	var p := Session.add_bot(_mind.bind(d), 1)
	_coming = null
	if not p:
		return
	dummies[p.id] = d
	targets.append(p.id)
	Session.set_hero(p, index)
	p.hero = h
	p.kit.set_hero(h)
	_server.refit(p)
	if game.roster.has(p.id):
		game.roster[p.id].name = ""


func _mind(p: Player, c: Command, d: Dummy) -> void:
	if d.kind != "thief":
		super._mind(p, c, d)
		return
	var to := rules.cart_pos - p.global_position
	to.y = 0
	c.yaw = atan2(-to.x, -to.z)
	if p.alive and to.length() > 2.6:
		c.buttons |= Command.FORWARD


func _on_acted(info: Dictionary) -> void:
	if not here() or info.get("player", 0) != 1:
		return
	match info.ability:
		"drained":
			_drained = _drained or info.victim in targets
		"blackfire":
			_cast_at = _server.now()
		"black_burst":
			_burst_at = _server.now()


# ---- every tick, after the server's

func tick(now: int) -> void:
	if not here() or not Session.local:
		return
	_publish()
	var me: Player = Session.local
	for p: Player in Session.players.values():
		p.safe_until = 0
		var d: Dummy = dummies.get(p.id)
		if d and d.kind != "thief":
			_look_after(p, d, now)
	if cart_out:
		_cart(now)
	if step_name() == "shop":
		game.shop.step()
	if step_name() == "end" or step < 0:
		return
	if due >= 0:
		due -= 1
		if due < 0:
			_advance()
		return
	ticks += 1
	_refund(me)
	_look(me, now)


## The step is done: a moment to see it, then the next.
func _win(after := 30) -> void:
	due = after
	won.emit()
	changed.emit()


func _all_down() -> bool:
	for id in targets:
		var p: Player = Session.players.get(id)
		if p and p.alive:
			return false
	return true


func _look(me: Player, now: int) -> void:
	var at := me.global_position
	match step_name():
		"walk":
			if Vector2(at.x - WALK_TO.x, at.z - WALK_TO.z).length() < 1.3 and me.grounded:
				_win(20)
		"jump":
			if me.grounded and at.x > Yard.RUN[1].x - 0.2 and at.y > Yard.RUN_TOP - 0.2 and at.z > Yard.RUN_Z.x - 0.3:
				_win(20)
		"wall":
			if me.grounded and at.y > Yard.STEP_UP - 0.15 and at.x > Yard.CLIMB_X[1] and at.z > Yard.CLIMB_Z.x and at.z < Yard.CLIMB_Z.y:
				_win(30)
		"shoot":
			if _all_down():
				_win(40)
		"frost":
			for id in targets:
				var p: Player = Session.players.get(id)
				if p and p.kit.status[Kit.SLOW] > 0:
					_win(100) # long enough to watch it wade
		"drain":
			if _drained:
				_win(100) # the light flies back
		"ult":
			var harmed := targets.any(func(id: int) -> bool:
				var p: Player = Session.players.get(id)
				return p != null and (not p.alive or p.health < p.max_health()))
			if _burst_at >= 0 and now - _burst_at > 60:
				if harmed:
					_win(120)
				else: # it went wide: again
					_burst_at = -1
					_cast_at = -1
					fill_ultimate()
			elif _cast_at >= 0 and now - _cast_at > 8 * 60:
				_cast_at = -1
				fill_ultimate()
			elif _cast_at < 0 and _burst_at < 0:
				if _all_down(): # shot down before the ultimate: up again
					for id in targets:
						_server.respawn(Session.players[id])
				if me.kit.charge < me.kit.mods.charge_full(me.hero) and me.kit.phase[Kit.ULTIMATE] == Ability.Phase.READY:
					fill_ultimate()
		"capture":
			if rules.holder == 0:
				_win(70)
		"haul":
			if rules.phase == RoundRules.Phase.RESULT:
				_win(120)
		"thief":
			if rules.holder == 1: # they got it: once more
				_clear_away()
				_hold_cart(HELD, 2)
				_thief()
				ticks = STUCK
			elif _all_down():
				_win(60)
		"shop":
			var mine: Array = game.shop.of(me.id)
			if mine and Array(mine[1]).any(func(owned: int) -> bool: return owned > 0):
				_win(80)


## What was cast and missed is soon there again: nobody waits out a cooldown to try a second time.
func _refund(me: Player) -> void:
	var slot := Kit.ALT if step_name() == "frost" else Kit.ONE if step_name() == "drain" else -1
	if slot < 0:
		return
	if me.kit.phase[slot] != Ability.Phase.WAITING:
		_waiting[slot] = 0
		return
	_waiting[slot] = _waiting.get(slot, 0) + 1
	if _waiting[slot] > 90:
		me.kit.phase[slot] = Ability.Phase.READY
		me.kit.left[slot] = 0


## The capture and the haul by the match's own rules, only quicker, and the cart where they say.
func _cart(now: int) -> void:
	var quick: float = {"capture": 5.0, "haul": Tuning.HAUL_TIME / 13.0, "thief": 1.0}.get(step_name(), 0.0)
	if quick > 0.0 and due < 0:
		var entries := []
		for p: Player in Session.players.values():
			var d: Dummy = dummies.get(p.id)
			if not d or d.kind == "thief":
				entries.append({"id": p.id, "crew": p.crew, "pos": p.global_position, "alive": p.alive, "bot": p.id < 0})
		rules.time_left = Tuning.PLAY_TIME # this round has no clock
		rules.step(quick / 60.0, entries)
		for e: Dictionary in rules.take_events():
			if e.type in ["captured", "stolen", "round_end"]:
				game._tell(e)
	else:
		rules.cart_moving = false
	Session.cart.follow(rules, now)
	game._cart_meets_bells(rules)
	game._cart_meets_things()
