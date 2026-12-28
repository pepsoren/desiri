extends CanvasLayer
## Menu, HUD, pick, pause and settings; decides when the mouse belongs to the game. A pad moves about them
## by way of ui/pad_menu.gd.

signal recolored(enemy: Color)

const Look := preload("res://ui/look.gd")
const Hud := preload("res://ui/hud.gd")
const Minimap := preload("res://ui/minimap.gd")
const Menu := preload("res://ui/menu.gd")
const LobbyPage := preload("res://ui/lobby.gd")
const Pick := preload("res://ui/pick.gd")
const Routes := preload("res://ui/routes.gd")
const CornerMark := preload("res://ui/corner.gd")
const Countdown := preload("res://ui/countdown.gd")
const Finish := preload("res://ui/finish.gd")
const Options := preload("res://ui/options.gd")
const ShopPage := preload("res://ui/shop.gd")
const KitPage := preload("res://ui/kit_page.gd")
const CardStrip := preload("res://ui/card_strip.gd")
const Loading := preload("res://ui/loading.gd")
const HeroesPage := preload("res://ui/heroes_page.gd")
const WallButton := preload("res://ui/wall_button.gd")
const Settings := preload("res://ui/settings.gd")
const Sound := preload("res://ui/sound.gd")
const Announcer := preload("res://ui/announcer.gd")
const HeroVoices := preload("res://ui/hero_voices.gd")
const Foley := preload("res://ui/foley.gd")
const Ears := preload("res://ui/ears.gd")
const Player := preload("res://player/player.gd")
const Door := preload("res://net/door.gd")
const Apply := preload("res://ui/apply.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Practice := preload("res://main/practice.gd")
const PracticePanel := preload("res://ui/practice.gd")
const Tutorial := preload("res://main/tutorial.gd")
const TutorialPage := preload("res://ui/tutorial.gd")
const Binds := preload("res://player/binds.gd")
const Pad := preload("res://player/pad.gd")
const PadMenu := preload("res://ui/pad_menu.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")

const ASK_FOR := 3.0 ## Seconds "sure?" waits for the second press.
const JOIN_PATIENCE := 12.0

var game: Node
var settings: Settings = Settings.new()
var sound: Sound
var announcer: Announcer
var voices: HeroVoices
var capture_mouse := true ## False for scripted runs.
var port := Session.DEFAULT_PORT ## Where the menu's buttons host and join. Tests use their own.
var paused := false
var hud: Hud
var options: Options
var shop := ShopPage.new()
var kit_page := KitPage.new() ## What your hero can do.
var door := Door.new() ## The way to the shared server.
var apply := Apply.new()
var pad := Pad.new()
var pad_menu := PadMenu.new()
var yard_panel: PracticePanel ## What is on the screen of the practice yard only.
var tutorial_page: TutorialPage ## And of the tutorial.
var _skip: WallButton
var _yard_hero := "sunday" ## Who was last tried out there.

var _menu: Menu
var loading: Loading
var _arrived := false # this session is past its loading screen
var heroes_page: HeroesPage
var _lobby: LobbyPage
var _map: Minimap
var _pause: Control
var _goodbyes: Array[WallButton] = [] # leave and quit
var _asked := 0 # which of them waits for its second press
var _asked_for := 0.0 # and for how much longer
var _vote: Pick
var _routes: Routes
var _corner: CornerMark
var _countdown: Countdown
var _finish: Finish
var _reopened := "" ## The screen brought back from behind the doors: "hero", "route" or "".
var _vote_buttons: Array[Button] = []
var _name: LineEdit
var _address: LineEdit
var _message: Label
var _waiting := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	settings.load_file()
	settings.use_binds()
	Binds.apply()
	Look.set_foe(settings.enemy)
	apply.settings = settings
	apply.game = game
	apply.ui = self
	apply.recolor.connect(_recolor)
	add_child(apply)
	sound = Sound.new()
	add_child(sound)
	apply.apply("ears")
	hud = Hud.new()
	hud.game = game
	hud.settings = settings
	_full(hud)
	var map := Minimap.new()
	map.game = game
	map.position = Vector2(32, 28)
	map.size = Minimap.SIZE
	hud.add_child(map)
	hud.map = map
	_map = map
	_corner = CornerMark.new()
	_corner.game = game
	_corner.hud = hud
	_full(_corner)
	_corner.hide()
	_countdown = Countdown.new()
	_countdown.game = game
	_countdown.sound = sound
	_countdown.hud = hud
	_full(_countdown)
	announcer = Announcer.new()
	announcer.game = game
	announcer.sound = sound
	add_child(announcer)
	announcer.listen_to(_countdown)
	voices = HeroVoices.new()
	voices.game = game
	voices.sound = sound
	voices.announcer = announcer
	voices.said.connect(func(p: Player, line: String, text: String) -> void:
		if settings.captions:
			hud.say(p, line == "ult_foe", text))
	add_child(voices)
	_routes = Routes.new()
	_routes.game = game
	_full(_routes)
	_routes.hide()
	_vote = Pick.new()
	_vote.game = game
	_full(_vote)
	_vote.hide()
	_vote_buttons = _routes.buttons
	_routes.route_chosen.connect(choose)
	_routes.hero_wanted.connect(func() -> void: _reopened = "hero")
	_vote.route_wanted.connect(func() -> void: _reopened = "route")
	_vote.hero_chosen.connect(look_at_hero)
	_vote.hero_locked.connect(lock_hero)
	_finish = Finish.new()
	_finish.game = game
	_full(_finish)
	_finish.hide()
	_finish.again_pressed.connect(func() -> void: game.flow.say_again())
	_finish.leave_pressed.connect(func() -> void: game.flow.leave())
	_build_shop()
	_full(kit_page)
	kit_page.hide()
	_vote.abilities_wanted.connect(show_kit.bind(true))
	add_child(door)
	_menu = Menu.new()
	_menu.door = door
	_full(_menu)
	_name = _menu.name_field
	_address = _menu.address
	_message = _menu.message
	_name.text = settings.name
	_address.text = "" if settings.address == "127.0.0.1" else settings.address # what it once began with, no friend's
	_menu.play_pressed.connect(play_online)
	_menu.bots_pressed.connect(practice)
	_menu.practice_pressed.connect(yard)
	_menu.tutorial_pressed.connect(tutorial)
	_menu.tutorial_button.hot = not settings.tutorial_done # the word to press first
	_menu.show_map(settings.map)
	_menu.map_chosen.connect(func(key: String) -> void:
		settings.map = key
		_apply("map")
		settings.save())
	_menu.host_pressed.connect(func() -> void: host(port))
	_menu.join_pressed.connect(func() -> void: join(_address.text, port))
	_menu.settings_pressed.connect(func() -> void: options.open())
	_menu.heroes_pressed.connect(func() -> void: heroes_page.open())
	_menu.quit_pressed.connect(_quit)
	heroes_page = HeroesPage.new()
	heroes_page.game = game
	_full(heroes_page)
	heroes_page.hide()
	_lobby = LobbyPage.new()
	_lobby.lobby = game.lobby
	_lobby.sound = sound
	_full(_lobby)
	_lobby.hide()
	_lobby.picked.connect(func(key: String, value: String) -> void:
		settings.set(key, value)
		_apply(key)
		_menu.show_map(settings.map)
		settings.save()
		game.lobby.choose(settings.map, settings.bots))
	_lobby.settings_pressed.connect(func() -> void: options.open())
	_lobby.leave_pressed.connect(func() -> void: game.flow.leave())
	yard_panel = PracticePanel.new()
	yard_panel.game = game
	yard_panel.settings = settings
	_full(yard_panel)
	yard_panel.hide()
	yard_panel.leave_pressed.connect(func() -> void: game.flow.leave())
	tutorial_page = TutorialPage.new()
	tutorial_page.game = game
	_full(tutorial_page)
	tutorial_page.hide()
	tutorial_page.practice_pressed.connect(_after_tutorial.bind(yard.bind("")))
	tutorial_page.play_pressed.connect(_after_tutorial.bind(play_online))
	_pause = _build_pause()
	options = Options.new()
	options.settings = settings
	_full(options)
	options.hide()
	options.changed.connect(func(key: String) -> void:
		_apply(key)
		if key == "map":
			_menu.show_map(settings.map)
		if key in ["map", "bots"]:
			game.lobby.choose(settings.map, settings.bots)
		settings.save())
	options.closed.connect(settings.save)
	loading = Loading.new()
	loading.game = game
	_full(loading)
	loading.cancelled.connect(func() -> void:
		Session.leave()
		say(""))
	loading.failed.connect(func(why: String) -> void:
		Session.leave()
		say(why))
	var foley := Foley.new()
	foley.game = game
	foley.sound = sound
	foley.hud = hud
	add_child(foley)
	var ears := Ears.new()
	ears.sound = sound
	add_child(ears)
	for b: Button in find_children("*", "Button", true, false):
		if not b in _vote_buttons:
			b.pressed.connect(sound.play.bind("click"))
	Session.player_added.connect(_on_player)
	Session.player_died.connect(_on_died)
	Session.left.connect(_on_left)
	game.happened.connect(_on_event)
	multiplayer.peer_connected.connect(func(_id: int) -> void: get_tree().paused = false)
	apply.all()
	get_viewport().size_changed.connect(_size_map)
	_apply("hud_size")
	_apply("raw_mouse")
	_build_pad()


## Last of all, so that it hears the pad before any page does.
func _build_pad() -> void:
	pad.settings = settings
	pad.game = game
	pad_menu.ui = self
	pad_menu.pad = pad
	add_child(pad_menu)
	add_child(pad)
	pad.switched.connect(func() -> void:
		if heroes_page.visible:
			heroes_page.look(heroes_page.hero) # it keeps the keys' names
		if options.visible:
			options.name_anew())
	# pulled out in the middle of a match: the menu, as if Menu had been pressed
	pad.lost.connect(func() -> void:
		if Session.local and not paused:
			set_paused(true))


func _exit_tree() -> void:
	Look.forget()


func _full(control: Control) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## One setting changed on the settings page, or was read at the start. apply.gd does what concerns the
## machine and the world, this what concerns the interface and the player.
func _apply(key: String) -> void:
	match key:
		"sensitivity", "aim_sensitivity", "invert_y", "invert_x", "aim_toggle":
			_keyboard()
		"raw_mouse":
			Input.use_accumulated_input = not settings.raw_mouse
		"binds", "hero_binds", "pad_binds", "pad_hero_binds":
			settings.use_binds()
			Binds.apply(Session.local.hero.key if Session.local else "")
			if Session.keyboard and Session.local:
				Session.keyboard.rebind()
		"hud_size", "minimap_size":
			_size_map()
		"name":
			_name.text = settings.name
			game.my_name = settings.name
		"damage_numbers":
			hud.numbers.clear()
		_:
			apply.apply(key)


## The minimap at its size, but never into the score in the top middle.
func _size_map() -> void:
	var hud_size := settings.hud_size
	var room := get_viewport().get_visible_rect().size.x / 2.0 - 232.0 * hud_size - 16.0
	_map.scale = Vector2.ONE * minf(settings.minimap_size * hud_size, room / _map.size.x)
	_map.position = Vector2(32, 28) * hud_size


func _recolor() -> void:
	for p: Player in Session.players.values():
		p.set_friendly(p.friendly)
	recolored.emit(Look.foe)


# ---- menu

func say(text: String) -> void:
	_menu.say(text)


func _remember() -> void:
	settings.name = _name.text.strip_edges() if _name.text.strip_edges() else "Player"
	settings.address = _address.text.strip_edges()
	settings.save()
	game.my_name = settings.name


## With friends on the shared server; an older game goes to where the new one is.
func play_online() -> void:
	if door.state == Door.State.OLD:
		if door.link:
			OS.shell_open(door.link)
		return
	_remember()
	say("")
	_waiting = 0.0
	await _cover()
	if game.join_house(door) != OK:
		loading.close()
		say("Offline" if door.state == Door.State.AWAY else "One moment")


## Alone with bots: a match only this machine can reach.
func practice() -> void:
	play(port, "127.0.0.1")


## Alone among dummies in the practice yard, as `hero` or whoever was last tried out. Nothing is opened to
## the network.
func yard(hero := "") -> void:
	_remember()
	say("")
	if game.practice:
		return
	await _cover()
	var made := Practice.new()
	made.game = game
	game.add_child(made)
	made.enter(hero if Heroes.find(hero) >= 0 else _yard_hero)


## The tutorial: the yard again, one step at a time. Leaving it is leaving a game like any.
func tutorial() -> void:
	_remember()
	say("")
	if game.practice:
		return
	await _cover()
	var made := Tutorial.new()
	made.game = game
	made.won.connect(sound.play.bind("vote"))
	made.finished.connect(func() -> void:
		settings.tutorial_done = true
		_menu.tutorial_button.hot = false
		settings.save())
	game.add_child(made)
	made.enter()


## Out of the tutorial's last screen and on to `next`.
func _after_tutorial(next: Callable) -> void:
	await game.flow.leave()
	next.call()


## A match on this machine that others can join by its address.
func play(port: int = Session.DEFAULT_PORT, bind := "*") -> void:
	_remember()
	say("")
	await _cover()
	if game.start(port, true, bind) != OK:
		loading.close()
		say("Port %d is in use" % port)


## A match on this machine that waits in a lobby until everyone is there.
func host(port: int = Session.DEFAULT_PORT) -> void:
	_remember()
	say("")
	_lobby.port = port
	if game.lobby.open(port) != OK:
		say("Port %d is in use" % port)


func join(address: String, port: int = Session.DEFAULT_PORT) -> void:
	_remember()
	var to := address.strip_edges()
	if to.count(":") == 1:
		port = int(to.get_slice(":", 1))
		to = to.get_slice(":", 0)
	if to == "":
		say("No address")
		return
	say("")
	_waiting = 0.0
	await _cover()
	if game.join(to, port) != OK:
		loading.close()
		say("Bad address")


## The loading screen goes up before anything heavy, and is on the glass before it starts. Without a
## machine to draw on, and in scripted runs, nothing is waited for.
func _cover() -> void:
	Session.leave()
	_arrived = false
	loading.begin()
	if not loading.quick and DisplayServer.get_name() != "headless":
		for i in 2:
			await RenderingServer.frame_post_draw


func _quit() -> void:
	_remember()
	if Session.local or game.lobby.on:
		await game.flow.leave() # so the others are told
	get_tree().quit()


func _on_left(reason: String) -> void:
	get_tree().paused = false
	paused = false
	_arrived = false
	loading.close()
	hud.clear()
	_vote.clear()
	_countdown.clear()
	_finish.clear()
	kit_page.up = false
	kit_page.hide()
	_reopened = ""
	if yard_panel.open and Session.local == null:
		yard_panel.open = false
	say(reason)


## The shop page over everything but the menu, and the way to the cards on the pick page.
func _build_shop() -> void:
	shop.game = game
	shop.sound = sound
	_full(shop)
	shop.hide()
	var strip := CardStrip.new()
	strip.game = game
	strip.pressed.connect(func() -> void: shop.open("cards"))
	if _vote.get("card_slot"):
		_vote.get("card_slot").add_child(strip)
	else:
		strip.position = Vector2(1088, 26)
		_vote._page.add_child(strip)
		_vote._page.move_child(strip, 0)


# ---- pick and vote

func choose(route: int) -> void:
	if game.state.get("phase", -1) != RoundRules.Phase.VOTE:
		return
	if Session.local and route != game.state.my_votes.get(Session.local.id, -1):
		sound.play("vote")
	_reopened = ""
	game.vote(route)


func look_at_hero(index: int) -> void:
	_vote.looking = index
	game.picks.ask(index, false)


func lock_hero(index: int) -> void:
	_reopened = ""
	if Session.local and index == game.picks.hero_of(Session.local.id) and game.picks.locked(Session.local.id):
		sound.play("click") # back, with what you had
		return
	sound.play("vote")
	game.picks.ask(index, true)


# ---- pause

func _build_pause() -> Control:
	var root := Control.new()
	root.theme = Look.theme()
	_full(root)
	root.hide()
	root.draw.connect(func() -> void:
		root.draw_rect(Rect2(Vector2.ZERO, root.size), Color(Look.TEAL, 0.55))
		var wall := PackedVector2Array([Vector2(0, 0), Vector2(614, 0), Vector2(606, 244), Vector2(402, 286), Vector2(401, 293),
				Vector2(603, 322), Vector2(568, root.size.y), Vector2(0, root.size.y)])
		root.draw_colored_polygon(wall, Look.TEAL)
		Look.outline(root, wall, Look.TEAL, 1.0))
	_skip = WallButton.new("skip step", 40, "word")
	_skip.position = Vector2(100, 516)
	_skip.size = Vector2(330, 56)
	_skip.pressed.connect(func() -> void:
		set_paused(false)
		if game.practice is Tutorial:
			game.practice.skip())
	var y := 380.0
	for item: Array in [["resume", "amber", set_paused.bind(false)], ["abilities", "word", func() -> void:
				set_paused(false)
				show_kit(true)],
			["settings", "word", func() -> void: options.open()], ["leave", "word", func() -> void:
				if _sure_of(0):
					set_paused(false)
					game.flow.leave()],
			["quit", "word", func() -> void:
				if _sure_of(1):
					_quit()]]:
		var amber: bool = item[1] == "amber"
		var b := WallButton.new(item[0], 60 if amber else 56, item[1])
		b.position = Vector2(100, y)
		b.size = Vector2(420, 130) if amber else Vector2(330, 76)
		b.pressed.connect(item[2])
		root.add_child(b)
		if item[0] in ["leave", "quit"]:
			_goodbyes.append(b)
		y += 200.0 if amber else 104.0
	root.add_child(_skip) # after the others, so that resume stays the first
	return root


## Out of a match that others are in, or that has a score, only on a second press. True: go.
func _sure_of(which: int) -> bool:
	if game.practice or _asked == which and _asked_for > 0.0:
		return true
	_unask()
	_asked = which
	_asked_for = ASK_FOR
	_goodbyes[which].word = "sure?"
	_goodbyes[which].hot = true
	return false


func _unask() -> void:
	_asked_for = 0.0
	for i in _goodbyes.size():
		_goodbyes[i].word = ["leave", "quit"][i]
		_goodbyes[i].hot = false


func show_kit(yes: bool) -> void:
	if kit_page.up != yes:
		sound.play("click")
	kit_page.up = yes


## The world only stops when nobody else is playing on it.
func set_paused(yes: bool) -> void:
	paused = yes and Session.local != null
	_unask()
	get_tree().paused = paused and Session.server != null and multiplayer.get_peers().is_empty()
	if not paused:
		if options.visible:
			options.close()
		settings.save()


func _physics_process(_dt: float) -> void:
	if get_tree().paused:
		multiplayer.poll() # still hear somebody knocking


# ---- the game

func _on_player(p: Player) -> void:
	p.shot.connect(_on_shot.bind(p))
	if not p.is_local:
		return
	apply.look_through(p)
	var gun: MeshInstance3D = p.head.get_node("Gun") # small, low and out of the way of the view
	gun.position = Vector3(0.24, -0.2, -0.55)
	gun.scale = Vector3(0.36, 0.36, 0.5)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("59616d")
	gun.material_override = metal
	p.hit_landed.connect(func(victim: int, damage: int) -> void:
		hud.hit_landed()
		if settings.damage_numbers and Session.players.has(victim):
			hud.numbers.add(Session.players[victim], damage)
		if settings.hit_volume > 0.0:
			if damage > 12: # the beam says so itself, all the time
				sound.play("hit_big" if damage >= 75 else "hit", linear_to_db(settings.hit_volume)))
	p.did.connect(func(slot: int, moment: int, _met: bool) -> void:
		hud.did(moment)
		if slot == Kit.WEAPON and moment == Ability.Moment.LAND:
			hud.kick()
		if slot == Kit.ULTIMATE and moment == Ability.Moment.LAND:
			pad.shake(0.6, 0.9, 0.45))
	p.hurt.connect(func(damage: int) -> void:
		hud.hurt()
		var hard := clampf(damage / 120.0, 0.0, 1.0) # a beam's little bites are only a hum
		pad.shake(0.2 + 0.3 * hard, 0.7 * hard, 0.1 + 0.15 * hard))
	hud.clear()
	_keyboard.call_deferred() # the keyboard is made right after the player


func _keyboard() -> void:
	var keyboard := Session.keyboard
	if keyboard:
		keyboard.sensitivity = Settings.BASE_SENSITIVITY * settings.sensitivity
		keyboard.aim_sensitivity = settings.aim_sensitivity
		keyboard.invert = Vector2(-1 if settings.invert_x else 1, -1 if settings.invert_y else 1)
		keyboard.aim_toggle = settings.aim_toggle


func _on_shot(from: Vector3, to: Vector3, p: Player) -> void:
	var me: Player = Session.local
	sound.gun(p, from)
	if p == me:
		hud.kick()
		return
	if me and me.alive and p.crew != me.crew:
		var near := Geometry3D.get_closest_point_to_segment(me.center(), from, to)
		if near.distance_to(me.center()) < 2.5:
			sound.threat.shot_at(p.slot, to.distance_to(me.center()) < 1.0)
		if near.distance_to(me.center()) < 1.2:
			hud.shot_from(from)
			var caught: bool = me.hero.catcher and to.distance_to(me.hero.catcher.catch_point(me.global_position, me.yaw)) < 0.6
			if to.distance_to(me.center()) > 1.0 and not caught and (p.hero.key != "moda" or randf() < 0.3): # past you, not into you; of his eleven a second, some
				sound.heard("near_miss", near)


func _on_died(victim: int, killer: int) -> void:
	hud.died(victim, killer)
	if Session.local and killer == Session.local.id and victim != killer:
		sound.play("kill")


func _on_event(e: Dictionary) -> void:
	var me: Player = Session.local
	if not me:
		return
	match e.type:
		"captured":
			hud.note("CAPTURED", Look.side(e.crew == me.crew))
			sound.play("captured_us" if e.crew == me.crew else "captured_them")
		"stolen":
			hud.note("STOLEN", Look.side(e.crew == me.crew))
			sound.play("stolen_us" if e.crew == me.crew else "stolen_them")
		"tunnels":
			sound.play("tunnels")
		"round_end":
			if e.reason != "captured": # that one won the match, which is heard next
				sound.play("round_none" if e.winner < 0 else "round_won" if e.winner == me.crew else "round_lost")
		"match_end":
			sound.play("match_won" if e.winner == me.crew else "match_lost")


func _process(dt: float) -> void:
	var me: Player = Session.local
	var connecting: bool = Session.client != null and me == null and not game.lobby.on
	var in_game: bool = me != null and not game.state.is_empty()
	if game.lobby.on:
		_waiting = 0.0
	if connecting:
		_waiting += dt
		say("Connecting")
		if _waiting > JOIN_PATIENCE:
			Session.leave()
			say("No answer")
	if paused and not me:
		paused = false
	if _asked_for > 0.0:
		_asked_for -= dt
		if _asked_for <= 0.0:
			_unask()
	if options.visible and me and not paused: # opened on the menu, and then the game began
		options.close()
	_lobby.visible = me == null and game.lobby.on
	_cover_the_way_in()
	if heroes_page.visible and (me != null or game.lobby.on or connecting):
		heroes_page.close()
	_menu.visible = me == null and not _lobby.visible and not heroes_page.visible
	door.looking = _menu.visible and not connecting
	var practising: bool = in_game and game.practice != null
	var touring: bool = practising and game.practice is Tutorial
	hud.visible = in_game
	_countdown.visible = in_game and not practising
	yard_panel.visible = practising and not touring
	tutorial_page.visible = touring
	_skip.visible = touring and not tutorial_page.ended()
	if practising and not touring:
		_yard_hero = me.hero.key
	elif yard_panel.open:
		yard_panel.open = false
	_pause.visible = paused
	if practising:
		_yard_screens(me)
		var held: Node3D = me.head.get_node("Gun")
		held.visible = me.alive and me.hero.gun != null and not me.hero.draws_gun
	elif in_game:
		_screens(me)
		var gun: Node3D = me.head.get_node("Gun")
		gun.visible = me.alive and me.hero.gun != null and not me.hero.draws_gun
	else:
		_vote.visible = false
		_routes.visible = false
		_finish.visible = false
		_corner.visible = false
		shop.up = false
		shop.visible = false
	_mouse()


## A lobby's match begins, or anything else brings a game without a button of this machine: cover that too.
func _cover_the_way_in() -> void:
	if game.lobby.on: # in the lobby: no world yet, and nothing to wait behind
		loading.close()
		_arrived = false
	elif not Session.client and not Session.server:
		_arrived = false
	elif loading.up:
		_arrived = true
	elif not _arrived:
		if Session.local and not game.state.is_empty():
			_arrived = true # already standing there
		else:
			loading.begin()


## Which screen is up. Read from what the server says, so someone who joins in the middle of anything
## is put where they belong.
func _screens(me: Player) -> void:
	var phase: int = game.state.phase
	var voting: bool = phase == RoundRules.Phase.VOTE
	var locked: bool = game.picks.locked(me.id)
	var voted: bool = game.state.my_votes.has(me.id)
	if not voting:
		_reopened = ""
	var step := ""
	if voting:
		step = _reopened if _reopened != "" else "hero" if not locked else "route" if not voted else ""
	elif phase != RoundRules.Phase.MATCH_END and game.picks.late_left() > 0.0:
		step = "hero"
	var ended := phase == RoundRules.Phase.MATCH_END
	var scores: bool = Input.is_action_pressed("scoreboard") and not paused and not (ended and game.flow.table) # the last page has its own
	var free := not paused and not scores
	_vote.late = not voting and step == "hero"
	_vote.loadout = voting and game.state.round == 1 and locked
	_vote.has_route = voting and voted
	_vote.visible = step == "hero" and free
	_routes.visible = step == "route" and free
	_finish.visible = ended and free
	_corner.visible = voting and step == "" and free
	hud.board = scores
	shop.mind(free)
	kit_page.mind(_vote.looking if _vote.visible else Heroes.find(me.hero.key), free and not _finish.visible and not shop.visible, _vote.visible or _routes.visible)
	hud.quiet = kit_page.visible or paused or _vote.visible or _routes.visible or shop.visible
	hud.camera = me.camera
	_countdown.covered = _screen_up()


func _screen_up() -> bool:
	return loading.up or _vote.visible or _routes.visible or _finish.visible or shop.visible or yard_panel.open or tutorial_page.visible and tutorial_page.ended()


## The yard has no round: none of a match's screens, and the panel.
func _yard_screens(me: Player) -> void:
	_vote.visible = false
	_routes.visible = false
	_finish.visible = false
	_corner.visible = false
	if game.practice.allows_shop: # the tutorial's one purchase
		shop.mind(not paused)
	else:
		shop.up = false
		shop.visible = false
	hud.board = false
	if paused:
		yard_panel.open = false
	var ended := tutorial_page.visible and tutorial_page.ended()
	kit_page.mind(Heroes.find(me.hero.key), not paused and not yard_panel.open and not shop.visible and not ended, false)
	hud.quiet = kit_page.visible or paused or yard_panel.open or shop.visible or ended
	tutorial_page.covered = paused or kit_page.visible
	tutorial_page.shopping = shop.visible
	hud.camera = me.camera


## The key that brings the choice back, and puts it away again.
func _rechoose() -> void:
	var me: Player = Session.local
	# the first vote only: afterwards neither hero nor cards can change
	if game.state.get("phase", -1) != RoundRules.Phase.VOTE or game.state.round != 1 or not (game.picks.locked(me.id) or _reopened != ""):
		return
	_reopened = "" if _reopened != "" else "hero"
	sound.play("click")


func _wants_pointer() -> bool:
	return not Session.local or paused or _screen_up()


func _mouse() -> void:
	var pointer := _wants_pointer()
	if Session.keyboard:
		Session.keyboard.enabled = not paused and not _screen_up() and Session.local != null
	if not capture_mouse:
		return
	var shown := Input.MOUSE_MODE_HIDDEN if Binds.on_pad else Input.MOUSE_MODE_VISIBLE # no pointer in a pad's way
	var mode := shown if pointer else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


func _input(event: InputEvent) -> void:
	if loading.up: # nothing under it can be pressed
		if (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")) and not event.is_echo():
			loading.cancel()
		if not event is InputEventMouse and not event.is_action("ui_accept"):
			get_viewport().set_input_as_handled()
		return
	if game.practice and game.practice.allows_panel and Session.local and event.is_action_pressed("practice_panel") and not event.is_echo():
		if not paused and not options.visible:
			show_kit(false)
			yard_panel.open = not yard_panel.open
			sound.play("click")
		get_viewport().set_input_as_handled()
		return
	if Session.local and not paused and (not game.practice or game.practice.allows_shop) and shop.key(event):
		get_viewport().set_input_as_handled()
		return
	if heroes_page.visible and not options.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")) and not event.is_echo():
		heroes_page.close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if options.visible:
			options.close()
			get_viewport().set_input_as_handled()
		elif yard_panel.open:
			yard_panel.open = false
			get_viewport().set_input_as_handled()
		elif kit_page.visible:
			show_kit(false)
			get_viewport().set_input_as_handled()
		elif _reopened != "" and not paused:
			_reopened = ""
			get_viewport().set_input_as_handled()
		elif Session.local:
			set_paused(not paused)
			get_viewport().set_input_as_handled()
		else:
			_menu.close_boxes()
		return
	if not Session.local or paused or game.state.is_empty():
		return
	if event.is_action_pressed("abilities") and not event.is_echo():
		show_kit(not kit_page.up)
	if game.practice: # no vote, no pick, no scores
		return
	if event.is_action_pressed("choose") and not event.is_echo():
		_rechoose()
	for route in MapData.route_count():
		# not before you have a hero: the way home is the second question, asked with the map
		if event.is_action_pressed("vote_%d" % (route + 1)) and not event.is_echo() and game.picks.locked(Session.local.id):
			choose(route)
	if event.is_action("scoreboard"):
		if _finish.visible and event.is_pressed() and not event.is_echo():
			_finish.turn()
		get_viewport().set_input_as_handled() # Tab would move the focus around
