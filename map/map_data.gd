class_name MapData
extends RefCounted
## Single source of truth for the map that is up. use() says which: "city" is written down here, box by box;
## any other is free ground in map/<key>/, see map/terrain.gd, and everything below asks that first.
## The city: sketch x is world x, sketch y is world z. Only the left half (crew 0, x <= 0) is authored; the
## right half is the same thing turned 180 degrees about the vertical axis.

enum Route { CANAL, ARCADE, ROOFTOPS }

const WALL_H := 8.0
const BLOCK_H := 6.0
const COVER_H := 1.3
const ARCADE_ROOF_H := 5.0
const ARCADE_WALL_H := 7.0 # its wall to the rooftops, above any jump from there
const ROOFTOP_H := 3.0
const PARAPET_H := 1.1 # waist-high edge on the roof's drops, jumpable
const PARAPET_T := 0.3
const PITCH := 1.12 # rise of a roof over its half width: 48 degrees, and nobody stands on more than 45.8
const SCREEN_H := 3.6 # the two walls before the ways out of a spawn room
const LANDMARK_TOP := 21.5 # the round bodies of the tower and the mill, a cone on top: seen from the point over the hall's roofs
const LANDMARK_R := 2.9
const HALL_H := 7.0 # the broken hall's walls; nothing below 5 m, so no jump reaches a top
const HALL_BROKEN_H := 5.2
const HALL_T := 0.7
const DECK_Y := 2.6 # underside of the hall's balconies and of the roof over the south tunnel room
const HALL_ROOF_Y := 5.6 # roof over the balconies only: a beam up to HALL_H, and tiles over it
const POINT_H := 0.4
const POINT_HALF := 7.0
const POINT_APRON := 0.8 # sloped edge so the point is walkable from every side
const ROOM_DOOR_H := 2.6
const ROOM_WALL_T := 0.6
const BARRIER_T := 0.1
const DOOR_H := 4.0
const BOUNDS := AABB(Vector3(-82, 0, -25.5), Vector3(164, WALL_H, 51)) # inner playable box

# The two hidden tunnel rooms of the left half, used by crew 1. The right half's, turned 180 degrees,
# are used by crew 0. NORTH is inside the block beside the canal, SOUTH under the roof beside the rooftops.
# A door: `plane` is the barrier's thin box (x0 x1 y0 y1 z0 z1), `out` a spot just outside, `face` what
# someone inside looks at to head for it (the way round the inner wall), `way` the walk from the middle.
enum Room { NORTH, SOUTH }

const _ROOMS := [
	{ # north
		"spots": [[-50.0, 0, -10.5], [-50.0, 0, -9.0], [-50.0, 0, -7.5], [-48.7, 0, -10.0], [-48.7, 0, -8.3]],
		# boxes someone can be in and be "in the room": x0 x1 y0 y1 z0 z1, doorways included
		"space": [[-56.4, -42.6, -0.5, 3.4, -13.9, -5.6], [-55, -53, -0.5, 2.6, -14.5, -13.9],
			[-46, -44, -0.5, 2.6, -5.6, -5.0], [-42.6, -42.0, -0.5, 2.6, -10.5, -8.5]],
		"doors": [
			{"plane": [-55, -53, 0, 2.6, -14.5, -14.4], "out": [-54, 0, -16.5], "face": [-52.5, 0, -6.6], "lamp": [-54, 2.75, -14.0], "trail": [[-49.8, -9], [-51, -6.6], [-54, -6.6], [-54, -13.8]]}, # canal
			{"plane": [-46, -44, 0, 2.6, -5.1, -5.0], "out": [-45, 0, -3.0], "face": [-47.3, 0, -13.4], "lamp": [-45, 2.75, -5.5], "trail": [[-49.8, -9], [-49, -12.9], [-45, -12.9], [-45, -5.8]]}, # arcade
			{"plane": [-42.1, -42.0, 0, 2.6, -10.5, -8.5], "out": [-40.4, 0, -9.5], "face": [-47.3, 0, -12.4], "lamp": [-42.5, 2.75, -9.5], "trail": [[-49.8, -9], [-49, -12.9], [-45.3, -12.9], [-43.8, -9.5], [-42.7, -9.5]]}, # cut-through
		],
	},
	{ # south
		"spots": [[-51.6, 0, 8.0], [-51.6, 0, 9.6], [-50.2, 0, 8.8], [-48.8, 0, 8.0], [-48.8, 0, 9.6]],
		"space": [[-56.4, -42.6, -0.5, 2.5, 5.6, 13.9], [-52.3, -46.9, -0.5, 5.5, 12.4, 13.9],
			[-57.0, -56.4, -0.5, 2.5, 8.5, 10.5], [-42.6, -42.0, -0.5, 2.5, 5.6, 7.4], [-48.6, -46.9, 2.5, 5.5, 13.9, 14.5]],
		"doors": [
			{"plane": [-57.0, -56.9, 0, 2.6, 8.5, 10.5], "out": [-58.8, 0, 9.5], "face": [-54.4, 0, 6.6], "lamp": [-56.5, 2.45, 9.5], "trail": [[-50, 9], [-51.5, 6.6], [-55.3, 6.6], [-55.3, 9.5], [-56.3, 9.5]]}, # base yard
			{"plane": [-42.1, -42.0, 0, 2.6, 5.6, 7.4], "out": [-40.4, 0, 6.5], "face": [-46.2, 0, 12.2], "lamp": [-42.5, 2.45, 6.5], "trail": [[-50, 9], [-47.5, 11.3], [-45, 11.6], [-44, 6.5], [-42.7, 6.5]]}, # cut-through
			{"plane": [-48.6, -46.9, 3.0, 5.6, 14.4, 14.5], "out": [-47.8, 3, 16.0], "face": [-52.5, 0, 13.1], "lamp": [-47.8, 5.45, 14.0], "trail": [[-50, 9], [-53.5, 11.5], [-53.5, 13.15], [-52.9, 13.15]]}, # rooftops
		],
	},
]

# Cart paths on the left half, point to base: [x, floor y, z].
const _PATHS := [
	[[0, 0.4, 0], [-7, 0.4, 0], [-7.8, 0, 0], [-18.5, 0, 0], [-18.5, 0, -20], [-61.5, 0, -20],
		[-61.5, 0, 0], [-72, 0, 0]],
	[[0, 0.4, 0], [-7, 0.4, 0], [-7.8, 0, 0], [-72, 0, 0]],
	[[0, 0.4, 0], [-7, 0.4, 0], [-7.8, 0, 0], [-18.5, 0, 0], [-18.5, 0, 20], [-22, 0, 20],
		[-29, 3, 20], [-50, 3, 20], [-57, 0, 20], [-61.5, 0, 20], [-61.5, 0, 0], [-72, 0, 0]],
]

const STALLS := [[-25.5, 4.1], [-30.0, -4.1], [-52.6, -4.1], [-54.6, 4.1]] # counters in the arcade: x, z

