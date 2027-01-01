extends Node3D
## Draws what abilities put in the world: the marker where a bell will land, the bell, the wave of a
## Toll, and for the one throwing it, where it would go. Also plays their sounds.
## Everything here stands on the tick it is announced for, so all screens show it at the same moment.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Things := preload("res://abilities/things.gd")
const Drop := preload("res://abilities/drop.gd")
const Toll := preload("res://abilities/toll.gd")
const Ground := preload("res://abilities/ground.gd")
const Parts := preload("res://abilities/parts.gd")
const Look := preload("res://ui/look.gd")
const Bell := preload("res://desiri_look/bell.gd")
const Desiri := preload("res://desiri_look/look.gd")
const RevealsView := preload("res://abilities/reveals_view.gd")
const Player := preload("res://player/player.gd")
const Heroes := preload("res://heroes/list.gd")
const Skins := preload("res://main/skins.gd")

const FALL := 12 # ticks the bell is seen coming down
const FALL_FROM := 9.0 # metres
const AS_ONE := ["sella_pod_swell", "sella_pod_pop", "sella_pod_pop_big"]
const APART := [0.0, 0.12, 0.24, 0.37] # seconds
const SOFTER := [0.0, -1.5, -2.0, -2.5] # dB
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Stage := preload("res://vfx/stage.gd")
const People := preload("res://vfx/people.gd")
const Air := preload("res://vfx/air.gd")
const Warm := preload("res://vfx/warm.gd")

var ui: CanvasLayer # for its sounds
var cart: Node3D # as it is drawn

var _drawn := {} # Thing -> [Node3D, {parts}, {sounds played}, the skin it was made in]
var stage := Stage.new() # draws every effect, see VFX.md
var _aim: Stage.Piece # where a bell would land
var _own: Stage.Piece # the own marker until the server's arrives
var _many := [] # pops and swells of this frame: {name, at, who}
var _seen := {} # player slot -> [act, tick], for sounds


func _ready() -> void:
	add_to_group("things_view") # a hero's own drawing finds its sounds here
	add_child(stage)
	var people := People.new()
	people.view = self
	add_child(people)
	add_child(RevealsView.new())
	var air := Air.new()
	air.view = self
	add_child(air)
	add_child(Warm.new())
	add_to_group("things_view") # the loading screen makes one of everything here
	_make_world_looks()
	Session.player_added.connect(func(p: Player) -> void:
		p.shot.connect(_on_shot.bind(p))
		if p.is_local:
			p.did.connect(_on_did.bind(p)))


## Each hero that draws its own things in the world brings one script for it.
func _make_world_looks() -> void:
	var made := {}
	for h in Heroes.all():
		for a: Ability in h.abilities:
			if a and a.world_look and not made.has(a.world_look):
				made[a.world_look] = true
				var node: Node3D = load(a.world_look).new()
				node.view = self
				add_child(node)


## The time this machine's own player is drawn at.
func now() -> float:
	var me: Player = Session.local
	return (me._tick if me else NetworkTime.tick) - 1.0 + Engine.get_physics_interpolation_fraction()


func _process(_dt: float) -> void:
	var at := now()
	var there := {}
	for t: Things.Thing in Session.things.all:
		there[t] = true
		var skin := _skin(t)
		if not _drawn.has(t):
			_drawn[t] = _make(t) + [skin]
		elif skin != _drawn[t][3]: # it stood here before this machine heard what they wear
			var heard: Dictionary = _drawn[t][2]
			_undraw(t)
			_drawn[t] = _make(t) + [skin]
			_drawn[t][2] = heard
		_draw_thing(t, _drawn[t], at)
	for t: Things.Thing in _drawn.keys():
		if not there.has(t):
			_undraw(t)
	_draw_aim(at)
	_listen()
	_draw_flights(at)


func _undraw(t: Things.Thing) -> void:
	if _drawn[t][1].has("view"):
		_drawn[t][1].view.thing_drop(_drawn[t][1])
	_let_go(_drawn[t][1])
	_drawn[t][0].queue_free()
	_drawn.erase(t)


