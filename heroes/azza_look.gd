extends Node3D
## Draws Azza: the body in azza_body.gd, the core of her staff going out and filling, the wind-ups at its
## head, for herself the marker of her cold field and the fill under the crosshair. show_act() is told what
## she does (Kit.act) and when it is now, for herself and others alike.

const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Body := preload("res://heroes/azza_body.gd")
const Fireball := preload("res://abilities/azza_fireball.gd")
const Frost := preload("res://abilities/azza_frost.gd")
const Look := preload("res://ui/look.gd")
const Ink := preload("res://abilities/azza_ink.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Eyes := preload("res://motion/eyes.gd")

const AREA := 0 ## vfx/kit.gd mark forms
const ARC := 46.0 # pixels from the crosshair, the fill under it
const FROM := 0.72 # of PI: its left end
const TO := 0.28
const DRAW_IN := 4.0 # ticks between the bits drawn into her staff as Blackfire winds up

var player: Node

var _body := Body.new()
var _eyes := Eyes.new()
var _slot := -1
var _phase := 0
var _since := 0.0
var _clock := 0.0
var _thrown := -1000.0 # when the last ball left
var _drew := 0.0
var _full := true
var _gathering := -1 # the ability winding up
var _gathered := 0.0 # for how long
var _loosed := -1 # the last one that left
var _let_loose := 9.0 # seconds since one of them left
var _mark: RefCounted # the cold field's marker, aimed or thrown
var _mark_stage: Node3D


func _ready() -> void:
	_body.player = player
	add_child(_body)


func _exit_tree() -> void:
	_let_go()
	if is_instance_valid(player) and player.is_local:
		_eyes.leave(player.camera)


func set_crew(_color: Color) -> void:
	if not is_node_ready():
		await ready
	_body.set_rim(preload("res://desiri_look/look.gd").rim(player.friendly))


func show_act(act: int, now: float) -> void:
	if not is_node_ready():
		return
	var own: bool = player.is_local
	var slot := (act & Kit.ACT_SLOT) - 1
	var phase := (act & Kit.ACT_PHASE) >> 3
	var gone := act & Kit.ACT_WHAT == Kit.ACT_GONE or act & Kit.ACT_WHAT == Kit.ACT_UNDER
	if gone:
		slot = -1
		phase = 0
	if slot != _slot or phase != _phase:
		# a ball has left as her weapon goes from winding up to winding down, or straight on to something else
		if _slot == Kit.WEAPON and _phase == Ability.Phase.WINDUP and player.alive:
			_thrown = now
		_slot = slot
		_phase = phase
		_since = now
	var dt := clampf((now - _clock) / 60.0, 0.0, 0.1)
	_clock = now
	var alive: bool = player.alive if own else player.track.alive
	var full := Fireball.full(player.kit) if own else clampf((now - _thrown) / player.kit.pause_of(Kit.WEAPON), 0.0, 1.0)
	_body.full = full
	_body.show_act(slot, phase, maxf(0.0, (now - _since) / 60.0), dt)
	if full >= 1.0 and not _full and alive:
		Vfx.play("azza_full", _body.muzzle(), {"own": own})
	_full = full >= 1.0
	if alive and slot == Kit.ULTIMATE and phase == Ability.Phase.WINDUP and absf(now - _drew) >= DRAW_IN:
		_drew = now
		Vfx.play("azza_black_windup", _body.muzzle(), {"own": own})
	if own:
		_aim(now)
		_eye_moves(slot if alive else -1, phase, (now - _since) / 60.0, dt)


## Every cast draws her eyes in as it gathers and lets them go with what leaves; the staff's foot on the ground
## shakes them. Her basic attack barely.
func _eye_moves(slot: int, phase: int, t: float, dt: float) -> void:
	var goal := 0.0
	var rate := 7.0
	var gathering := phase == Ability.Phase.WINDUP
	match slot:
		Kit.WEAPON:
			if not gathering and phase != 0 and t < 0.06:
				goal = 1.6
				rate = 24.0
		Kit.ALT, Kit.ONE, Kit.ULTIMATE:
			var much: float = {Kit.ALT: 3.0, Kit.ONE: 3.5, Kit.ULTIMATE: 7.0}[slot]
			if gathering:
				goal = -much
				rate = 3.0 if slot == Kit.ULTIMATE else 10.0
	if _gathering >= 0 and not (gathering and slot == _gathering): # done with, or cut off?
		if player.alive and _gathered > player.hero.abilities[_gathering].windup / 60.0 - 0.06:
			_loosed = _gathering
			_let_loose = 0.0
			_eyes.knock(0.9 if player._tick % 2 else -0.9)
	_gathering = slot if gathering and slot != Kit.WEAPON else -1
	_gathered = t
	_let_loose += dt
	if _let_loose < 0.13:
		goal = 11.0 if _loosed == Kit.ULTIMATE else 5.0
		rate = 30.0
	_eyes.step(player.camera, goal, rate, dt)


## Her cold field: where it would land while the key is held, and the own marker until the server's arrives.
func _aim(now: float) -> void:
	var at := Vector3.INF
	var fill := 0.0
	if player.alive and player.hero.key == "azza":
		var frost: Ability = player.hero.abilities[Kit.ALT]
		if player.kit.held >> Kit.ALT & 1 and player.kit.can_use(Kit.ALT):
			var way := Basis.from_euler(Vector3(player.look.y, player.look.x, 0)) * Vector3.FORWARD
			at = Frost.aim(player, way, player._tick)
		elif player.kit.phase[Kit.ALT] == Ability.Phase.WINDUP and player.kit.spot != Vector3.INF and not Session.things.of(player.slot, Kit.ALT, int(now)):
			at = player.kit.spot
			fill = 1.0 - clampf(player.kit.left[Kit.ALT] / float(frost.windup), 0.0, 1.0)
	if at == Vector3.INF or not is_instance_valid(Vfx.stage):
		_let_go()
		return
	var wide: float = Frost.RADIUS + player.kit.mods.card("wide_frost")
	if not _mark:
		_mark_stage = Vfx.stage
		_mark = _mark_stage.mark(AREA, at, wide, 0.0, {"tint": Ink.FROST, "crew": Look.BLUE})
	_mark.at(_mark_stage.flat(at, wide))
	_mark.put("fill", fill * 0.3)


func _let_go() -> void:
	if _mark and is_instance_valid(_mark_stage):
		_mark.let_go(_mark_stage.clock, 0.08)
	_mark = null


## The next ball, a short arc under the crosshair: gone as one leaves, full again in a second.
func hud(on: Control) -> void:
	var full := Fireball.full(player.kit)
	if full >= 1.0:
		return
	on.draw_set_transform(on.size / 2.0, 0.0, Vector2.ONE * on.settings.hud_size)
	var mid := Vector2.ZERO
	on.draw_arc(mid, ARC, FROM * PI, TO * PI, 20, Color(Look.TEAL, 0.8), 10.0, true)
	on.draw_arc(mid, ARC, FROM * PI, lerpf(FROM, TO, full) * PI, 20, Ink.EDGE, 5.0, true)
	on.draw_set_transform(Vector2.ZERO)
