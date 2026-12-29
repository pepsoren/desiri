extends Node3D
## Watches everybody and plays what happens to them: hurt, healed, killed, back again, slowed, staggered, held,
## in the water. It only reads what this screen already knows.

const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Stage := preload("res://vfx/stage.gd")
const Husk := preload("res://vfx/husk.gd")
const Act := preload("res://abilities/kit.gd")
const Player := preload("res://player/player.gd")
const Anka := preload("res://abilities/anka_state.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const HEAVY := ["anka"] # their steps and landings are felt

const HERO := {"sunday": Ink.SUNDAY, "ines": Ink.INES, "merjensy": Ink.MERJENSY, "koshen": Ink.KOSHEN, "morra": Ink.MORRA, "moda": Ink.MODA, "reva": Ink.REVA, "azza": Ink.AZZA, "sella": Ink.SELLA, "korda": Ink.KORDA, "anka": Ink.ANKA, "mender": Ink.MENDER, "bali": Ink.BALI}
const BLOW := 0.13 # seconds the torn patches of a blow stay on them

var view: Node3D # abilities/things_view.gd
var _seen := {} # slot -> what was known of them last frame
var _husks := {} # slot -> Husk


static var _pools: Array = [] # the map's water, asked once for each
static var _pools_of := -1


static func in_water(at: Vector3) -> bool:
	if at.y > 0.12:
		return false
	if _pools_of != MapData.edition:
		_pools_of = MapData.edition
		_pools = MapData.water_areas()
	for b: AABB in _pools:
		if at.x > b.position.x and at.x < b.end.x and at.z > b.position.z and at.z < b.end.z:
			return true
	return false


func _ready() -> void:
	Session.player_removed.connect(func(p: Player) -> void:
		if _husks.has(p.slot):
			_husks[p.slot].queue_free()
			_husks.erase(p.slot)
		_seen.erase(p.slot))


## The figure drawn for them, null while there is none.
static func figure(p: Player) -> Node3D:
	var look := p.look_node()
	return look.find_child("Figure", true, false) if look else null


func _process(dt: float) -> void:
	if Stage.off:
		return
	_ready_husks()
	for p: Player in Session.players.values():
		if not p.is_node_ready():
			continue
		var act: int = p.kit.act() if p.is_local else p.track.act
		var alive: bool = p.alive if p.is_local else p.track.alive
		var was: Dictionary = _seen.get(p.slot, {})
		if was.is_empty():
			_seen[p.slot] = {"alive": alive, "health": p.health, "act": act, "life": p.life, "blow": 0.0, "guard": 0.0, "step": p.view.global_position, "wet": false, "kind": -1, "heal": 0.0, "last": p.view.global_position, "air": false, "fall": 0.0, "foot": p.view.global_position}
			continue
		_one(p, was, act, alive, dt)
		was.alive = alive
		was.health = p.health
		was.act = act


func _one(p: Player, was: Dictionary, act: int, alive: bool, dt: float) -> void:
	var stage: Stage = Vfx.stage
	var at := p.view.global_position
	var side := Ink.of(p)
	var chest := at + Vector3(0, p.hero.body_height * 0.62, 0)
	var under: bool = act & Act.ACT_WHAT == Act.ACT_UNDER
	if was.alive and not alive:
		_die(p, chest, side)
	elif alive and not was.alive:
		if not was.get("rising", false): # Anka gets up by herself, see vfx/show_anka.gd
			Vfx.play("spawn", at, {"side": side, "own": p.is_local})
		was.step = at
	if not alive:
		was.rising = _rises(p)
		_paint(p, was, 0.0, 0.0, side)
		was.last = at
		was.air = false
		return
	if not p.is_local and act & Act.ACT_WHAT == Act.ACT_GONE: # not there to be seen: nothing of them
		_paint(p, was, 0.0, 0.0, side)
		was.last = at
		was.air = false
		return
	var lost: int = was.health - p.health
	if lost > 0 and not p.has_meta("quiet_loss"): # the practice yard's friends, losing health by themselves
		was.blow = BLOW
		was.big = clampf(lost / 70.0, 0.0, 1.0)
		if not p.is_local:
			var way := (chest - stage.eye()).normalized()
			Vfx.play("hit", chest - way * p.hero.body_radius + Vector3(randf_range(-0.12, 0.12), randf_range(-0.25, 0.3), 0), {"side": side, "way": way, "big": clampf(lost / 90.0, 0.1, 1.0)})
	was.heal -= dt
	if lost < 0 and was.alive and was.heal <= 0.0 and p.health < p.max_health() + 1:
		was.heal = 0.42 if quilled(p) else 0.16 # a quill has a slow pulse of its own, abilities/mender_view.gd
		Vfx.play("heal", chest, {"color": healer(p), "own": p.is_local})
	was.blow = maxf(0.0, was.blow - dt)
	was.guard = move_toward(was.guard, 1.0 if p.protected else 0.0, dt * 4.0)
	_paint(p, was, was.blow, was.guard, side)
	if under or not p.view.visible or not p.is_local and not p.friendly and p.kit.veiled(p.track.shown):
		was.last = at
		was.air = false
		return
	_feet(p, was, at, dt)
	_afflicted(p, act, was, at, side)
	_water(p, was, at)


## Dead, and about to stand up again by her own ultimate.
static func _rises(p: Player) -> bool:
	return p.hero.key == "anka" and (p.kit.shown() if p.is_local else p.track.shown) & Anka.SHOWN_RISING != 0


## Healed by a quill: they have one in them, or one of theirs is in a friend.
func quilled(p: Player) -> bool:
	for t: RefCounted in Session.things.all:
		if t.ability is Quill and (t.extra == p.slot or t.owner == p.slot) and t.lands < t.gone and view.now() < t.gone:
			return true
	return false


## Whose light or shadow they stand in, or whose quill they have, for the colour of their healing.
func healer(p: Player) -> Color:
	if quilled(p):
		return Ink.MENDER
	var best := INF
	var color := Ink.MERJENSY
	for q: Player in Session.players.values():
		if q.crew == p.crew and q.hero.key in ["morra", "merjensy"]:
			var d := q.view.global_position.distance_to(p.view.global_position)
			if d < best:
				best = d
				color = HERO[q.hero.key]
	return color


## Everybody's falling shape is made ahead, one in a frame, so that no death makes one.
func _ready_husks() -> void:
	for p: Player in Session.players.values():
		if p.is_local or not p.is_node_ready() or not figure_known(p.hero.key):
			continue
		if not _husks.has(p.slot):
			_husks[p.slot] = Husk.new()
			add_child(_husks[p.slot])
		if _husks[p.slot].fits(p.hero.key):
			continue
		_husks[p.slot].fit(p.hero.key)
		return


static func figure_known(key: String) -> bool:
	return Husk.Figure.BODY.has(key)


func _die(p: Player, chest: Vector3, side: Color) -> void:
	if p.is_local:
		return
	var way: Vector3 = (chest - Vfx.stage.eye()).normalized()
	Vfx.play("kill", chest, {"side": side, "way": way})
	Vfx.play("death", chest, {"side": side, "hero": HERO.get(p.hero.key, Ink.BONE)})
	var body := figure(p)
	if not body or not _husks.has(p.slot):
		return
	_husks[p.slot].fall(p.hero.key, body, chest - way * 0.3, side, way)


# ---- what lies over their skin

var _skins := {} # slot -> [ShaderMaterial, the figure it is on]

func _paint(p: Player, was: Dictionary, blow: float, guard: float, side: Color) -> void:
	var kind := 0 if blow > 0.0 else (1 if guard > 0.02 else -1)
	if p.is_local: # nothing over one's own hands
		return
	if kind < 0 and was.kind < 0:
		return
	var look := p.look_node()
	if was.get("look") != look or not is_instance_valid(was.get("body")): # looking for it takes long
		was.look = look
		was.body = figure(p)
	var body: Node3D = was.body
	if not body:
		return
	if not _skins.has(p.slot):
		_skins[p.slot] = Vfx.stage.material("skin")
	var m: ShaderMaterial = _skins[p.slot]
	if kind != was.kind or not was.get("on") or was.on != body:
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = m if kind >= 0 else null
		was.on = body
	was.kind = kind
	if kind < 0:
		return
	m.set_shader_parameter("kind", float(kind))
	m.set_shader_parameter("tint", side if kind == 1 else Ink.BONE)
	m.set_shader_parameter("age", 1.0 - blow / BLOW if kind == 0 else 1.0 - guard)
	m.set_shader_parameter("big", was.get("big", 1.0))
	m.set_shader_parameter("foot", p.view.global_position.y)


# ---- their feet

## Dust where they push off, run and come down. Read off how the drawn figure moves.
func _feet(p: Player, was: Dictionary, at: Vector3, dt: float) -> void:
	var moved: Vector3 = at - was.last
	was.last = at
	if dt <= 0.0 or moved.length() > 2.5: # put somewhere else
		was.air = false
		was.foot = at
		return
	var up := moved.y / dt
	if not was.air:
		if absf(up) > 2.6 and not _on_floor(at):
			was.air = true
			was.fall = 0.0
			if up > 0.0 and not was.wet:
				Vfx.play("jump", at - Vector3(0, moved.y, 0), {"own": p.is_local})
		elif not p.is_local and not was.wet:
			var run: Vector3 = (at - was.foot) * Vector3(1, 0, 1)
			if run.length() > 2.3:
				was.foot = at
				if run.length() < 4.0 and moved.length() / dt > 4.0 and at.distance_to(Vfx.stage.eye()) < 30.0:
					Vfx.play("step", at, {"way": run.normalized(), "heavy": p.hero.key in HEAVY})
		return
	was.fall = minf(was.fall, up)
	if up < 0.8 and _on_floor(at):
		was.air = false
		was.foot = at
		var dived: bool = p.hero.key == "bali" and was.fall < -14.0 # what his dive does to the ground is in vfx/book_bali.gd
		if not dived and not in_water(Vector3(at.x, minf(at.y, 0.0) if at.y < 0.6 else at.y, at.z)):
			Vfx.play("land", at, {"size": clampf((-was.fall - 3.0) / 9.0 + (0.35 if p.hero.key in HEAVY else 0.0), 0.1, 1.0), "own": p.is_local})


func _on_floor(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.22, 0), Stage.Gun.WORLD_LAYER)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---- slowed, staggered

