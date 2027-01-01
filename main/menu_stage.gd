extends Node3D
## The picture behind every page outside a match: the map that is up, the cart standing in its middle, a few
## heroes waiting around it and a camera that never quite stands still. In a crew they are the crew, each as the hero
## they last played. The camera's picture moves aside for a page. main/view.gd brings it and takes it away.

const Finish := preload("res://ui/finish.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Desiri := preload("res://desiri_look/look.gd")
const Glide := preload("res://ui/glide.gd")

## Where the camera stands and what it looks at, and where the heroes stand. The first place is the nearest to the
## camera and gets the smallest of them; the second is yours in a crew; the fifth is for a full crew only.
## Metres; the cart is at 0, 0.
const SHOTS := {
	"hill": {
		"camera": Vector3(-7.2, 1.75, 6.4), "at": Vector3(0.0, 1.55, 0.0), "fov": 34.0,
		"stand": [Vector2(-3.4, 2.7), Vector2(-1.3, 2.5), Vector2(-3.0, -0.6), Vector2(1.55, 2.35), Vector2(-2.7, 1.0)],
	},
	"ring": { # through the open side: a wall stands to the left and right of the middle
		"camera": Vector3(-3.6, 1.9, -8.4), "at": Vector3(0.0, 1.75, 0.0), "fov": 37.0,
		"stand": [Vector2(-1.86, -3.48), Vector2(0.25, -2.86), Vector2(-2.72, -0.95), Vector2(1.79, -2.44), Vector2(-2.16, -2.2)],
	},
	"valla": {
		"camera": Vector3(-7.4, 1.95, 6.6), "at": Vector3(0.0, 1.75, 0.0), "fov": 34.0,
		"stand": [Vector2(-3.4, 2.7), Vector2(-1.3, 2.5), Vector2(-3.0, -0.6), Vector2(1.55, 2.35), Vector2(-2.7, 1.0)],
	},
	"city": {
		"camera": Vector3(-1.6, 1.6, 9.0), "at": Vector3(0.0, 1.55, 0.0), "fov": 36.0,
		"stand": [Vector2(-0.75, 3.3), Vector2(0.85, 2.5), Vector2(-2.35, 1.5), Vector2(2.15, 1.7), Vector2(-1.5, 1.9)],
	},
}
const SWAY := Vector3(0.42, 0.10, 0.0) # metres the camera drifts to either side
const FOLLOW := Vector2(0.16, 0.07) # and how far it leans after the mouse
const FILL := Color("ffe9cf") # a soft light from the camera's side, on the heroes alone: some stand in the cart's shadow
const FILL_LAYER := 1 << 18
const BUILD_EVERY := 0.05 # seconds from one hero to the next, so that nothing stops while they come
const FADE := 0.35
## How the picture sits, as the drawings have it: [where across the screen what is looked at is, how near].
const VIEWS := {
	"home": [0.64, 1.0], # the left belongs to the buttons
	"page": [0.64 - 76.0 / 1920.0, 1.0],
	"social": [0.5 + 0.14 * 0.9 - 285.4 / 1920.0, 0.9], # further off, and well aside of the list
}
const SOLO := 4 # who stands there when there is no crew
const SEATS := [2, 3, 0, 4] # where the others of a crew go, you being at the second
const SMALL := 1.4 # eyes lower than this stand in front
const OVER := {"sella": 0.5, "anka": 0.62, "bali": 0.25, "lejen": 0.42} # metres over their eyes that the name goes, where it is more than the usual
const USUAL_OVER := 0.32

var shot := {}
var wearing := Callable() ## func(hero, part) -> the skin you last wore. What others wear is not known here.
var own := "" ## Your hero, who is among them when you are alone.
var middle := Glide.new(0.64, 0.75)
var near := Glide.new(1.0, 0.75)
var _camera: Camera3D
var _fill := DirectionalLight3D.new()
var _here: Array = [] # {hero, seat, id, name, you, skins, mate, body, look, shown}
var _coming: Array = [] # {hero, seat, id, name, you, skins}, not built yet
var _asked := {} # the bodies asked for off the disk and not taken up yet
var _solo: Array[String] = [] # who is there when you are alone
var _crew: Array = [] # as last asked: [{id, name, hero, you}]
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


## Up for this map, with other heroes than last time. `only`: these and nobody else.
func open(key: String, only: Array[String] = []) -> void:
	close()
	shot = SHOTS.get(key, SHOTS.hill)
	var way: Vector3 = shot.at - shot.camera
	_fill.rotation = Vector3(deg_to_rad(-28.0), atan2(-way.x, -way.z) - deg_to_rad(24.0), 0.0)
	_solo = only.duplicate()
	if not _solo:
		for hero: Dictionary in Heroes.list():
			if _built(hero.key):
				_solo.append(hero.key)
		_solo.shuffle()
		if _built(own):
			_solo.erase(own)
			_solo.push_front(own)
		_solo.resize(mini(SOLO, _solo.size()))
	_cast()
	step(0.0)


func close() -> void:
	for one: Dictionary in _here:
		one.mate.queue_free()
	_here.clear()
	_coming.clear()


func coming() -> int:
	return _coming.size()


## Who stands there: a crew, [{id, name, hero, you}], you first; or nobody in particular.
func crew(people: Array) -> void:
	if people == _crew:
		return
	_crew = people.duplicate(true)
	if shot:
		_cast()


## You may have put on something else.
func look_again() -> void:
	if shot and (_here + _coming).any(func(one: Dictionary) -> bool: return not one.get("gone", false) and (one.you or not _crew) and one.skins != _skins(one.hero)):
		_cast()


## The picture moves to where a page leaves room for it: "home", "page" or "social".
func aim(view: String) -> void:
	middle.to(VIEWS[view][0])
	near.to(VIEWS[view][1])


static func _built(key: String) -> bool:
	return key != "" and ResourceLoader.exists("res://heroes/%s_body.gd" % key) # nobody in a stand-in body


func _skins(key: String) -> Dictionary:
	return {"outfit": wearing.call(key, "outfit"), "weapon": wearing.call(key, "weapon")} if wearing.is_valid() else {}


## Who is to be at which place: [{hero, seat, id, name, you, skins}]. With nobody else there, all of them are yours.
func _parts() -> Array:
	var out := []
	if not _crew:
		var keys := _solo.duplicate()
		keys.sort_custom(func(a: String, b: String) -> bool: return _eye(a) < _eye(b))
		for i in keys.size():
			out.append({"hero": keys[i], "seat": i, "id": -1 - i, "name": "", "you": false, "skins": _skins(keys[i])})
		return out
	var free := SEATS.duplicate()
	var taken := {}
	for person: Dictionary in _crew.slice(0, shot.stand.size()):
		var key: String = person.hero
		if not _built(key): # not known: somebody who is not there already, the same one every time
			var spare: Array = Heroes.list().map(func(h: Dictionary) -> String: return h.key).filter(
					func(k: String) -> bool: return _built(k) and not taken.has(k))
			key = own if person.you and _built(own) else spare[absi(hash(person.name)) % spare.size()]
		taken[key] = true
		var seat := 1
		if not person.you:
			seat = free.pop_front()
			if _eye(key) < SMALL and 0 in free:
				free.push_front(seat)
				free.erase(0)
				seat = 0
		out.append({"hero": key, "seat": seat, "id": person.id, "name": person.name, "you": person.you, "skins": _skins(key) if person.you else {}})
	return out


## Whoever is already standing where they are wanted stays; the others fade out and the new ones come one by one.
func _cast() -> void:
	var wanted := _parts()
	_coming.clear()
	var kept := []
	for one: Dictionary in _here:
		var still: Array = wanted.filter(func(p: Dictionary) -> bool: return p.hero == one.hero and p.seat == one.seat and p.skins == one.skins)
		if still and not one.gone:
			one.merge(still[0], true)
			wanted.erase(still[0])
		elif not one.gone:
			one.gone = true
			one.shown.to(0.0)
		kept.append(one)
	_here = kept
	wanted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seat < b.seat)
	for part: Dictionary in wanted:
		var path := "res://heroes/%s_body.gd" % part.hero
		if not ResourceLoader.has_cached(path) and not _asked.has(path):
			ResourceLoader.load_threaded_request(path)
			_asked[path] = true
		_coming.append(part)


