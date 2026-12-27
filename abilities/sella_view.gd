## How Sella's standing pods and her mushroom are drawn, see abilities/things_view.gd. What an enemy must tell
## apart at 15 m: a fresh pod is small and dull, a ripe one large, lit and giving off spores, a swelling one
## blows up fast with the ground under it marked out as far as it will reach: twice as big if she harvests it.

const Things := preload("res://abilities/things.gd")
const Parts := preload("res://abilities/parts.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Look := preload("res://ui/look.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Mushroom := preload("res://abilities/sella_mushroom.gd")
const Kit := preload("res://abilities/kit.gd")

const POD := "res://art/sella_pod.glb"
const CAP := "res://art/sella_bounce.glb"
const AREA := 0 ## vfx/kit.gd mark forms
const SMALL := 0.6 # the pod's size fresh, and ripe
const GROWN := 1.15
const BURSTING := 1.45 # just before it goes, and when she harvests it
const BURSTING_BIG := 2.1
const LATE := 30.0 # ticks after which what happened is old news


static func thing_make(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	parts.stage = view.stage
	var friend: bool = Session.local != null and Session.local.crew == t.crew
	var rim: Color = Desiri.FRIEND if friend else Desiri.ENEMY
	var model := Figure.thing("sella", POD if t.ability is Pod else CAP, rim)
	var holder := Node3D.new()
	node.add_child(holder)
	holder.add_child(model)
	parts.holder = holder
	if t.ability is Pod:
		# the light that says it is ripe: a soft ball round it, and a brighter heart at the top
		parts.glow = Parts.ball(holder, 0.25, Vector3(0, 0.16, 0), Parts.clear(Ink.SELLA, 0.22))
		parts.heart = Parts.ball(holder, 0.07, Vector3(0, 0.30, 0), Parts.light(Ink.SELLA_PALE))
		parts.glow.hide()
		parts.heart.hide()
	else:
		parts.back = Parts.box(node, Vector3(1.0, 0.12, 0.02), Vector3(0, 1.25, 0), Parts.light(Look.INK))
		parts.bar = Parts.box(node, Vector3(0.96, 0.08, 0.04), Vector3(0, 1.25, 0), Parts.light(view._color(t.crew)))
		parts.back.hide()
		parts.bar.hide()
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	if t.ability is Pod:
		_draw_pod(view, drawn, t, at)
	else:
		_draw_cap(view, drawn, t, at)


static func thing_drop(parts: Dictionary) -> void:
	_let_go(parts, "marker")


static func _let_go(parts: Dictionary, name: String) -> void:
	if parts.get(name):
		parts[name].let_go(parts.stage.clock)
		parts[name] = null


## Once for this Thing: true the first time `name` is asked for.
static func _first(drawn: Array, name: String) -> bool:
	if drawn[2].has(name):
		return false
	drawn[2][name] = true
	return true


## Turned so that up is `normal`.
static func _on(normal: Vector3) -> Basis:
	if normal.y > 0.999:
		return Basis.IDENTITY
	if normal.y < -0.999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, normal.normalized()))


