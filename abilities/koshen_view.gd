extends Node3D
## Draws what Koshen puts in the world, and plays its sounds: holes and the knock, the cracking floor,
## thrown rubble, the ripples his crew hears, anyone held, and for him the markers while he aims.
## Made once by things_view.gd. Single moments are in vfx/book_koshen.gd.

const Feel := preload("res://ui/feel.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Things := preload("res://abilities/things.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Draw := preload("res://vfx/kit.gd")
const Stones := preload("res://vfx/stones.gd")
const Aim := preload("res://abilities/aim.gd")
const Lob := preload("res://abilities/lob.gd")
const Dig := preload("res://abilities/koshen_dig.gd")
const CaveIn := preload("res://abilities/koshen_cavein.gd")
const Rubble := preload("res://abilities/koshen_rubble.gd")
const Shape := preload("res://abilities/shape.gd")
const Player := preload("res://player/player.gd")

const BAD := Color("ff3b30") # where it cannot go
const KNOCK_AFTER := 12 # ticks after somebody drops in: 0.4 s before they are out

var view: Node3D # things_view.gd

var _holes := {} # Thing -> [Stones, {}, {}]
var _caves := {} # Thing -> [Stones, {}, {}]
var _rocks := [] # {slot, born, from, way, start, node, own, stopped_at}
var _knocks := [] # [at, tick, done]
var _ripples := {} # key -> true
var _held := {} # player slot -> [Stones, seconds]
var _marker: Draw.Piece # exit hole while aiming
var _circle: Draw.Piece # cave-in while aiming
var _was_under := {} # player slot -> whether
var _under := false # one's own self
var _shaking := false
var _pinged := false


func _ready() -> void:
	Session.told.connect(_on_told)


func _now() -> float:
	return view.now()


## The time the others are drawn at.
func _their_now() -> float:
	return Session.client.view_tick if Session.client else _now()


func _process(dt: float) -> void:
	var at := _now()
	_draw_things(at)
	_draw_rocks()
	_draw_knocks()
	_draw_ripples()
	_draw_held(dt)
	_watch_under()
	_draw_aim(at)
	_feel(at)


func _sound(name: String, at: Vector3, db := 0.0) -> void:
	view._sound(name, at, db)


# ---- holes and the cracking floor

func _draw_things(at: float) -> void:
	var there := {}
	for t: Things.Thing in Session.things.all:
		if t.ability is Dig:
			there[t] = true
			if not _holes.has(t):
				_holes[t] = _make_hole(t)
			_draw_hole(t, _holes[t], at)
		elif t.ability is CaveIn:
			there[t] = true
			if not _caves.has(t):
				_caves[t] = _make_cave(t)
			_draw_cave(t, _caves[t], at)
	for book: Dictionary in [_holes, _caves]:
		for t: Things.Thing in book.keys():
			if not there.has(t):
				for piece: Variant in book[t][1].values():
					if piece is Draw.Piece:
						piece.let_go(Vfx.stage.clock, 0.4)
				book[t][0].queue_free()
				book.erase(t)


func _make_hole(t: Things.Thing) -> Array:
	var stones := Stones.new(13, 0.16, 0.42, 1 + absi(int(t.pos.x * 7.0 + t.pos.z * 3.0)) % 50)
	stones.position = t.pos
	add_child(stones)
	return [stones, {"next": 0.0}, {}]


func _draw_hole(t: Things.Thing, drawn: Array, at: float) -> void:
	var stones: Stones = drawn[0]
	var parts: Dictionary = drawn[1]
	stones.position = t.pos
	stones.visible = at < t.gone and not (t.gone < t.lands)
	var stage: Draw = Vfx.stage
	if not stones.visible:
		if parts.get("pit"):
			parts.pit.let_go(stage.clock, 0.4)
			parts.pit = null
		return
	var crew: Color = view._color(t.crew)
	var opening := clampf(1.0 - (t.lands - at) / 54.0, 0.0, 1.0)
	var open := at >= t.lands
	_once(drawn, "dig_scrape", t, at < t.lands, {"seconds": maxf(0.1, (t.lands - at) / 60.0)})
	_once(drawn, "hole_open", t, open and at < t.lands + 30)
	if not open and stage.clock > parts.next:
		parts.next = stage.clock + 0.11
		Vfx.play("dig_claw", t.pos, {"share": opening})
	if open and not parts.get("pit"):
		parts.pit = stage.mark(Draw.PIT, t.pos, 0.95, 0.0, {"tint": Ink.KOSHEN, "crew": crew})
		parts.rim = stage.mark(Draw.AREA, t.pos, 1.25, 0.0, {"tint": Ink.KOSHEN, "crew": crew, "fill": -1.0})
	# slabs prised up round the edge: they jump while it is clawed open, then lie
	for i in stones.sizes.size():
		var a := i * TAU / stones.sizes.size() + 0.3 * sin(i * 5.0)
		var hop := 0.0 if open else 0.30 * opening * absf(sin(at * 0.45 + i * 1.9))
		var out := lerpf(0.35, 0.98, opening) + 0.10 * sin(i * 3.7)
		stones.put(i, Vector3(cos(a) * out, stones.sizes[i] * 0.16 + hop, sin(a) * out), clampf(opening * 1.6 - (i % 4) * 0.15, 0.0, 1.0))
	# what is down there breathes out: violet flecks and slow dust
	if open and stage.clock > parts.next:
		parts.next = stage.clock + 0.16
		var a := randf() * TAU
		var from := t.pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.1, 0.6)
		stage.bit(Draw.SHARD, from, Vector3(0, randf_range(0.7, 1.5), 0), Vector2(0.09, 0.02), 1.1, Ink.KOSHEN, 0.6, {"spin": 1.6})
		if randf() < 0.3:
			stage.bit(Draw.PUFF, from, Vector3(0, 0.5, 0), Vector2(0.15, 0.6), 1.2, Color("4a4560"), 0.0, {"spin": 0.3})


