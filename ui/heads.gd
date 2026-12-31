extends Control
## Name and health over everybody's head: your own crew always, faint behind a wall; the others only while you can see them.

const Look := preload("res://ui/look.gd")
const Ink := preload("res://vfx/ink.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Player := preload("res://player/player.gd")
const Gun := preload("res://player/gun.gd")
const Cart := preload("res://sim/cart.gd")
const Kit := preload("res://abilities/kit.gd")

const PIECE := 50 # health in one piece of the bar, as in the bar at the bottom
const REACH := 65.0 # metres at which the others' bars stop
const NAMED := 38.0 # and names
const LOOKS := 0.08 # seconds between looks at who is in sight

var camera: Camera3D
var game: Node
var _seen := {} # id -> 0 to 1, how much of it is drawn
var _sight := {} # id -> whether it was in sight at the last look
var _was := {} # id -> the health it had, running down after a hit
var _clock := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func clear() -> void:
	for d: Dictionary in [_seen, _sight, _was]:
		d.clear()


func _process(dt: float) -> void:
	var me: Player = Session.local
	if not me or not camera or not camera.is_inside_tree() or not is_visible_in_tree():
		return
	_clock += dt
	var look := _clock >= LOOKS
	if look:
		_clock = 0.0
	for p: Player in Session.players.values():
		if p == me:
			continue
		if look:
			_sight[p.id] = _in_sight(p)
		var want := 0.0
		if _there(p):
			want = 1.0 if _sight.get(p.id, false) else 0.45 if p.crew == me.crew else 0.0
		_seen[p.id] = move_toward(_seen.get(p.id, 0.0), want, dt * (9.0 if want > 0.0 else 4.0)) if p.alive and not _veiled(p) else 0.0 # no fading after them
		var was: float = _was.get(p.id, p.health)
		_was[p.id] = maxf(p.health, was - dt * maxf(60.0, (was - p.health) * 5.0))
	queue_redraw()


## Whether there is anybody to put it over: not who is down a hole, under a bell that is not ours or not
## to be made out.
func _there(p: Player) -> bool:
	return p.alive and not _veiled(p) and p.view.is_visible_in_tree() and p.kit.under == 0 and (p.crew == Session.local.crew or Session.things.over(p.global_position, game.now) == null)


## Of the other crew, not to be made out just now and not shown by anything (Ability.veiled): no bar and
## no name, which would give them away.
func _veiled(p: Player) -> bool:
	if p.crew == Session.local.crew or Session.reveals.outlined(p.slot):
		return false
	return p.track.act & Kit.ACT_WHAT == Kit.ACT_GONE or p.kit.veiled(p.track.shown)


## Whether you can make them out on your screen this moment.
func sees(p: Player) -> bool:
	return is_instance_valid(camera) and camera.is_inside_tree() and Session.local != null and _there(p) \
			and camera.is_position_in_frustum(p.view.global_position + Vector3(0, p.hero.body_height * 0.75, 0)) and _in_sight(p)


func _in_sight(p: Player) -> bool:
	var from := camera.global_position
	var feet: Vector3 = p.view.global_position
	if p.crew != Session.local.crew:
		if from.distance_to(feet) > REACH:
			return false
		if Session.reveals.outlined(p.slot):
			return true
	var space := camera.get_world_3d().direct_space_state
	for high: float in [0.95, 0.55]:
		var to := feet + Vector3(0, p.hero.body_height * high, 0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Gun.WORLD_LAYER | MapData.ALL_BARRIERS | Cart.LAYER)).is_empty():
			return true
	return false


func _draw() -> void:
	var me: Player = Session.local
	if not me or not camera or not camera.is_inside_tree():
		return
	var rows := []
	for p: Player in Session.players.values():
		if p != me and _seen.get(p.id, 0.0) > 0.01:
			var top: Vector3 = p.view.global_position + Vector3(0, p.hero.body_height + 0.28, 0)
			if not camera.is_position_behind(top):
				rows.append([camera.global_position.distance_to(top), top, p])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]) # the nearest over the others
	for row: Array in rows:
		_one(row[2], camera.unproject_position(row[1]), row[0], me)


func _one(p: Player, at: Vector2, metres: float, me: Player) -> void:
	var k: float = clampf(1.12 - metres / 55.0, 0.58, 1.0) * get_parent().settings.hud_size
	var alpha: float = _seen[p.id]
	var mine := p.crew == me.crew
	var color := Look.side(mine)
	var full := Heroes.max_health(p)
	var wide := roundf(clampf(66.0 + full * 0.27, 110.0, 180.0) * k) # who can take more has a longer one
	var tall := roundf(maxf(14.0 * k, 8.0))
	var box := Rect2((at - Vector2(wide / 2.0, tall)).round(), Vector2(wide, tall))
	var per := wide / full
	var extra: int = Session.things.extra_health(p, game.now) # on top of full, lost first
	var more := roundf(extra * per)
	var under := box if extra <= 0 else box.grow_side(SIDE_RIGHT, more + 1.0)
	draw_rect(under.grow(2.0), Color(Look.TEAL, 0.8 * alpha))
	if extra > 0:
		draw_rect(Rect2(box.end.x + 1.0, box.position.y, more, tall), Color(Ink.MODA, alpha))
	var pieces := ceili(float(full) / PIECE)
	for i in pieces:
		var from := i * PIECE
		var to := mini(from + PIECE, full)
		var x := box.position.x + from * per
		var room := (to - from) * per - (1.0 if i < pieces - 1 else 0.0)
		for part: Array in [[_was.get(p.id, 0.0), Look.BONE], [float(p.health), color]]:
			var share := clampf((part[0] - from) / (to - from), 0.0, 1.0)
			if share > 0.0:
				draw_rect(Rect2(x, box.position.y, room * share, tall), Color(part[1], alpha))
	if metres < NAMED and game.roster.has(p.id):
		Look.text(self, Vector2(at.x, box.position.y - 7.0 * k), game.roster[p.id].name, maxi(roundi(22 * k), 15), Color(Look.pale(color), alpha), 0)