static func _draw_pod(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var holder: Node3D = parts.holder
	var place: Array = Pod.place(t, at)
	var normal: Vector3 = place[1]
	var middle: Vector3 = place[0]
	node.global_position = middle - normal * Pod.MIDDLE
	holder.basis = _on(normal)
	var swelling: bool = t.extra & Pod.SWELLING != 0
	var ripe := Pod.grown(t, at)
	var mine: bool = Session.local != null and Session.local.slot == t.owner
	var more := {"side": view._color(t.crew), "own": mine, "way": normal}
	if at < t.lands:
		node.hide()
		return
	if at - t.lands < LATE and _first(drawn, "stick"):
		Vfx.play("sella_stick", node.global_position, more)
		view._heard("sella_pod_stick", middle, t.owner)
	# the ways it ends: shot, popped, or withered
	if t.health <= 0:
		if _first(drawn, "end") and at - t.gone < LATE:
			Vfx.play("sella_break", middle, more)
			view._heard("sella_pod_break", middle, t.owner)
		node.hide()
		_let_go(parts, "marker")
		return
	if at >= t.gone - (1.0 if swelling else 0.0):
		if _first(drawn, "end") and at - t.gone < LATE:
			if swelling and t.gone > t.lands:
				more.wide = Pod.size(Pod.is_big(t), t.extra)[1]
				more.floor = view.stage.floor_at(middle + Vector3(0, 0.1, 0), 5.0).y
				Vfx.play("sella_pop", middle, more)
				view._heard("sella_pod_pop_big" if Pod.is_big(t) else "sella_pod_pop", middle, t.owner)
			else:
				Vfx.play("sella_wither", middle, more)
				view._heard("sella_pod_wither", middle, t.owner)
		node.hide()
		_let_go(parts, "marker")
		return
	node.show()
	var size := lerpf(SMALL, GROWN, ripe)
	var breathe := 0.0
	var lit := false
	if swelling:
		var done := clampf(1.0 - (t.gone - at) / Pod.SWELL, 0.0, 1.0)
		size = lerpf(size, BURSTING_BIG if Pod.is_big(t) else BURSTING, done * done)
		breathe = sin(at * 2.3) * 0.07
		lit = int(at / 3.0) % 2 == 0
		var wide: float = Pod.size(Pod.is_big(t), t.extra)[1]
		if parts.get("wide", wide) != wide: # taken by her while it swelled by itself: the bigger mark, from the start
			_let_go(parts, "marker")
			drawn[2].erase("swell")
		parts.wide = wide
		if _first(drawn, "swell"):
			Vfx.play("sella_swell", middle, more)
			view._heard("sella_pod_swell", middle, t.owner)
		var floor_at: Vector3 = view.stage.floor_at(middle + Vector3(0, 0.1, 0), wide + 0.5)
		if floor_at.distance_to(middle + Vector3(0, 0.1, 0)) > 0.0001 and not parts.get("marker"):
			parts.marker = view.stage.mark(AREA, floor_at, wide, 0.0, {"tint": Ink.SELLA, "crew": view._color(t.crew)})
		if parts.get("marker"):
			parts.marker.put("fill", done)
	elif ripe >= 1.0:
		breathe = sin(at * 0.11 + t.id) * 0.05
		lit = true
		if at - (t.lands + Pod.GROW) < LATE and _first(drawn, "ripe"):
			Vfx.play("sella_ripe", middle, more)
			view._heard("sella_pod_ripe", middle, t.owner)
		var beat := int((at + t.id * 7) / 14.0)
		if beat != parts.get("beat", -1):
			parts.beat = beat
			Vfx.play("sella_breath", middle + normal * 0.18, more)
	if t.gone - at < Things.NOTICE and not swelling: # sagging
		size *= clampf((t.gone - at) / Things.NOTICE, 0.3, 1.0)
	holder.scale = Vector3(1.0 + breathe, 1.0 - breathe * 0.6, 1.0 + breathe) * size
	parts.glow.visible = lit
	parts.heart.visible = lit
	parts.glow.scale = Vector3.ONE * (1.35 + 0.3 * sin(at * 1.4) if swelling else 1.0 + 0.1 * sin(at * 0.11 + t.id))


static func _draw_cap(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var holder: Node3D = parts.holder
	var side: Color = view._color(t.crew)
	var mine: bool = Session.local != null and Session.local.slot == t.owner
	var more := {"side": side, "own": mine, "floor": t.pos.y}
	var coming := t.lands - Mushroom.GROW
	if t.gone <= t.lands: # called off before it was there
		node.hide()
		_let_go(parts, "marker")
		return
	if t.health <= 0 or at >= t.gone:
		if _first(drawn, "end") and at - t.gone < LATE:
			if t.health <= 0:
				Vfx.play("sella_mushroom_break", t.pos, more)
				view._heard("sella_mushroom_break", t.pos + Vector3(0, 0.5, 0), t.owner)
			else:
				Vfx.play("sella_mushroom_wither", t.pos, more)
				view._heard("sella_mushroom_wither", t.pos + Vector3(0, 0.5, 0), t.owner)
		node.hide()
		_let_go(parts, "marker")
		return
	node.show()
	if not parts.get("marker") and at >= t.born:
		parts.marker = view.stage.mark(AREA, t.pos, Mushroom.HALF + 0.1, 0.0, {"tint": Ink.SELLA, "crew": side})
	if parts.get("marker"):
		parts.marker.put("fill", clampf((at - t.born) / maxf(1.0, t.lands - t.born), 0.0, 1.0) if at < t.lands else -1.0)
	if at < coming: # her hand is still on its way up: only the ground shows where
		holder.scale = Vector3.ONE * 0.001
		return
	var grown := clampf((at - coming) / Mushroom.GROW, 0.0, 1.0)
	if at < t.lands:
		if _first(drawn, "grow"):
			view._heard("sella_mushroom_grow", t.pos + Vector3(0, 0.3, 0), t.owner)
		var beat := int(at / 5.0)
		if beat != parts.get("beat", -1):
			parts.beat = beat
			Vfx.play("sella_mushroom_grow", t.pos, more)
	elif at - t.lands < LATE and _first(drawn, "up"):
		Vfx.play("sella_mushroom_up", t.pos, more)
		view._heard("sella_mushroom_up", t.pos + Vector3(0, 0.6, 0), t.owner)
	var whole := Kit.Mods.whole(t, Mushroom.HEALTH)
	if t.health < parts.get("health", t.health):
		var from: Vector3 = (view.stage.eye() - t.pos) * Vector3(1, 0, 1)
		var out := from.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
		Vfx.play("sella_mushroom_hit", t.pos + out * 0.65 + Vector3(0, 0.6, 0), {"way": out})
		view._heard("sella_mushroom_hit", t.pos + Vector3(0, 0.6, 0), t.owner)
		parts.shake = at
	parts.health = t.health
	# it pops up with a wobble, sinks under whoever is thrown off it, and shudders when shot
	var up := grown * (1.0 + 0.18 * sin(grown * PI))
	var since: float = at - parts.get("squash", -100.0)
	var squash := 1.0 - 0.42 * exp(-since / 7.0) * cos(since * 0.55) if since >= 0.0 and since < 45.0 else 1.0
	var struck: float = at - parts.get("shake", -100.0)
	var shake := sin(struck * 2.4) * 0.05 * exp(-struck / 5.0) if struck >= 0.0 else 0.0
	var breathe := sin(at * 0.09) * 0.02
	holder.scale = Vector3((1.0 / sqrt(squash)) * (0.35 + 0.65 * grown) + shake, up * squash + breathe, (1.0 / sqrt(squash)) * (0.35 + 0.65 * grown) - shake)
	var hurt: bool = t.health < whole
	parts.back.visible = hurt
	parts.bar.visible = hurt
	var camera: Camera3D = view.get_viewport().get_camera_3d()
	if hurt and camera:
		parts.back.global_rotation = Vector3(0, camera.global_rotation.y, 0)
		parts.bar.global_rotation = parts.back.global_rotation
		parts.bar.scale.x = maxf(0.001, float(t.health) / whole)
