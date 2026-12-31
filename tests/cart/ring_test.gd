extends "res://tests/abilities/rules_test.gd"
## The ring round the cart: its radius is the reach the rules count with, and what it shows is what the rules
## count. One server, no network, no picture.   tests/cart/ring.sh

const Ring := preload("res://main/cart_ring.gd")
const Stage := preload("res://vfx/stage.gd")
const Look := preload("res://ui/look.gd")

var ring: Ring
var drawn := Node3D.new()
var me: Player


func _init() -> void:
	where = OS.get_environment("MAP") if OS.get_environment("MAP") else "city"
	parts = ["ring"]


func _ring() -> void:
	add_child(Stage.new())
	add_child(drawn)
	ring = Ring.new()
	ring.game = game
	ring.cart = drawn
	add_child(ring)
	var rules := game.rules
	_look()
	check(not ring.visible and ring.shows < 0, "no ring before anybody has the cart")

	me = someone(0, MapData.base_spawns(0)[0])
	var friend := someone(0, MapData.base_spawns(0)[1])
	var foe := someone(1, MapData.base_spawns(1)[0])
	Session.local = me
	rules.debug_set_cart(0, 0.45)
	run(20, true)
	_look()
	check(ring.visible and ring.shows == 0 and not ring.yours, "nobody at it: nobody's")
	check(_tint() == Look.AMBER and _value("contested") == 0.0, "in faint amber")
	check(_value("radius") == Tuning.CART_REACH, "drawn at %.1f m, the rules' reach" % Tuning.CART_REACH)
	var drum := ring.mesh as CylinderMesh
	var inner := drum.top_radius * cos(PI / drum.radial_segments)
	check(inner > Tuning.CART_REACH + 0.45, "the drum it is drawn in holds all of it (%.2f m)" % inner)
	check(ring.position.distance_to(drawn.position) < 0.001, "round the cart as it is drawn")

	_put(friend, 4.9)
	check(ring.shows == 1 and _tint() == Look.side(true) and not ring.yours, "a crew mate at 4.9 m: your crew's colour")
	_put(friend, 5.15)
	check(ring.shows == 0, "at 5.15 m nobody")
	var weak := _value("strength")
	_put(me, 4.9)
	check(ring.shows == 1 and ring.yours and _value("yours") == 1.0 and _value("strength") > weak, "you at 4.9 m: heavier")
	_put(me, 5.15)
	check(not ring.yours and ring.shows == 0, "you at 5.15 m: not")
	_put(foe, 3.6)
	check(ring.shows == 2 and _tint() == Look.foe and _value("contested") == 0.0, "an enemy alone: theirs")
	_put(me, 3.6, -1.0)
	check(ring.shows == 3 and _value("contested") == 1.0 and ring.yours, "both: contested")
	check(bool(rules.public_state(0).fought), "as the rules say")
	foe.kit.under = 600
	_settle()
	check(ring.shows == 1 and ring.yours, "one who is below ground colours nothing")
	foe.kit.under = 0
	_put(foe, 30.0)
	me.kit.under = 600
	_settle()
	check(ring.shows == 0 and not ring.yours, "nor do you, and you do not count")
	me.kit.under = 0
	_put(me, 3.6, 1.0, 3.2)
	check(ring.shows == 0 and not ring.yours, "3.2 m over it: not")
	_put(me, 3.6)
	check(ring.yours, "back down")
	Session.server.auto_respawn = false
	Session.server.damage(me, 10000, foe.id)
	_settle()
	check(not me.alive and not ring.yours and ring.shows == 0, "nothing for the dead")

	rules._end_round(0, Tuning.POINTS_CAPTURED, "time")
	run(2, true)
	_look()
	check(not ring.visible, "gone when the round is over")


## Puts someone `out` metres from the cart's middle, ahead of it or (side -1) behind, and lets everybody be
## told. They go along with it from then on.
func _put(p: Player, out: float, side := 1.0, up := 0.0) -> void:
	p.set_meta("at", [out * side, up])
	_settle()


func _settle() -> void:
	for i in 16: # a moment for the solid cart, which goes its way a little later than the rules'
		var cart: Transform3D = Session.cart.at(game.now + 1)
		var along := Vector3(-cart.basis.z.x, 0, -cart.basis.z.z).normalized()
		for p: Player in Session.players.values():
			if p.has_meta("at") and p.alive:
				var at: Array = p.get_meta("at")
				p.place(cart.origin + along * at[0] + Vector3(0, at[1] + 0.02, 0), p.yaw)
		run(1, true)
	_look()


func _look() -> void:
	drawn.position = Session.cart.at(game.now).origin if Session.cart.is_here() else Vector3.ZERO
	ring._process(0.0)
	if ring.shows >= 0:
		var rules := game.rules
		var bits := int(rules._at_cart(0) > 0) | int(rules._at_cart(1) > 0) << 1
		check(ring.shows == bits, "shows what the rules count (%d, %d)" % [ring.shows, bits])


func _value(name: String) -> float:
	return (ring.material_override as ShaderMaterial).get_shader_parameter(name)


func _tint() -> Color:
	return (ring.material_override as ShaderMaterial).get_shader_parameter("tint")
