extends Node3D
## What Sella has in the air: pods on their way out of her hand or down from the seed head, the big one out of
## her sling and the three it breaks into.
## Made once by things_view.gd. Standing things are in sella_view.gd, single moments in vfx/book_sella.gd.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Aim := preload("res://abilities/aim.gd")
const Lob := preload("res://abilities/lob.gd")
const Shape := preload("res://abilities/shape.gd")
const Gun := preload("res://player/gun.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Sling := preload("res://abilities/sella_sling.gd")
const Seed := preload("res://abilities/sella_seed.gd")
const Player := preload("res://player/player.gd")

const FLOWN := 0.8 # how big a pod is in the air
const RAINED := 1.15
const BIG := 1.75 # the one she slings
const MIDDLE := Vector3(0, 0.12, 0) # of a pod, from its foot
const JOINS := 9.0 # ticks in which a pod drawn from her hand joins the line it really flies

var view: Node3D # things_view.gd

var _pods := [] # {slot, born, from, way, speed, start, own, rain, node, off, end, end_at, met, normal, hidden,
	# size: how big it is drawn, big: the one she slings}


func _ready() -> void:
	Session.told.connect(_on_told)


func _now() -> float:
	return view.now()


## The time the others are drawn at.
func _their_now() -> float:
	return Session.client.view_tick if Session.client else _now()


func _process(_dt: float) -> void:
	_fly()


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


func _throw(data: Array) -> void:
	var p: Player = Session.by_slot(data[0])
	if not p:
		return
	var rain: bool = data[1] < 0
	var kind: int = data[6] if data.size() > 6 else Sling.SEED
	var big := kind == Sling.BIG
	var piece := kind == Sling.PIECE # out of the big one: only the server knows where that burst
	var mine: bool = Session.local != null and data[0] == Session.local.slot
	var own := mine and not rain and not piece
	var size := RAINED if rain else BIG if big else FLOWN
	var friend: bool = Session.local != null and Session.local.crew == p.crew
	var node := Figure.thing("sella", "res://art/sella_pod.glb", Desiri.FRIEND if friend else Desiri.ENEMY, false, p)
	node.scale = Vector3.ONE * size
	node.visible = false
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var from: Vector3 = data[2]
	# out of her hand, not out of her eye: it joins its true line within a moment
	var off := Vector3.ZERO
	var held := Transform3D(Basis.IDENTITY, Vector3.INF) # the very one in her own hand: its place, turn and size go on from there
	if not rain and not piece:
		if own:
			held = _let_go(p, big)
		if held.origin != Vector3.INF:
			off = held * MIDDLE - from
		elif own and p.camera:
			off = p.camera.global_basis * Vector3(0.22, -0.20, -0.45)
		elif p.view:
			var hand := _hand(p, big)
			off = hand - from if hand != Vector3.INF else p.view.global_basis * Vector3(0.25, -0.35, -0.3)
	_pods.append({slot = data[0], born = data[1], from = from, way = data[3], speed = data[5], start = float(data[4]), own = own, mine = mine, rain = rain,
			node = node, off = off, end = Vector3.INF, end_at = 0.0, met = "", normal = Vector3.UP, was = Vector3.INF, side = view._color(p.crew), hidden = false,
			size = size, big = big, piece = piece, radius = Sling.RADIUS if big else Pod.RADIUS, held = held})
	var at := from + off
	if rain:
		Vfx.play("sella_rain", at, {"way": data[3], "own": mine})
		view._heard("sella_rain_pod", at, data[0])
	elif big:
		Vfx.play("sella_sling", at, {"way": data[3], "own": own})
		view._heard("sella_sling_throw", at, data[0])
	elif not piece:
		Vfx.play("sella_toss", at, {"way": data[3], "own": own})
		if not own:
			view._heard("sella_pod_fly", at, data[0])


## Where what she throws is, as she is drawn: in her right hand, or at the end of her sling. INF without her figure.
func _hand(p: Player, big: bool) -> Vector3:
	var look: Node = p.view.find_child("ShowSella", true, false)
	return look.hand(big) if look else Vector3.INF


## What lies in her own hand, or in her sling, leaves it. INF where there is none, seen from outside.
func _let_go(p: Player, big: bool) -> Transform3D:
	var look: Node = p.view.find_child("ShowSella", true, false)
	return look.let_go(big) if look else Transform3D(Basis.IDENTITY, Vector3.INF)


func _fly() -> void:
	var keep := []
	for r: Dictionary in _pods:
		var age: float = (_now() if r.own else _their_now()) - r.start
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
				met = met or not r.rain and not r.piece and Aim.drawn_magnet(thrower.crew, was, line, r.radius)[0] < INF
				for q: Player in Session.players.values():
					if not r.piece and q.crew != thrower.crew and q.view.visible and Gun.body_hit(was, line, q.view.global_position, q.hero.body_radius + r.radius, q.hero.body_height) >= 0.0:
						met = true
			if met: # it waits, unseen, for the server to say what became of it
				r.hidden = true
				r.end_at = maxf(r.end_at, Time.get_ticks_msec() * 0.001 + 0.6)
		if r.end != Vector3.INF:
			var there: float = Vector2(r.end.x - r.from.x, r.end.z - r.from.z).length()
			var come: bool = Vector2(line.x - r.from.x, line.z - r.from.z).length() >= there - 0.15 or there < 0.6
			if come and (r.piece or absf(r.way.y) > 0.9): # what goes nearly straight up has yet to come down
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
				var k := smoothstep(0.0, JOINS, age)
				turned = Basis((r.held.basis.orthonormalized().get_rotation_quaternion() * turned.get_rotation_quaternion()).normalized())
				turned = turned.scaled_local((r.held.basis.get_scale() as Vector3).lerp(Vector3.ONE * r.size, k))
				node.transform = Transform3D(turned, at - turned * MIDDLE)
			else:
				node.position = at - MIDDLE * node.scale.x
				node.basis = turned.scaled_local(node.scale)
			if r.was != Vector3.INF:
				Vfx.play("sella_trail", at, {"from": r.was, "big": r.big})
			r.was = at
		keep.append(r)
	_pods = keep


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
	elif met == "sling":
		more.wide = Sling.WIDE
		Vfx.play("sella_sling_burst", at, more)
		view._heard("sella_sling_burst", at, slot)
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