## Closing while one is still being read off the disk breaks it off with errors.
func _exit_tree() -> void:
	for path: String in _asked:
		ResourceLoader.load_threaded_get(path)
	_asked.clear()


## Where each one's name goes, on the screen: [{key, name, you, at}].
func tags() -> Array:
	var out := []
	for one: Dictionary in _here:
		if one.gone or one.name == "":
			continue
		var over: Vector3 = one.mate.position + Vector3.UP * (one.mate.hero.eye + OVER.get(one.hero, USUAL_OVER))
		if not _camera.is_position_behind(over):
			out.append({"key": one.id, "name": one.name, "you": one.you, "at": _camera.unproject_position(over)})
	return out


static func _eye(key: String) -> float:
	return load("res://heroes/%s.gd" % key).make().eye


func _add(part: Dictionary) -> void:
	var path := "res://heroes/%s_body.gd" % part.hero
	var place: Vector2 = shot.stand[part.seat]
	var mate := Finish.Mate.new()
	mate.slot = 100 + part.seat
	mate.hero = load("res://heroes/%s.gd" % part.hero).make()
	mate.skins = part.skins
	mate.add_child(mate.view)
	mate.view.add_child(mate.head)
	mate.head.position.y = mate.hero.eye
	mate.position = Vector3(place.x, _ground(place), place.y)
	var to: Vector3 = _camera.global_position - mate.position
	mate.view.rotation.y = atan2(-to.x, -to.z) + [0.35, -0.2, 0.55, -0.45, 0.1][part.seat]
	add_child(mate)
	var body: Node3D = (ResourceLoader.load_threaded_get(path) if _asked.erase(path) else load(path)).new()
	body.player = mate
	mate.view.add_child(body)
	body.set_rim(Color.BLACK)
	var meshes: Array = body.figure.find_children("*", "VisualInstance3D", true, false)
	for mesh: VisualInstance3D in meshes:
		mesh.layers |= FILL_LAYER
	var one := part.duplicate()
	one.merge({"mate": mate, "body": body, "look": mate.view.rotation.y, "shown": Glide.new(0.0, FADE), "gone": false,
			"meshes": meshes.filter(func(m: Node) -> bool: return m is GeometryInstance3D)})
	_fade(one)
	one.shown.to(1.0)
	_here.append(one)