## The first time `when` holds: the moment and its sound.
func _once(drawn: Array, name: String, t: Things.Thing, when: bool, more := {}) -> void:
	if when and not drawn[2].has(name):
		drawn[2][name] = true
		_sound(name, t.pos + Vector3(0, 0.5, 0))
		more.side = view._color(t.crew)
		Vfx.play(name, t.pos, more)


func _make_cave(t: Things.Thing) -> Array:
	var stones := Stones.new(34, 0.30, 0.85, 1 + absi(int(t.pos.x * 5.0 + t.pos.z * 11.0)) % 50)
	stones.position = t.pos
	add_child(stones)
	return [stones, {"next": 0.0}, {}]


func _draw_cave(t: Things.Thing, drawn: Array, at: float) -> void:
	var stones: Stones = drawn[0]
	var parts: Dictionary = drawn[1]
	var stage: Draw = Vfx.stage
	stones.position = t.pos
	stones.visible = at < t.gone and not (t.gone < t.lands)
	if not stones.visible:
		for key: String in ["area", "cracks", "pit"]:
			if parts.get(key):
				parts[key].let_go(stage.clock, 0.5)
				parts[key] = null
		return
	var r: float = t.ability.radius
	var crew: Color = view._color(t.crew)
	var rumbling := at < t.lands
	var f := clampf(1.0 - (t.lands - at) / 120.0, 0.0, 1.0)
	_once(drawn, "cave_rumble", t, rumbling, {"size": r})
	_once(drawn, "cave_drop", t, not rumbling and at < t.lands + 30, {"size": r})
	if rumbling and not parts.get("area"):
		parts.area = stage.mark(Draw.AREA, t.pos, r, 0.0, {"tint": Ink.KOSHEN, "crew": crew})
		parts.cracks = stage.mark(Draw.CRACKS, t.pos, r, 0.0, {"tint": Ink.KOSHEN})
	if rumbling:
		parts.area.put("fill", f)
		parts.cracks.put("fill", 0.15 + 0.9 * f)
		if stage.clock > parts.next:
			parts.next = stage.clock + lerpf(0.10, 0.045, f)
			var a := randf() * TAU
			var d := sqrt(randf()) * r * minf(1.0, 0.3 + f)
			Vfx.play("cave_jump", t.pos + Vector3(cos(a) * d, 0.05, sin(a) * d), {"share": f})
	elif parts.get("area"):
		parts.area.let_go(stage.clock, 0.15)
		parts.area = null
	if not rumbling and not parts.get("pit"):
		parts.pit = stage.mark(Draw.PIT, t.pos, r * 0.98, 0.0, {"tint": Ink.KOSHEN, "crew": crew})
	# slabs of the floor: shaken loose, then flung up and fallen crooked
	var since := (at - t.lands) / 60.0
	for i in stones.sizes.size():
		var a := i * 2.399963
		var d := sqrt((i + 0.5) / stones.sizes.size()) * (r - 0.35)
		var up := 0.20 * f * absf(sin(at * 0.7 + i * 2.3)) - 0.10 if rumbling else maxf(0.0, (2.2 + 1.4 * sin(i * 1.7)) * since - 6.0 * since * since) - 0.06
		var share := clampf((f - 0.25) * 2.0, 0.0, 1.0) if rumbling else 1.0
		stones.put(i, Vector3(cos(a) * d, up, sin(a) * d), share, Basis(Vector3(cos(a * 3.0), 0, sin(a * 3.0)), minf(since, 0.35) * 5.0 if not rumbling else 0.0))


