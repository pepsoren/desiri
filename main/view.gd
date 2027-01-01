extends Node3D
## What is drawn but not simulated: the cart, the shots (vfx/book_ines.gd draws their lines) and the camera behind the menu.

const Look := preload("res://ui/look.gd")
const Player := preload("res://player/player.gd")
const CART := preload("res://map/cart.tscn")
const Actor := preload("res://motion/actor.gd")
const ThingsView := preload("res://abilities/things_view.gd")
const DoorCount := preload("res://map/door_count.gd")
const MenuStage := preload("res://main/menu_stage.gd")

const MAP_RED := Color("e83a30")
const Vfx := preload("res://vfx/vfx.gd")
const Watch := preload("res://main/watch.gd")
const CartRing := preload("res://main/cart_ring.gd")

var game: Node
var ui: CanvasLayer

var cart: Node3D
var _camera := Camera3D.new()
var _stage: MenuStage # what is seen behind the pages outside a match
var _mark := {} # the marked tunnel door of this life: {life, room, door}
var _enemy := MAP_RED
var _viewer := [] # how the tunnel doors are coloured: [crew, whether its own are shut to it]


func _ready() -> void:
	cart = CART.instantiate()
	add_child(cart)
	_park()
	var ring := CartRing.new()
	ring.game = game
	ring.cart = cart
	add_child(ring)
	var things := ThingsView.new()
	things.ui = ui
	things.cart = cart
	add_child(things)
	var count := DoorCount.new()
	count.game = game
	add_child(count)
	game.happened.connect(func(e: Dictionary) -> void:
		if e.type in ["captured", "stolen"]:
			Vfx.play(e.type, cart.position - Vector3(0, 0.05, 0), {"side": Look.side(Session.local != null and e.crew == Session.local.crew)}))
	if ui:
		var watch := Watch.new()
		watch.name = "Watch"
		watch.game = game
		watch.ui = ui
		watch.cart = cart
		add_child(watch)
	_camera.fov = 70
	add_child(_camera)
	_camera.current = true
	_open_stage.call_deferred()
	if ui:
		ui.recolored.connect(func(enemy: Color) -> void:
			_enemy = MAP_RED if enemy == Look.RED else enemy # the usual red keeps its own shades
			game.map.set_enemy_color(_enemy))
	game.map_changed.connect(func() -> void:
		cart.dress()
		_mark = {}
		_viewer = []
		count.clear()
		game.map.set_enemy_color(_enemy)
		_park()
		if _stage:
			_close_stage()
			_open_stage())
	Session.player_added.connect(func(p: Player) -> void:
		p.shot.connect(_on_shot.bind(p))
		if p.is_local: # the facing can arrive after the position: read it again
			p.respawned.connect(func() -> void: _mark = {}))
	Session.cleared.connect(func() -> void:
		_park()
		_open_stage()
		_camera.make_current())


func _open_stage() -> void:
	if _stage or Session.local:
		return
	for i in 2: # its people look for the ground, which is not there at once
		await get_tree().physics_frame
	if _stage or Session.local:
		return
	_stage = MenuStage.new(_camera)
	_stage.wearing = game.locker.wearing
	add_child(_stage)
	if ui:
		_stage.own = ui.settings.hero
		_stage.crew(ui.stage_crew())
	_stage.open(MapData.key)


## How many of those who stand behind the menu are not there yet. 99: not known before the ground is there.
func coming() -> int:
	return 0 if Session.local else _stage.coming() if _stage else 99


func _close_stage() -> void:
	if _stage:
		_stage.queue_free()
		_stage = null


func _park() -> void:
	cart.transform = Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(0, MapData.point_y(), 0))


## In the tunnel room you came back in, lights the door you were turned toward. The server picked it;
## reading it back off the facing keeps enemy positions out of the messages.
func _mark_door() -> void:
	var me: Player = Session.local
	if not me:
		_mark = {}
		_viewer = []
		return
	var room := MapData.room_of(1 - me.crew, me.global_position)
	var viewer := [me.crew, room < 0 and not Session.rooms.open(me.crew, me._tick)]
	if viewer != _viewer:
		_viewer = viewer
		game.map.set_viewer(viewer[0], viewer[1])
	if room < 0 or not me.alive:
		game.map.mark_door(0, 0, -1)
		return
	if _mark.get("life") != me.life or _mark.get("room") != room:
		var doors := MapData.room_doors(1 - me.crew, room)
		var best := 0
		var off := INF
		for i in doors.size():
			var d: Vector3 = doors[i].face - me.global_position
			var angle := absf(angle_difference(me.look.x, atan2(-d.x, -d.z)))
			if angle < off:
				off = angle
				best = i
		_mark = {"life": me.life, "room": room, "door": best}
	game.map.mark_door(1 - me.crew, room, _mark.door)


func _process(dt: float) -> void:
	_mark_door()
	_draw_cart()
	Actor.won = game.state.get("match_winner", -1) # how they stand once it is over
	if ui:
		ui.hud.cart_at = cart.position
	if Session.local:
		_close_stage()
	elif _stage:
		if ui:
			_stage.own = ui.settings.hero
			_stage.aim(ui.backdrop())
			_stage.crew(ui.stage_crew())
		_stage.look_again()
		_stage.step(dt)
		if ui:
			ui.show_tags(_stage.tags())


## The cart at the moment this machine's own player is drawn at, so it is where they touch it and shoot at it.
## Without one, at the same moment as everyone else.
func _draw_cart() -> void:
	if not Session.cart.is_here():
		return
	var at: float = game.now - 1.0 + Engine.get_physics_interpolation_fraction()
	if Session.local:
		at = Session.local._tick - 1.0 + Session.local.drawn_frac
	elif Session.client:
		at = Session.client.view_tick
	cart.transform = Session.cart.at_time(at)


func _on_shot(from: Vector3, to: Vector3, p: Player) -> void:
	if not is_instance_valid(Vfx.stage):
		return
	var form := p.shoots()
	Vfx.play(form if form else "shot", Vfx.stage.muzzle(p, from, to), {"to": to, "own": p.is_local and not p.outside, "by": p, "side": Look.side(Session.local == null or p.crew == Session.local.crew)})