func _fade(one: Dictionary) -> void:
	for mesh: GeometryInstance3D in one.meshes:
		if is_instance_valid(mesh):
			mesh.transparency = 1.0 - one.shown.value


func _ground(place: Vector2) -> float:
	var ask := PhysicsRayQueryParameters3D.create(Vector3(place.x, 2.6, place.y), Vector3(place.x, -3.0, place.y), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	return hit.position.y if hit else MapData.point_y()


func step(dt: float) -> void:
	_clock += dt
	_wait -= dt
	if _coming and _wait <= 0.0 and dt > 0.0:
		var path := "res://heroes/%s_body.gd" % _coming[0].hero
		# not while it is still on its way off the disk
		if not _asked.has(path) or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_wait = BUILD_EVERY
			_add(_coming.pop_front())
	for one: Dictionary in _here.duplicate():
		var i: int = one.seat
		if one.shown.step(dt):
			_fade(one)
		if one.gone and one.shown.value <= 0.0:
			one.mate.queue_free()
			_here.erase(one)
			continue
		# they look about, each in their own time
		one.mate.head.rotation.x = sin(_clock * 0.31 + i * 2.1) * 0.05
		one.mate.view.rotation.y = one.look + sin(_clock * (0.17 + i * 0.023) + i * 1.7) * 0.10
		one.body.show_act(-1, 0, 0.0, dt)
	middle.step(dt)
	near.step(dt)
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
	var front := 0.05
	var tall := 2.0 * front * tan(deg_to_rad(shot.fov) / 2.0) * maxf(1.0, 16.0 / 9.0 / (page.x / page.y)) # a narrow screen sees as much across
	tall /= near.value
	var wide := tall * page.x / page.y
	_camera.set_frustum(tall, Vector2(-(middle.value - 0.5) * wide, 0.0), front, 400.0)