## What its owner wears for a weapon; what it was made in once they are gone or play somebody else.
func _skin(t: Things.Thing) -> String:
	var owner: Player = Session.by_slot(t.owner)
	if owner and owner.hero.index == t.hero:
		return owner.skins[Skins.WEAPON]
	return _drawn[t][3] if _drawn.has(t) else ""


func _color(crew: int) -> Color:
	return Look.side(Session.local != null and Session.local.crew == crew)


func _let_go(parts: Dictionary) -> void:
	if parts.get("marker"):
		parts.marker.let_go(stage.clock)
		parts.marker = null


## [node, parts, sounds played]
func _make(t: Things.Thing) -> Array:
	var color := _color(t.crew)
	var node := Node3D.new()
	node.position = t.pos
	add_child(node)
	var parts := {}
	if t.ability is Drop:
		parts.marker = stage.mark(Stage.AREA, t.pos, t.ability.thing_radius, 0.0, {"tint": Ink.SUNDAY, "crew": color})
		parts.metal = Parts.paint(Color("77736a"))
		parts.metal.cull_mode = BaseMaterial3D.CULL_DISABLED
		parts.metal.emission_enabled = true
		parts.metal.emission = Ink.SUNDAY
		parts.bell = Bell.make(node, t.ability.thing_radius, t.ability.thing_height, Desiri.FRIEND if Session.local and Session.local.crew == t.crew else Desiri.ENEMY, Session.by_slot(t.owner))
		parts.back = Parts.box(node, Vector3(1.5, 0.16, 0.02), Vector3(0, 3.35, 0), Parts.light(Look.INK))
		parts.bar = Parts.box(node, Vector3(1.44, 0.1, 0.04), Vector3(0, 3.35, 0), Parts.light(color))
	elif t.ability is Toll:
		pass # one moment, see _draw_thing
	elif t.ability.thing_view:
		parts.view = load(t.ability.thing_view)
		parts.view.thing_make(self, node, t, parts)
		return [node, parts, {}]
	for part: Variant in parts.values():
		if part is GeometryInstance3D and part != parts.get("bell"):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [node, parts, {}]


func _draw_thing(t: Things.Thing, drawn: Array, at: float) -> void:
	var node: Node3D = drawn[0]
	var parts: Dictionary = drawn[1]
	node.position = t.pos
	if parts.has("view"):
		parts.view.thing_draw(self, drawn, t, at)
		return
	if t.gone < t.lands and at > t.gone:
		node.hide() # called off
		_let_go(parts)
		return
	node.show()
	if t.ability is Drop:
		var falling := at < t.lands
		var fill := clampf((at - t.born) / maxf(1.0, t.lands - t.born), 0, 1)
		if parts.marker:
			parts.marker.put("fill", fill if falling else -1.0) # standing, its rim stays: whose bell it is
			if at >= t.gone:
				_let_go(parts)
		if falling: # strokes standing over the spot, so it is seen over cover and from inside it
			for i in 7:
				var a := i * TAU / 7.0 + at * 0.02
				var foot: Vector3 = t.pos + Vector3(cos(a), 0, sin(a)) * t.ability.thing_radius
				var high := (4.2 + 1.8 * sin(i * 2.4 + at * 0.13)) * minf(1.0, fill * 5.0)
				stage.cord(foot + Vector3(0, high, 0), foot, Vector2(0.02, 0.13), _color(t.crew) if i % 3 else Ink.SUNDAY, 0.0, Stage.TORN, 5.0, 0.0, i * 0.13)
		var left := t.lands - at
		parts.bell.visible = left < FALL and at < t.gone
		parts.bell.position.y = clampf(left / FALL, 0, 1) ** 1.5 * FALL_FROM
		# long as it falls, squat as it lands, then it rings itself still
		var squash := 1.0 + 0.22 * clampf(left / FALL, 0, 1) if falling else 1.0 - 0.20 * exp(left * 0.16) * cos(left * 0.55)
		parts.bell.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
		var share := clampf(float(t.health) / Kit.Mods.whole(t, t.ability.health), 0, 1)
		var breaking := t.health == 0 or not falling and t.gone - at < Things.NOTICE
		parts.metal.emission_energy_multiplier = (0.5 + 0.5 * sin(at * 1.5)) * 1.5 if breaking else (0.5 * maxf(0.0, 1.0 - (at - t.lands) / 12.0) if not falling else 0.8)
		parts.bell.rotation.z = sin(at * 2.0) * 0.05 if breaking else 0.0
		var camera := get_viewport().get_camera_3d()
		var under: bool = Session.local != null and camera != null and Session.things.over(Session.local.global_position, int(at)) == t
		for bar: MeshInstance3D in [parts.bar, parts.back]:
			bar.visible = not falling and at < t.gone
			bar.position.y = 2.15 if under else 3.35
			if camera and bar.visible:
				bar.global_rotation = Vector3(0, camera.global_rotation.y, 0)
		parts.bar.scale.x = maxf(0.001, share)
		# from inside it is thin enough to see who waits outside
		parts.metal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if under else BaseMaterial3D.TRANSPARENCY_DISABLED
		parts.metal.albedo_color.a = 0.3 if under else 1.0
		parts.bell.follow(parts.metal)
		_once(drawn, "bell_fall", t, left < FALL + 6 and left > 0)
		_once(drawn, "bell_land", t, left <= 0 and left > -20)
		_once(drawn, "bell_break", t, breaking and at < t.gone and t.health == 0)
		if t.health < parts.get("health", t.health) and t.health > 0:
			var from: Vector3 = (stage.eye() - t.pos) * Vector3(1, 0, 1)
			var out := from.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
			Vfx.play("bell_hit", t.pos + out * t.ability.thing_radius * 0.85 + Vector3(0, randf_range(0.7, 1.7), 0), {"way": out})
		parts.health = t.health
		if at >= t.gone and not drawn[2].has("bell_gone"):
			drawn[2]["bell_gone"] = true
			if t.health > 0:
				Vfx.play("bell_gone", t.pos, {"side": _color(t.crew)})
	elif t.ability is Toll:
		_once(drawn, "toll", t, at < t.gone)
	for heard: Array in t.ability.thing_sounds(t, at):
		if not drawn[2].has(heard[1]):
			drawn[2][heard[1]] = true
			_sound(heard[0], t.pos, 0.0, heard[2])