const MAPS: Array[String] = ["hill", "ring", "valla", "city"] ## In the order of a list. The first is the usual one.
const YARD := "yard" ## The practice yard, map/yard/: not one of MAPS, so no list, turn or server offers it.
const TITLES := {"hill": "The hill", "ring": "Danton", "valla": "Valla", "city": "The city"}
const CITY_ROUTES: Array[String] = ["Canal", "Arcade", "Roofs"]

static var key := "city" ## The map that is up.
static var terrain: Terrain ## Its ground, null for the city.
static var edition := 0 ## Goes up with every change: whatever is remembered about a map is remembered for one of these.
static var _terrains := {} # key -> Terrain

static var _cache_solids: Array[Dictionary] = []
static var _cache_hulls: Array[Dictionary] = []
static var _cache_planes: Array = [] # of each hull: [bounds, planes]
static var _cache_ramps: Array[Dictionary] = []
static var _cache_waypoints := PackedVector3Array()
static var _cache_links: Array[Vector2i] = []
static var _cache_barriers: Array[Dictionary] = []
static var _cache_room_points := {} # waypoint index -> the crew whose room it is in


## Puts another map up. The solid world has to follow: main/game.gd does both.
static func use(name: String) -> void:
	if name not in MAPS and name != YARD or name == key:
		return
	key = name
	edition += 1
	terrain = ground(name)


## The ground of a map, null for the city. Read once.
static func ground(name: String) -> Terrain:
	if name != "city" and not _terrains.has(name):
		_terrains[name] = load("res://map/yard/yard.gd").new() if name == YARD else Terrain.new(name)
	return _terrains.get(name)


static func route_names() -> Array[String]:
	return terrain.route_names if terrain else CITY_ROUTES


static func route_count() -> int:
	return route_names().size()


## How high the floor of the point lies, and so the cart while it stands there.
static func point_y() -> float:
	return terrain.plan.point.y if terrain and terrain.plan.has("point") else POINT_H # the practice yard has no point


## On the point, feet at `p`.
static func on_point(p: Vector3) -> bool:
	if p.y <= -0.5 or p.y >= point_y() + 2.5:
		return false
	if terrain:
		return Vector2(p.x, p.z).length() <= Terrain.POINT_REACH
	return absf(p.x) <= Tuning.POINT_REACH and absf(p.z) <= Tuning.POINT_REACH


## Whose base `p` is in, or -1. The city's begin at its spawn rooms, `edge` metres out.
static func base_of(p: Vector3, edge := 75.0) -> int:
	if terrain:
		return 0 if terrain.in_base(0, p) else 1 if terrain.in_base(1, p) else -1
	if absf(p.x) < edge or absf(p.z) > 14.5:
		return -1
	return 0 if p.x < 0.0 else 1


## In the spawn rooms of either crew: past `edge` metres from the middle in the city.
static func at_base(p: Vector3, edge := 75.0) -> bool:
	return base_of(p) >= 0 if terrain else absf(p.x) >= edge


## Where nothing may be put and nothing gets in: a tunnel room or a spawn room.
static func kept(p: Vector3, edge := 75.0) -> bool:
	return room_of(0, p) >= 0 or room_of(1, p) >= 0 or at_base(p, edge)


## Flat, the way from `p` toward the base of `crew`.
static func homeward(crew: int, p: Vector3) -> Vector3:
	if not terrain:
		return Vector3(-1.0 if crew == 0 else 1.0, 0, 0)
	var to: Vector3 = terrain.base_middle[crew] - p
	return Vector3(to.x, 0, to.z).normalized()


## Below this somebody has fallen off the map.
static func low() -> float:
	return terrain.low if terrain else -INF


static func rotate_point(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.y, -p.z)


static func rotate_box(b: AABB) -> AABB:
	return AABB(Vector3(-b.end.x, b.position.y, -b.end.z), b.size)


static func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> AABB:
	return AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0))


static func _left_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(kind: String, b: AABB) -> void: out.append({"kind": kind, "box": b})
	add.call("floor", _box(-84, 0, -0.5, 0, -28, 28))
	# Outer walls
	add.call("wall", _box(-66, 0, 0, WALL_H, -27.5, -25.5))
	add.call("wall", _box(-66, 0, 0, WALL_H, 25.5, 27.5))
	add.call("wall", _box(-68, -66, 0, WALL_H, -27.5, -13))
	add.call("wall", _box(-68, -66, 0, WALL_H, 13, 27.5))
	# Base
	add.call("wall", _box(-83.5, -68, 0, WALL_H, -14.5, -13))
	add.call("wall", _box(-83.5, -68, 0, WALL_H, 13, 14.5))
	add.call("wall", _box(-83.5, -82, 0, WALL_H, -13, 13))
	# Spawn room front with its two exits at z = -6 and 6
	add.call("wall", _box(-76, -75, 0, WALL_H, -13, -8))
	add.call("wall", _box(-76, -75, 0, WALL_H, -4, 4))
	add.call("wall", _box(-76, -75, 0, WALL_H, 8, 13))
	add.call("wall", _box(-76, -75, DOOR_H, WALL_H, -8, -4))
	add.call("wall", _box(-76, -75, DOOR_H, WALL_H, 4, 8))
	# A wall before each: nobody down the arcade sees who comes back
	add.call("screen", _box(-72.7, -72.1, 0, SCREEN_H, -8.6, -4.6))
	add.call("screen", _box(-72.7, -72.1, 0, SCREEN_H, 4.6, 8.6))
	_add_yard(add)
	# Solid blocks; the west one is hollow (the north tunnel room)
	_add_north_room(add)
	add.call("block", _box(-38, -22, 0, BLOCK_H, -14.5, -5))
	_add_high_roof(add)
	# Arcade
	for x: float in [-50.0, -35.0]:
		add.call("pillar", _box(x, x + 2, 0, ARCADE_ROOF_H, -4.9, -3.1))
		add.call("pillar", _box(x, x + 2, 0, ARCADE_ROOF_H, 3.1, 4.9))
	add.call("roof", _box(-57, -22, ARCADE_ROOF_H, ARCADE_ROOF_H + 0.5, -5, 5))
	# market stalls, 3.3 m clear of the cart's line, none before a tunnel door
	for at: Array in STALLS:
		add.call("cover", _box(at[0] - 0.55, at[0] + 0.55, 0, COVER_H, at[1] - 0.8, at[1] + 0.8))
	# Low cover (slivers against walls closed up)
	add.call("cover", _box(-34, -28, 0, COVER_H, -25.5, -22.9))
	add.call("cover", _box(-49, -43, 0, COVER_H, -17.2, -14.5))
	add.call("cover", _box(-39, -34, ROOFTOP_H, ROOFTOP_H + COVER_H, 23.4, 25.5))
	# Rooftop lane
	add.call("raised", _box(-50, -29, 0, ROOFTOP_H, 14.5, 25.5))
	_add_hall(add)
	return out


