extends Node
## One player of tests/main/together.py: the whole real game without a picture, used only by its buttons. Does what it
## reads in the file --orders and says what is on its screen, each time in a line "SAW {...}".

const Main := preload("res://main/main.tscn")
const Go := preload("res://ui/go.gd")

var _o := {}
var _main: Node
var _said := ""
var _read := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_fps = 60
	_main = Main.instantiate()
	_main.options = {"map": "city", "scripted": "1", "link": "1", "name": _o.name, "meet": _o.meet}
	_main.name = "Main"
	_main.stood.connect(func() -> void:
		_main.game.my_hero = _o.get("hero", "")
		_main.game.test.skip_vote = true
		print("SAW ", JSON.stringify({"what": "stood"})))
	get_tree().root.add_child.call_deferred(_main)


func _process(_dt: float) -> void:
	if not _main or not _main.stands:
		return
	var f := FileAccess.open(_o.orders, FileAccess.READ)
	if f and f.get_length() > _read:
		f.seek(_read)
		var order: Variant = JSON.parse_string(f.get_line())
		if order is Dictionary:
			_read = f.get_position()
			var went := _do(order)
			print("SAW ", JSON.stringify({"what": "did", "n": order.n, "went": went}))
	var ui: Node = _main.ui
	var named := {}
	for p: Dictionary in _main.game.lobby.people.values():
		named[p.name] = [p.crew, p.hero]
	var now := {"what": "now", "home": ui._menu.visible and ui._menu.is_home(), "games": ui._games.up, "lobby": ui._lobby.up, "title": ui._lobby.title, "bar": ui.friends.open_now,
			"rows": ui._games.shown().map(func(r: Button) -> Array: return [r.game.code, r.game.host, r.game.people]) if ui._games.up else [],
			"code": Meet.code, "people": named, "quiet": _main.game.lobby.quiet, "bell": ui.friends._badge_count if ui.friends._badge.goal else 0, "social": Social.on,
			"start": ui._lobby.play_button.is_visible_in_tree(), "says": ui._menu.message.text, "listed": Meet.listed,
			"playing": Session.local != null and _main.game.state.get("phase", -1) == 1, "there": Session.players.size()}
	if JSON.stringify(now) != _said:
		_said = JSON.stringify(now)
		print("SAW ", _said)


## What a person could not press is not pressed.
func _press(b: Variant) -> bool:
	if not (b is BaseButton and b.is_visible_in_tree()) or b.disabled or b.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return false
	b.pressed.emit()
	return true


func _do(order: Dictionary) -> bool:
	var ui: Node = _main.ui
	match order["do"]:
		"press": # "_menu.games_button"
			var at: Variant = ui
			for part: String in order.on.split("."):
				at = at.get(part) if at else null
			return _press(at)
		"says": # in the sidebar
			for c: Control in ui.friends._order:
				if is_instance_valid(c) and (c is Go and c.word == order.word or c.get_meta("says", "") == order.word):
					return _press(c)
			return false
		"row":
			var rows: Array = ui._games.shown().filter(func(r: Button) -> bool: return r.game.host == order.host)
			return rows.size() == 1 and _press(rows[0])
		"listed":
			ui._lobby.listing.item_selected.emit(0 if order.yes else 1)
			return true
		"type":
			if not ui._games.up:
				return false
			ui._games.code.text = order.code
			ui._games.code.text_changed.emit(order.code)
			return true
	return false
