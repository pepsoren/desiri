extends Node
## What the game does with the line to grapple (net/grapple.gd): the player's name for those who have chosen none here,
## a word to friends about what is going on, the way to a friend, and levels, which only those who come through it have. A child of Main while it has a menu.

const Settings := preload("res://ui/settings.gd")
const Places := preload("res://net/places.gd")
const JoinCode := preload("res://net/join_code.gd")
const Names := preload("res://net/names.gd")
const Tutorial := preload("res://main/tutorial.gd")

const LOOK_EVERY := 0.5 # seconds

var game: Node
var ui: Node

var _next := 0.0
var _following := false
var _told_old := false


func _ready() -> void:
	Grapple.welcomed.connect(_name)
	Grapple.join_came.connect(_follow)
	Session.left.connect(func(why: String) -> void:
		if why == "Update" and game.at_house:
			_old())
	ui.door.changed.connect(func() -> void:
		if ui.door.state == ui.door.State.OLD:
			_old())
	if Grapple.linked:
		_name()


## The menu can be used now.
func begin() -> void:
	Grapple.menu_stands()
	_follow()


func _name() -> void:
	game.locker.on = true # and stays on, should the line drop
	ui.settings.lent_name = Names.clean(str(Grapple.me.get("name", "")))
	ui.settings_changed("name")


func _old() -> void:
	if Grapple.linked and not _told_old:
		_told_old = true
		Grapple.too_old()


func _process(dt: float) -> void:
	_next -= dt
	if Grapple.linked and _next <= 0.0:
		_next = LOOK_EVERY
		Grapple.tell(doing(), _has_room())


## "City, 3 : 2", one's own crew first.
func doing() -> String:
	if game.practice:
		return "Tutorial" if game.practice is Tutorial else "Practice"
	if game.lobby.on:
		return "Lobby"
	if not Session.local or game.state.is_empty():
		return "Menu"
	var where: String = MapData.TITLES[MapData.key].trim_prefix("The ").capitalize()
	var mine: int = Session.local.crew
	return "%s, %d : %d" % [where, game.state.scores[mine], game.state.scores[1 - mine]]


## Only a game with a code can be reached with one, and not once it is full.
func _has_room() -> bool:
	var there: Array = game.lobby.people.keys() if game.lobby.on else Session.players.keys().filter(func(id: int) -> bool: return id > 0)
	return (ui.door.code != "" or Meet.code != "") and there.size() < Session.MAX_PLAYERS


# ---- to a friend

func _follow() -> void:
	if _following or not get_parent().stands:
		return
	_following = true
	while Grapple.join_waits():
		await _go_to(Grapple.take_join())
	_following = false


func _go_to(code: String) -> void:
	var to := JoinCode.read(code)
	var logo := get_tree().root.get_node_or_null("Logo")
	if logo:
		logo.skip()
	var hosted: bool = not to.is_empty() and to.server == Places.MEET # on somebody's own computer, see net/meet.gd
	var known: bool = hosted or not to.is_empty() and to.server in Places.SERVERS
	for here: String in [ui.door.code, Meet.invite_code()]:
		if known and here and JoinCode.bare(here) == JoinCode.bare(code): # this is it
			return
	if not known and (Session.local or Session.client or game.lobby.on): # nothing to leave this one for
		return
	if Session.local or Session.client or Session.server or game.lobby.on:
		await game.flow.leave()
	ui.to_menu()
	if not known:
		ui.say(ui.door.NOT_THERE)
		return
	if hosted:
		await ui.join_by_code(code)
		return
	for i in 2: # the door looks again once the menu is up
		await get_tree().process_frame
	while ui.door.state == ui.door.State.LOOKING:
		await ui.door.changed
		if Grapple.join_waits() or Session.client or Session.server: # another one, or they went somewhere themselves
			return
	match ui.door.state:
		ui.door.State.OPEN, ui.door.State.FULL: # the match everybody shares is, a room is another matter
			await ui.join_room(code)
		ui.door.State.OLD:
			_old()
			ui.say("Update")
		_:
			ui.say("Offline")
