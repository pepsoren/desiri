extends RefCounted
## What one crew's bots do together: go in as a group and by more than one way, wait for each other when too few,
## hold the point with one or two while the rest hold the ways in, walk round the cart or cut it off, and know when
## it is now or never. It knows what public_state() says to its crew, what its bots have seen or heard (ken.gd), and
## who is dead, as the board says. People on the crew count as company; only bots are told anything.

const Brain := preload("res://bots/brain.gd")
const Ken := preload("res://bots/ken.gd")
const Level := preload("res://bots/level.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Phase := preload("res://abilities/ability.gd").Phase

enum { GATHER, GO }

const RUN := 6.0 # metres a second on foot, corners and all
const CART := 1.9 # and those of the cart, about
const NEAR_CART := 24.0 # metres from the cart that count as with the gang
const ALL_IN := 0.52 # and on the way of the other crew's cart: by then everybody goes for it, with whoever is there
const LATE := 0.72 # this near home there is no more waiting for anyone
# Crew 0 sides; crew 1 is the same turned around. `wing` is the side of the smaller group, 1 or -1 along z.
const STREET := Vector3(-18.2, 0, 8.6) # beside the gate, out of sight of the hall
const LANE := Vector3(-14, 0, 18) # behind the hall
const BACK_LANE := Vector3(0, 0, 19.3)
const HALL := 16.0 # metres round the point of a map of free ground that count as the hall does

var crew := 0
var bots: RefCounted # bots.gd
var ken := Ken.new()
var level: RefCounted = Level.of(Level.USUAL)

var _round := -1
var _playing := false
var _mode := GO
var _since := 0 # tick of the last change of mode
var _wing := 1.0
var _perch := 0 # where the shooter stands this time
var _rally := Vector3.INF
var _rally_until := 0
var _tick := 0
var _still := 0 # orders in a row in which the enemy's cart did not move
var _mates: Array[Player] = [] # alive, people too
var _foes_up := 0 # how many of them are alive
var _goes := 0 # attacks so far: each gets its own key, so that the ways in are given anew
var _apart := {} # id -> tick until which it waits for company before it goes in
var _off := {} # id -> a small step off the exact place, so that nobody stands twice in the same spot


func _init(number: int, of: RefCounted) -> void:
	crew = number
	bots = of


func new_ground() -> void:
	ken.clear()
	_rally = Vector3.INF
	_rally_until = 0
	_round = -1


func set_level(name: String) -> void:
	level = Level.of(name)


func orders(state: Dictionary, mine: Array[Player], tick: int) -> void:
	_tick = tick
	if state.round != _round:
		_round = state.round
		ken.clear()
		_go(true)
		_off.clear()
		_apart.clear()
		_still = 0
	if state.phase != RoundRules.Phase.PLAY:
		_playing = false
	_mates.clear()
	_foes_up = 0
	for p: Player in bots.session.players.values():
		if p.alive and p.crew == crew:
			_mates.append(p)
		elif p.alive:
			_foes_up += 1
	for p in mine:
		var b: Brain = bots.brains[p.id]
		b.ken = ken
		b.level = level
		b.holding = false
		b.radius = 0.8
		b.leash = 6.0
		b.roam = 0.0
		b.firm = false
		b.urgent = false
		b.eyes = []
		b.cart_at = state.cart_pos
		b.road = Vector3.INF
	match state.phase:
		RoundRules.Phase.VOTE:
			for i in mine.size():
				var b: Brain = bots.brains[mine[i].id]
				var side := -1.0 if i % 2 else 1.0
				b.send("vote")
				b.goal = _by_the_door(i) if MapData.terrain else _side(Vector3(-77.3, 0, side * (6.0 + (i / 2) * 0.9 - 0.9)))
				b.holding = true
				b.crew_job = "vote"
		RoundRules.Phase.PLAY:
			if not _playing:
				_playing = true
				_go(true)
			if state.holder < 0:
				_capture(state, mine)
			elif state.holder == crew:
				_haul(state, mine)
			else:
				_chase(state, mine)
		_:
			for p in mine:
				var b: Brain = bots.brains[p.id]
				b.send("over")
				b.goal = p.global_position
				b.holding = true
				b.crew_job = "wait"


# ---- small things

func _side(at: Vector3) -> Vector3:
	return at if crew == 0 else MapData.rotate_point(at)


## The same side of the map as seen from crew 0.
func _home(at: Vector3) -> Vector3:
	return _side(at)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _go(first := false) -> void:
	_mode = GO
	_since = _tick
	_wing = 1.0 if bots.rng.randf() < 0.5 else -1.0
	_perch = bots.rng.randi_range(0, 2)
	_goes += 1
	if not first:
		_off.clear()


func _gather() -> void:
	_mode = GATHER
	_since = _tick
	_rally_until = 0


func _step_off(p: Player, wide: float) -> Vector3:
	if not _off.has(p.id):
		_off[p.id] = Vector3.RIGHT.rotated(Vector3.UP, bots.rng.randf() * TAU) * bots.rng.randf_range(0.3, 1.0)
	return _off[p.id] * wide


func _near(at: Vector3, within: float) -> int:
	var n := 0
	for p in _mates:
		n += int(p.global_position.distance_to(at) <= within)
	return n


## A person of this crew fights there: bots never leave them to it, whatever the numbers say.
func _with_people(at: Vector3, within: float) -> bool:
	for p in _mates:
		if not bots.brains.has(p.id) and p.global_position.distance_to(at) <= within:
			return true
	return false


## The other crew has an ultimate going that lasts, everybody hears that: not now, it is over in a few seconds.
func _wait_out() -> bool:
	if level.wits < 0.7 or _tick - _since > 720:
		return false
	for p: Player in bots.session.players.values():
		if p.crew != crew and p.alive and p.kit.phase[Kit.ULTIMATE] == Phase.ACTIVE:
			return true
	return false


## Who does what: {front, flank, damage: [], support: []} of the living, the front line made up if Sunday is missing.
func _roles(mine: Array[Player]) -> Dictionary:
	var out := {"front": null, "flank": null, "damage": [], "support": []}
	for p in mine:
		if not p.alive:
			continue
		match p.hero.key:
			"sunday", "moda", "anka":
				if out.front: # two of them: the second fights beside the first
					out.damage.append(p)
				else:
					out.front = p
			"koshen", "reva", "bali":
				if out.flank: # two who go round: the second fights with the others
					out.damage.append(p)
				else:
					out.flank = p
			"merjensy", "morra", "mender": out.support.append(p)
			_: out.damage.append(p)
	return out


## The middle of those of them that are known of near `at`, INF if there are none.
func _their_middle(at: Vector3, within: float) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for s in ken.foes(_tick, 210):
		if s.at.distance_to(at) <= within:
			sum += s.at
			n += 1
	return sum / n if n else Vector3.INF


## Waiting for the start: just inside one of the base's doors.
func _by_the_door(i: int) -> Vector3:
	var doors := MapData.doors().filter(func(d: Dictionary) -> bool: return d.crew == crew)
	var d: Dictionary = doors[i % doors.size()]
	return (d.pose as Transform3D) * Vector3((i / 2) * 1.6 - 1.2, 0, 2.2)


# ---- the middle

## A place the bake found for this side of the map: `what` for the wing.
func _found(what: String, wing: float) -> Variant:
	return MapData.terrain.tactics[what][0 if wing < 0.0 else 1]


func _sides(places: PackedVector3Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in places:
		out.append(_side(p))
	return out


func _in_hall(at: Vector3) -> bool:
	if MapData.terrain:
		return Vector2(at.x, at.z).length() < HALL and absf(at.y) < 4.0
	return absf(at.x) < 15.5 and absf(at.z) < 16.5


func _capture(state: Dictionary, mine: Array[Player]) -> void:
	var theirs: bool = state.capture_crew == 1 - crew
	var last: bool = theirs and state.capture > 0.62 or state.time_left < 40.0
	var inside := 0
	var on_point := 0
	for p in _mates:
		inside += int(_in_hall(p.global_position))
		on_point += int(MapData.on_point(p.global_position) if MapData.terrain else absf(p.global_position.x) <= Tuning.POINT_REACH and absf(p.global_position.z) <= Tuning.POINT_REACH)
	var there := 0
	for s in ken.foes(_tick, 600): # whoever was seen in there is still taken to be there
		there += int(_in_hall(s.at) if MapData.terrain else absf(s.at.x) < 17.0 and absf(s.at.z) < 17.0)
	if theirs and state.capture > 0.02:
		there = maxi(there, 1)
	var ready := 0 # those at the street corner or in the hall already
	for p in _mates:
		ready += int(_flat(p.global_position, _corner(p)) < 8.0 or _in_hall(p.global_position))
	var age := _tick - _since
	if _mode == GO:
		if age > 200 and not last and not _with_people(Vector3.ZERO, 17.0) and inside < 4 and inside <= there - _patience():
			_gather()
	elif last or _with_people(Vector3.ZERO, 17.0) or not _wait_out() and (ready >= mini(_mates.size(), 4) and _mates.size() >= mini(4, _foes_up + 1) or ready >= 3 and ready >= there or age > (600 if level.team > 0.5 else 300)):
		_go()

	var r := _roles(mine)
	var threat := _their_middle(Vector3.ZERO, 26.0)
	var gate := _side(Vector3(15.5, 0, 0))
	var doors: Array[Vector3] = [gate, _side(Vector3(13.6, 0, 11.4)), _side(Vector3(13.6, 0, -11.4))]
	var way_out: Array[Vector3] = [_side(Vector3(-15, 0, 0)), _side(Vector3(-14, 0, _wing * -11.4))]
	if MapData.terrain:
		doors = _sides(PackedVector3Array(MapData.terrain.tactics.doors))
		way_out = [_side(_found("way_in", -1.0)[1]), _side(_found("way_in", 1.0)[1])]
	if _mode == GATHER:
		for p in mine:
			var b: Brain = bots.brains[p.id]
			if p.alive and _in_hall(p.global_position) and p.hero.key == "ines" and p.global_position.y > 2.0:
				b.send("perch") # up there one can stay
			elif p.slot / 2 % 2: # some by the arcade, some by the street beside it
				b.send("gather%d" % _goes, _ahead_of(p, [_street(-_wing)] as Array[Vector3]))
			else:
				b.send("gather%d" % _goes)
			b.goal = _corner(p) + _step_off(p, 2.0)
			b.holding = true
			b.roam = 1.6
			b.leash = 7.0
			b.crew_job = "gather"
			b.eyes = way_out
		return

	var held: bool = state.capture_crew == crew or on_point > 0 and there == 0
	var plus := func(p: Player, job: String, at: Vector3, leash: float, roam: float, stops: Array[Vector3] = []) -> void:
		var b: Brain = bots.brains[p.id]
		b.send("%s%d" % [job, _goes], _ahead_of(p, stops))
		b.goal = bots.session.cart.outside(at, 0.6, _tick)
		b.leash = leash
		b.roam = roam
		b.holding = true
		b.urgent = last
		b.eyes = doors
		b.crew_job = job
	var main_way: Array[Vector3] = [_side(Vector3(-17.2, 0, 0))]
	var wing_way: Array[Vector3] = [_side(Vector3(-17, 0, 11.4 * _wing)), _side(Vector3(-13.4, 0, 11.4 * _wing))]
	if MapData.terrain:
		main_way = _sides(_found("way_in", -_wing))
		wing_way = _sides(_found("way_in", _wing))
	if age < 300: # from the base by another street than the rest
		wing_way.push_front(_street(_wing))
	var toward := Vector3(1.0 if crew == 0 else -1.0, 0, 0) if threat == Vector3.INF else Vector3(threat.x, 0, threat.z).normalized()
	var point := Vector3(0, MapData.point_y(), 0)

	# somebody is always meant to stand on the point: the front line and those who heal
	var standing := 0
	if r.front:
		plus.call(r.front, "point", point + toward * 3.4 + toward.cross(Vector3.UP) * -1.2 * _wing, 8.0, 1.6, main_way)
		standing += 1
	for i in r.support.size():
		var p: Player = r.support[i]
		var across := toward.cross(Vector3.UP) * (3.1 if i == 0 else -3.1)
		var at := point - toward * (3.0 if r.front else 2.4) + across
		plus.call(p, "point", at, 5.0, 1.6, main_way if i == 0 else wing_way)
		standing += 1
	for i in r.damage.size():
		var p: Player = r.damage[i]
		var at: Vector3
		var stops := wing_way
		match (_perch + i) % 3:
			0:
				at = _side(Vector3(-7.4, MapData.ROOFTOP_H, 12.0 * _wing))
				stops = [_side(Vector3(-17.2, 0, 0))]
			1:
				at = _side(Vector3(-8.4, 0, 9.2 * _wing))
			_:
				at = _side(Vector3(-6.4, 0.3, -5.6 * _wing))
				stops = main_way
		if MapData.terrain:
			var perch: Array = _found("perch", _wing)
			at = _side(perch[(_perch + i) % 3])
			stops = main_way if (_perch + i) % 3 == 2 else wing_way
		if standing == 0 or last:
			at = point - toward * 3.4
		plus.call(p, "guard" if held else "wing", at, 7.0, 2.2, stops)
		if standing == 0:
			(bots.brains[p.id] as Brain).firm = true
		standing += int(standing == 0 or last)
	if r.flank:
		var p: Player = r.flank
		if standing == 0 or last and theirs:
			plus.call(p, "point", point - toward * 2.8, 7.0, 1.4, wing_way)
		elif held and there == 0:
			plus.call(p, "guard", _side(_found("guard", _wing) if MapData.terrain else Vector3(3.4, 0, 10.6 * _wing)), 9.0, 2.2, wing_way)
		elif MapData.terrain:
			plus.call(p, "flank", _side(_found("flank_to", _wing)), 13.0, 2.0, _sides(_found("flank", _wing)))
		else: # behind the hall and in by their back door
			plus.call(p, "flank", _side(Vector3(8.6, 0, 9.2 * _wing)), 13.0, 2.0,
					[_side(Vector3(LANE.x, 0, LANE.z * _wing)), _side(Vector3(BACK_LANE.x, 0, BACK_LANE.z * _wing)), _side(Vector3(9.1, 0, 14.4 * _wing))] as Array[Vector3])
	if not last and level.team > 0.5:
		for p in mine:
			if _on_its_own(p, there):
				var b: Brain = bots.brains[p.id]
				b.send("apart%d" % _goes)
				b.goal = _corner(p) + _step_off(p, 1.5)
				b.leash = 5.0
				b.roam = 1.6
				b.firm = false
				b.crew_job = "gather"
				if not MapData.terrain:
					way_out[1] = _side(Vector3(-14, 0, signf(b.goal.z) * (11.4 if crew == 0 else -11.4)))
				b.eyes = way_out
	# the last one on it stays on it
	if on_point == 1 and there < 3:
		for p in mine:
			if p.alive and MapData.on_point(p.global_position):
				(bots.brains[p.id] as Brain).firm = true


## Where to meet before going in: from inside the nearest corner of the street, else the one on this attack's side.
func _corner(p: Player) -> Vector3:
	if MapData.terrain:
		var side := -_wing
		if _in_hall(p.global_position):
			side = 1.0 if _flat(p.global_position, _side(_found("gather", 1.0))) < _flat(p.global_position, _side(_found("gather", -1.0))) else -1.0
		return _side(_found("gather", side))
	var z := _wing * -STREET.z
	if _in_hall(p.global_position):
		z = STREET.z if _home(p.global_position).z > 0.0 else -STREET.z
	return _side(Vector3(STREET.x, 0, z))


## Alone where three of them are, or about to be the first to walk in on three: it steps out and waits for somebody,
## but not for ever.
func _on_its_own(p: Player, there: int) -> bool:
	if not p.alive or _mates.size() < 2 or _with_people(p.global_position, 18.0):
		return false
	var company := _near(p.global_position, 14.0) - 1
	if _apart.get(p.id, 0) > _tick:
		if company >= 2 or company >= 1 and there <= 3:
			_apart.erase(p.id)
			return false
		return true
	if company > 0 or _tick - _apart.get(p.id, -9999) < 180:
		return false
	var at := _home(p.global_position)
	var inside := _in_hall(p.global_position)
	var before := at.x > -27.0 and at.x < -15.0 # it
	if MapData.terrain:
		before = at.x < 0.0 and _flat(at, Vector3.ZERO) < HALL + 11.0
	if inside and ken.near(p.global_position, 21.0, _tick, 150) >= 3 or not inside and there >= 3 and before:
		_apart[p.id] = _tick + 330
		return true
	return false


## In the middle of the street between base and hall on that side: the canal or the rooftops.
func _street(side: float) -> Vector3:
	if MapData.terrain:
		return _side(_found("street", side))
	return _side(Vector3(-46, 0, -21) if side < 0.0 else Vector3(-40, 3, 19))


## Those of the stops that are not behind them already.
func _ahead_of(p: Player, stops: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := _home(p.global_position).x
	if MapData.terrain: # nearer to the middle
		var far := _flat(p.global_position, Vector3.ZERO)
		out.assign(stops.filter(func(s: Vector3) -> bool: return _flat(s, Vector3.ZERO) < far - 4.0))
		return out
	for s in stops:
		if _home(s).x > x + 4.0 or absf(_home(s).x) < 16.0 and absf(x) > 12.0 and x < 0.0:
			out.append(s)
	return out


## How many short they may be before they fall back.
func _patience() -> int:
	return 2 if level.team > 0.5 else 3


# ---- our cart

func _haul(state: Dictionary, mine: Array[Player]) -> void:
	var cart: Vector3 = state.cart_pos
	var forward := _forward(state)
	var right := forward.cross(Vector3.UP)
	var ahead := _along(state, 12.0)
	var r := _roles(mine)
	var foes := ken.near(cart, 22.0, _tick, 180)
	var threat := _their_middle(cart, 26.0)
	var danger := forward if threat == Vector3.INF else Vector3(threat.x - cart.x, 0, threat.z - cart.z).normalized()
	var close := _near(cart, NEAR_CART)
	var stopped: bool = not state.cart_moving
	var home: float = state.progress if state.path_crew == crew else 0.0
	var last: bool = home > LATE or state.steal > 0.05 or state.time_left < 25.0
	# too few of us left: back along the way, where the others come from, and then all together
	if _mode == GO:
		if _mates.size() < 5 and close <= foes - _patience() and not last and _tick - _since > 180 and not _with_people(cart, 18.0):
			_gather()
	elif last or _with_people(cart, 18.0) or close >= mini(3, _mates.size()) or foes == 0 or _tick - _since > 480:
		_go()
	var eyes: Array[Vector3] = [_along(state, 22.0), _along(state, -16.0), cart + right * 14.0, cart - right * 14.0]
	if _mode == GATHER:
		var back := _along(state, 15.0)
		for p in mine:
			var b: Brain = bots.brains[p.id]
			b.send("back%d" % _goes)
			b.goal = back + _step_off(p, 2.0)
			b.leash = 8.0
			b.roam = 1.6
			b.holding = true
			b.crew_job = "gather"
			b.eyes = [cart]
		return
	var job := func(p: Player, name: String, at: Vector3, leash: float, roam: float) -> void:
		var b: Brain = bots.brains[p.id]
		b.send(name)
		b.goal = at
		b.leash = leash
		b.roam = roam
		b.radius = 0.7
		b.road = ahead
		b.holding = true
		b.urgent = last
		b.eyes = eyes
		b.crew_job = name
	# at the cart: whoever heals, else the nearest. One is enough to roll it, two are safe.
	var at_cart: Array[Player] = []
	at_cart.assign(r.support)
	var rest: Array[Player] = []
	for p: Player in r.damage:
		rest.append(p)
	rest.sort_custom(func(a: Player, b: Player) -> bool: return _flat(a.global_position, cart) < _flat(b.global_position, cart))
	if r.flank:
		rest.append(r.flank)
	if r.front:
		rest.append(r.front)
	while at_cart.size() < 1 and rest:
		at_cart.append(rest.pop_front())
	if state.overtime: # a moment with nobody on it ends the round: everybody stays with it
		at_cart.append_array(rest)
		rest.clear()
	for i in at_cart.size():
		# the cart between them and the others, one at each side
		var off := -danger * 3.1 + danger.cross(Vector3.UP) * (1.2 if i == 0 else -1.2)
		if threat == Vector3.INF:
			off = right * (2.5 if i % 2 == 0 else -2.5) - forward * 0.8
		if state.overtime: # round its far side, and no further off than still counts
			off = (-danger * 3.0).rotated(Vector3.UP, (i % 5 - 2) * 0.8)
		job.call(at_cart[i], "escort", _beside(cart, off), 2.0 if state.overtime else 4.5, 0.0)
		(bots.brains[at_cart[i].id] as Brain).firm = i == 0 or state.overtime
	var fight: bool = foes > 0 and stopped
	for p in rest:
		if p == r.front: # before the others, where they come from
			var far := 5.0 if foes or at_cart.is_empty() else 7.0
			job.call(p, "ahead", _beside(cart, danger * (3.4 if fight else far)), 9.0, 1.2)
		elif p == r.flank:
			var door := _their_door(state)
			if threat != Vector3.INF and _flat(threat, cart) < 22.0:
				job.call(p, "ahead", _beside(cart, danger * 6.0 + right * 3.0), 12.0, 1.5)
			elif door != Vector3.INF: # beside the door they will come out of
				job.call(p, "ahead", door, 9.0, 2.0)
			else:
				job.call(p, "behind", _along(state, -9.0) + _step_off(p, 1.5), 11.0, 2.0)
		elif fight:
			job.call(p, "ahead", _beside(cart, -danger * 4.0 + _step_off(p, 1.5)), 9.0, 1.5)
		else:
			job.call(p, "ahead", _along(state, 9.0) + _step_off(p, 2.2), 8.0, 1.5)


## Just beside the tunnel door they are most likely to come out of ahead of the cart, INF if none matters now.
func _their_door(state: Dictionary) -> Vector3:
	if not state.enemy_tunnels_open:
		return Vector3.INF
	var ahead := _along(state, 9.0)
	var best := Vector3.INF
	var far := 13.0
	for room in 2:
		for d: Dictionary in MapData.room_doors(crew, room):
			var off := _flat(d.out, ahead)
			if off < far and absf(d.out.y - ahead.y) < 1.5:
				far = off
				best = d.out + (ahead - d.out).normalized() * 3.5
	return best


# ---- their cart

func _chase(state: Dictionary, mine: Array[Player]) -> void:
	var cart: Vector3 = state.cart_pos
	var forward := _forward(state)
	var ahead := _along(state, 12.0)
	_still = 0 if state.cart_moving else _still + 1
	var gang := _near(cart, NEAR_CART)
	var guards := ken.near(cart, 14.0, _tick, 400)
	if gang == 0:
		guards = maxi(guards, mini(_foes_up, 3)) # nobody has looked: reckon with some
	var on_it := _near(cart, Tuning.CART_REACH + 1.0)
	var progress: float = state.progress if state.path_crew == state.holder else 0.0
	var last: bool = progress > ALL_IN or state.time_left < 28.0 or state.steal > 0.1
	if _tick >= _rally_until:
		_rally_until = _tick + 90
		_rally = _find_rally(state, cart)
	var ready := 0
	for p in _mates:
		ready += int(_rally != Vector3.INF and _flat(p.global_position, _rally) < 8.0 or _flat(p.global_position, cart) < 20.0)
	var age := _tick - _since
	var need := clampi(guards, 3, 4) if level.team > 0.5 else 2
	if _mode == GO:
		if age > 200 and not last and gang <= guards - _patience() and not _with_people(cart, 18.0):
			_gather()
	elif last or _with_people(cart, 18.0) or guards <= 1 or ready >= need or ready >= 2 and _rally != Vector3.INF and _flat(cart, _rally) < 15.0 or ready >= 2 and ready >= _mates.size() and _mates.size() >= _foes_up or level.team <= 0.5 and age > 180 and ready >= 1:
		_go()
	var threat := _their_middle(cart, 20.0)
	var thief := _best_thief(mine, cart)
	var clear_now := guards == 0 and _foes_up <= 2 or ken.near(cart, 9.0, _tick, 120) == 0 and gang > 0
	var r := _roles(mine)
	var from := _crew_side(cart)
	var i := 0
	for p in mine:
		var b: Brain = bots.brains[p.id]
		b.road = ahead
		b.urgent = last
		b.holding = true
		b.eyes = [cart, ahead]
		if not p.alive:
			continue
		var far := _flat(p.global_position, cart)
		var past: Array[Vector3] = []
		if state.cart_moving and forward.dot(p.global_position - cart) < -5.0: # behind it: by another street to get before it
			var by := _pass_by(p, cart, forward)
			if by != Vector3.INF:
				past.append(by)
		# nobody goes in alone against three, unless there is no time left to wait
		var alone: bool = not last and guards >= 3 and level.team > 0.5 and far > 9.0 and _near(p.global_position, 14.0) < 2 and gang < 2
		if (_mode == GATHER or alone) and _rally != Vector3.INF and far > 5.0:
			b.send("gather%d" % _goes, past)
			b.goal = _rally + _step_off(p, 2.0)
			b.roam = 1.6
			b.leash = 7.0
			b.crew_job = "gather"
			continue
		b.crew_job = "stop" if state.overtime else "steal" # in overtime there is only getting them off it
		if clear_now or last or on_it < 2 and p == thief: # hands on it: that alone stops it
			b.send("steal%d" % _goes)
			b.goal = _beside(cart, _step_off(p, 1.0).normalized() * 3.0)
			b.leash = 6.0
			b.roam = 0.9
			b.firm = on_it <= 1 and far < Tuning.CART_REACH + 1.0
			i += 1
			continue
		if p == r.front:
			b.send("steal%d" % _goes)
			b.goal = _beside(cart, from * 3.0)
			b.leash = 9.0
			b.roam = 1.0
		elif p == r.flank: # from the other side than the rest
			b.crew_job = "cut off"
			b.send("flank%d" % _goes, past)
			b.goal = _beside(cart, -from * 6.0 + forward * 2.0)
			b.leash = 13.0
			b.roam = 1.5
		elif p in r.support:
			b.send("back up%d" % _goes)
			var lead: Vector3 = r.front.global_position if r.front and _flat(r.front.global_position, cart) < 14.0 else cart
			b.goal = _beside(lead if lead == cart else cart, from * 6.5 + _step_off(p, 1.2))
			b.leash = 8.0
			b.roam = 1.4
		else:
			b.crew_job = "cut off" if _still < 6 and far > 18.0 else "stop" if state.overtime else "steal"
			b.send("shoot%d" % _goes)
			b.goal = _along(state, 11.0) + _step_off(p, 1.6) if _still < 6 else _beside(cart, from * 9.0 + _step_off(p, 2.0))
			b.leash = 10.0
			b.roam = 1.6


## A place in the next street over, about level with where the cart will be, nearest to `p`. INF if there is none.
func _pass_by(p: Player, cart: Vector3, forward: Vector3) -> Vector3:
	var best := Vector3.INF
	var far := 60.0
	var lead := 4.0 + _flat(p.global_position, cart) / RUN * CART
	for i in bots.nav.point_count():
		var at: Vector3 = bots.nav.point(i)
		var to := at - cart
		var on := forward.dot(to)
		if on < lead or on > lead + 14.0 or (to - forward * on).length() < 9.0 or bots.nav.aside(i):
			continue
		var d := _flat(at, p.global_position)
		if d < far:
			far = d
			best = at
	return best


## From the cart to where most of us are.
func _crew_side(cart: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	for p in _mates:
		var d := p.global_position - cart
		d.y = 0
		if d.length() < 40.0 and d.length() > 0.5:
			sum += d.normalized() / maxf(4.0, d.length())
	return sum.normalized() if sum.length() > 0.01 else MapData.homeward(crew, cart)


## The one to put hands on the cart first: near, and healthy.
func _best_thief(mine: Array[Player], cart: Vector3) -> Player:
	var best: Player = null
	var score := INF
	for p in mine:
		if p.alive and not p.hero.key in ["sunday", "moda", "anka"]: # who go there anyway
			var s := _flat(p.global_position, cart) - p.health * 0.04
			if s < score:
				score = s
				best = p
	return best


## Where they meet before they go for the cart: ahead of it, out of its sight, not far for those on their way.
func _find_rally(state: Dictionary, cart: Vector3) -> Vector3:
	# where it will be once most of them are there: it does not wait
	var away := 0.0
	for p in _mates:
		away += minf(70.0, _flat(p.global_position, cart)) / _mates.size()
	var on := (away + 14.0) / RUN * CART if state.cart_moving else 0.0
	var then := _along(state, on)
	var ahead := _along(state, on + 16.0)
	var forward := _forward(state)
	var best := Vector3.INF
	var score := INF
	for i in bots.nav.point_count():
		var at: Vector3 = bots.nav.point(i)
		var d := at.distance_to(then)
		if d < 11.0 or d > 28.0 or bots.nav.aside(i):
			continue
		var s := _flat(at, ahead) * 0.3 - (4.0 if at == _rally else 0.0) + (14.0 if forward.dot(at - then) < -3.0 and state.cart_moving else 0.0)
		for p in _mates:
			s += minf(60.0, _flat(at, p.global_position)) / _mates.size()
		if s < score and bots.nav.blocked(then + Vector3(0, 1.6, 0), at + Vector3(0, 1.4, 0)):
			score = s
			best = at
	return best


# ---- the cart and its way

func _forward(state: Dictionary) -> Vector3:
	var forward: Vector3 = -(state.cart_xform as Transform3D).basis.z
	if state.path_crew != state.holder:
		forward = -forward # a stolen cart first rolls back to the point
	return Vector3(forward.x, 0, forward.z).normalized()


## Where a bot can stand `offset` from the cart without a wall between them, never in the cart itself.
## If there is no room, on the other side of it or at one of its ends.
func _beside(cart: Vector3, offset: Vector3) -> Vector3:
	var eye := Vector3(0, 0.9, 0)
	for turn: Vector2 in [Vector2(1, 0), Vector2(0.7, 0), Vector2(1, 0.7), Vector2(1, -0.7), Vector2(0.85, PI), Vector2(1, PI / 2), Vector2(1, -PI / 2)]:
		var at: Vector3 = bots.session.cart.outside(cart + offset.rotated(Vector3.UP, turn.y) * turn.x, 0.5, _tick)
		if MapData.terrain:
			var cell := MapData.terrain.cell_at(at, 3.0, 3.0)
			if cell < 0:
				continue
			at.y = MapData.terrain.cell_y(cell)
		if bots.nav.blocked(cart + eye, at + eye):
			continue
		var query := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at + Vector3(0, -2.2, 0), 1)
		var floor_hit: Dictionary = bots.nav.space.intersect_ray(query)
		if floor_hit:
			return floor_hit.position
	return cart


## The floor point `metres` further along the way the cart is going (negative: behind it).
func _along(state: Dictionary, metres: float) -> Vector3:
	var holder: int = state.holder
	var owner: int = state.path_crew
	var path := MapData.route_path(owner, state.my_route if owner == crew else state.enemy_route)
	var s: float = state.progress * MapData.path_length(path)
	if owner == holder:
		return MapData.path_point(path, clampf(s + metres, 0.0, MapData.path_length(path)))
	s -= metres
	if s >= 0.0:
		return MapData.path_point(path, minf(s, MapData.path_length(path)))
	var next := MapData.route_path(holder, state.my_route if holder == crew else state.enemy_route)
	return MapData.path_point(next, -s)
