extends Node3D
## Draws Merjensy. The robot, both hands in her own view and the lanterns on her rack are merjensy_body.gd;
## here is everything that is not a part of her: the beam, the light over her while Every light comes and
## lasts, the lantern in flight, and the planted lamps themselves (thing_make and thing_draw, called by
## abilities/things_view.gd). show_act() is told what the player does (Kit.act) and when it is now.
##   a planted lamp   Shape (the lantern), beside Light, LightRim, Warning, WarningRim (vfx/lamp.gd),
##                    WarningMark, HealthBack and HealthBar

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Parts := preload("res://abilities/parts.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Overload := preload("res://abilities/merjensy_overload.gd")
const Ground := preload("res://abilities/ground.gd")
const Gun := preload("res://player/gun.gd")
const Aim := preload("res://abilities/aim.gd")
const Things := preload("res://abilities/things.gd")
const Look := preload("res://ui/look.gd")
const Body := preload("res://heroes/merjensy_body.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Show := preload("res://vfx/show_merjensy.gd")
const Glow := preload("res://vfx/lamp.gd")

const TALL := 2.1 # a lantern opens to this many times its size when it is planted: 0.7 m
const HELD := 0.2 # of its flight a lantern of one's own is still seen in the hand: 0.1 s, Own.GONE
const FOOT := 0.03 # the edge of its light lies this far above the floor

var beam_on := "" ## what the beam does on this screen just now: beam_burn, beam_heal (a lamp drinks it) or nothing. For ui/ears.gd
var player: Node

static var _let_go := Vector3.INF # on this screen the lantern swings in his own hand before it flies: where it leaves it

var _body := Body.new()
var _effects := Node3D.new()
var _show := Show.new() # beam and light
var _ghost: Node3D # own throw, until the server's lamp arrives
var _ghost_from := Vector3.ZERO
var _ghost_to := Vector3.ZERO
var _ghost_at := 0.0
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0


func _ready() -> void:
	var own: bool = player.is_local
	_body.player = player
	add_child(_body)

	_show.player = player
	add_child(_show)
	_effects.name = "Effects"
	add_child(_effects)
	_ghost = _lantern(_effects, Desiri.FRIEND, player)
	_ghost.name = "ThrowGhost"
	_ghost.top_level = true
	_ghost.hide()
	if own:
		player.did.connect(_on_did)


func _exit_tree() -> void:
	if is_queued_for_deletion() and player.did.is_connected(_on_did):
		player.did.disconnect(_on_did)


## The lantern, 33 cm, standing on its foot.
static func _lantern(parent: Node, rim: Color, whose: Object = null) -> Node3D:
	var node := Figure.thing("merjensy", Body.LANTERN, rim, false, whose)
	parent.add_child(node)
	return node


static func _burn(lantern: Node3D, times: float) -> void:
	for g: ShaderMaterial in lantern.get_meta("glows"):
		g.set_shader_parameter("energy", float(g.get_meta("energy")) * times)


func set_crew(color: Color) -> void:
	_show.side = color
	if not is_node_ready():
		await ready
	_body.set_rim(Desiri.rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	if slot != _slot or phase != _phase and not (slot == Kit.WEAPON and _slot == Kit.WEAPON):
		_since = now
	_slot = slot
	_phase = phase
	var t := (now - _since) / 60.0
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var carried: int = player.kit.shown() if player.is_local else player.track.shown
	var racked := carried & 15
	var big := carried & 16 != 0
	_body.racked = racked
	var rising := slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP
	var flicker := 1.0 if int(now / 4.0) % 2 == 0 else 0.15
	_body.set_glow(0.2 + 2.2 * flicker if rising else (2.0 if big else 1.0))
	_body.show_act(slot, phase, t, dt)
	_show.starts(slot, phase)
	var alive: bool = player.alive if player.is_local else player.track.alive
	_show.shine(alive and rising, t, alive and big, dt)
	var beaming: bool = player.alive if player.is_local else player.track.alive
	beaming = beaming and slot == Kit.WEAPON and (phase == Ability.Phase.ACTIVE or phase == Ability.Phase.RECOVER)
	if beaming:
		_draw_beam(now, dt)
	if player.is_local:
		_let_go = _body.lantern_at()
	_draw_ghost(now)


# ---- the beam

func _draw_beam(now: float, dt: float) -> void:
	var eye: Vector3 = player.view.global_position + Vector3(0, player.hero.eye, 0)
	var way := Vector3(player.look.y, player.look.x, 0) if player.is_local else Vector3(player.head.rotation.x, player.view.rotation.y, 0)
	var met := _beam_end(eye, Basis.from_euler(way) * Vector3.FORWARD, int(now))
	_show.beam(_body.beam_start(), met[0], met[1], dt)
	beam_on = "beam_heal" if met[1] else "beam_burn" if met[2] else ""


## [where the beam ends on this screen, whether that is one of her lamps, whether it burns somebody or something]
func _beam_end(eye: Vector3, direction: Vector3, tick: int) -> Array:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ability: RefCounted = player.hero.abilities[Kit.WEAPON]
	var end := Gun.wall_point(space, eye, direction)
	var far := minf(eye.distance_to(end), ability.feed_reach)
	var shield := Aim.stop(Session, player, eye, eye + direction * far, tick, tick, tick, false)
	var stop := minf(far, shield[0])
	if shield[1] == "magnet": # it bends into the hammer
		var bent := Aim.drawn_magnet(player.crew, eye, eye + direction * far)
		if bent[0] < INF:
			stop = eye.distance_to(bent[1])
			direction = (bent[1] - eye) / maxf(0.001, stop)
	var burns := false
	for q: Node in Session.players.values():
		if q.crew != player.crew and q.view.visible:
			var d := Gun.body_hit(eye, eye + direction * far, q.view.global_position, q.hero.body_radius, q.hero.body_height)
			if d >= 0.0 and d <= ability.reach and d < stop:
				stop = d
				burns = true
	var thing := Aim.thing(Session, player, eye, eye + direction * far, tick, tick, tick)
	if thing[0] <= ability.reach and thing[0] < stop:
		stop = thing[0]
		burns = true
	var feeding := false
	for t: Things.Thing in Session.things.all:
		if t.owner != player.slot or not t.ability is Lamp or not t.stands(tick) or t.health <= 0:
			continue
		# others' view of where she looks is coarse: a beam that nearly meets a lamp of hers is on it
		var radius: float = ability.FEED_RADIUS if player.is_local else ability.FEED_RADIUS + 0.3
		var middle: Vector3 = t.pos + Vector3(0, Lamp.HEIGHT / 2.0, 0)
		var d := Things.meets(eye, eye + direction * far, {"centre": middle, "radius": radius, "height": Lamp.HEIGHT + 0.3})
		if d >= 0.0 and d <= stop + 0.01:
			stop = eye.distance_to(middle)
			direction = (middle - eye) / maxf(0.001, stop)
			feeding = true
			break
	return [eye + direction * stop, feeding, burns]


# ---- the throw, on the owner's screen before the server answers

func _on_did(slot: int, moment: int, _met: bool) -> void:
	if slot != Kit.TWO or moment != Ability.Moment.START or player.kit.spot == Vector3.INF:
		return
	_ghost_from = player.head.global_transform * Vector3(-0.25, -0.25, -0.5)
	_ghost_to = player.kit.spot
	_ghost_at = player._tick


func _draw_ghost(now: float) -> void:
	_ghost.visible = false
	if _ghost_at == 0.0:
		return
	var f := (now - _ghost_at) / 30.0
	if f >= 0.0 and f < HELD: # still in his hand
		_ghost_from = _body.lantern_at()
		return
	f = (f - HELD) / (1.0 - HELD)
	if f < 0.0 or f > 2.0:
		_ghost_at = 0.0
		return
	for t: Things.Thing in Session.things.all:
		if t.owner == player.slot and t.ability is Lamp and t.born >= _ghost_at - 3 and t.pos.distance_to(_ghost_to) < 0.3:
			_ghost_at = 0.0
			return
	_ghost.visible = true
	_ghost.global_position = arc(_ghost_from, _ghost_to, f)
	_ghost.scale = Vector3.ONE * lerpf(1.0, TALL, minf(1.0, f * f))


static func arc(from: Vector3, to: Vector3, f: float) -> Vector3:
	f = clampf(f, 0, 1)
	return from.lerp(to, f) + Vector3(0, sin(f * PI) * (0.6 + 0.06 * from.distance_to(to)), 0)


# ---- the lamps

static func thing_make(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	var color: Color = view._color(t.crew)
	parts.crew = Parts.light(color)
	parts.lamp = Node3D.new()
	parts.lamp.name = "Shape"
	node.add_child(parts.lamp)
	var rim: Color = Desiri.rim(color == Look.BLUE)
	var owner: Node = Session.by_slot(t.owner)
	parts.lantern = _lantern(parts.lamp, rim, owner)
	parts.lantern.scale = Vector3.ONE * TALL
	Parts.torus(parts.lamp, 0.2, 0.025, Vector3(0, 0.03, 0), parts.crew)
	parts.flight = _lantern(view, rim, owner)
	parts.flight.hide()
	parts.from = t.pos
	if owner:
		parts.from = owner.view.global_position + Vector3(0, 1.3, 0)
	parts.glow = Glow.new(node, color) # its light and the warning before it bursts
	parts.radius = 0.0
	parts.at = Vector3.INF
	parts.clock = 0.0
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 96
	mark.pixel_size = 0.008
	mark.outline_size = 28
	mark.modulate = color
	mark.outline_modulate = Color.WHITE
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position = Vector3(0, 1.55, 0)
	mark.hide()
	node.add_child(mark)
	parts.mark = mark
	parts.back = Parts.box(node, Vector3(0.66, 0.09, 0.02), Vector3(0, 0.98, 0), Parts.light(Look.INK))
	parts.bar = Parts.box(node, Vector3(0.62, 0.055, 0.035), Vector3(0, 0.98, 0), Parts.light(color))
	for named: Array in [[parts.mark, "WarningMark"], [parts.back, "HealthBack"], [parts.bar, "HealthBar"]]:
		(named[0] as Node).name = named[1]
	parts.warned = -1.0
	parts.warn_full = false
	parts.burst_at = -1.0
	parts.hum = 0.0
	parts.health = t.health
	for part: Variant in [parts.back, parts.bar]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	node.position = t.pos
	var bursting := t.extra & Lamp.BURST != 0
	var broken := t.health <= 0
	var gone := at >= t.gone
	var there := not gone and not broken
	# one of one's own that the machine already knows to have been moved or picked up
	var me: Node = Session.local
	if me and t.owner == me.slot and there and t.ability is Lamp:
		var i: int = t.extra & 3
		if Lamp.state(me.kit, i) != Lamp.OUT or Lamp.generation(me.kit, i) != t.extra >> 8 & 15:
			there = false
	var flying := there and at < t.lands
	parts.flight.visible = flying
	var dt := clampf((at - parts.clock) / 60.0, 0.0, 0.1)
	parts.clock = at
	if flying:
		var f := 1.0 - (t.lands - at) / maxf(1.0, t.lands - t.born)
		if me and t.owner == me.slot and _let_go != Vector3.INF:
			if f < HELD:
				parts.from = _let_go
				parts.flight.visible = false
			f = maxf(0.0, (f - HELD) / (1.0 - HELD))
		parts.flight.position = arc(parts.from, t.pos, f)
		parts.flight.scale = Vector3.ONE * lerpf(1.0, TALL, f * f)
		parts.glow.fly(parts.flight.position, dt)
	var standing := there and at >= t.lands
	var dark: bool = standing and Session.things.over(t.pos + Vector3(0, 0.2, 0), int(at)) != null
	var on := standing and not dark
	var big := t.extra & Lamp.BIG != 0
	var fed := t.extra & Lamp.FED != 0
	var flicker := standing and t.extra & Lamp.FLICKER != 0
	parts.lamp.visible = standing
	var blink := 1.0 if int(at / 4.0) % 2 == 0 else 0.0
	_burn(parts.lantern, 0.05 if dark else (2.6 * blink + 0.2 if flicker else (2.0 if fed else (1.6 if big else 1.0))))
	var since: float = (at - t.lands) / 60.0 # it lands squat and springs up
	parts.lamp.scale = Vector3.ONE * (1.0 + (0.12 + 0.05 * sin(at * 0.7) if fed else 0.0)) * (Vector3(1.0 + 0.25 * exp(-since * 9.0) * cos(since * 26.0), 1.0 - 0.35 * exp(-since * 9.0) * cos(since * 26.0), 1.0 + 0.25 * exp(-since * 9.0) * cos(since * 26.0)) if since < 1.0 and since >= 0.0 else Vector3.ONE)
	var space: PhysicsDirectSpaceState3D = view.get_world_3d().direct_space_state
	var radius: float = t.ability.big_light if big else t.ability.light
	if on and (radius != parts.radius or parts.at != t.pos):
		parts.radius = radius
		parts.at = t.pos
		parts.glow.light(_lit_ground(space, t.pos, radius), radius)
	parts.mark.visible = flicker
	var warn := -1.0
	var owner: Node = Session.by_slot(t.owner)
	var overload: RefCounted = owner.hero.abilities[Kit.ONE] if owner else null
	var burst: float = overload.burst if overload is Overload else 4.0
	if flicker: # the reach of the burst, filling up
		if parts.warned < 0:
			parts.warned = at
			if Session.local and Session.local.global_position.distance_to(t.pos) < 20.0:
				view._sound("overload_whine", t.pos + Vector3(0, 0.5, 0))
		if not parts.warn_full:
			parts.warn_full = true
			parts.glow.threaten(_lit_ground(space, t.pos, burst))
		warn = clampf((at - parts.warned) / (float(overload.windup) if overload is Overload else 48.0), 0.0, 1.0)
		parts.mark.scale = Vector3.ONE * (1.0 + 0.25 * blink)
	else:
		parts.warned = -1.0
		parts.warn_full = false
	parts.glow.burn(on, {"big": big, "fed": fed, "warn": warn, "radius": radius}, dt)
	if bursting and parts.burst_at < 0:
		parts.burst_at = at
		view._sound("overload_burst", t.pos + Vector3(0, 0.5, 0))
		if at < t.gone + 30:
			Vfx.play("overload_burst", t.pos, {"side": view._color(t.crew), "reach": burst})
	if t.health < parts.health and t.health > 0:
		Vfx.play("hurt_thing", t.pos + Vector3(0, 0.5, 0), {"color": Vfx.Ink.MERJENSY})
	parts.health = t.health
	# health, once it has lost some
	var share := clampf(float(t.health) / Kit.Mods.whole(t, t.ability.health), 0, 1)
	var camera: Camera3D = view.get_viewport().get_camera_3d()
	for bar: MeshInstance3D in [parts.bar, parts.back]:
		bar.visible = standing and share < 1.0
		if camera and bar.visible:
			bar.global_rotation = Vector3(0, camera.global_rotation.y, 0)
	parts.bar.scale.x = maxf(0.001, share)
	view._once(drawn, "lamp_throw", t, flying)
	view._once(drawn, "lamp_on", t, standing and at - t.lands < 20)
	view._once(drawn, "lamp_break", t, broken and not bursting and not gone)
	if gone and not broken and t.health > 0 and not parts.has("away"):
		parts.away = true
		if at < t.gone + 20:
			Vfx.play("lamp_away", t.pos, {})
	if on and Session.local and Session.local.global_position.distance_to(t.pos) < 8.0 and at >= parts.hum:
		parts.hum = at + 120.0
		view._sound("lamp_hum", t.pos + Vector3(0, 0.5, 0), -8.0)


static func thing_drop(parts: Dictionary) -> void:
	parts.flight.queue_free()


## The edge of what a lamp at `at` lights, around it: stopped by walls, and at the edge of the floor.
static func _lit_ground(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := at + Vector3(0, Lamp.EYE, 0)
	for i in 64:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 64.0)
		var hit := Ground.ray(space, from, from + way * radius)
		var far: float = from.distance_to(hit.position) - 0.02 if hit else radius
		while far > 0.4:
			var end := at + way * far
			if Ground.ray(space, end + Vector3(0, 0.6, 0), end + Vector3(0, -0.6, 0), true):
				break
			far -= 0.25
		var p := way * far
		var floor_hit := Ground.ray(space, at + p + Vector3(0, 0.6, 0), at + p + Vector3(0, -0.6, 0))
		p.y = (floor_hit.position.y - at.y if floor_hit else 0.0) + FOOT
		out.append(p)
	return out