## The haulers' yard: low cover beside the last metres of every way, and what they work with along the walls.
static func _add_yard(add: Callable) -> void:
	for s: float in [1.0, -1.0]:
		var at := func(x0: float, x1: float, h: float, z0: float, z1: float) -> AABB:
			return _box(x0, x1, 0, h, minf(z0 * s, z1 * s), maxf(z0 * s, z1 * s))
		add.call("cover", at.call(-67.05, -65.95, COVER_H, 4.0, 6.8))
		add.call("cover", at.call(-70.6, -67.8, COVER_H, 10.05, 11.15))
		add.call("cover", at.call(-66.15, -65.05, COVER_H, 14.2, 17.0))
		# the corner of the yard: a stack as high as the wall is worked, a bench, a rack
		add.call("prop", at.call(-66.0, -64.2, 2.3, 23.6, 25.5))
		add.call("prop", at.call(-63.6, -61.2, 0.95, 24.7, 25.5))
		add.call("prop", at.call(-60.6, -58.4, 2.3, 24.9, 25.5))
		# the spawn room: racks on the back wall
		add.call("prop", at.call(-82.0, -81.5, 2.3, 5.6, 9.4))
	add.call("cover", _box(-65.95, -64.35, 0, COVER_H, 3.0, 4.1)) # the southern stack goes round a corner


## The middle: a broken hall round the point, a balcony on each side. North is z < 0; the south half
## is the north mirrored.
static func _add_hall(add: Callable) -> void:
	for s: float in [1.0, -1.0]:
		var at := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> AABB:
			return _box(x0, x1, y0, y1, minf(z0 * s, z1 * s), maxf(z0 * s, z1 * s))
		var t := HALL_T
		# west wall: a side door under the balcony, the big gate between the two halves
		add.call("wall", at.call(-15, -15 + t, 0, HALL_H, -15.5, -12.6))
		add.call("wall", at.call(-15, -15 + t, DECK_Y, HALL_H, -12.6, -10.2)) # over the side door
		add.call("wall", at.call(-15, -15 + t, 0, HALL_H, -10.2, -6.6))
		add.call("wall", at.call(-15, -15 + t, 0, HALL_BROKEN_H, -6.6, -3.4)) # broken, by the gate
		# back wall: a door under the balcony, two windows to shoot the balcony through
		var front := -15.5 + t
		add.call("wall", at.call(-15, -10.4, 0, HALL_H, -15.5, front))
		add.call("wall", at.call(-10.4, -7.8, DECK_Y, HALL_H, -15.5, front)) # over the back door
		add.call("wall", at.call(-7.8, -5.0, 0, 6.2, -15.5, front))
		add.call("wall", at.call(-5.0, -2.4, 0, 3.3, -15.5, front)) # window: 1.6 m, nobody fits through
		add.call("wall", at.call(-5.0, -2.4, 4.9, 6.2, -15.5, front))
		add.call("wall", at.call(-2.4, 0, 0, HALL_H, -15.5, front))
		# under the balcony
		add.call("pillar", at.call(-10.6, -9.6, 0, DECK_Y, -10.6, -9.6))
		add.call("pillar", at.call(-3.6, -2.6, 0, DECK_Y, -10.6, -9.6))
		add.call("wall", at.call(-6.6, -5.9, 0, DECK_Y, -14.8, -12))
		add.call("wall", at.call(-11, -9.8, 0, HALL_BROKEN_H, -6.4, -4)) # a fallen piece of wall
		# the balcony: nothing along its inner edge, so whoever stands there is in the open
		add.call("raised", at.call(-15 + t, 0, DECK_Y, ROOFTOP_H, front, -9.6))
		add.call("roof", at.call(-15, 0, HALL_ROOF_Y, HALL_H, -15.5, -9.6))
		# middle of the back lane: the foot of the tower (north) and of the mill (south), and beside the hall's back
		# door the stump of a wall, so that nobody sees from one end of the city to the other
		add.call("block", at.call(-4, 0, 0, BLOCK_H, -25.5, -18.8))
		add.call("wall", at.call(-7.55, -6.85, 0, 4.0, -18.6, -15.5))
		# low cover: street, point (1.3 m above its floor), back lane
		add.call("cover", at.call(-22, -20.7, 0, COVER_H, -9.8, -7))
		add.call("cover", at.call(-5.6, -2.8, 0, POINT_H + COVER_H, -5, -4.2))
		add.call("cover", at.call(-5.6, -4.8, 0, POINT_H + COVER_H, -4.2, -3))
		add.call("cover", at.call(-12.5, -10.5, 0, COVER_H, -20.6, -18.6))


## Walls with their doorways: `holes` are [from, to] along the wall.
static func _add_wall(add: Callable, kind: String, along_x: bool, fixed0: float, fixed1: float, from: float,
		to: float, height: float, holes: Array) -> void:
	var piece := func(a: float, b: float, y0: float, y1: float) -> void:
		if b - a > 0.001 and y1 - y0 > 0.001:
			add.call(kind, _box(a, b, y0, y1, fixed0, fixed1) if along_x else _box(fixed0, fixed1, y0, y1, a, b))
	var at := from
	for h: Array in holes:
		piece.call(at, h[0], 0.0, height)
		piece.call(h[0], h[1], ROOM_DOOR_H, height)
		at = h[1]
	piece.call(at, to, 0.0, height)


static func _add_north_room(add: Callable) -> void:
	var h := 3.4
	var t := ROOM_WALL_T
	_add_wall(add, "block", true, -14.5, -14.5 + t, -57, -42, h, [[-55.0, -53.0]])
	_add_wall(add, "block", true, -5 - t, -5, -57, -42, h, [[-46.0, -44.0]])
	_add_wall(add, "block", false, -57, -57 + t, -14.5 + t, -5 - t, h, [])
	_add_wall(add, "block", false, -42 - t, -42, -14.5 + t, -5 - t, h, [[-10.5, -8.5]])
	add.call("block", _box(-57, -42, h, BLOCK_H, -14.5, -5))
	# inner walls: no standing spot is in sight of a door
	add.call("inner", _box(-52.7, -52.3, 0, h, -13.9, -7.6))
	add.call("inner", _box(-47.5, -47.1, 0, h, -11.9, -5.6))


## Under the wide roof; its stairs come up through a hut onto the rooftops.
static func _add_south_room(add: Callable) -> void:
	var h := DECK_Y
	var t := ROOM_WALL_T
	_add_wall(add, "block", true, 5, 5 + t, -57, -42, h, [])
	_add_wall(add, "block", true, 14.5 - t, 14.5, -57, -42, h, [])
	_add_wall(add, "block", false, -57, -57 + t, 5 + t, 14.5 - t, h, [[8.5, 10.5]])
	_add_wall(add, "block", false, -42 - t, -42, 5 + t, 14.5 - t, h, [[5.6, 7.4]])
	add.call("inner", _box(-54.6, -54.2, 0, h, 7.6, 13.9))
	add.call("inner", _box(-46.4, -46.0, 0, h, 5.6, 10.6))
	add.call("inner", _box(-52.3, -47.6, 0, h, 12.0, 12.4)) # beside the stairs: no sight up the well
	# the roof, open over the stairs
	for piece in _subtract(_box(-57, -42, DECK_Y, ROOFTOP_H, 5, 14.5), _box(-52.3, -48.4, DECK_Y, ROOFTOP_H, 12.4, 13.9)):
		add.call("raised", piece)
	# the hut over the stairs, doorway onto the rooftop lane
	var deck := ROOFTOP_H
	var top := deck + ROOM_DOOR_H
	add.call("block", _box(-52.9, -52.3, deck, top, 12.0, 14.5))
	add.call("block", _box(-52.3, -46.9, deck, top, 12.0, 12.4))
	add.call("block", _box(-52.3, -48.6, deck, top, 13.9, 14.5))
	add.call("block", _box(-46.9, -46.3, deck, top, 12.0, 14.5))
	add.call("block", _box(-52.9, -46.3, top, deck + 3.0, 12.0, 14.5))