## While the key is held: where it would land. And the own marker at once, before the server answers.
func _draw_aim(at: float) -> void:
	var aimed := Vector3.INF
	var thrown := Vector3.INF
	var fill := 0.0
	var me: Player = Session.local
	if not me or not me.alive:
		_aim = _hold(_aim, aimed, Look.WHITE, 0.0)
		_own = _hold(_own, thrown, Look.BLUE, 0.0)
		return
	for slot: int in me.hero.used:
		var a: Ability = me.hero.abilities[slot]
		if not a is Drop:
			continue
		if me.kit.held >> slot & 1 and me.kit.can_use(slot):
			var way := Basis.from_euler(Vector3(me.look.y, me.look.x, 0)) * Vector3.FORWARD
			var spot := Ground.find(me.get_world_3d().direct_space_state, me.eye(), way, a.reach, a.thing_radius, a.thing_height, Session.cart, me._tick)
			if spot != Vector3.INF and not Drop.taken(Session.things, spot, a.thing_radius, int(at)):
				aimed = spot
		elif me.kit.phase[slot] == Ability.Phase.WINDUP and me.kit.spot != Vector3.INF and not Session.things.of(me.slot, slot, int(at)):
			thrown = me.kit.spot
			fill = 1.0 - clampf(me.kit.left[slot] / float(a.windup), 0.05, 1.0)
	_aim = _hold(_aim, aimed, Look.WHITE, 0.0)
	_own = _hold(_own, thrown, Look.BLUE, fill)


## Keeps a marker at `at`, or lets it go when that is INF.
func _hold(p: Stage.Piece, at: Vector3, color: Color, fill: float) -> Stage.Piece:
	if at == Vector3.INF:
		if p:
			p.let_go(stage.clock, 0.08)
		return null
	if p == null:
		p = stage.mark(Stage.AREA, at, 1.1, 0.0, {"tint": Ink.SUNDAY, "crew": color})
	p.at(Stage.flat(at, 1.1))
	p.put("fill", fill)
	return p


## Shots on their way, each as far along as the picture it belongs to: your own in your own time, the rest
## where everyone else is drawn.
func _draw_flights(at: float) -> void:
	var others := at
	if Session.client:
		others = Session.client.view_tick
	Session.drawn_flights.draw(self, at, others)


