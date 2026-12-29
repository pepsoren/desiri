extends Node3D
## The picture behind every page outside a match: the map that is up, the cart standing in its middle, a few
## heroes waiting around it and a camera that never quite stands still. main/view.gd brings it and
## takes it away.

const Finish := preload("res://ui/finish.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Desiri := preload("res://desiri_look/look.gd")

## Where the camera stands and what it looks at, and where the heroes stand: [place, turned to]. The first
## place is the nearest to the camera and gets the smallest of them. Metres; the cart is at 0, 0.
const SHOTS := {
	"hill": {
		"camera": Vector3(-7.2, 1.75, 6.4), "at": Vector3(0.0, 1.55, 0.0), "fov": 34.0,
		"stand": [Vector2(-3.4, 2.7), Vector2(-1.3, 2.5), Vector2(-3.0, -0.6), Vector2(1.55, 2.35)],
	},
	"city": {
		"camera": Vector3(-1.6, 1.6, 9.0), "at": Vector3(0.0, 1.55, 0.0), "fov": 36.0,
		"stand": [Vector2(-0.75, 3.3), Vector2(0.85, 2.5), Vector2(-2.35, 1.5), Vector2(2.15, 1.7)],
	},
}
const SWAY := Vector3(0.42, 0.10, 0.0) # metres the camera drifts to either side
const FOLLOW := Vector2(0.16, 0.07) # and how far it leans after the mouse
const FILL := Color("ffe9cf") # a soft light from the camera's side, on the heroes alone: some stand in the cart's shadow
const FILL_LAYER := 1 << 18
const BUILD_EVERY := 0.05 # seconds from one hero to the next, so that nothing stops while they come

var shot := {}
var middle := 0.64 ## Across the screen, where what the camera looks at is: the left belongs to the buttons.
var _camera: Camera3D
var _fill := DirectionalLight3D.new()
var _here: Array = [] # [Mate, body, look]
var _coming: Array[String] = []
var _wait := 0.0
var _clock := 0.0
var _lean := Vector2.ZERO


func _init(camera: Camera3D) -> void:
	_camera = camera
	_fill.light_color = FILL
	_fill.light_energy = 0.38
	_fill.light_cull_mask = FILL_LAYER
	_fill.shadow_enabled = false
	add_child(_fill)


## Up for this map, with other heroes than last time.
func open(key: String, only: Array[String] = []) -> void:
	close()
	shot = SHOTS.get(key, SHOTS.hill)
	var way: Vector3 = shot.at - shot.camera
	_fill.rotation = Vector3(deg_to_rad(-28.0), atan2(-way.x, -way.z) - deg_to_rad(24.0), 0.0)
	_coming = only.duplicate()
	if not _coming:
		for hero: Dictionary in Heroes.list():
			if ResourceLoader.exists("res://heroes/%s_body.gd" % hero.key): # nobody in a stand-in body
				_coming.append(hero.key)
		_coming.shuffle()
		_coming.resize(mini(shot.stand.size(), _coming.size()))
	_coming.sort_custom(func(a: String, b: String) -> bool: return _eye(a) < _eye(b))
	step(0.0)


func close() -> void:
	for one: Array in _here:
		one[0].queue_free()
	_here.clear()
	_coming.clear()


## Behind a page that covers the middle nobody is there: half of them would show.
func people(there: bool) -> void:
	for one: Array in _here:
		one[0].visible = there
		one[1].figure.visible = there


static func _eye(key: String) -> float:
	return load("res://heroes/%s.gd" % key).make().eye


func _add(key: String) -> void:
	var path := "res://heroes/%s_body.gd" % key
	var place: Vector2 = shot.stand[_here.size()]
	var mate := Finish.Mate.new()
	mate.slot = 100 + _here.size()
	mate.hero = load("res://heroes/%s.gd" % key).make()
	mate.add_child(mate.view)
	mate.view.add_child(mate.head)
	mate.head.position.y = mate.hero.eye
	mate.position = Vector3(place.x, _ground(place), place.y)
	var to: Vector3 = _camera.global_position - mate.position
	mate.view.rotation.y = atan2(-to.x, -to.z) + [0.35, -0.2, 0.55, -0.45, 0.1][_here.size() % 5]
	add_child(mate)
	var body: Node3D = load(path).new()
	body.player = mate
	mate.view.add_child(body)
	body.set_rim(Color.BLACK)
	for mesh: VisualInstance3D in body.figure.find_children("*", "VisualInstance3D", true, false):
		mesh.layers |= FILL_LAYER
	_here.append([mate, body, mate.view.rotation.y])


func _ground(place: Vector2) -> float:
	var ask := PhysicsRayQueryParameters3D.create(Vector3(place.x, 2.6, place.y), Vector3(place.x, -3.0, place.y), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	return hit.position.y if hit else MapData.POINT_H


func step(dt: float) -> void:
	_clock += dt
	_wait -= dt
	if _coming and _wait <= 0.0 and dt > 0.0:
		_wait = BUILD_EVERY
		_add(_coming.pop_front())
	for i in _here.size():
		var one: Array = _here[i]
		# they look about, each in their own time
		one[0].head.rotation.x = sin(_clock * 0.31 + i * 2.1) * 0.05
		one[0].view.rotation.y = one[2] + sin(_clock * (0.17 + i * 0.023) + i * 1.7) * 0.10
		one[1].show_act(-1, 0, 0.0, dt)
	_frame(dt)


## The middle of the picture is kept in the free part of the screen, whatever its shape, by shifting the lens and not
## by turning the camera: that would bend the picture.
func _frame(dt: float) -> void:
	var page := _camera.get_viewport().get_visible_rect().size
	var mouse := _camera.get_viewport().get_mouse_position() / page * 2.0 - Vector2.ONE
	_lean = _lean.lerp(mouse.clampf(-1.0, 1.0), 1.0 - exp(-dt * 2.5))
	var from: Vector3 = shot.camera
	var way := Basis.looking_at(shot.at - from)
	from += way * Vector3(sin(_clock * 0.11) * SWAY.x + _lean.x * FOLLOW.x, sin(_clock * 0.083 + 1.0) * SWAY.y - _lean.y * FOLLOW.y, 0.0)
	_camera.global_transform = Transform3D(Basis.looking_at(shot.at - from), from)
	var near := 0.05
	var tall := 2.0 * near * tan(deg_to_rad(shot.fov) / 2.0) * maxf(1.0, 16.0 / 9.0 / (page.x / page.y)) # a narrow screen sees as much across
	var wide := tall * page.x / page.y
	_camera.set_frustum(tall, Vector2(-(middle - 0.5) * wide, 0.0), near, 400.0)