## The rooftop side of the arcade: two blocks only as high as the lane, so it is one wide
## roof ending in a ledge over the square.
static func _add_high_roof(add: Callable) -> void:
	var deck := ROOFTOP_H
	var edge := deck + PARAPET_H
	for x: Array in [[-57.0, -42.0], [-38.0, -22.0]]:
		if x[0] == -57.0:
			_add_south_room(add)
		else:
			add.call("raised", _box(x[0], x[1], 0, deck, 5, 14.5))
		add.call("block", _box(x[0], x[1], deck, ARCADE_WALL_H, 5, 5.5)) # the arcade stays closed, and nobody jumps up between its roofs
	add.call("block", _box(-42, -38, ARCADE_ROOF_H, ARCADE_WALL_H, 5, 5.5)) # over the cut-through
	# Edges along the drops: base yard, both sides of the cut-through, the square.
	for x: float in [-57.0, -42.0 - PARAPET_T, -38.0, -22.0 - PARAPET_T]:
		add.call("parapet", _box(x, x + PARAPET_T, deck, edge, 5.5, 14.5))
	# and above the two lane ramps, where the lane is lower than the roof
	for x: Array in [[-57.0, -50.0], [-29.0, -22.0]]:
		add.call("parapet", _box(x[0], x[1], deck, edge, 14.5 - PARAPET_T, 14.5))
	# Low cover, so the ledge can be approached and is not safe from behind
	add.call("cover", _box(-30.5, -29.5, deck, deck + COVER_H, 7, 11))
	add.call("cover", _box(-52, -51, deck, deck + COVER_H, 8, 11.2))


## Ramps: a box whose top slopes from its bottom face up to full height toward `rise`.
static func _left_ramps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(b: AABB, rise: Vector3) -> void: out.append({"box": b, "rise": rise})
	add.call(_box(-57, -50, 0, ROOFTOP_H, 14.5, 25.5), Vector3.RIGHT)
	add.call(_box(-29, -22, 0, ROOFTOP_H, 14.5, 25.5), Vector3.LEFT)
	add.call(_box(-42, -38, 0, ROOFTOP_H, 7.5, 14.5), Vector3.BACK) # cut-through to rooftops
	add.call(_box(-52.9, -48.4, 0, ROOFTOP_H, 12.4, 13.9), Vector3.RIGHT) # up out of the south room
	# stairs to the hall's balconies
	add.call(_box(-14.3, -12, 0, ROOFTOP_H, -9.6, -4.4), Vector3.FORWARD)
	add.call(_box(-14.3, -12, 0, ROOFTOP_H, 4.4, 9.6), Vector3.BACK)
	return out


## b minus hole, as up to six boxes.
static func _subtract(b: AABB, hole: AABB) -> Array[AABB]:
	var out: Array[AABB] = []
	if not b.intersects(hole):
		out.append(b)
		return out
	var rest := b
	for axis in 3:
		if hole.position[axis] > rest.position[axis]:
			var low := rest
			low.size[axis] = hole.position[axis] - rest.position[axis]
			out.append(low)
			rest.size[axis] -= low.size[axis]
			rest.position[axis] = hole.position[axis]
		if hole.end[axis] < rest.end[axis]:
			var high := rest
			high.position[axis] = hole.end[axis]
			high.size[axis] = rest.end[axis] - hole.end[axis]
			out.append(high)
			rest.size[axis] = hole.end[axis] - rest.position[axis]
	return out


