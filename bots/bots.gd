extends RefCounted
## Runs the bots on the server: makes their brains and, a few times a second, has each crew told where to be.
## Orders (bots/crew.gd) come only from RoundRules.public_state() of the bot's own crew, so bots know no secrets.

const Brain := preload("res://bots/brain.gd")
const Nav := preload("res://bots/nav.gd")
const Crew := preload("res://bots/crew.gd")
const Level := preload("res://bots/level.gd")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://heroes/list.gd")

const EVERY := 15 # ticks between orders, the two crews in turn
const WAIT_TICKS := 300 # how long a bot waits in its tunnel room for company
const COMPANY := 3
const DOOR_WATCH := 14.0 # metres: an enemy this near a door, in view of it, is watching it

var nav: Nav
var brains := {} # id -> Brain
var crews: Array[Crew] = []
var session: Node
var rng := RandomNumberGenerator.new()

var _plays := [] # the scripts that play the heroes, kept loaded
var _left := [0, 8]
var _inside := {} # id -> {life, spot, since, door (-1 waiting), marked}: bots in their tunnel room
var _now := 0
var _health := {} # id -> at the last tick


func _init(session_node: Node, state: PhysicsDirectSpaceState3D, seed_value := -1) -> void:
	session = session_node
	nav = Nav.new(state)
	nav.survey()
	for h in Heroes.all(): # now, and not in the middle of the match
		if h.bot:
			_plays.append(load(h.bot))
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for crew in 2:
		crews.append(Crew.new(crew, self))


## Another map is up: they learn it, and forget what they were doing on the old one.
func new_ground(state: PhysicsDirectSpaceState3D) -> void:
	nav = Nav.new(state)
	nav.survey()
	_inside.clear()
	for c in crews:
		c.new_ground()
	for b: Brain in brains.values():
		b.new_ground(nav)


## How good they are, see bots/level.gd. Both crews, or one. At once, in the middle of a match too.
func set_level(name: String, crew := -1) -> void:
	for c in crews:
		if crew < 0 or c.crew == crew:
			c.set_level(name)


## Adds a bot to `crew`, or null if there is no room.
func add(crew: int) -> Player:
	var brain := Brain.new()
	brain.nav = nav
	brain.others = func() -> Array: return session.players.values()
	brain.rng.seed = rng.randi()
	brain.ken = crews[crew].ken
	brain.level = crews[crew].level
	var p: Player = session.add_bot(brain.think, crew)
	if p:
		brain.goal = p.global_position
		brains[p.id] = brain
		_left = [0, 0]
	return p


func remove(id: int) -> void:
	brains.erase(id)
	_health.erase(id)
	session.remove_player(id)


func step(rules: RoundRules, tick: int) -> void:
	_now = tick
	_notice_hits()
	for crew in 2:
		_left[crew] -= 1
		if _left[crew] > 0:
			continue
		_left[crew] = EVERY + (7 if crew == 1 and _left[0] == EVERY else 0) # never both in one tick
		var mine: Array[Player] = []
		for p: Player in session.players.values():
			if p.crew == crew and brains.has(p.id):
				mine.append(p)
		mine.sort_custom(func(a: Player, b: Player) -> bool: return a.id > b.id)
		if mine:
			var state := rules.public_state(crew)
			crews[crew].orders(state, mine, tick)
			_leave_rooms(crew, mine, tick)


## Somebody lost health: the crew that did it knows, as the mark on the screen of whoever shot says.
func _notice_hits() -> void:
	for p: Player in session.players.values():
		if p.health < _health.get(p.id, 0) and p.alive:
			crews[1 - p.crew].ken.hurt[p.slot] = _now
		_health[p.id] = p.health


## Bots that came back in a tunnel room wait for company, then all go at once by different doors:
## the first by the door it was turned toward, the rest by the others.
func _leave_rooms(crew: int, mine: Array[Player], tick: int) -> void:
	var waiting: Array[Player] = []
	var company := 0
	for p in mine:
		var room := MapData.room_of(1 - crew, p.global_position) if p.alive else -1
		if room < 0:
			_inside.erase(p.id)
			continue
		if not _inside.has(p.id) or _inside[p.id].life != p.life:
			var marked := 0
			var off := INF
			var doors := MapData.room_doors(1 - crew, room)
			for i in doors.size():
				var d: Vector3 = doors[i].face - p.global_position
				var angle := absf(angle_difference(p.yaw, atan2(-d.x, -d.z)))
				if angle < off:
					off = angle
					marked = i
			_inside[p.id] = {"life": p.life, "spot": p.global_position, "since": tick, "door": -1, "marked": marked, "room": room}
		company += 1
		if _inside[p.id].door < 0:
			waiting.append(p)
	var hurry: bool = crews[crew]._mode == Crew.GO and tick - crews[crew]._since < 240 # the others are going now
	var go := company >= COMPANY or hurry or waiting.any(func(p: Player) -> bool: return tick - _inside[p.id].since >= WAIT_TICKS)
	var out := {} # room -> the doors to use, the marked one first
	var next := {} # room -> how many have been sent out of it this time
	for p in waiting:
		var mind: Dictionary = _inside[p.id]
		var late: bool = tick - mind.since >= WAIT_TICKS
		if not go and not late:
			continue
		if not out.has(mind.room):
			out[mind.room] = _open_doors(crew, mind.room, mind.marked)
			next[mind.room] = 0
		var list: Array = out[mind.room]
		if list[0].watched > 0 and not late:
			continue # every door has someone outside it: wait a little
		var clear: Array = list.filter(func(d: Dictionary) -> bool: return d.watched == list[0].watched)
		mind.door = clear[next[mind.room] % clear.size()].door
		next[mind.room] += 1
	for p in mine:
		if not _inside.has(p.id):
			continue
		var mind: Dictionary = _inside[p.id]
		var b: Brain = brains[p.id]
		b.send("room%d" % mind.door)
		b.radius = 0.5
		b.roam = 0.0
		b.holding = mind.door < 0
		b.crew_job = "wait" if mind.door < 0 else "leave"
		b.goal = mind.spot if mind.door < 0 else MapData.room_doors(1 - crew, mind.room)[mind.door].out


## The doors of a room with how many enemies are in view just outside each, seen through the door as a
## player of this crew can. Least watched first, the marked one before its equals.
func _open_doors(crew: int, room: int, marked: int) -> Array:
	var out := []
	var doors := MapData.room_doors(1 - crew, room)
	for i in doors.size():
		var watched := 0
		for q: Player in session.players.values():
			var from: Vector3 = doors[i].out + Vector3(0, 1.4, 0)
			if q.crew != crew and q.alive and q.kit.hidden_beyond() == 0.0 and q.global_position.distance_to(doors[i].out) < DOOR_WATCH \
					and not nav.blocked(from, q.eye(), Nav.WORLD):
				watched += 1
		out.append({"door": i, "watched": watched})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.watched < b.watched or a.watched == b.watched and a.door == marked and b.door != marked)
	return out