# ---- rubble in the air

func _on_told(kind: String, data: Array) -> void:
	match kind:
		"rubble":
			var own: bool = Session.local != null and data[0] == Session.local.slot
			var p: Player = Session.by_slot(data[0])
			var crew: Color = view._color(p.crew if p else 0)
			var node := Stones.new(4, 0.16, 0.34, 3 + int(data[1]) % 9)
			node.sizes[0] = 0.40
			node.visible = false
			for i in 4:
				node.put(i, Vector3(sin(i * 2.2), cos(i * 1.7), sin(i * 4.1 + 1.0)) * 0.13 * float(i > 0))
			add_child(node)
			var a: Ability = p.hero.abilities[Kit.ALT] if p else null
			_rocks.append({slot = data[0], born = data[1], from = data[2], way = data[3], start = data[4], own = own, node = node, side = crew, was = Vector3.INF,
					speed = a.speed if a else 30.0, gravity = a.gravity if a else 15.0,
					reach = a.reach if a else 30.0, end = Vector3.INF, end_at = 0.0})
			_sound("rubble_throw", data[2])
			if not own:
				Vfx.play("rubble_throw", data[2], {"way": data[3], "side": crew})
			else:
				Vfx.play("rubble_throw", data[2] + p.camera.global_basis * Vector3(-0.3, -0.25, -0.5), {"way": data[3], "side": crew, "own": true})
		"rubble_end":
			for r: Dictionary in _rocks:
				if r.slot == data[0] and r.born == data[1]:
					r.end = data[2]
					r.end_at = Time.get_ticks_msec() * 0.001 + 0.5 # not waiting for one it never reaches
		"knock":
			_knocks.append([data[0], data[1], false])