# ---- sounds. Only those ui/sound.gd knows are played; the names are the wish list.

func _sound(name: String, at: Vector3, db := 0.0, everywhere := false) -> void:
	if not ui or not ui.get("sound") or not ui.sound.SOUNDS.has(name):
		return
	if everywhere or Session.local and at.distance_to(Session.local.global_position) < 2.5:
		ui.sound.play(name, db)
	else:
		ui.sound.play_at(name, at, db)


## Of somebody's: `who` is a player's slot. What your own does far from you is yours all the same.
func _heard(name: String, at: Vector3, who: int) -> void:
	if not ui or not ui.get("sound") or not ui.sound.enabled:
		return
	if name in AS_ONE:
		if _many.is_empty():
			_as_one.call_deferred()
		_many.append({name = name, at = at, who = who})
		return
	_speak(name, at, who, 0.0)


func _speak(name: String, at: Vector3, who: int, db: float) -> void:
	var sound: Node = ui.sound
	if Session.local and who == Session.local.slot and at.distance_to(Session.local.global_position) >= 2.5 and sound.has(name):
		db += 1.0 - sound.RANKS[sound._kind(name)][sound.Threat.REST]
	sound.heard(name, at, db, false, who)


## Six pods that swell or pop at one tick: the biggest and nearest few, one just after the other and each
## softer. All at once would be a roar, and in step a single pop. The big ones that follow are short, or
## each would drown the next.
func _as_one() -> void:
	var ear: Vector3 = stage.eye()
	var groups := {}
	for one: Dictionary in _many:
		groups.get_or_add([one.who, one.name == "sella_pod_swell"], []).append(one)
	_many = []
	for key: Array in groups:
		var all: Array = groups[key]
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.at.distance_to(ear) - (6.0 if a.name == "sella_pod_pop_big" else 0.0) < b.at.distance_to(ear) - (6.0 if b.name == "sella_pod_pop_big" else 0.0))
		for i in mini(all.size(), 2 if key[1] else 4):
			if i == 0:
				_speak(all[i].name, all[i].at, all[i].who, 0.0)
			else:
				get_tree().create_timer(APART[i]).timeout.connect(_speak.bind("sella_pod_pop_run" if all[i].name == "sella_pod_pop_big" else all[i].name, all[i].at, all[i].who, SOFTER[i]))


func _once(drawn: Array, name: String, t: Things.Thing, when: bool) -> void:
	if when and not drawn[2].has(name):
		drawn[2][name] = true
		_sound(name, t.pos + Vector3(0, 1, 0))
		if stage.knows(name):
			var more := {"side": _color(t.crew), "own": Session.local != null and Session.local.slot == t.owner}
			if name == "lamp_on":
				more.size = t.ability.big_light if t.extra & t.ability.BIG else t.ability.light
			if t.ability is Toll:
				more.reach = t.ability.reach
				more.seconds = (t.lands - t.born) / 60.0
			Vfx.play(name, t.pos - Vector3(0, 1, 0) if t.ability is Toll else t.pos, more)


## What others start doing.
func _listen() -> void:
	for p: Player in Session.players.values():
		var act: int = p.kit.act() if p.is_local else p.track.act
		var was: int = _seen.get(p.slot, 0)
		if act == was:
			continue
		_seen[p.slot] = act
		var slot := (act & Kit.ACT_SLOT) - 1
		var phase := (act & Kit.ACT_PHASE) >> 3
		var before := was & (Kit.ACT_SLOT | Kit.ACT_PHASE)
		var ability: Ability = p.hero.abilities[slot] if slot >= 0 and slot < p.hero.abilities.size() else null
		# one with no wind-up is heard as it begins
		if ability and ability.sound != "none" and (phase == Ability.Phase.WINDUP and act & Kit.ACT_WHAT != before \
				or ability.windup == 0 and ability.sound and act & Kit.ACT_SLOT != was & Kit.ACT_SLOT):
			_sound(ability.sound if ability.sound else ["swing", "alt", "ring_windup", "bell_throw", "move", "toll_windup"][slot],
					p.view.global_position, 0.0, ability.sound_everywhere)
		if act & Kit.ACT_SHIELD and not was & Kit.ACT_SHIELD:
			_sound("ring_up", p.view.global_position)
		if was & Kit.ACT_SHIELD and not act & Kit.ACT_SHIELD:
			_sound("ring_down", p.view.global_position)
		if act & Kit.ACT_SILENCE and not was & Kit.ACT_SILENCE:
			_sound("staggered", p.view.global_position)


