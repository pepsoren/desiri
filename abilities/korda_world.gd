extends Node3D
## What only this machine shows of Korda's: where the Loop would be thrown while its key is held, the grey of
## Last reel over an enemy's own view, and hurt going from an echo to the one it echoes. Made once by
## things_view.gd. Standing things are in korda_view.gd, single moments in vfx/book_korda.gd.

const Kit := preload("res://abilities/kit.gd")
const Vfx := preload("res://vfx/vfx.gd")
const Ink := preload("res://vfx/ink.gd")
const Draw := preload("res://vfx/kit.gd")
const Look := preload("res://ui/look.gd")
const Feel := preload("res://ui/feel.gd")
const Loop := preload("res://abilities/korda_loop.gd")
const Reel := preload("res://abilities/korda_reel.gd")
const Player := preload("res://player/player.gd")

const GREY := preload("res://vfx/shaders/korda_grey.gdshader")
const IN := 0.20 # seconds the grey takes to come
const OUT := 0.35 # and to go

var view: Node3D # things_view.gd

var _aim: Draw.Piece
var _screen: ColorRect
var _paint: ShaderMaterial
var _grey := -1.0 # seconds into it, -1 for none


func _ready() -> void:
	Session.told.connect(_on_told)
	var over := CanvasLayer.new()
	over.layer = 0 # over the world, under everything the interface draws
	add_child(over)
	_screen = ColorRect.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = ShaderMaterial.new()
	_paint.shader = GREY
	_screen.material = _paint
	_screen.hide()
	over.add_child(_screen)


func _on_told(kind: String, data: Array) -> void:
	if kind == "korda_grey":
		view._heard("korda_grey", view.stage.eye(), -1)
		if not Feel.calm and not Vfx.reduced:
			_grey = 0.0
	elif kind == "korda_echo":
		_sent(data[0], data[1], data[2], data[3])


## How grey the view is `t` seconds after it began.
static func grey_at(t: float) -> float:
	if t < 0.0 or t >= Reel.GREY / 60.0:
		return 0.0
	return minf(smoothstep(0.0, IN, t), smoothstep(0.0, OUT, Reel.GREY / 60.0 - t))


## An echo has been hit: it shows there, and runs on to the one it echoes if they are in plain sight.
func _sent(_thing: int, who: int, at: Vector3, amount: int) -> void:
	var p: Player = Session.by_slot(who)
	var chest := at + Vector3(0, 1.1, 0)
	Vfx.play("korda_echo_hit", chest, {})
	view._heard("korda_echo_hit", chest, -1)
	if not p or amount <= 0:
		return
	if p.is_local:
		view._heard("korda_echo_sent", view.stage.eye(), -1)
		Vfx.play("korda_echo_sent", p.camera.global_transform * Vector3(0, -0.3, -0.9), {"own": true})
	elif p.view.visible:
		var there: Vector3 = p.view.global_position + Vector3(0, p.hero.body_height * 0.6, 0)
		Vfx.play("korda_echo_sent", there, {})
		view._heard("korda_echo_sent", there, -1)


func _process(dt: float) -> void:
	var me: Player = Session.local
	if _grey >= 0.0:
		_grey += dt
		var amount := grey_at(_grey)
		if _grey >= Reel.GREY / 60.0 or not me or not me.alive:
			_grey = -1.0
			amount = 0.0
		_paint.set_shader_parameter("amount", amount)
	_screen.visible = _grey >= 0.0
	_draw_aim()


## While the key is held: the circle it would play in.
func _draw_aim() -> void:
	var at := Vector3.INF
	var me: Player = Session.local
	if me and me.alive:
		for slot: int in me.hero.used:
			var a: RefCounted = me.hero.abilities[slot]
			if a is Loop and me.kit.held >> slot & 1 and me.kit.can_use(slot):
				var way := Basis.from_euler(Vector3(me.look.y, me.look.x, 0)) * Vector3.FORWARD
				at = Loop.aim(me, way, me._tick)
	if at == Vector3.INF:
		if _aim:
			_aim.let_go(view.stage.clock, 0.08)
			_aim = null
		return
	if _aim == null:
		_aim = view.stage.mark(Draw.AREA, at, Loop.RADIUS, 0.0, {"tint": Ink.KORDA, "crew": Look.BLUE})
		_aim.put("fill", -1.0)
	_aim.at(Draw.flat(at, Loop.RADIUS))
	view.stage.cord(at + Vector3(0, 0.02, 0), at + Vector3(0, 0.7, 0), Vector2(0.06, 0.01), Ink.KORDA, 0.3)
