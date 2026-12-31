extends Node
## Pings: one press marks what the pinger looks at, for their own crew only. A client sends where it
## aims and nothing else; the server says what is there, from its own eye for that player, and tells that
## crew. This node sits at the same path on every machine so the messages find it.

const Player := preload("res://player/player.gd")
const Command := preload("res://net/command.gd")
const Gun := preload("res://player/gun.gd")
const Kit := preload("res://abilities/kit.gd")
const Shape := preload("res://abilities/shape.gd")

enum { NONE, PLACE, ENEMY, CART } ## NONE: that owner's mark is gone.

const LASTS := 5.0 # seconds
const REACH := 100.0
const NEAR := 0.052 # radians off the crosshair that still take an enemy, about three degrees
const GAP := 24 # ticks between two asks
const MOST := 4 # marks in WINDOW
const WINDOW := 360
const OVER := 0.2 # metres the enemy mark stands above the head it marked
const CART_WIDE := 0.25 # the aim may miss the cart by this much

signal shown(kind: int) ## A mark came up on this machine.

var game: Node
var live := {} ## This machine's marks: owner id -> {kind, at, age}.

# server
var _made := {} # owner id -> {kind, victim, crew, until}
var _asked := {} # id -> tick of their last ask
var _times := {} # id -> ticks of their marks within WINDOW
# client: the same limits, so that an honest one never spends what the server would count against it
var _own: Array[int] = []


func _ready() -> void:
	Session.player_died.connect(_on_died)
	Session.player_removed.connect(_on_removed)


func reset() -> void:
	live.clear()
	_made.clear()
	_asked.clear()
	_times.clear()
	_own.clear()


func _process(dt: float) -> void:
	for owner: int in live.keys():
		live[owner].age += dt
		if live[owner].age >= LASTS:
			live.erase(owner)


# ---- asking

## This machine's player presses the button.
func ask() -> void:
	var me: Player = Session.local
	if not me or not me.alive or game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		return
	if Session.server:
		_decide(me, me.look.x, me.look.y, me.drawn_tick)
	elif Session.client:
		var now := Engine.get_physics_frames()
		_own = _own.filter(func(at: int) -> bool: return now - at < WINDOW + GAP)
		if _own.size() >= MOST or _own and now - _own.back() < GAP + 3:
			return
		_own.append(now)
		_ask.rpc_id(1, me.look.x, me.look.y, float(me.drawn_tick))


@rpc("any_peer", "call_remote", "reliable")
func _ask(yaw: float, pitch: float, view: float) -> void:
	if not Session.allow():
		return
	var p: Player = Session.players.get(multiplayer.get_remote_sender_id())
	if p:
		_decide(p, yaw, pitch, view)


# ---- the server

## `view`: the tick at which the pinger saw the others, as with a shot.
func _decide(p: Player, yaw: float, pitch: float, view: float) -> void:
	if not is_finite(yaw) or not is_finite(pitch) or not is_finite(view) or absf(yaw) > TAU + 0.01 or absf(pitch) > PI / 2 + 0.01:
		return
	if not p.alive or not _playing() or not _allowed(p.id):
		return
	var found := _look(p, Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD, view)
	if found.is_empty():
		return
	_times[p.id].append(Session.server.now())
	_made[p.id] = {"kind": found.kind, "victim": found.get("victim", 0), "crew": p.crew, "until": Session.server.now() + int(LASTS * 60)}
	_tell(p.crew, p.id, found.kind, found.at)


func _playing() -> bool:
	if game.practice:
		return true
	return game.rules != null and game.rules.phase == RoundRules.Phase.PLAY


func _allowed(id: int) -> bool:
	var now: int = Session.server.now()
	if now - _asked.get(id, -GAP) < GAP:
		return false
	_asked[id] = now
	_times[id] = _times.get(id, []).filter(func(at: int) -> bool: return now - at < WINDOW)
	return _times[id].size() < MOST


## What `p` looks at along `way`: {kind, at, victim}, or nothing.
func _look(p: Player, way: Vector3, view: float) -> Dictionary:
	var eye := p.eye()
	var enemy := _enemy(p, eye, way, view)
	if not enemy.is_empty():
		return enemy
	var end := eye + way * REACH
	var wall := _wall(p, eye, end)
	var reach: float = REACH if wall.is_empty() else wall.d
	var cart: float = Session.cart.blocks(eye, eye + way * reach, p._tick - 1.0, CART_WIDE)
	if cart >= 0.0:
		return {"kind": CART, "at": Session.cart.at(Session.server.now()).origin}
	if wall.is_empty():
		return {} # the sky
	return {"kind": PLACE, "at": wall.at}