func _draw_rocks() -> void:
	var keep := []
	for r: Dictionary in _rocks:
		var age: float = (_now() if r.own else _their_now()) - r.start
		var at := Lob.at(r.from, r.way, r.speed, r.gravity, maxf(0.0, age))
		var done: bool = at.distance_to(r.from) > r.reach or age > 240.0
		if not done and age > 0.0:
			var was := Lob.at(r.from, r.way, r.speed, r.gravity, maxf(0.0, age - 1.0))
			var stop := Lob.wall(get_world_3d().direct_space_state, was, at)
			if stop != at:
				at = stop
				done = true
			var cart: float = Session.cart.blocks(was, at, _now())
			if cart >= 0.0:
				at = was.move_toward(at, cart)
				done = true
			for t in Session.things.walls(int(_now())):
				if Shape.cross_bell(was, at, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0:
					done = true
			var thrower: Node = Session.by_slot(r.slot)
			var screen: float = Session.things.screen(thrower.crew, was, at, int(_now()), _now())[0] if thrower else INF
			if screen < INF:
				at = was.move_toward(at, screen)
				done = true
			var taken: Array = Aim.drawn_magnet(thrower.crew, was, at, 0.15) if thrower else [INF]
			if taken[0] < INF: # into the hammer that takes it
				at = taken[1]
				done = true
		if r.end != Vector3.INF: # the server said where it ended: stop when it gets there
			var whole: float = r.from.distance_to(r.end)
			if Vector2(at.x - r.from.x, at.z - r.from.z).length() >= Vector2(r.end.x - r.from.x, r.end.z - r.from.z).length() - 0.1 \
					or whole < 0.5 or Time.get_ticks_msec() * 0.001 > r.end_at:
				at = r.end
				done = true
		var node: Node3D = r.node
		node.visible = age >= 0.0 and at.distance_to(r.from) > 0.6 # not in the thrower's face
		var way: Vector3 = (at - r.was).normalized() if r.was != Vector3.INF and r.was != at else r.way
		if node.visible:
			node.position = at
			node.basis = Basis.from_euler(Vector3(age * 0.24, age * 0.17, age * 0.05))
			if r.was != Vector3.INF: # a tail in the crew's colour, dust and grit shaken off
				var stage: Draw = Vfx.stage
				stage.cord(at - way * minf(2.2, at.distance_to(r.from)), at, Vector2(0.03, 0.34), r.side, 0.1, Draw.TORN)
				if randf() < 0.5:
					stage.bit(Draw.PUFF, at, way * 1.5, Vector2(0.14, 0.46), 0.4, Ink.DUST, 0.0, {"drag": 3.0, "spin": 0.5})
				if randf() < 0.25:
					stage.chunk(at, way * 8.0, randf_range(0.04, 0.09), 0.7, Ink.STONE, at.y - 2.0)
			r.was = at
		if done:
			Vfx.play("rubble_hit", at, {"way": way, "side": r.side})
			_sound("rubble_hit", at, -4.0)
			node.queue_free()
		else:
			keep.append(r)
	_rocks = keep


## Somebody is about to come out: a knock and a puff of dust at the other end.
func _draw_knocks() -> void:
	var now := _their_now()
	for k: Array in _knocks:
		if not k[2] and now >= k[1] + KNOCK_AFTER:
			k[2] = true
			var at: Vector3 = k[0]
			Vfx.play("hole_knock", at)
			_sound("hole_knock", at + Vector3(0, 0.5, 0), 3.0)
	_knocks = _knocks.filter(func(k: Array) -> bool: return not k[2] and now < k[1] + 120)


# ---- what his crew hears

func _draw_ripples() -> void:
	var now := NetworkTime.tick
	var live := {}
	for s: Dictionary in Session.reveals.showing():
		var key := "%d %v" % [s.from, s.at]
		live[key] = true
		if not _ripples.has(key):
			_ripples[key] = true
			_sound("ripple", s.at, -6.0)
			Vfx.play("ripple", s.at)
		# seen through walls: rings spreading on the floor and a drop standing over the spot
		var f := clampf(float(now - s.from) / maxf(1.0, s.until - s.from), 0.0, 1.0)
		var stage: Draw = Vfx.stage
		var big := maxf(1.0, stage.eye().distance_to(s.at) / 14.0)
		stage.still(Draw.RING, s.at + Vector3(0, 0.1, 0), 0.8 + 1.7 * f, Ink.KOSHEN, 0.6, 0.0, 0.25 + 0.6 * f, true, Vector3.ZERO, 1.0, Draw.FLAT)
		stage.still(Draw.RING, s.at + Vector3(0, 0.1, 0), 0.3 + 1.0 * f, Ink.KOSHEN, 0.9, 0.5, 0.2 + 0.6 * f, true, Vector3.ZERO, 1.0, Draw.FLAT)
		stage.still(Draw.DROP, s.at + Vector3(0, 1.0 + 0.25 * (1.0 - (1.0 - f) ** 3), 0), 0.44 * big, Ink.KOSHEN, 0.9, 0.0, 0.7 * f, true, Vector3.UP, 1.4)
	for key: String in _ripples.keys():
		if not live.has(key):
			_ripples.erase(key)


# ---- held, aim, shake

## Rubble closed round the feet of anyone held.
func _draw_held(dt: float) -> void:
	var on := {}
	for p: Player in Session.players.values():
		if p.is_local or not p.track.alive:
			continue
		var what: int = p.track.act & Kit.ACT_WHAT
		# While they are busy with their hands the act byte cannot say "held": the stones stay as long
		# as they have not moved.
		var still: bool = _held.has(p.slot) and what != 0 and what != Kit.ACT_UNDER \
				and p.view.global_position.distance_to(_held[p.slot][0].position) < 0.3
		if what != Kit.ACT_HELD and not still:
			continue
		on[p.slot] = true
		if not _held.has(p.slot):
			var stones := Stones.new(11, 0.22, 0.48, 5 + p.slot)
			add_child(stones)
			_held[p.slot] = [stones, 0.0]
			Vfx.play("caught", p.view.global_position, {"side": Ink.of(p)})
		var heap: Stones = _held[p.slot][0]
		_held[p.slot][1] += dt
		heap.position = p.view.global_position
		var f: float = 1.0 - (1.0 - minf(1.0, _held[p.slot][1] / 0.16)) ** 2 # they snap shut and grind
		for i in 11:
			var a := i * TAU / 11.0
			var grind: float = 0.02 * sin(_held[p.slot][1] * 21.0 + i * 2.0)
			heap.put(i, Vector3(cos(a), 0, sin(a)) * (lerpf(1.2, 0.46, f) + grind) + Vector3(0, 0.10 + 0.17 * (i % 3) * f, 0), 1.0, Basis(Vector3.UP, -a))
	for slot: int in _held.keys():
		if not on.has(slot):
			for i in 6:
				var a := i * TAU / 6.0
				var out := Vector3(cos(a), 0, sin(a))
				Vfx.stage.chunk(_held[slot][0].position + out * 0.45 + Vector3(0, 0.25, 0), out * 2.0 + Vector3(0, 1.8, 0), 0.26, 0.9, Ink.STONE, _held[slot][0].position.y)
			_held[slot][0].queue_free()
			_held.erase(slot)


## Going down a hole and coming out, whoever does it.
func _watch_under() -> void:
	for p: Player in Session.players.values():
		var act: int = p.kit.act() if p.is_local else p.track.act
		var under := act & Kit.ACT_WHAT == Kit.ACT_UNDER
		if under != _was_under.get(p.slot, false):
			_was_under[p.slot] = under
			if p.alive:
				Vfx.play("hole_in" if under else "hole_out", p.view.global_position, {"side": Ink.of(p), "own": p.is_local})


## While he holds the key: where the exit or the cave-in would be, violet if it may, red if not.
func _draw_aim(_at: float) -> void:
	var exit := {}
	var cave := {}
	var me: Player = Session.local
	if me and me.alive:
		for slot: int in me.hero.used:
			var a: Ability = me.hero.abilities[slot]
			var aiming: bool = me.kit.held >> slot & 1 == 1 and me.kit.can_use(slot)
			if a is Dig:
				if aiming:
					var found := Dig.plan(me, me.look.x, me.look.y, Session.things)
					exit = {"at": found.exit, "ok": found.ok}
				elif me.kit.phase[slot] == Ability.Phase.WINDUP and me.kit.spot != Vector3.INF and not Session.things.of(me.slot, slot, me._tick):
					exit = {"at": me.kit.spot, "ok": true} # until the server's holes arrive
			elif a is CaveIn and aiming:
				cave = a.plan(me, me.look.x, me.look.y, Session.things)
	_marker = _show_marker(_marker, exit, 1.2)
	_circle = _show_marker(_circle, cave, 6.0)
	if exit: # it can be behind walls, or under the floor he stands on: also drawn on top of everything
		var stage: Draw = Vfx.stage
		var color := Ink.KOSHEN if exit.ok else BAD
		stage.still(Draw.RING, exit.at + Vector3(0, 0.12, 0), 2.1, color, 0.5, fmod(stage.clock * 0.2, 1.0), 0.0, true, Vector3.ZERO, 1.0, Draw.FLAT)
		stage.still(Draw.DROP, exit.at + Vector3(0, 1.1 + 0.12 * sin(stage.clock * 5.0), 0), 0.5, color, 0.9, 0.0, 0.0, true, Vector3.DOWN, 1.7)


func _show_marker(p: Draw.Piece, found: Dictionary, radius: float) -> Draw.Piece:
	if found.is_empty():
		if p:
			p.let_go(Vfx.stage.clock, 0.08)
		return null
	if p == null:
		p = Vfx.stage.mark(Draw.AREA, found.at, radius, 0.0, {"tint": Ink.KOSHEN, "crew": Ink.KOSHEN})
	p.at(Draw.flat(found.at, radius))
	p.put("tint", Ink.KOSHEN if found.ok else BAD)
	p.put("crew", Ink.KOSHEN if found.ok else BAD)
	return p


## Inside a rumbling circle the screen and the controller shake. Going through a hole sounds at both ends.
func _feel(at: float) -> void:
	var me: Player = Session.local
	if not me:
		return
	# one ping when somebody starts listening for you; the hud shows the ear while it lasts
	var listened: bool = Session.reveals.heard()
	if listened and not _pinged:
		Vfx.play("listen_ping", me.global_position)
		_sound("listen_ping", me.global_position)
	_pinged = listened
	var under := me.kit.under > 0
	if under != _under:
		_under = under
		_sound("hole_in" if under else "hole_out", me.global_position)
	var shake := 0.0
	for t: Things.Thing in Session.things.all:
		if t.ability is CaveIn and at >= t.born and at < t.lands + 18 and at < t.gone and me.alive \
				and t.ability.inside(me.global_position, t.pos):
			shake = maxf(shake, 0.35 + 0.65 * clampf(1.0 - (t.lands - at) / 120.0, 0.0, 1.0))
	shake *= Feel.shake
	if shake > 0.0:
		me.camera.h_offset = sin(at * 2.3) * 0.035 * shake
		me.camera.v_offset = sin(at * 3.1) * 0.035 * shake
		if not _shaking and Feel.vibration:
			for pad: int in Input.get_connected_joypads():
				Input.start_joy_vibration(pad, 0.35, 0.6, 2.2)
		_shaking = true
	elif _shaking:
		me.camera.h_offset = 0.0
		me.camera.v_offset = 0.0
		for pad: int in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad)
		_shaking = false
