extends Control
## Your crew's pings over the world (main/pings.gd), seen through walls and the same size at any distance:
## a mint pin for a place, a warning sign in the enemy's colour for an enemy, an amber point up under the
## cart, each with who pinged and how far. Held at the edge when out of view. Under the rest of the HUD.

const Look := preload("res://ui/look.gd")
const Faces := preload("res://ui/faces.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Pings := preload("res://main/pings.gd")

const MINT := Color("7ff0c4")
const POPS := 0.18 # seconds it takes to land
const FADES := 0.6 # seconds it takes to go
const LIFT := 46.0 # an enemy's stands over the bar and name above their head
const CART_HIGH := 0.7 # metres up the cart that its point aims at
const CLEAR := 84.0 # pixels from the crosshair within which a mark thins out
const MARGIN := Vector2(66, 90) # of the edge it is held at
const APART := 50.0 # two nearer than this are stacked
const BIG := 1.25 # of the shapes below

var hud: Node


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var camera: Camera3D = hud.camera
	if not Session.local or not camera or not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	var live: Dictionary = hud.game.pings.live
	var owners := live.keys()
	owners.sort_custom(func(a: int, b: int) -> bool: return live[a].age > live[b].age) # the newest on top
	var taken: Array[Vector2] = []
	for owner: int in owners:
		_one(camera, owner, live[owner], taken)
	draw_set_transform(Vector2.ZERO)


func _one(camera: Camera3D, owner: int, ping: Dictionary, taken: Array[Vector2]) -> void:
	var k: float = hud.settings.hud_size * BIG
	var world: Vector3 = ping.at
	if ping.kind == Pings.CART:
		world = hud.cart_at + Vector3(0, CART_HIGH, 0)
	var mid := size / 2.0
	var lift := LIFT * k if ping.kind == Pings.ENEMY else 0.0
	var local := camera.global_transform.affine_inverse() * world
	var at := Vector2.ZERO
	var beyond := local.z >= -0.1
	if not beyond:
		at = camera.unproject_position(world) - Vector2(0, lift)
		beyond = not Rect2(MARGIN, size - MARGIN * 2.0).has_point(at)
	var toward := Vector2.ZERO
	if beyond:
		var d := at - mid if local.z < -0.1 else Vector2(local.x, -local.y)
		toward = d.normalized() if d.length() > 0.01 else Vector2.DOWN
		at = _edge(toward, ping.kind)
	var centre := at + Vector2(0, (14.0 if ping.kind == Pings.CART else -20.0) * k)
	while taken.any(func(other: Vector2) -> bool: return other.distance_to(centre) < APART * k):
		at.y -= APART * 1.2 * k
		centre.y -= APART * 1.2 * k
	taken.append(centre)

	# out of the way of what you aim at
	var thin := not beyond and (centre.distance_to(mid) < CLEAR or at.distance_to(mid) < CLEAR * 0.6)
	var alpha := clampf((Pings.LASTS - ping.age) / FADES, 0.0, 1.0) * (0.4 if thin else 1.0)
	var land := 1.0 - clampf(ping.age / POPS, 0.0, 1.0)
	draw_set_transform(at, 0.0, Vector2.ONE * (1.0 + 0.8 * land * land) * (0.7 if thin else 1.0))
	var color: Color = {Pings.PLACE: MINT, Pings.ENEMY: Look.foe, Pings.CART: Look.AMBER}[ping.kind]
	match ping.kind:
		Pings.PLACE:
			_pin(Color(color, alpha), k)
		Pings.ENEMY:
			_warning(Color(color, alpha), k)
		Pings.CART:
			_point(Color(color, alpha), k)
	var middle := Vector2(0, (8.0 if ping.kind == Pings.CART else -20.0) * k)
	if beyond:
		_arrow(middle, toward, Color(color, alpha), k)
	if thin:
		return
	var from: Node3D = hud.watch.camera if hud.watch else Session.local
	var metres := from.global_position.distance_to(hud.cart_at if ping.kind == Pings.CART else world)
	# over the mark, under it for the cart's: never on what it marks
	_who(owner, metres, (46.0 if ping.kind == Pings.CART else -56.0) * k, Color(Look.pale(color), alpha), k)


## Where on the rim of the screen a mark out of view waits: clear of the score, the map and the numbers.
func _edge(toward: Vector2, kind: int) -> Vector2:
	var mid := size / 2.0
	var room := mid - MARGIN
	var at := mid + toward * minf(room.x / maxf(absf(toward.x), 0.001), room.y / maxf(absf(toward.y), 0.001))
	if absf(at.x - mid.x) < 340 and at.y < hud.mark_top:
		at.y = hud.mark_top
	if at.x < 540 and at.y < 280:
		at.y = 280
	if at.y > size.y - 270 and (at.x < 700 or at.x > size.x - 700):
		at.y = size.y - 270
	return _clear_of_cart(at, kind)


## The cart's own mark waits on the rim too: a ping's goes under it, or over it where there is no room.
## A cart ping hangs below its point, every other stands above its spot.
func _clear_of_cart(at: Vector2, kind: int) -> Vector2:
	var cart: Vector2 = hud.cart_mark
	var tall := 80.0 if kind == Pings.CART else 0.0
	var over := at.y - cart.y
	if cart == Vector2.INF or absf(at.x - cart.x) > 170.0 or over < -75.0 - tall or over > 120.0 - tall:
		return at
	at.y = cart.y + 120.0 - tall if cart.y + 210.0 < size.y else cart.y - 75.0 - tall
	return at


## Who pinged, and how far it is: a face and a number, side by side and centred.
func _who(owner: int, metres: float, y: float, color: Color, k: float) -> void:
	var words := "%d m" % roundi(metres)
	var tall := maxi(roundi(22 * k), 16)
	var r := 14.0 * k
	var p: Node = Session.players.get(owner)
	var wide := r * 2.0 + 5.0 * k + Look.width(words, tall, "black")
	var left := -wide / 2.0
	if p:
		var face := Vector2(left + r, y)
		draw_circle(face, r + 2.5 * k, Color(Look.TEAL, color.a), true, -1.0, true)
		Faces.round_one(self, Heroes.hero(Heroes.shown(p, hud.game.picks.hero_of(owner))), face, r, Color(1, 1, 1, color.a))
		draw_circle(face, r + 1.0 * k, color, false, 2.0 * k, true)
	Look.num(self, Vector2(left + r * 2.0 + 5.0 * k, y + tall * 0.36), words, tall, color, -1)


## A place: a pin whose tip is the spot.
func _pin(color: Color, k: float) -> void:
	var head := Vector2(0, -26) * k
	var shape := PackedVector2Array()
	for i in 25:
		shape.append(head + Vector2.from_angle(PI * 0.8 + PI * 1.4 * i / 24.0) * 14.0 * k)
	shape.append(Vector2.ZERO)
	_filled(shape, color, k)
	draw_circle(head, 5.0 * k, Color(Look.TEAL, color.a), true, -1.0, true)


## An enemy: a warning sign, its foot on the spot.
func _warning(color: Color, k: float) -> void:
	_filled(PackedVector2Array([Vector2(0, -40) * k, Vector2(23, 0) * k, Vector2(-23, 0) * k]), color, k)
	var ink := Color(Look.TEAL, color.a)
	draw_rect(Rect2(Vector2(-3, -27) * k, Vector2(6, 15) * k), ink)
	draw_rect(Rect2(Vector2(-3, -9) * k, Vector2(6, 5) * k), ink)


## The cart: a point up from below it.
func _point(color: Color, k: float) -> void:
	_filled(PackedVector2Array([Vector2(0, 0) * k, Vector2(22, 19) * k, Vector2(14, 27) * k, Vector2(0, 14) * k,
			Vector2(-14, 27) * k, Vector2(-22, 19) * k]), color, k)


func _filled(shape: PackedVector2Array, color: Color, k: float) -> void:
	var shadow := shape.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(0, 3) * k
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3 * color.a))
	draw_colored_polygon(shape, color)
	Look.outline(self, shape, Color(Look.TEAL, color.a), 3.0 * k)


## Out of view: which way to turn.
func _arrow(middle: Vector2, toward: Vector2, color: Color, k: float) -> void:
	var tip := middle + toward * 44.0 * k
	var side := toward.orthogonal() * 10.0 * k
	_filled(PackedVector2Array([tip, tip - toward * 12.0 * k + side, tip - toward * 12.0 * k - side]), color, k)
