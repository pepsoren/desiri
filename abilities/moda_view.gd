## How Moda's shield and the marks of his Rally are drawn, see abilities/things_view.gd.

const Things := preload("res://abilities/things.gd")
const Parts := preload("res://abilities/parts.gd")
const Look := preload("res://ui/look.gd")
const Ink := preload("res://vfx/ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Wall := preload("res://abilities/moda_wall.gd")
const Rally := preload("res://abilities/moda_rally.gd")
const Desiri := preload("res://desiri_look/look.gd")

const PANELS := 7


static func thing_make(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	if t.ability is Rally:
		_make_mark(view, node, t, parts)
		return
	var color: Color = view._color(t.crew)
	var wall := Node3D.new()
	node.add_child(wall)
	parts.wall = wall
	parts.pane = Parts.clear(Ink.MODA, 0.2)
	var edge := Parts.light(color) # whose it is: the rim in the crew's colour
	var spar := Parts.light(Ink.MODA)
	parts.ribs = [] # not for those who stand behind it: it is close, and they have to see through it
	var chord: float = 2.0 * Wall.BEND * sin(Wall.HALF / PANELS) + 0.02
	for i in PANELS:
		var side := (i + 0.5) / PANELS * 2.0 - 1.0
		var panel := Node3D.new()
		panel.position = Wall.point(side)
		panel.rotation.y = -side * Wall.HALF
		wall.add_child(panel)
		Parts.box(panel, Vector3(chord, Wall.TALL - 0.1, 0.02), Vector3(0, Wall.TALL / 2, 0), parts.pane)
		Parts.box(panel, Vector3(chord, 0.07, 0.05), Vector3(0, Wall.TALL - 0.035, 0), edge)
		Parts.box(panel, Vector3(chord, 0.05, 0.05), Vector3(0, 0.03, 0), edge)
	for i in PANELS + 1:
		var side := float(i) / PANELS * 2.0 - 1.0
		var post := Parts.box(wall, Vector3(0.035, Wall.TALL, 0.035), Wall.point(side, Wall.TALL / 2), edge if i == 0 or i == PANELS else spar)
		post.rotation.y = -side * Wall.HALF
		if i > 0 and i < PANELS:
			parts.ribs.append(post)
	parts.back = Parts.box(wall, Vector3(1.66, 0.13, 0.02), Vector3(0, Wall.TALL + 0.22, 0), Parts.light(Look.INK))
	parts.bar = Parts.box(wall, Vector3(1.6, 0.08, 0.035), Vector3(0, Wall.TALL + 0.22, 0), Parts.light(color))
	for m: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.health = t.health
	wall.hide()


static func thing_draw(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	if t.ability is Rally:
		_draw_mark(view, drawn, t, at)
		return
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var wall: Node3D = parts.wall
	var called_off := t.gone <= t.lands
	wall.visible = not called_off and at >= t.lands and at < t.gone
	if called_off:
		return
	var pose: Transform3D = Wall.pose(t, Session.cart, view.now())
	node.global_transform = pose
	if at >= t.lands and at < t.lands + 30 and not drawn[2].has("slam"):
		drawn[2].slam = true
		Vfx.play("moda_wall_up", pose.origin, {"side": view._color(t.crew), "place": pose})
	if wall.visible:
		var rise := clampf((at - t.lands) / 6.0, 0.05, 1.0) # up out of the ground
		wall.scale.y = rise
		var share := clampf(float(t.health) / (Wall.HEALTH + _more(t)), 0.0, 1.0)
		var ours: bool = Session.local != null and t.crew == Session.local.crew
		var flicker := absf(sin(at * 0.6)) if t.gone - at < 60.0 or share < 0.3 else 0.0 # about to go, or to break
		parts.pane.albedo_color.a = 0.025 + 0.035 * share + 0.05 * flicker if ours else 0.08 + 0.16 * share + 0.08 * flicker
		for rib: MeshInstance3D in parts.ribs:
			rib.visible = not ours
		parts.bar.scale.x = maxf(0.001, share)
		var camera: Camera3D = view.get_viewport().get_camera_3d()
		if camera:
			for bar: MeshInstance3D in [parts.bar, parts.back]:
				bar.global_rotation = Vector3(0, camera.global_rotation.y, 0)
	if t.health < parts.health and t.health > 0 and wall.visible:
		view._sound("moda_wall_hit", pose.origin + Vector3(0, 1.2, 0), -6.0)
	parts.health = t.health
	if at >= t.gone and not drawn[2].has("gone"):
		drawn[2].gone = true
		var broke := t.health == 0
		view._sound("moda_wall_break" if broke else "moda_wall_gone", pose.origin + Vector3(0, 1.0, 0))
		Vfx.play("moda_wall_break" if broke else "moda_wall_gone", pose.origin, {"side": view._color(t.crew), "place": pose})


static func _more(t: Things.Thing) -> int:
	var owner: Node = Session.by_slot(t.owner)
	return owner.kit.mods.sturdy() if owner else 0


static func thing_drop(_parts: Dictionary) -> void:
	pass


# ---- Rally: a mark on every friend it reaches, for both crews

static func _make_mark(view: Node3D, node: Node3D, t: Things.Thing, parts: Dictionary) -> void:
	var color: Color = view._color(t.crew)
	var mark := Node3D.new()
	node.add_child(mark)
	parts.mark = mark
	var lit := Parts.light(Ink.MODA)
	parts.low = Parts.torus(mark, 0.62, 0.035, Vector3(0, 0.06, 0), lit)
	Parts.torus(mark, 0.69, 0.015, Vector3(0, 0.06, 0), Parts.light(color))
	parts.crown = Node3D.new()
	mark.add_child(parts.crown)
	for side: float in [-1.0, 1.0]: # two chevrons pointing up
		for i in 2:
			var stroke := Parts.box(parts.crown, Vector3(0.2, 0.05, 0.02), Vector3(0.075 * side, i * 0.14, 0), lit)
			stroke.rotation.z = -0.62 * side
	for m: MeshInstance3D in mark.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.hide()


static func _draw_mark(view: Node3D, drawn: Array, t: Things.Thing, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	var mark: Node3D = parts.mark
	var who: Node = Session.by_slot(t.extra & 255)
	mark.visible = who != null and who.alive and who.life == t.extra >> 8 and t.stands(int(at)) and (who.is_local or who.view.visible)
	if not mark.visible:
		return
	node.global_position = who.view.global_position
	node.global_rotation = Vector3.ZERO
	if not drawn[2].has("on"):
		drawn[2].on = true
		Vfx.play("moda_rally_on", who.view.global_position, {"side": view._color(t.crew), "own": who.is_local})
	var tall: float = who.hero.body_height
	parts.low.visible = not who.is_local
	parts.crown.visible = not who.is_local
	parts.crown.position.y = tall + 0.78 + sin(at * 0.12) * 0.04
	var camera: Camera3D = view.get_viewport().get_camera_3d()
	if camera:
		parts.crown.global_rotation = Vector3(0, camera.global_rotation.y, 0)
