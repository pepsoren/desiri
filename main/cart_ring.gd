extends MeshInstance3D
## The cart's reach, drawn on the ground round it, so that one sees where one counts for it. Faint amber while
## nobody is there, a crew's colour while that crew is, both in turn while both are, and heavier while you count
## yourself. Only what everyone is told goes into it, so somebody unseen colours nothing.

const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")
const Vfx := preload("res://vfx/vfx.gd")
const MARGIN := 0.7 # the drum it is drawn in stands this far outside the line
const IDLE := 0.42 # how strong: nobody there
const TAKEN := 0.66 # a crew there, or both
const YOURS := 0.3 # and this much more while you are one of them

var game: Node
var cart: Node3D

var shows := -1 # -1 hidden, else one bit a crew that colours it
var yours := false
var _paint: ShaderMaterial


func _ready() -> void:
	process_priority = 10 # after view.gd has put the cart where it is drawn
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drum := CylinderMesh.new()
	drum.top_radius = Tuning.CART_REACH + MARGIN
	drum.bottom_radius = drum.top_radius
	drum.height = Tuning.CART_REACH_HEIGHT * 2.0
	drum.radial_segments = 24
	drum.rings = 0
	mesh = drum
	hide()


func _process(_dt: float) -> void:
	var state: Dictionary = game.state
	if state.is_empty() or state.phase != RoundRules.Phase.PLAY or state.holder < 0 or not Session.cart.is_here():
		shows = -1
		yours = false
		hide()
		return
	var me: Player = Session.local
	shows = state.at_cart
	yours = me != null and me.alive and RoundRules.reaches(me.crew, me.global_position, cart.position,
			game.hidden(me, me._tick), game.aboard(me, me._tick))
	position = cart.position
	_show(me.crew if me else 0)


func _show(mine: int) -> void:
	if not _paint:
		if not is_instance_valid(Vfx.stage):
			return
		_paint = Vfx.stage.material("cart_ring")
		_paint.render_priority = -2 # under every warning on the ground
		_paint.set_shader_parameter("radius", Tuning.CART_REACH)
		_paint.set_shader_parameter("reach_height", Tuning.CART_REACH_HEIGHT)
		material_override = _paint
	var tint := Look.AMBER
	if shows == 3:
		tint = Look.side(true)
	elif shows != 0:
		tint = Look.side(shows == 1 << mine)
	_paint.set_shader_parameter("tint", tint)
	_paint.set_shader_parameter("second", Look.side(false))
	_paint.set_shader_parameter("contested", float(shows == 3))
	_paint.set_shader_parameter("strength", (IDLE if shows == 0 else TAKEN) + (YOURS if yours else 0.0))
	_paint.set_shader_parameter("yours", float(yours))
	show()