func _afflicted(p: Player, act: int, was: Dictionary, at: Vector3, _side: Color) -> void:
	var stage: Stage = Vfx.stage
	if act & Act.ACT_SILENCE and not was.act & Act.ACT_SILENCE:
		Vfx.play("toll_reach", at + Vector3(0, 1.0, 0), {})
	if p.is_local:
		return
	var t := stage.clock
	if act & Act.ACT_SILENCE: # hooks of sound going round their head
		var head := at + Vector3(0, p.hero.body_height + 0.16, 0)
		for i in 3:
			var a := t * 3.4 + i * TAU / 3.0
			var out := Vector3(cos(a), 0.10 * sin(a * 2.0 + t), sin(a)) * 0.42
			stage.still(Stage.CURL, head + out, 0.30, Ink.DAZED, 0.5, fmod(t * 0.55 + i * 0.33, 1.0))
		stage.still(Stage.STAR, head, 0.30 + 0.06 * sin(t * 13.0), Ink.DAZED, 1.0, fmod(t * 0.4, 1.0))
	if act & Act.ACT_SLOW: # bands dragging at their feet
		for i in 2:
			var f := fmod(t * 1.1 + i * 0.5, 1.0)
			stage.still(Stage.RING, at + Vector3(0, 0.75 * (1.0 - f) + 0.05, 0), 1.35 - 0.2 * f, Ink.DAZED, 0.1, fmod(t * 0.2 + i * 0.4, 1.0), 0.25 + 0.5 * f, false, Vector3.ZERO, 1.0, Stage.FLAT)


func _water(p: Player, was: Dictionary, at: Vector3) -> void:
	var wet := in_water(at)
	if wet and not was.wet:
		Vfx.play("splash", Vector3(at.x, 0.02, at.z), {"size": 0.75, "own": p.is_local})
		was.step = at
	elif wet and was.step.distance_to(at) > 1.5:
		was.step = at
		if not p.is_local or at.distance_to(Vfx.stage.eye()) > 3.0:
			Vfx.play("wade", Vector3(at.x, 0.02, at.z), {})
	was.wet = wet