func _on_did(slot: int, moment: int, met: bool, p: Player) -> void:
	if slot == Kit.WEAPON and moment == Ability.Moment.LAND and met:
		_sound("swing_hit", p.global_position)
		if p.hero.key in ["anka", "bali"]: # theirs are drawn where they met it, vfx/show_anka.gd and show_bali.gd
			return
		Vfx.play("swing_hit", _met(p), {"way": -p.head.global_basis.z, "color": People.HERO.get(p.hero.key, Ink.BONE), "own": true})


## The nearest one in front of `p` that a blow of theirs can have met.
func _met(p: Player) -> Vector3:
	var eye: Vector3 = p.head.global_position
	var way: Vector3 = -p.head.global_basis.z
	var best := eye + way * 2.2
	var near := INF
	for q: Player in Session.players.values():
		if q.crew == p.crew or not q.view.visible:
			continue
		var to: Vector3 = q.view.global_position + Vector3(0, q.hero.body_height * 0.62, 0) - eye
		if to.length() < near and to.length() < 6.0 and to.normalized().dot(way) > 0.3:
			near = to.length()
			best = eye + to.normalized() * (near - q.hero.body_radius)
	return best


## What a shot stops at: a ring, a bell, the cart, a person, water or a wall.
func _on_shot(from: Vector3, to: Vector3, p: Player) -> void:
	var way := (to - from).normalized()
	var color := _color(p.crew) if p.hero.key != "ines" else Ink.INES
	for q: Player in Session.players.values():
		if q.crew != p.crew and q.hero.shield > 0.0 and (q.track.act if not q.is_local else q.kit.act()) & Kit.ACT_SHIELD:
			var middle: Vector3 = q.view.global_position + Vector3(0, 1, 0)
			if absf(to.distance_to(middle) - q.hero.shield) < 0.35:
				_sound("ring_hit", to, -4.0)
				var show: Node = q.view.find_child("ShowSunday", true, false)
				if show:
					show.struck(to)
				return
	var screen: Array = Session.things.screen(p.crew, from, to + way * 0.3, int(now()), now())
	if screen[1] and absf(from.distance_to(to) - screen[0]) < 0.35:
		screen[1].ability.screen_struck(self, screen[1], to)
		return
	for t in Session.things.walls(int(now())):
		if absf(Vector2(to.x - t.pos.x, to.z - t.pos.z).length() - t.ability.thing_radius) < 0.15 and to.y < t.pos.y + t.ability.thing_height + 0.2 and to.y > t.pos.y - 0.2:
			_sound("bell_hit", to, -4.0)
			Vfx.play("bell_hit", to, {"way": ((to - t.pos) * Vector3(1, 0, 1)).normalized()})
			return
	if p.is_local and not p.shoots(): # one's own is seen to land at once; what it did is only known when the server says so
		for q: Player in Session.players.values():
			if q.crew != p.crew and q.view.visible and Stage.Gun.body_hit(from, to + way * 0.05, q.view.global_position, q.hero.body_radius + 0.03, q.hero.body_height) >= 0.0:
				stage.pop(to - way * 0.05, 1.0, color, 0.10)
				return
	stopped(from, to, way, color)


## A shot has come to rest at `to`: draws what it met there, if that was the cart, water or stone.
func stopped(from: Vector3, to: Vector3, way: Vector3, color: Color) -> void:
	if Session.cart.is_here() and Session.cart.blocks(to - way * 0.3, to + way * 0.6, now()) >= 0.0:
		Vfx.play("cart_hit", to, {"way": -way, "from": from})
		return
	var q := PhysicsRayQueryParameters3D.create(to - way * 0.15, to + way * 0.25, Stage.Gun.WORLD_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var wet: bool = hit.normal.y > 0.7 and People.in_water(hit.position)
		Vfx.play("splash" if wet else "wall_hit", hit.position, {"way": hit.normal, "color": color, "size": 0.35})