## Join pieces that meet on the middle line so there are no seams to snag on.
static func _merge_middle(items: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used := {}
	for i in items.size():
		if used.has(i):
			continue
		var a: AABB = items[i].box
		var item := items[i].duplicate()
		if is_zero_approx(a.end.x):
			for j in items.size():
				var b: AABB = items[j].box
				if j != i and not used.has(j) and is_zero_approx(b.position.x) \
						and items[j].get("kind") == item.get("kind") and items[j].get("rise") == item.get("rise") \
						and is_equal_approx(a.position.y, b.position.y) and is_equal_approx(a.size.y, b.size.y) \
						and is_equal_approx(a.position.z, b.position.z) and is_equal_approx(a.size.z, b.size.z):
					item.box = a.merge(b)
					used[j] = true
					break
		used[i] = true
		out.append(item)
	return out


## Every axis-aligned solid with its kind: {kind, box}.
static func solid_items() -> Array[Dictionary]:
	if _cache_solids.is_empty():
		var left := _left_boxes()
		var all := left.duplicate()
		for item in left:
			all.append({"kind": item.kind, "box": rotate_box(item.box)})
		_cache_solids = _merge_middle(all)
	return _cache_solids


## Boxes only. Ramps are in ramps(), the point and the roofs in hulls();
## use segment_blocked() for line of sight against all of them.
static func solids() -> Array[AABB]:
	var out: Array[AABB] = []
	for item in solid_items():
		out.append(item.box)
	return out


static func ramps() -> Array[Dictionary]:
	if _cache_ramps.is_empty():
		var left := _left_ramps()
		var all := left.duplicate()
		for r in left:
			all.append({"box": rotate_box(r.box), "rise": rotate_point(r.rise)})
		_cache_ramps = all
	return _cache_ramps


## The six corners of a ramp wedge.
static func ramp_points(ramp: Dictionary) -> PackedVector3Array:
	var b: AABB = ramp.box
	var rise: Vector3 = ramp.rise
	var c := b.get_center()
	var half := b.size / 2
	var side := Vector3(absf(rise.z), 0, absf(rise.x))
	var out := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		var across := side * (s * (half * side).length())
		var along := rise * (half * rise.abs()).length()
		out.append(Vector3(c.x, b.position.y, c.z) - along + across)
		out.append(Vector3(c.x, b.position.y, c.z) + along + across)
		out.append(Vector3(c.x, b.end.y, c.z) + along + across)
	return out


## A flat top with sloped sides down to the floor. Rect2 is x, z.
static func _frustum(kind: String, bottom: Rect2, top: Rect2, h: float) -> Dictionary:
	var points := PackedVector3Array()
	for i in 4: # corners (-,-) (-,+) (+,-) (+,+), each top then bottom
		var f := Vector2(i / 2, i % 2)
		var t := top.position + top.size * f
		var b := bottom.position + bottom.size * f
		points.append(Vector3(t.x, h, t.y))
		points.append(Vector3(b.x, 0, b.y))
	return {"kind": kind, "points": points}


## A roof: three corners at one end, the same three at the other. `along` is the axis its ridge runs, `a` to `b` on it.
static func _gable(kind: String, along: int, a: float, b: float, lo: float, hi: float, base: float) -> Dictionary:
	var points := PackedVector3Array()
	for t: float in [a, b]:
		for q: Vector2 in [Vector2(lo, base), Vector2(hi, base), Vector2((lo + hi) / 2, base + (hi - lo) / 2 * PITCH)]:
			points.append(Vector3(t, q.y, q.x) if along == 0 else Vector3(q.x, q.y, t))
	return {"kind": kind, "points": points}


## Eight-sided and upright: radius `r0` at the foot, `r1` at the top.
static func _drum(kind: String, x: float, z: float, r0: float, r1: float, y0: float, y1: float) -> Dictionary:
	var points := PackedVector3Array()
	for ring: Vector2 in [Vector2(r0, y0), Vector2(r1, y1)]:
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			points.append(Vector3(x + cos(a) * ring.x, ring.y, z + sin(a) * ring.x))
	return {"kind": kind, "points": points}


## Every roof and coping of the left half, steep enough that nobody stands on it. Tops below are flat, see _left_boxes.
static func _left_roofs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var top := ARCADE_ROOF_H + 0.5
	for i in 7: # the market hall: seven small roofs in a row
		out.append(_gable("tiles", 2, -5, 5, -57 + 5 * i, -52 + 5 * i, top))
	out.append(_gable("coping", 0, -57, -22, 5, 5.5, ARCADE_WALL_H))
	for x: Vector2 in [Vector2(-57, -49.5), Vector2(-49.5, -42), Vector2(-38, -30), Vector2(-30, -22)]: # houses on the canal
		out.append(_gable("tiles", 2, -14.5, -5, x.x, x.y, BLOCK_H))
	out.append(_gable("tiles", 0, -52.9, -46.3, 12.0, 14.5, ROOFTOP_H + 3.0)) # the hut over the stairs
	for s: float in [-1.0, 1.0]:
		var z := func(a: float, b: float) -> Vector2: return Vector2(minf(a * s, b * s), maxf(a * s, b * s))
		var q: Vector2 = z.call(9.6, 15.5)
		out.append(_gable("tiles", 0, -15, 0, q.x, q.y, HALL_H)) # over the balcony
		q = z.call(25.5, 27.5)
		out.append(_gable("coping", 0, -68, 0, q.x, q.y, WALL_H)) # the outer walls
		q = z.call(13, 14.5)
		out.append(_gable("coping", 0, -83.5, -66, q.x, q.y, WALL_H))
		q = z.call(13, 27.5)
		out.append(_gable("coping", 2, q.x, q.y, -68, -66, WALL_H))
		q = z.call(6.6, 9.6)
		out.append(_gable("coping", 2, q.x, q.y, -15, -15 + HALL_T, HALL_H)) # the hall's west wall
		q = z.call(3.4, 6.6)
		out.append(_gable("coping", 2, q.x, q.y, -15, -15 + HALL_T, HALL_BROKEN_H))
		q = z.call(4, 6.4)
		out.append(_gable("coping", 2, q.x, q.y, -11, -9.8, HALL_BROKEN_H))
		q = z.call(4.6, 8.6)
		out.append(_gable("coping", 2, q.x, q.y, -72.7, -72.1, SCREEN_H))
		q = z.call(15.5, 18.6)
		out.append(_gable("coping", 2, q.x, q.y, -7.55, -6.85, 4.0))
		# what is left of the hall's great ribs: from the beam up and inward, steep all the way
		for k in 3:
			var a := deg_to_rad(14.0 * k)
			var b := deg_to_rad(14.0 * (k + 1))
			var pts := PackedVector3Array()
			for corner: Array in [[-6.4, 0], [-6.4, 1], [-5.6, 0], [-5.6, 1]]:
				for t: float in [b, a]:
					var r: float = 9.6 + 0.75 * (corner[1] if s > 0 else 1 - corner[1])
					pts.append(Vector3(corner[0], HALL_H + r * sin(t), r * cos(t) * s))
			out.append({"kind": "rib", "points": pts})
	out.append(_gable("coping", 2, -13, 13, -83.5, -82, WALL_H))
	out.append(_gable("coping", 2, -13, 13, -76, -75, WALL_H))
	return out


## The tower stands on the north house of the back lane, the mill on the south one: other pictures, the same body.
static func _landmark(z: float) -> Array[Dictionary]:
	var points := PackedVector3Array() # the skirt: from the house's edge up to the drum
	for i in 4:
		var f := Vector2(i / 2 * 2 - 1, i % 2 * 2 - 1)
		points.append(Vector3(f.x * 1.0, BLOCK_H + 3.0 * PITCH, z + f.y * 0.35))
		points.append(Vector3(f.x * 4.0, BLOCK_H, z + f.y * 3.35))
	return [{"kind": "tiles", "points": points}, _drum("tower", 0, z, LANDMARK_R, LANDMARK_R, BLOCK_H, LANDMARK_TOP),
		_drum("tiles", 0, z, LANDMARK_R, 0.05, LANDMARK_TOP, LANDMARK_TOP + 3.6)]


## Sloped solids: the capture point, walkable from its sides, and every roof.
static func hulls() -> Array[Dictionary]:
	if _cache_hulls.is_empty():
		var reach := POINT_HALF + POINT_APRON
		_cache_hulls.append(_frustum("point", Rect2(-reach, -reach, reach * 2, reach * 2),
				Rect2(-POINT_HALF, -POINT_HALF, POINT_HALF * 2, POINT_HALF * 2), POINT_H))
		for h in _left_roofs():
			_cache_hulls.append(h)
			var turned := PackedVector3Array()
			for p: Vector3 in h.points:
				turned.append(rotate_point(p))
			_cache_hulls.append({"kind": h.kind, "points": turned})
		_cache_hulls.append_array(_landmark(-22.15))
		_cache_hulls.append_array(_landmark(22.15))
	return _cache_hulls


## The faces of a frustum and of a gable, as indexes into its points.
const HULL_FACES := [[0, 2, 6, 4], [1, 3, 7, 5], [0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6]]
const GABLE_FACES := [[0, 1, 2], [3, 4, 5], [0, 1, 4, 3], [1, 2, 5, 4], [0, 2, 5, 3]]
const DRUM_FACES := [[0, 1, 2, 3, 4, 5, 6, 7], [8, 9, 10, 11, 12, 13, 14, 15], [0, 1, 9, 8], [1, 2, 10, 9], [2, 3, 11, 10],
	[3, 4, 12, 11], [4, 5, 13, 12], [5, 6, 14, 13], [6, 7, 15, 14], [7, 0, 8, 15]]


static func hull_faces(points: PackedVector3Array) -> Array:
	return GABLE_FACES if points.size() == 6 else DRUM_FACES if points.size() == 16 else HULL_FACES


static func _hull_planes(points: PackedVector3Array) -> Array[Plane]:
	var centre := Vector3.ZERO
	for p in points:
		centre += p / points.size()
	var planes: Array[Plane] = []
	for face: Array in hull_faces(points):
		var plane := Plane(points[face[0]], points[face[1]], points[face[2]])
		if plane.is_point_over(centre):
			plane = -plane
		planes.append(plane)
	return planes


## [bounds, planes] of every hull.
static func hull_shapes() -> Array:
	if _cache_planes.is_empty():
		for h in hulls():
			var bounds := AABB(h.points[0], Vector3.ZERO)
			for p: Vector3 in h.points:
				bounds = bounds.expand(p)
			_cache_planes.append([bounds, _hull_planes(h.points)])
	return _cache_planes


static func _wedge_planes(ramp: Dictionary) -> Array[Plane]:
	var b: AABB = ramp.box
	var rise: Vector3 = ramp.rise
	var side := Vector3(absf(rise.z), 0, absf(rise.x))
	var length := absf(b.size.dot(rise.abs()))
	var low_edge := b.get_center() - rise * (length / 2)
	low_edge.y = b.position.y
	var slope := (Vector3.UP * length - rise * b.size.y).normalized()
	var high := b.get_center() + rise * (length / 2)
	return [
		Plane(Vector3.DOWN, b.position), Plane(rise, high), Plane(slope, low_edge),
		Plane(side, b.end), Plane(-side, b.position),
	]


static func _segment_hits_convex(a: Vector3, b: Vector3, planes: Array[Plane]) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	for p in planes:
		var da := p.distance_to(a)
		var db := p.distance_to(b)
		if da > 0 and db > 0:
			return false
		if da > 0:
			t0 = maxf(t0, da / (da - db))
		elif db > 0:
			t1 = minf(t1, da / (da - db))
	return t0 < t1


## True if anything solid (not doors) is between a and b.
static func segment_blocked(a: Vector3, b: Vector3) -> bool:
	if terrain:
		return terrain.segment_blocked(a, b)
	for item in solid_items():
		if (item.box as AABB).intersects_segment(a, b):
			return true
	for r in ramps():
		if _segment_hits_convex(a, b, _wedge_planes(r)):
			return true
	for h: Array in hull_shapes():
		if (h[0] as AABB).intersects_segment(a, b) and _segment_hits_convex(a, b, h[1]):
			return true
	return false


## A door has `pose` (on the floor in its middle, -z the way out) and `size` along that; `box` is what holds it.
static func _posed(d: Dictionary, out: Vector3) -> Dictionary:
	var b: AABB = d.box
	d.pose = Transform3D(Basis.looking_at(out), Vector3(b.get_center().x, b.position.y, b.get_center().z))
	d.size = Vector3(b.size.z, b.size.y, b.size.x) if absf(out.x) > 0.5 else b.size
	return d


## Base exit doors, closed during the vote: {crew, box, pose, size}.
static func doors() -> Array[Dictionary]:
	if terrain:
		return terrain.doors()
	var out: Array[Dictionary] = []
	for z0: float in [-8.0, 4.0]:
		var b := _box(-75.7, -75.3, 0, DOOR_H, z0, z0 + 4)
		out.append(_posed({"crew": 0, "box": b}, Vector3.RIGHT))
		out.append(_posed({"crew": 1, "box": rotate_box(b)}, Vector3.LEFT))
	return out


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


static func _b(p: Array) -> AABB:
	return _box(p[0], p[1], p[2], p[3], p[4], p[5])


## The collision layer (as a mask bit) of the barriers that stop `crew`: layer 3 stops crew 0, layer 4 crew 1.
static func barrier_layer(crew: int) -> int:
	return 4 if crew == 0 else 8


const ALL_BARRIERS := 4 | 8
const FENCE := 32 # the unseen edge of a terrain map: stops people and nothing else


## The doors of one room on `home_crew`'s half: {box, pose, size, out, face, lamp, trail}. The other crew's to use.
static func room_doors(home_crew: int, room: int) -> Array[Dictionary]:
	if terrain:
		return terrain.room_doors(home_crew, room)
	var out: Array[Dictionary] = []
	for d: Dictionary in _ROOMS[room].doors:
		var box := _b(d.plane)
		var door := {"box": box, "out": _v(d.out), "face": _v(d.face), "lamp": _v(d.lamp)}
		var trail := PackedVector3Array()
		for p: Array in d.trail: # along the floor, from the middle of the room to the door
			trail.append(Vector3(p[0], 0, p[1]) if home_crew == 0 else Vector3(-p[0], 0, -p[1]))
		door.trail = trail
		if home_crew == 1:
			door.box = rotate_box(box)
			for k: String in ["out", "face", "lamp"]:
				door[k] = rotate_point(door[k])
		var off: Vector3 = door.out - (door.box as AABB).get_center()
		var way := Vector3(signf(off.x), 0, 0) if door.box.size.x < door.box.size.z else Vector3(0, 0, signf(off.z))
		out.append(_posed(door, way))
	return out


## Every tunnel door: {home_crew, room, door, box, pose, size}. Its barrier stops `home_crew` and every shot, and while
## the tunnels are shut it stops the other crew from outside too, see sim/rooms.gd.
static func barriers() -> Array[Dictionary]:
	if terrain:
		return terrain.barriers()
	if _cache_barriers:
		return _cache_barriers
	var out := _cache_barriers
	for home in 2:
		for room in 2:
			var doors := room_doors(home, room)
			for i in doors.size():
				out.append({"home_crew": home, "room": room, "door": i, "box": doors[i].box, "pose": doors[i].pose, "size": doors[i].size})
	return out


## Which room on `home_crew`'s half `p` (feet) is in, or -1.
static func room_of(home_crew: int, p: Vector3) -> int:
	if terrain:
		return terrain.room_of(home_crew, p)
	var at := p if home_crew == 0 else rotate_point(p)
	if at.x > -42.0 or at.x < -57.0:
		return -1
	for room in _ROOMS.size():
		for b: Array in _ROOMS[room].space:
			if at.x >= b[0] and at.x <= b[1] and at.y >= b[2] and at.y <= b[3] and at.z >= b[4] and at.z <= b[5]:
				return room
	return -1


## True inside a room `crew` owns: there it cannot be hurt while the tunnels are open, and cannot shoot out.
static func in_own_room(crew: int, p: Vector3) -> bool:
	return room_of(1 - crew, p) >= 0


## True for someone (feet at `p`) who is part way through the barrier of a room `crew` owns.
static func in_own_doorway(crew: int, p: Vector3) -> bool:
	if not terrain and (absf(p.x) < 41.0 or absf(p.x) > 58.0):
		return false
	for b in barriers():
		if b.home_crew == crew or not (b.box as AABB).grow(Tuning.PLAYER_HEIGHT).has_point(p):
			continue
		var at: Vector3 = (b.pose as Transform3D).affine_inverse() * p
		if at.y >= b.size.y or at.y + Tuning.PLAYER_HEIGHT <= 0.0:
			continue
		var off := Vector2(maxf(absf(at.x) - b.size.x / 2, 0.0), maxf(absf(at.z) - b.size.z / 2, 0.0))
		if off.length() < Tuning.PLAYER_RADIUS - 0.03: # standing against it does not count
			return true
	return false


## Whether going from `a` to `b` passes through the opening of a door, or within `wide` metres of it.
static func passes(d: Dictionary, a: Vector3, b: Vector3, wide := 0.0) -> bool:
	var back := (d.pose as Transform3D).affine_inverse()
	var size: Vector3 = d.size
	return AABB(Vector3(-size.x / 2, 0, -size.z / 2), size).grow(wide).intersects_segment(back * a, back * b) != null


## False only while a map is being made and its tunnel rooms are not dug yet.
static func has_rooms() -> bool:
	return not terrain or terrain.rooms_dug


## The rooms the chasing crew may come back in while the cart is `s` metres out on `route`. Two: the quieter one.
static func rooms_for(route: int, s: float) -> Array[int]:
	if terrain:
		return [terrain.room_for(route, s)]
	if route == Route.ARCADE:
		return [Room.NORTH, Room.SOUTH]
	return [Room.NORTH if route == Route.CANAL else Room.SOUTH]


## Metres from a door of a room to the cart, by which the doors are ranked. Metres on foot where the ways wind.
static func door_way(home_crew: int, room: int, door: int, route: int, s: float) -> float:
	if terrain:
		return terrain.door_walk(room, door, route, s)
	return room_doors(home_crew, room)[door].out.distance_to(path_point(route_path(home_crew, route), s))


## Cart path from the point to `crew`'s base, at floor height.
static func route_path(crew: int, route: int) -> PackedVector3Array:
	if terrain:
		return terrain.route_path(crew, route)
	var out := PackedVector3Array()
	for p: Array in _PATHS[route]:
		var v := Vector3(p[0], p[1], p[2])
		out.append(v if crew == 0 else rotate_point(v))
	return out


static func route_length(route: int) -> float:
	return terrain.route_length(route) if terrain else path_length(route_path(0, route))


static func path_length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	return total


static func path_point(path: PackedVector3Array, s: float) -> Vector3:
	s = maxf(s, 0.0)
	for i in path.size() - 1:
		var d := path[i].distance_to(path[i + 1])
		if s <= d:
			return path[i].lerp(path[i + 1], s / d)
		s -= d
	return path[path.size() - 1]


## Where to draw the cart at distance s: origin on the floor under its middle,
## -z pointing toward the path owner's base, tilted on ramps.
static func cart_pose(path: PackedVector3Array, s: float) -> Transform3D:
	if terrain:
		return terrain.cart_pose(path, s)
	var half := Tuning.CART_SIZE.z / 2
	var length := path_length(path)
	var here := path_point(path, s)
	var front := path_point(path, minf(s + half, length))
	var back := path_point(path, maxf(s - half, 0.0))
	var dir := front - back
	if Vector2(dir.x, dir.z).length() < 0.01:
		dir = path[1] - path[0]
	here.y = maxf(here.y, (front.y + back.y) / 2)
	return Transform3D(Basis.looking_at(dir.normalized()), here)


## Five places to stand in `crew`'s spawn room, behind the wall between its two ways out.
static func base_spawns(crew: int) -> PackedVector3Array:
	if terrain:
		return terrain.base_spawns(crew)
	var out := PackedVector3Array()
	for p: Vector3 in [Vector3(-78.6, 0, 0), Vector3(-78.6, 0, -2.4), Vector3(-78.6, 0, 2.4),
			Vector3(-80.8, 0, -1.2), Vector3(-80.8, 0, 1.2)]:
		out.append(p if crew == 0 else rotate_point(p))
	return out


## Five places to stand in a room on `home_crew`'s half, out of sight of every door.
static func tunnel_spots(home_crew: int, room: int) -> PackedVector3Array:
	if terrain:
		return terrain.tunnel_spots(home_crew, room)
	var out := PackedVector3Array()
	for p: Array in _ROOMS[room].spots:
		out.append(_v(p) if home_crew == 0 else rotate_point(_v(p)))
	return out


static func _build_graph() -> void:
	var nodes := {
		# base
		"spawn": [-79, 0, 0], "spawn_n": [-78.4, 0, -6], "spawn_s": [-78.4, 0, 6],
		"door_n": [-73.9, 0, -6], "door_s": [-73.9, 0, 6], "home": [-70, 0, 0],
		"out_n": [-72.4, 0, -9.7], "out_s": [-72.4, 0, 9.7], "in_n": [-72.4, 0, -3.4], "in_s": [-72.4, 0, 3.4], # round the screens
		"gate_n": [-65, 0, -8.6], "gate_s": [-65, 0, 8.6], "apron": [-62, 0, 0],
		"apron_n": [-62, 0, -20], "apron_s": [-62, 0, 20],
		# canal and the back lane behind the hall
		"c1": [-54, 0, -19], "c2": [-46, 0, -21], "c3": [-40, 0, -19], "c4": [-31, 0, -19],
		"c5": [-22, 0, -19], "c6": [-14, 0, -18], "c6b": [-11.5, 0, -17],
		"c6c": [-7.2, 0, -21.3], "c6d": [-5.4, 0, -18.4], "c7": [0, 0, -17.15],
		# arcade and the street
		"a1": [-57, 0, 0], "a2": [-47, 0, 0], "a3": [-40, 0, 0], "a4": [-33, 0, 0],
		"a5": [-24, 0, 0], "st": [-18.5, 0, 0], "g_in": [-13, 0, 0],
		"st_n": [-17, 0, -11.4], "st_s": [-17, 0, 11.4],
		# cut-throughs
		"cut_n": [-40, 0, -10], "cut_s": [-40, 0, 6], "stair_top": [-40, 3, 15.5],
		# rooftops
		"r_low_w": [-58.5, 0, 20], "r_top_w": [-49, 3, 20], "r_mid": [-40, 3, 19],
		"r_top_e": [-30, 3, 20], "r_w2": [-44, 3, 17],
		# the wide roof: behind the arcade wall, out to the ledge over the street
		"d_far": [-54, 3, 7], "d_near": [-45, 3, 8], "e_back": [-34, 3, 6.3],
		"e_mid": [-34, 3, 12.5], "e_front": [-27, 3, 12.5], "e_wall": [-27, 3, 6.3],
		"ledge": [-22.9, 3, 9.75], "r_low_e": [-21, 0, 20], "r_sq": [-14, 0, 18], "r_sqb": [-11.5, 0, 17],
		"r_sqc": [-7.2, 0, 21.3], "r_sqd": [-5.4, 0, 18.4], "r_end": [0, 0, 17.15],
		# the point
		"p_w": [-6, 0.4, 0], "p_c": [0, 0.4, 0], "p_n": [0, 0.4, -5.5], "p_s": [0, 0.4, 5.5],
	}
	var chains := [
		["spawn_n", "spawn", "spawn_s"], ["spawn_n", "door_n", "out_n", "gate_n", "apron"],
		["spawn_s", "door_s", "out_s", "gate_s", "apron"], ["door_n", "in_n", "home", "in_s", "door_s"],
		["home", "apron", "a1"], ["gate_n", "apron_n"], ["gate_s", "apron_s"],
		["apron_n", "apron", "apron_s"],
		["apron_n", "c1", "c2", "c3", "c4", "c5", "c6", "c6b"],
		["a1", "a2", "a3", "a4", "a5", "st", "g_in", "p_w", "p_c"],
		["a3", "cut_n", "c3"], ["a3", "cut_s", "stair_top", "r_mid"],
		["apron_s", "r_low_w", "r_top_w", "r_mid", "r_top_e", "r_low_e", "r_sq", "r_sqb"],
		["d_far", "d_near", "r_w2"], ["r_top_w", "r_w2", "r_mid", "e_mid", "r_top_e"],
		["e_mid", "e_back", "e_wall", "ledge", "e_front", "e_mid"],
		["c5", "st_n", "c6"], ["st_n", "st", "st_s"], ["r_low_e", "st_s", "r_sq"],
		["p_n", "p_c", "p_s"],
	]
	# The hall, north and south alike ("#" becomes n or s).
	var hall := {
		"h": [-8.4, 0, 8.4], "um": [-8, 0, 11.2], "uc": [0, 0, 11.4], "ud": [-13.4, 0, 11.4],
		"bd": [-9.1, 0, 13.6], "bo": [-9.1, 0, 17.2], "sf": [-13.15, 0, 3.0], "sb": [-13.15, 3, 10.8],
		"bw": [-13.1, 3, 12.2], "bm": [-8, 3, 12.2], "bc": [0, 3, 12.2],
	}
	var hall_chains := [
		["g_in", "h#", "p_#"], ["p_w", "h#"], ["h#", "um#", "uc#"], ["um#", "ud#", "st_#"],
		["um#", "bd#", "bo#"], ["g_in", "sf#", "sb#", "bw#", "bm#", "bc#"],
	]
	for side: String in ["n", "s"]:
		var z := -1.0 if side == "n" else 1.0
		for name: String in hall:
			var p: Array = hall[name]
			nodes[name + side] = [p[0], p[1], p[2] * z]
		for chain: Array in hall_chains:
			chains.append(chain.map(func(n: String) -> String:
				return n.replace("#", side)))
	chains.append_array([["c6b", "bon", "c6c", "c6d", "c7"], ["r_sqb", "bos", "r_sqc", "r_sqd", "r_end"]])
	# The tunnel rooms. Names starting with "i" are inside a room; only its own crew goes there.
	nodes.merge({
		"in": [-49.8, 0, -9], "inw": [-51, 0, -6.6], "inww": [-54.2, 0, -6.6], "ind": [-54, 0, -12.8],
		"ine": [-49, 0, -12.9], "inee": [-45.3, 0, -12.9], "iad": [-45, 0, -7], "icd": [-43.8, 0, -9.5],
		"out_nc": [-54, 0, -16.5], "out_na": [-45, 0, -3], "out_nk": [-40.4, 0, -9.5],
		"is": [-50, 0, 9], "iswa": [-51.5, 0, 6.6], "iswb": [-55.3, 0, 6.6], "iswd": [-55.3, 0, 9.5],
		"isea": [-47.5, 0, 11.3], "iseb": [-45, 0, 11.6], "isk": [-44, 0, 6.5],
		"isa": [-53.5, 0, 11.5], "isb": [-53.5, 0, 13.15], "ist": [-47.8, 3, 13.15],
		"out_sy": [-58.8, 0, 9.5], "out_sk": [-40.4, 0, 6.5], "out_sr": [-47.8, 3, 16],
	})
	chains.append_array([
		["in", "inw", "inww", "ind", "out_nc"], ["in", "ine", "inee", "iad", "out_na"], ["inee", "icd", "out_nk"],
		["is", "iswa", "iswb", "iswd", "out_sy"], ["is", "isea", "iseb", "isk", "out_sk"],
		["is", "isa", "isb", "ist", "out_sr"],
		# the outside spots join the lanes
		["c1", "out_nc", "c2"], ["a1", "out_na", "a2"], ["cut_n", "out_nk", "c3"],
		["apron", "out_sy", "apron_s"], ["cut_s", "out_sk", "a3"], ["r_top_w", "out_sr", "r_w2"],
	])
	var index := {} # name (left) and "~name" (right) to index
	_cache_waypoints = PackedVector3Array()
	_cache_links = []
	_cache_room_points = {}
	for right: bool in [false, true]:
		for name: String in nodes:
			var p: Array = nodes[name]
			var v := Vector3(p[0], p[1], p[2])
			if right:
				v = rotate_point(v)
			var found := -1
			for i in _cache_waypoints.size():
				if _cache_waypoints[i].distance_to(v) < 0.1:
					found = i
			if found < 0:
				found = _cache_waypoints.size()
				_cache_waypoints.append(v)
			index[("~" if right else "") + name] = found
			if name.begins_with("i"):
				_cache_room_points[found] = 0 if right else 1
		var prefix := "~" if right else ""
		for chain: Array in chains:
			for i in chain.size() - 1:
				var a: int = index[prefix + chain[i]]
				var b: int = index[prefix + chain[i + 1]]
				var link := Vector2i(mini(a, b), maxi(a, b))
				if a != b and not _cache_links.has(link):
					_cache_links.append(link)


static func waypoints() -> PackedVector3Array:
	if _cache_waypoints.is_empty():
		_build_graph()
	return _cache_waypoints


## Waypoints inside tunnel rooms: index -> the only crew that can go there.
static func room_points() -> Dictionary:
	if _cache_waypoints.is_empty():
		_build_graph()
	return _cache_room_points


## Two-way links as pairs of waypoint indexes.
static func links() -> Array[Vector2i]:
	if _cache_links.is_empty():
		_build_graph()
	return _cache_links


## Floor tints: {kind: "water"|"dry", box} (flat, y ignored).
static func water_areas() -> Array[AABB]:
	if terrain:
		return []
	var left: Array[AABB] = [
		_box(-57, -42, 0, 0, -25.5, -14.5), _box(-42, -15, 0, 0, -25.5, -5), # the tunnel rooms are dry
		_box(-57, -42, 0, 0, 14.5, 25.5), _box(-42, -15, 0, 0, 5, 25.5), _box(-22, -15, 0, 0, -5, 5),
		_box(-15, 0, 0, 0, -25.5, -15.5), _box(-15, 0, 0, 0, 15.5, 25.5),
	]
	var out: Array[AABB] = []
	for b in left:
		out.append(b)
		out.append(rotate_box(b))
	return out
