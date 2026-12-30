extends "res://tests/cart/cart_test.gd"
## How much of a bot's left click hits, hero by hero, at set distances, on somebody who stands, runs from side to side
## (turning at another place each time, or a throw a second always meets them at the same one), or steps about as people do in a fight (legs of a quarter to seven tenths of a second, never two alike).
##   tests/bots/range.sh [--level=normal] [--heroes=ines,moda]

const Level := preload("res://bots/level.gd")
const ON := {near = 7.0, middle = 14.0, far = 22.0}
const MOST := 0.95 # of the damage it does to somebody who stands, 14 m off: nobody leads a runner without a fault
const SPELLS := 10
const LONG := 420 # ticks a spell
const HANDS_OFF := Command.ALT | Command.ABILITY_1 | Command.ABILITY_2 | Command.ULTIMATE | Command.JUMP


class Server extends "res://net/server_side.gd":
	var hits := {}

	func damage(p: Node, amount: int, by := 0, area := false, weapon := false, at_most := INF) -> float:
		hits[_now] = hits.get(_now, 0) + amount
		return super.damage(p, amount, by, area, weapon, at_most)


var level := "normal"
var heroes: PackedStringArray = ["ines", "moda", "merjensy", "morra", "reva", "azza", "korda", "mender", "sella"]


func _init() -> void:
	parts = ["range"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level = a.get_slice("=", 1)
		if a.begins_with("--heroes="):
			heroes = a.get_slice("=", 1).split(",")


func fresh() -> void:
	super()
	var s := Server.new(Session)
	s._now = tick
	Session.server = s


func _range() -> void:
	for key in heroes:
		var still := 0.0
		for how: String in ["stands", "runs", "steps"]:
			var line: Array[float] = []
			for far: String in ON:
				line.append(_spell(key, how, ON[far]))
			var all := line[1] / maxf(0.1, still) if how != "stands" else 1.0
			if how == "stands":
				still = line[1]
			check(all <= MOST or how == "stands" or key == "merjensy", # her beam is wide
					 "%-9s %-7s damage a second near %4.1f, middle %4.1f, far %4.1f   (%d%% of all it could)" % [key, how, line[0], line[1], line[2], roundi(all * 100)])


func _spell(key: String, how: String, metres: float) -> float:
	var hurt := 0
	for k in SPELLS:
		fresh()
		var dice := RandomNumberGenerator.new()
		dice.seed = k * 31 + 7
		var foe := someone(1, YARD + Vector3(0, 0, -metres / 2.0))
		var bot := _bot(0, YARD + Vector3(0, 0, metres / 2.0), YARD)
		var p: Player = bot[0]
		var brain: Brain = bot[1]
		brain.rng.seed = k + 1
		brain.level = Level.of(level)
		Session.set_hero(p, Heroes.find(key))
		p.place(YARD + Vector3(0, 0.05, metres / 2.0), 0)
		p.safe_until = 0
		p.brain = func(q: Player, c: Command) -> void:
			brain.think(q, c)
			c.buttons &= ~HANDS_OFF
			c.set_direction(Vector2.ZERO)
		var way := 1
		var until := 0
		var turns := 3.6
		for i in LONG:
			foe.health = foe.hero.health
			p.health = p.hero.health
			var off := foe.global_position.x - YARD.x
			if how == "runs" and off * way > turns:
				way = -way
				turns = dice.randf_range(1.8, 5.2)
			elif how == "steps" and (i >= until or absf(off) > 3.6):
				way = -way if absf(off) <= 3.6 else -int(signf(off))
				until = i + dice.randi_range(15, 42)
			keys[foe.id] = 0 if how == "stands" else (Command.RIGHT if way > 0 else Command.LEFT)
			run(1)
		for t: int in Session.server.hits:
			hurt += Session.server.hits[t]
	return hurt / (SPELLS * LONG / 60.0)
