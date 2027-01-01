## How Sella's standing pods are drawn, see abilities/things_view.gd. What an enemy must tell
## apart at 15 m: a fresh pod is small and dull, a ripe one large, lit and giving off spores, a swelling one
## blows up fast with the ground under it marked out as far as it will reach: twice as big if she harvests it.

const Things := preload("res://abilities/things.gd")
const Parts := preload("res://abilities/parts.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Pod := preload("res://abilities/sella_pod.gd")

const POD := "res://art/sella_pod.glb"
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
	var model := Figure.thing("sella", POD, rim, false, Session.by_slot(t.owner))
	var holder := Node3D.new()
	node.add_child(holder)
	holder.add_child(model)
	parts.holder = holder
	# the light that says it is ripe: a soft ball round it, and a brighter heart at the top
	parts.glow = Parts.ball(holder, 0.25, Vector3(0, 0.16, 0), Parts.clear(Ink.SELLA, 0.22))
	parts.heart = Parts.ball(holder, 0.07, Vector3(0, 0.30, 0), Parts.light(Ink.SELLA_PALE))
	parts.glow.hide()
	parts.heart.hide()
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	_draw_pod(view, drawn, t, at)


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