## The first ground, wall, barrier or bell from `from` to `to`: {d, at}, or nothing.
func _wall(p: Player, from: Vector3, to: Vector3) -> Dictionary:
	var out := {}
	var query := PhysicsRayQueryParameters3D.create(from, to, Gun.WORLD_LAYER | MapData.ALL_BARRIERS)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		out = {"d": from.distance_to(hit.position), "at": hit.position + hit.normal * 0.05}
	var length := from.distance_to(to)
	for t in Session.things.walls(Session.server.now()):
		var d := Shape.cross_bell(from, to, t.pos, t.ability.thing_radius, t.ability.thing_height)
		if d >= 0.0 and d < length and (out.is_empty() or d < out.d):
			out = {"d": d, "at": from.move_toward(to, d)}
	return out


## The enemy on the crosshair or next to it whom `p` can really see, marked where they are now.
func _enemy(p: Player, eye: Vector3, way: Vector3, view: float) -> Dictionary:
	var command := Command.new()
	command.view = view
	var at: float = Session.server.seen_by(p, command)
	var best := {}
	var closest := NEAR
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.alive or not q.track.sample(at):
			continue
		if not q.track.alive or q.track.life != q.life or Kit.absent(q.track.act) or q.kit.under > 0:
			continue
		var lit: bool = Session.reveals.shows(p.crew, q.slot) # outlined through walls for this crew anyway
		if Session.server.veil.hides(p.crew, q) or Session.server.hidden(p, q) or not lit and (q.kit.unseen() or q.kit.veiled(q.track.shown)):
			continue
		var feet: Vector3 = q.global_position if q.hero.carrier and q.hero.carrier.carrying(q, p) else q.track.pos
		var radius: float = q.hero.body_radius
		var tall: float = q.hero.body_height
		var near := Geometry3D.get_closest_points_between_segments(eye, eye + way * REACH,
				feet + Vector3(0, radius, 0), feet + Vector3(0, maxf(tall - radius, radius), 0))
		var along := eye.distance_to(near[0])
		var off := atan2(maxf(near[0].distance_to(near[1]) - radius, 0.0), maxf(along, 0.01))
		if along < 0.3 or off > closest:
			continue
		if not lit and not _sees(p, eye, [near[1], feet + Vector3(0, tall * 0.95, 0), feet + Vector3(0, tall * 0.55, 0)]):
			continue
		closest = off
		best = {"kind": ENEMY, "victim": q.id, "at": feet + Vector3(0, tall + OVER, 0)}
	return best


## Whether any of the `spots` on a body has nothing solid before it.
func _sees(p: Player, eye: Vector3, spots: Array) -> bool:
	for spot: Vector3 in spots:
		if _wall(p, eye, spot).is_empty() and Session.cart.blocks(eye, spot, p._tick - 1.0) < 0.0:
			return true
	return false


## The match's clock runs the server's marks out, and a round's end takes them all.
func step() -> void:
	if _made.is_empty():
		return
	var playing := _playing()
	for owner: int in _made.keys():
		if not playing or Session.server.now() >= _made[owner].until:
			_end(owner)


func _end(owner: int) -> void:
	var made: Dictionary = _made[owner]
	_made.erase(owner)
	_tell(made.crew, owner, NONE, Vector3.ZERO)


func _on_died(victim: int, _killer: int) -> void:
	if not Session.server:
		return
	for owner: int in _made.keys():
		if _made[owner].kind == ENEMY and _made[owner].victim == victim:
			_end(owner)


func _on_removed(p: Player) -> void:
	live.erase(p.id)
	if not Session.server:
		return
	_asked.erase(p.id)
	_times.erase(p.id)
	for owner: int in _made.keys():
		if owner == p.id or _made[owner].kind == ENEMY and _made[owner].victim == p.id:
			_end(owner)


## To `crew`, and to nobody else: the dead of it too, who watch.
func _tell(crew: int, owner: int, kind: int, at: Vector3) -> void:
	for q: Player in Session.players.values():
		if q.crew != crew:
			continue
		if q == Session.local:
			_put(owner, kind, at)
		elif q.id > 1 and q.id in multiplayer.get_peers():
			_show.rpc_id(q.id, owner, kind, at)


# ---- every machine

@rpc("authority", "call_remote", "reliable")
func _show(owner: int, kind: int, at: Vector3) -> void:
	if not game.lobby.on:
		_put(owner, kind, at)


func _put(owner: int, kind: int, at: Vector3) -> void:
	if kind != PLACE and kind != ENEMY and kind != CART or not at.is_finite():
		live.erase(owner)
		return
	live[owner] = {"kind": kind, "at": at, "age": 0.0}
	shown.emit(kind)
