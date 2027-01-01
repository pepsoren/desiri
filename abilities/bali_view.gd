extends Node3D
## Draws what Bali puts in the world: his spear once it is out of his hands. Everything else of his that is seen (the cord,
## the marks, the lines) is vfx/show_bali.gd, which gets its places from the same State.Watch, and vfx/book_bali.gd.

const State := preload("res://abilities/bali_state.gd")
const Look := preload("res://heroes/bali_look.gd")
const Show := preload("res://vfx/show_bali.gd")

static var plain := {"spear": true} ## Whether the spear is drawn here.

var view: Node3D # things_view.gd

var _of := {} # slot -> {seen, spear, show, by}


func _process(_dt: float) -> void:
	for slot: int in _of.keys():
		var p: Node = Session.by_slot(slot)
		if not p or p.hero.key != "bali" or p != _of[slot].by:
			_forget(slot)
	for p: Node in Session.players.values():
		if p.hero.key == "bali" and p.is_node_ready():
			_draw(p)


func _exit_tree() -> void:
	for slot: int in _of.keys():
		_forget(slot)


func _forget(slot: int) -> void:
	_of[slot].show.end()
	_of[slot].spear.queue_free()
	_of.erase(slot)


func _draw(p: Node) -> void:
	if _of.has(p.slot) and _of[p.slot].skins != p.skins:
		_forget(p.slot)
	if not _of.has(p.slot):
		var spear := Node3D.new()
		Look.make_spear(spear, p)
		add_child(spear)
		_of[p.slot] = {"seen": State.Watch.new(), "spear": spear, "show": Show.new(p), "by": p, "skins": p.skins.duplicate()}
	var o: Dictionary = _of[p.slot]
	var seen: State.Watch = o.seen
	var now := State.time_of(p)
	seen.follow(p, now)
	var there: bool = seen.empty and seen.spear_at.is_finite() and seen.spear != State.Spear.HAND
	var look: Node3D = p.look_node()
	if not look: # nobody draws him here, as on a server or as he is just being made
		o.spear.visible = false
		return
	var held: bool = look.holds()
	var drawn := Transform3D.IDENTITY
	if there:
		drawn = look.flying(seen)
		if held: # his hands draw it, and are on it already
			var butt: Vector3 = look.butt()
			var point: Vector3 = look.point()
			if point.distance_to(butt) > 0.5:
				var way := (point - butt).normalized()
				drawn = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT), point)
		else:
			drawn = _shiver(seen, drawn)
	o.spear.visible = there and plain.spear and not held
	if o.spear.visible:
		o.spear.global_transform = drawn
	o.show.follow(seen, now, drawn)


## Just gone in it shivers about its point, and again as his hand pulls at it or the cord does.
func _shiver(seen: State.Watch, drawn: Transform3D) -> Transform3D:
	var hard := 0.0
	if seen.spear in [State.Spear.PERSON, State.Spear.WORLD, State.Spear.CART]:
		hard = 0.10 * exp(-seen.spear_since * 7.0) + 0.02 * clampf(1.0 - seen.spear_left / 0.45, 0.0, 1.0)
	elif seen.spear == State.Spear.GRIP:
		hard = 0.035
	if hard < 0.002:
		return drawn
	var turn := drawn.basis
	return Transform3D(turn.rotated(turn.x, hard * sin(seen.spear_since * 80.0)).rotated(turn.y, hard * 0.5 * sin(seen.spear_since * 61.0)), drawn.origin)
