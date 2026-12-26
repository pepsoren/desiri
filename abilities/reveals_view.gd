extends Node3D
## Draws what this machine's crew is shown through walls (net/reveals.gd): the outline of each person they may
## see, exactly as that person stands, and strokes across them where a wall hides them.
## (Ripples, spots where somebody was heard, are drawn by abilities/koshen_view.gd.)

const Look := preload("res://ui/look.gd")
const People := preload("res://vfx/people.gd")

static var _paint: ShaderMaterial # the strokes, and after it the line round them all

var _shown := {} # player slot -> [their drawing, its meshes]


static func paint() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://vfx/shaders/seen_fill.gdshader")
		_paint.render_priority = 9
		var line := ShaderMaterial.new()
		line.shader = load("res://vfx/shaders/seen_line.gdshader")
		line.render_priority = 10
		_paint.next_pass = line
	return _paint


func _process(_dt: float) -> void:
	paint().set_shader_parameter("tint", Color(Look.foe, 1.0))
	paint().next_pass.set_shader_parameter("tint", Color(Look.foe, 1.0))
	for p: Node in Session.players.values():
		var see: bool = not p.is_local and p.is_node_ready() and Session.reveals.outlined(p.slot) and p.view.visible
		if not see:
			if _shown.has(p.slot):
				_leave(p.slot)
			continue
		var body: Node3D = People.figure(p) if not _shown.has(p.slot) or not is_instance_valid(_shown[p.slot][0]) else _shown[p.slot][0]
		if not body:
			continue
		if not _shown.has(p.slot) or _shown[p.slot][0] != body:
			_shown[p.slot] = [body, body.find_children("*", "MeshInstance3D", true, false)]
		for m: MeshInstance3D in _shown[p.slot][1]:
			if not is_instance_valid(m):
				continue
			if not m.material_overlay:
				m.material_overlay = paint()
			elif m.material_overlay != paint(): # a blow lies over them just now
				m.material_overlay.next_pass = paint()
	for slot: int in _shown.keys():
		if not Session.players.values().any(func(p: Node) -> bool: return p.slot == slot):
			_shown.erase(slot)


func _leave(slot: int) -> void:
	for m: Variant in _shown[slot][1]:
		if is_instance_valid(m):
			if m.material_overlay == paint():
				m.material_overlay = null
			elif m.material_overlay:
				m.material_overlay.next_pass = null
	_shown.erase(slot)
