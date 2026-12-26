extends Node3D
## The count on your own two doors while they are shut: a row of lamps going out one a second over a
## number, then the doors drop away into the ground.

const Countdown := preload("res://ui/countdown.gd")
const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")

const LAMPS := 10
const DROP := 0.9 ## Seconds a door takes to go down.
const OFF := Color("22343a")

var game: Node

var _signs: Array = [] # {root, number, lamps} for each of your doors
var _crew := -1
var _was_open := true
var _lit := StandardMaterial3D.new()
var _out := StandardMaterial3D.new()


func _ready() -> void:
	for m: StandardMaterial3D in [_lit, _out]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit.albedo_color = Color("fff0d0")
	_out.albedo_color = OFF


func _process(_dt: float) -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty() or not game.map:
		_show(false)
		_was_open = true
		return
	if _crew != me.crew:
		_build(me.crew)
	var shut: bool = not game.map.doors_open
	if not _was_open and not shut and state.phase == RoundRules.Phase.PLAY:
		_drop()
	_was_open = not shut
	var left: float = Countdown.phase_left(state)
	var n := ceili(left)
	var counting: bool = shut and state.phase == RoundRules.Phase.VOTE and n >= 1 and n <= LAMPS
	_show(counting)
	if not counting:
		return
	for s: Dictionary in _signs:
		s.number.text = str(n)
		s.number.modulate = Look.BONE
		for i in LAMPS:
			s.lamps[i].material_override = _lit if i < n else _out


## For another map: made anew when somebody needs it.
func clear() -> void:
	_crew = -1
	_was_open = true


func _show(on: bool) -> void:
	for s: Dictionary in _signs:
		s.root.visible = on


func _build(crew: int) -> void:
	_crew = crew
	for s: Dictionary in _signs:
		s.root.queue_free()
	_signs = []
	for d: Dictionary in MapData.doors():
		if d.crew != crew:
			continue
		var root := Node3D.new()
		root.transform = (d.pose as Transform3D).translated_local(Vector3(0, 0, d.size.z / 2.0 + 0.16)) # inside, facing in
		var number := Label3D.new()
		number.font = Look.font("black")
		number.font_size = 256
		number.outline_size = 40
		number.outline_modulate = Look.TEAL
		number.pixel_size = 0.0052
		number.position = Vector3(0, 2.25, 0.04)
		root.add_child(number)
		var lamps: Array = []
		var shape := BoxMesh.new()
		shape.size = Vector3(0.2, 0.2, 0.08)
		for i in LAMPS:
			var lamp := MeshInstance3D.new()
			lamp.mesh = shape
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.position = Vector3((i - (LAMPS - 1) / 2.0) * 0.3, 3.3, 0.0)
			root.add_child(lamp)
			lamps.append(lamp)
		root.visible = false
		add_child(root)
		_signs.append({"root": root, "number": number, "lamps": lamps})


## The doors are gone from the world already; what goes down into the ground is their likeness.
func _drop() -> void:
	var list := MapData.doors()
	var bodies: Array = game.map.get("_doors")
	for i in mini(list.size(), bodies.size()):
		var copy: Node3D = bodies[i].duplicate()
		if copy is CollisionObject3D:
			copy.collision_layer = 0
		copy.visible = true
		add_child(copy)
		var tween := copy.create_tween()
		tween.tween_property(copy, "position:y", -(list[i].size as Vector3).y - 0.3, DROP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(copy.queue_free)
