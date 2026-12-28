extends Node3D
## What Sella has in the air and what only her own screen shows: pods on their way out of her hand or down
## from the seed head, whoever is thrown off a mushroom, and where one would stand while she aims.
## Made once by things_view.gd. Standing things are in sella_view.gd, single moments in vfx/book_sella.gd.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Draw := preload("res://vfx/kit.gd")
const Look := preload("res://ui/look.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Aim := preload("res://abilities/aim.gd")
const Lob := preload("res://abilities/lob.gd")
const Shape := preload("res://abilities/shape.gd")
const Gun := preload("res://player/gun.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Player := preload("res://player/player.gd")

const FLOWN := 0.8 # how big a pod is in the air
const RAINED := 1.15
const MIDDLE := Vector3(0, 0.12, 0) # of a pod, from its foot
const JOINS := 9.0 # ticks in which a pod drawn from her hand joins the line it really flies

var view: Node3D # things_view.gd

var _pods := [] # {slot, born, from, way, speed, start, own, rain, node, off, end, end_at, met, normal, hidden,
	# first: when it left the hand, hops: how often it sprang off her mushroom, seen: the age it was last looked at,
	# told: what the server says of its hops}
var _rest := 0 # one's own, to see a new bounce
var _aim: Draw.Piece
var _own: Draw.Piece


func _ready() -> void:
	Session.told.connect(_on_told)


func _now() -> float:
	return view.now()


## The time the others are drawn at.
func _their_now() -> float:
	return Session.client.view_tick if Session.client else _now()


func _process(_dt: float) -> void:
	_fly()
	_watch_bounce()
	_draw_aim(_now())


func _on_told(kind: String, data: Array) -> void:
	match kind:
		"sella_pod":
			_throw(data)
		"sella_pod_end":
			for p: Dictionary in _pods:
				if p.slot == data[0] and p.born == data[1]:
					p.end = data[2]
					p.met = data[3]
					p.normal = data[4]
					p.end_at = Time.get_ticks_msec() * 0.001 + 0.4
					return
			_ended(data[0], data[2], data[3], data[4], data[1] < 0) # one never seen in the air
		"sella_pod_hop":
			for p: Dictionary in _pods:
				if p.slot == data[0] and p.born == data[1]:
					p.told.append(data)
		"sella_bounce":
			_bounced(data[0], data[2], Session.players.get(data[1]))


func _throw(data: Array) -> void:
	var p: Player = Session.by_slot(data[0])
	if not p:
		return
	var rain: bool = data[1] < 0
	var mine: bool = Session.local != null and data[0] == Session.local.slot
	var own := mine and not rain
	var friend: bool = Session.local != null and Session.local.crew == p.crew
	var node := Figure.thing("sella", "res://art/sella_pod.glb", Desiri.FRIEND if friend else Desiri.ENEMY)
	node.scale = Vector3.ONE * (RAINED if rain else FLOWN)
	node.visible = false
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var from: Vector3 = data[2]
	# out of her hand, not out of her eye: it joins its true line within a moment
	var off := Vector3.ZERO
	var held := Transform3D(Basis.IDENTITY, Vector3.INF) # the very one in her own hand: its place, turn and size go on from there
	if not rain:
		if own:
			held = _let_go(p)
		if held.origin != Vector3.INF:
			off = held * MIDDLE - from
		elif own and p.camera:
			off = p.camera.global_basis * Vector3(0.22, -0.20, -0.45)
		elif p.view:
			var hand := _hand(p)
			off = hand - from if hand != Vector3.INF else p.view.global_basis * Vector3(0.25, -0.35, -0.3)
	_pods.append({slot = data[0], born = data[1], from = from, way = data[3], speed = data[5], start = float(data[4]), own = own, mine = mine, rain = rain,
			node = node, off = off, end = Vector3.INF, end_at = 0.0, met = "", normal = Vector3.UP, was = Vector3.INF, side = view._color(p.crew), hidden = false,
			first = float(data[4]), hops = 0, seen = 0.0, told = [], held = held})
	var at := from + off
	if rain:
		Vfx.play("sella_rain", at, {"way": data[3], "own": mine})
		view._heard("sella_rain_pod", at, data[0])
	else:
		Vfx.play("sella_toss", at, {"way": data[3], "own": own})
		if not own:
			view._heard("sella_pod_fly", at, data[0])


## Where her right hand is, as she is drawn; INF without her figure.
func _hand(p: Player) -> Vector3:
	var look: Node = p.view.find_child("ShowSella", true, false)
	return look.hand() if look else Vector3.INF


## What lies in her own hand leaves it. INF where there is none, seen from outside.
func _let_go(p: Player) -> Transform3D:
	var look: Node = p.view.find_child("ShowSella", true, false)
	return look.let_go() if look else Transform3D(Basis.IDENTITY, Vector3.INF)


func _fly() -> void:
	var keep := []
	for r: Dictionary in _pods:
		var age: float = (_now() if r.own else _their_now()) - r.start
		if r.hidden and r.told.any(func(told: Array) -> bool: return told[6] > r.hops):
			r.hidden = false # this screen had it end at somebody; the server knows it went on
		if not r.rain and not r.hidden and age > 0.0:
			age = _spring(r, age)
		var line := Lob.at(r.from, r.way, r.speed, Pod.GRAVITY, maxf(0.0, age))
		var done: bool = age > 300.0 or line.distance_to(r.from) > Pod.REACH
		var node: Node3D = r.node
		if not done and not r.hidden and age > 0.0:
			var was := Lob.at(r.from, r.way, r.speed, Pod.GRAVITY, maxf(0.0, age - 1.0))
			var stop := Lob.wall(get_world_3d().direct_space_state, was, line)
			var cart: float = Session.cart.blocks(was, line, _now())
			var met := stop != line or cart >= 0.0
			for t in Session.things.walls(int(_now())):
				met = met or Shape.cross_bell(was, line, t.pos, t.ability.thing_radius, t.ability.thing_height) >= 0.0
			var thrower: Node = Session.by_slot(r.slot)
			if thrower:
				met = met or Session.things.screen(thrower.crew, was, line, int(_now()), _now())[0] < INF
				met = met or not r.rain and Aim.drawn_magnet(thrower.crew, was, line, Pod.RADIUS)[0] < INF
				for q: Player in Session.players.values():
					if q.crew != thrower.crew and q.view.visible and Gun.body_hit(was, line, q.view.global_position, q.hero.body_radius + Pod.RADIUS, q.hero.body_height) >= 0.0:
						met = true
			if met: # it waits, unseen, for the server to say what became of it
				r.hidden = true
				r.end_at = maxf(r.end_at, Time.get_ticks_msec() * 0.001 + 0.6)
		if r.end != Vector3.INF:
			var there: float = Vector2(r.end.x - r.from.x, r.end.z - r.from.z).length()
			var come: bool = Vector2(line.x - r.from.x, line.z - r.from.z).length() >= there - 0.15 or there < 0.6
			if come and r.hops > 0: # what goes nearly straight up has yet to come down
				come = line.distance_to(r.end) < 0.8 or Lob.way_at(r.way, r.speed, Pod.GRAVITY, age).y < 0.0 and line.y <= r.end.y
			if r.hidden or come or r.met == "magnet" \
					or Time.get_ticks_msec() * 0.001 > r.end_at:
				_ended(r.slot, r.end, r.met, r.normal, r.rain)
				done = true
		elif r.hidden and Time.get_ticks_msec() * 0.001 > r.end_at:
			done = true
		if done:
			node.queue_free()
			continue
		var at: Vector3 = line + r.off * clampf(1.0 - age / JOINS, 0.0, 1.0)
		node.visible = age >= 0.0 and not r.hidden and (not r.own or r.held.origin != Vector3.INF or at.distance_to(r.from) > 0.5)
		if node.visible:
			var turned := Basis.from_euler(Vector3(age * 0.11, age * 0.07, 0.0))
			if r.held.origin != Vector3.INF: # it grows as it goes: small in her hand, as big as everybody sees it once it is on its line
				var k := smoothstep(0.0, JOINS, r.start + age - r.first)
				turned = Basis((r.held.basis.orthonormalized().get_rotation_quaternion() * turned.get_rotation_quaternion()).normalized())
				turned = turned.scaled_local((r.held.basis.get_scale() as Vector3).lerp(Vector3.ONE * FLOWN, k))
				node.transform = Transform3D(turned, at - turned * MIDDLE)
			else:
				node.position = at - MIDDLE * node.scale.x
				node.basis = turned.scaled_local(node.scale)
			if r.was != Vector3.INF:
				Vfx.play("sella_trail", at, {"from": r.was})
			r.was = at
		keep.append(r)
	_pods = keep


## Off her own mushroom it flies on: seen here as the server works it out, at once and on every machine; what
## the server says of it counts where this machine saw none. Returns its age on the line it is on now.
func _spring(r: Dictionary, age: float) -> float:
	var thrower: Player = Session.by_slot(r.slot)
	while r.told:
		var data: Array = r.told[0]
		if data[6] > r.hops and age < r.first + data[5] - r.start:
			break # that is still to come
		r.told.pop_front()
		if data[6] > r.hops:
			age -= r.first + data[5] - r.start
			_fly_on(r, data[2], data[3], data[4], r.first + data[5])
			r.hops = data[6]
			_sprung(data[2], thrower)
			return maxf(0.0, age)
	if thrower and r.hops < Pod.HOPS and age > r.seen:
		var now := int(_now() if r.own else _their_now())
		while r.seen < age: # a tick at a time, as the server goes
			var next := minf(age, floorf(r.seen) + 1.0)
			var a := Lob.at(r.from, r.way, r.speed, Pod.GRAVITY, r.seen)
			var b := Lob.at(r.from, r.way, r.speed, Pod.GRAVITY, next)
			var off := Pod.cap(Session.things, thrower.crew, a, b, now)
			if off[0] < INF:
				# (the whole tick is the server's: it goes on from there with the next one)
				var when := ceilf(next)
				var at := a.move_toward(b, off[0])
				at.y = maxf(at.y, off[1].pos.y + Mushroom.TALL)
				var on := Pod.hop(Lob.way_at(r.way, r.speed, Pod.GRAVITY, when))
				_fly_on(r, at, on.normalized(), on.length(), r.start + when)
				r.hops += 1
				_sprung(at, thrower)
				return maxf(0.0, age - when)
			r.seen = next
	return age


func _fly_on(r: Dictionary, from: Vector3, way: Vector3, speed: float, start: float) -> void:
	r.from = from
	r.way = way
	r.speed = speed
	r.start = start
	r.seen = 0.0
	r.off = Vector3.ZERO


## The cap under `at` gives and throws the pod back up.
func _sprung(at: Vector3, by: Player) -> void:
	for t: RefCounted in Session.things.all:
		if by and t.ability is Mushroom and t.crew == by.crew and Vector2(t.pos.x - at.x, t.pos.z - at.z).length() < Mushroom.HALF + 0.4:
			if view._drawn.has(t):
				view._drawn[t][1].squash = _now()
			Vfx.play("sella_bounce", t.pos, {"side": view._color(by.crew), "own": false})
			view._heard("sella_bounce", t.pos + Vector3(0, 0.6, 0), by.slot)
			return


## The server has said how one's way ended. One that stuck is drawn as a Thing from here on.
func _ended(slot: int, at: Vector3, met: String, normal: Vector3, rain: bool) -> void:
	var p: Player = Session.by_slot(slot)
	var crew: Color = view._color(p.crew if p else 0)
	var mine: bool = Session.local != null and Session.local.slot == slot
	var floor_y: float = view.stage.floor_at(at + Vector3(0, 0.3, 0), 5.0).y
	var more := {"side": crew, "own": mine, "way": normal, "floor": floor_y}
	if rain:
		if met:
			more.wide = Seed.RAIN_WIDE
			Vfx.play("sella_pop", at + normal * 0.15, more)
			view._heard("sella_rain_pop", at + normal * 0.15, slot)
	elif met in ["player", "thing", "bell", "screen", "ring", "door"]:
		more.wide = Pod.NEAR_WIDE
		Vfx.play("sella_pop", at, more)
		if met == "player":
			Vfx.play("sella_hit", at, more)
			view._heard("sella_pod_hit", at, slot)
		else:
			view._heard("sella_pod_pop", at, slot)
	elif met == "kept" or met == "":
		Vfx.play("sella_wither", at, more)
		view._heard("sella_pod_wither", at, slot)


# ---- the mushroom

func _watch_bounce() -> void:
	var me: Player = Session.local
	if not me:
		return
	var rest: int = me.kit.bounce_rest
	if rest > _rest:
		for t: RefCounted in Session.things.all:
			if t.ability is Mushroom and Vector2(t.pos.x - me.global_position.x, t.pos.z - me.global_position.z).length() < Mushroom.HALF + 0.5 \
					and absf(t.pos.y - me.global_position.y) < 2.0:
				_bounced(t.id, t.pos, me)
				break
	_rest = rest


func _bounced(id: int, at: Vector3, p: Player) -> void:
	for t: RefCounted in Session.things.all:
		if t.id == id and view._drawn.has(t):
			view._drawn[t][1].squash = _now()
	var crew: Color = view._color(p.crew) if p else Color.WHITE
	Vfx.play("sella_bounce", at, {"side": crew, "own": p != null and p == Session.local})
	view._heard("sella_bounce", at + Vector3(0, 0.6, 0), p.slot if p else -1)


## While her key is held: where it would grow. And the own marker at once, before the server answers.
func _draw_aim(at: float) -> void:
	var aimed := Vector3.INF
	var thrown := Vector3.INF
	var fill := 0.0
	var me: Player = Session.local
	if me and me.alive and me.hero.key == "sella":
		var a: Ability = me.hero.abilities[Kit.ONE]
		if me.kit.held >> Kit.ONE & 1 and me.kit.can_use(Kit.ONE):
			var way := Basis.from_euler(Vector3(me.look.y, me.look.x, 0)) * Vector3.FORWARD
			aimed = Mushroom.aim(me, way, me._tick)
		elif me.kit.phase[Kit.ONE] == Ability.Phase.WINDUP and me.kit.spot != Vector3.INF:
			var there := false
			for t: RefCounted in Session.things.all:
				there = there or t.owner == me.slot and t.ability == a and t.gone > at and t.born > at - 40
			if not there:
				thrown = me.kit.spot
				fill = 1.0 - clampf(me.kit.left[Kit.ONE] / float(a.windup), 0.05, 1.0)
	_aim = _hold(_aim, aimed, Look.WHITE, 0.0)
	_own = _hold(_own, thrown, Look.BLUE, fill)


func _hold(p: Draw.Piece, at: Vector3, color: Color, fill: float) -> Draw.Piece:
	var stage: Draw = view.stage
	if at == Vector3.INF:
		if p:
			p.let_go(stage.clock, 0.08)
		return null
	if p == null:
		p = stage.mark(Draw.AREA, at, Mushroom.HALF + 0.1, 0.0, {"tint": Ink.SELLA, "crew": color})
	p.at(Draw.flat(at, Mushroom.HALF + 0.1))
	p.put("fill", fill)
	return p
