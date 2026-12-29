extends CanvasLayer
## Moving about the pages with a pad: which page is on top, the one thing on it that is picked out in an amber
## frame, the D-pad and the left stick to move, A to take it, B to go back, the bumpers for tabs. The pages keep
## their buttons as they are for the mouse; while the mouse or the keys are in the hand there is no frame.
##
## A button can say what A does on it (meta "pad", where pressing is not enough) and what X does (meta "pad_x").
## A field with meta "pad_skip" is passed by: there is another way to set it. One with meta "pad_plain" shows for
## itself that it is picked, and gets no frame.
##
## The keys use the menu's pages by the engine's own focus; here it is only given somewhere to start.

const Binds := preload("res://player/binds.gd")
const Look := preload("res://ui/look.gd")
const Drop := preload("res://ui/drop.gd")

const PUSH := 0.6 # the stick steps from here
const EASE := 0.4 # and is let go under this
const FIRST_REPEAT := 0.4
const REPEAT := 0.12
const WAYS := {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT,
		JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}

static var picked: Control ## What the pad is on, null for nothing.
static var keys := false ## The keys were used last, not the mouse: what has the focus shows it.

var ui: Node ## ui/ui.gd
var pad: Node ## player/pad.gd

var _frame := Control.new()
var _ring := StyleBoxFlat.new()
var _edge := StyleBoxFlat.new()
var _rim := StyleBoxFlat.new() # so it is not taken for the amber some pages mark things with
var _page: Control # the one picked belongs to
var _age := 0 # frames on it
var _at := Vector2.ZERO # where the picked one was, for a page built anew
var _last := {} # page -> what was picked when it was left
var _after: Control # to move on to as soon as it can be pressed
var _held := Vector2i.ZERO # the way held, to go on stepping
var _wait := 0.0
var _key_page: Control # the menu page the keys are on
var _key_last := {} # menu page -> what had the focus there


## Lit, as under the pointer: under the mouse, or picked by the pad.
static func lit(b: BaseButton) -> bool:
	return picked == b if Binds.on_pad else b.is_hovered()


## Lit, or held by the keys.
static func marked(b: BaseButton) -> bool:
	return lit(b) or keys and b.has_focus()


func _init() -> void:
	layer = 64
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	picked = null
	keys = false
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	for ring: Array in [[_edge, Color(Look.TEAL, 0.9), 8], [_ring, Look.AMBER, 4], [_rim, Look.BONE, 2]]:
		var box: StyleBoxFlat = ring[0]
		box.draw_center = false
		box.border_color = ring[1]
		box.set_border_width_all(ring[2])
		box.set_corner_radius_all(12)
	# the engine's own lists and popups answer to these
	for one: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = one[1]
		if not InputMap.action_has_event(one[0], e):
			InputMap.action_add_event(one[0], e)
	pad.switched.connect(_switched)


func _switched() -> void:
	_held = Vector2i.ZERO
	if Binds.on_pad:
		var held := get_viewport().gui_get_focus_owner()
		if held and not held is LineEdit: # its mark from the mouse would be a second one
			held.release_focus()
	else:
		_pick(null)


# ---- which page

## The page on top, null while playing.
func page() -> Control:
	if ui.loading.up:
		return ui.loading
	if Drop.open_one and Drop.open_one.catcher() and Session.local == null:
		return Drop.open_one.catcher()
	if ui.options.up:
		return ui.options
	if ui.paused:
		return ui._pause
	if Session.local == null:
		if ui.friends and ui.friends.open_now:
			return ui.friends.bar()
		if ui.heroes_page.up:
			return ui.heroes_page
		if ui._lobby.up:
			return ui._lobby
		if ui._games.up:
			return ui._games
		if ui._menu.name_box.visible:
			return ui._menu.name_box
		return ui._menu if ui._menu.visible else null
	if ui.kit_page.visible and ui.kit_page.pointer:
		return ui.kit_page
	if ui.shop.visible:
		return ui.shop
	if ui.yard_panel.visible and ui.yard_panel.open:
		return ui.yard_panel
	if ui.tutorial_page.visible and ui.tutorial_page.ended():
		return ui.tutorial_page
	if ui._finish.visible:
		return ui._finish
	if ui._vote.visible:
		return ui._vote
	if ui._routes.visible:
		return ui._routes
	return null


## What can be picked on `on`.
func targets(on: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect(on, out)
	# the friends' tab and bell are part of whatever page they float over
	if ui.friends and ui.friends.visible and not ui.friends.open_now and on in [ui._menu, ui._games, ui._lobby]:
		for b: Button in [ui.friends.bell, ui.friends.tab]:
			if _takes(b):
				out.append(b)
	return out


func _collect(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Window or child is CanvasItem and not child.visible:
			continue
		if child is Control and _takes(child):
			out.append(child)
		_collect(child, out)


static func _takes(c: Control) -> bool:
	if c.has_meta("pad_skip") or c.is_queued_for_deletion():
		return false
	if c.focus_mode != Control.FOCUS_NONE and c.get_focus_mode_with_override() == Control.FOCUS_NONE:
		return false # shut with its page or the part of one it is in
	if c is BaseButton:
		return not c.disabled and not c is ColorPickerButton
	if c is Slider:
		return c.editable
	return c is LineEdit and c.editable


## Where one starts on a page, null when it is not there yet.
func _first(on: Control) -> Control:
	var wanted: Array = []
	if on == ui._menu:
		wanted = [ui._menu.play_button, ui._menu.solo_button]
	elif on == ui._menu.name_box:
		wanted = [ui._menu.name_field]
	elif on == ui._games:
		wanted = [ui._games.host_button]
	elif ui.friends and on == ui.friends.bar():
		wanted = [ui.friends.first()]
	elif Drop.open_one and on == Drop.open_one.catcher():
		wanted = [Drop.open_one.rows[Drop.open_one.selected]]
	elif on == ui.options:
		wanted = [ui.options.tabs.get(ui.options.section)]
	elif on == ui.heroes_page:
		wanted = [ui.heroes_page.tiles.get(ui.heroes_page.hero)]
	elif on == ui._vote:
		wanted = [ui._vote.lock if ui._vote.loadout else ui._vote.doors.get(ui._vote.looking)]
	elif on == ui._routes:
		var mine: int = ui.game.state.get("my_votes", {}).get(Session.local.id, 0)
		wanted = [ui._routes.buttons[mine]]
	elif on == ui.shop:
		wanted = [ui.shop.next_button, ui.shop.tiles[0][0], ui.shop.cards[0]]
	elif on == ui.yard_panel:
		wanted = [ui.yard_panel.hero_list]
	elif on == ui.tutorial_page:
		wanted = [ui.tutorial_page.play_button]
	elif on == ui._finish:
		wanted = [ui._finish.again, ui._finish.leave]
	elif on == ui._lobby:
		wanted = [ui._lobby.play_button, ui._lobby.leave_button]
	var there := targets(on)
	for c: Variant in wanted:
		if c != null and c in there:
			return c
	return null


## A menu page is up: the keys start at its first thing, and come back to where they were.
func _mind_keys() -> void:
	var on := page() if Session.local == null else null
	if on == ui.loading:
		on = null
	var held := get_viewport().gui_get_focus_owner()
	if on != _key_page:
		_key_page = on
		if on and keys and not Binds.on_pad and not (held and on.is_ancestor_of(held)):
			var to: Variant = _key_last.get(on)
			if not (is_instance_valid(to) and to in targets(on)):
				to = _first(on)
			if to:
				to.grab_focus.call_deferred()
	elif on and held and on.is_ancestor_of(held):
		_key_last[on] = held


func _process(dt: float) -> void:
	_mind_keys()
	var on := page() if Binds.on_pad else null
	if on != _page:
		if is_instance_valid(_page) and is_instance_valid(picked):
			_last[_page] = picked
		_page = on
		_age = 0
		_pick(null)
		_held = Vector2i.ZERO
		_after = null
	_age += 1
	# nothing to choose on the loading screen: an impatient second press must not cancel
	if on and on != ui.loading and not (is_instance_valid(picked) and picked in targets(on)):
		_place(on)
	if is_instance_valid(_after) and on and _after in targets(on):
		_pick(_after)
		_after = null
	if is_instance_valid(picked):
		# a list built anew is not laid out yet when its row is picked
		var list := _scroller(picked)
		if list and not _rect(list).grow(1).encloses(_rect(picked)):
			list.ensure_control_visible(picked)
		_at = _rect(picked).get_center()
	_frame.queue_redraw()
	if not get_viewport().get_embedded_subwindows().is_empty():
		_held = Vector2i.ZERO # an open list hears the pad by itself
		for menu: Node in on.find_children("*", "PopupMenu", true, false) if on else []:
			if menu.visible and menu.get_focused_item() < 0:
				menu.set_focused_item(0)
		return
	if _held != Vector2i.ZERO:
		_wait -= dt
		if _wait <= 0.0:
			_wait = REPEAT
			_go(_held)


func _place(on: Control) -> void:
	var there := targets(on)
	var was: Variant = _last.get(on) if on in [ui._menu, ui._games, ui.options, ui.heroes_page, ui.yard_panel] else null
	var next: Control = null
	if picked != null or _at != Vector2.ZERO and _age > 3: # it went away under us: the nearest to where it was
		var far := INF
		for c in there:
			var by := _rect(c).get_center().distance_to(_at)
			if by < far:
				far = by
				next = c
	elif is_instance_valid(was) and was in there:
		next = was
	else:
		next = _first(on)
		if not next and _age > 3 and there: # a page builds itself over a frame or two
			next = there[0]
	if next:
		_pick(next)


func _pick(c: Control) -> void:
	if c == null:
		_at = Vector2.ZERO
	if c == picked:
		return
	var old := picked if is_instance_valid(picked) else null
	picked = c
	for b: Control in [old, c]:
		if b == null or not b.is_inside_tree():
			continue
		b.queue_redraw()
		if b is BaseButton: # words that step out, faces that redraw
			(b.focus_entered if b == c else b.focus_exited).emit()
	if c:
		_at = _rect(c).get_center()
		var scroll := _scroller(c)
		if scroll:
			scroll.ensure_control_visible(c)


# ---- moving

static func _rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


static func _scroller(c: Control) -> ScrollContainer:
	var up := c.get_parent()
	while up:
		if up is ScrollContainer:
			return up
		up = up.get_parent()
	return null


## One step: within the list one is in, or else to what is on the screen beside it.
func step(way: Vector2i) -> void:
	var there := targets(_page)
	var within := _scroller(picked)
	var from := _rect(picked)
	var next: Control = null
	if within:
		next = _nearest(way, from, there.filter(func(c: Control) -> bool: return _scroller(c) == within))
	if not next:
		if within: # out of a list: from where it is seen, also before the list has scrolled to it
			var seen := _rect(within)
			from.position.y = clampf(from.position.y, seen.position.y, maxf(seen.position.y, seen.end.y - from.size.y))
		next = _nearest(way, from, there.filter(func(c: Control) -> bool:
			var scroll := _scroller(c)
			return scroll == null or scroll != within and _rect(scroll).intersects(_rect(c))))
	if next:
		_pick(next)


func _nearest(way: Vector2i, from: Rect2, among: Array) -> Control:
	var along := Vector2(way)
	var across := Vector2(absf(along.y), absf(along.x))
	var best: Control = null
	var least := INF
	for c: Control in among:
		if c == picked:
			continue
		var to := _rect(c)
		var by := to.get_center() - from.get_center()
		if by.dot(along) <= 2.0:
			continue
		var gap := maxf(0.0, by.dot(along) - (from.size + to.size).dot(along.abs()) / 2.0)
		var aside := maxf(0.0, absf(by.dot(across)) - (from.size + to.size).dot(across) / 2.0)
		var cost := gap + aside * 3.0 + absf(by.dot(across)) * 0.1
		if cost < least:
			least = cost
			best = c
	return best


func _go(way: Vector2i) -> void:
	if not _page:
		return
	if not is_instance_valid(picked):
		_place(_page)
	elif picked is Slider and way.x != 0:
		picked.value += way.x * maxf(picked.step, snappedf((picked.max_value - picked.min_value) / 40.0, picked.step))
	else:
		step(way)


# ---- buttons

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		keys = true
		# nothing has the focus yet: it goes to where the page starts, and the key then moves it from there
		if Session.local == null and not Binds.on_pad and get_viewport().gui_get_focus_owner() == null and \
				["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev", "ui_accept"].any(
				func(a: String) -> bool: return event.is_action_pressed(a)):
			var on := page()
			if on and on != ui.loading:
				var to: Control = ui._menu.word_on() if on == ui._menu else _first(on)
				if to:
					to.grab_focus()
	elif event is InputEventMouseButton or event is InputEventMouseMotion and event.relative.length() > 2.0:
		keys = false
	if event is InputEventJoypadButton:
		_button(event)
	elif event is InputEventJoypadMotion and event.axis in Binds.STICK:
		_stick()


func _stick() -> void:
	var on := page()
	if not on or on == ui.options and ui.options.waiting():
		return
	get_viewport().set_input_as_handled()
	var at: Vector2 = pad.stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if at.length() < EASE:
		_held = Vector2i.ZERO
		return
	if at.length() < PUSH:
		return
	var way := Vector2i(int(signf(at.x)), 0) if absf(at.x) > absf(at.y) else Vector2i(0, int(signf(at.y)))
	if way != _held:
		_start(way)


func _start(way: Vector2i) -> void:
	_after = null
	_held = way
	_wait = FIRST_REPEAT
	_go(way)


## The press was for the page: nothing else hears of it, not even as a key held down.
func _take(e: InputEventJoypadButton) -> void:
	get_viewport().set_input_as_handled()
	for action in Binds.actions():
		if InputMap.event_is_action(e, action):
			Input.action_release(action)


func _button(e: InputEventJoypadButton) -> void:
	var button := e.button_index
	if not e.pressed:
		if WAYS.get(button, Vector2i.ZERO) == _held:
			_held = Vector2i.ZERO
		return
	var on := page()
	if not on:
		if button == JOY_BUTTON_A:
			get_viewport().gui_release_focus() # nothing left over from a page is pressed by jumping
		elif button == JOY_BUTTON_B and ui.kit_page.visible:
			ui.show_kit(false)
			_take(e)
		return
	if on == ui.options and ui.options.waiting():
		return # the page wants it for itself
	if WAYS.has(button):
		# the three ways home are on the pad's three arrows, as the plates say
		if on == ui._routes and button != JOY_BUTTON_DPAD_DOWN:
			return
		_take(e)
		_start(WAYS[button])
	elif button == JOY_BUTTON_A:
		_take(e)
		if on == ui.kit_page:
			ui.show_kit(false)
		elif is_instance_valid(picked) and picked in targets(on):
			_accept(picked)
		elif on != ui.loading:
			_place(on)
	elif button == JOY_BUTTON_B:
		_take(e)
		_back(on)
	elif button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_take(e)
		_turn(on, 1 if button == JOY_BUTTON_RIGHT_SHOULDER else -1)
	elif button == JOY_BUTTON_X and is_instance_valid(picked) and picked.has_meta("pad_x"):
		_take(e)
		picked.get_meta("pad_x").call()


func _accept(c: Control) -> void:
	if c == ui._menu.solo_button: # into what the long pill holds
		ui._menu.solo_button.pressed.emit()
		_pick(ui._menu.tutorial_button)
	elif c.has_meta("pad"):
		c.get_meta("pad").call()
	elif c is OptionButton:
		c.show_popup()
		c.get_popup().set_focused_item(maxi(0, c.selected))
	elif c is BaseButton:
		if c.toggle_mode:
			c.button_pressed = not c.button_pressed
		c.pressed.emit()
		# a hero taken: on to the button that keeps them, once the server has said so
		if _page == ui._vote and c in ui._vote.doors.values():
			_after = ui._vote.lock
	elif c is LineEdit: # for a keyboard, the Deck's or a real one; B leaves it as it was
		c.grab_focus()
		c.caret_column = c.text.length()


func _back(on: Control) -> void:
	var held := get_viewport().gui_get_focus_owner()
	if held is LineEdit:
		held.release_focus()
		if on != ui._menu.name_box:
			if ui.friends and held == ui.friends.add_field:
				ui.friends.open_add(false)
			return
	if on == ui.loading:
		ui.loading.cancel()
	elif Drop.open_one and on == Drop.open_one.catcher():
		Drop.open_one.show_list(false)
	elif ui.friends and on == ui.friends.bar():
		ui.friends.show_bar(false)
	elif on == ui._menu.name_box:
		ui._menu.open_name(false)
	elif Session.local == null and on in [ui._menu, ui._games] and (ui._joining or Session.client and not ui.game.lobby.on):
		ui.cancel_join()
	elif on == ui._games:
		ui._games.show_up(false)
	elif on == ui.options:
		ui.options.close()
	elif on == ui._pause:
		ui.set_paused(false)
	elif on == ui.heroes_page:
		ui.heroes_page.close()
	elif on == ui._menu:
		if picked in [ui._menu.tutorial_button, ui._menu.practice_button, ui._menu.bots_button, ui._menu.map_list]:
			_pick(ui._menu.solo_button)
		elif ui._menu.solo_open:
			ui._menu.rest()
			_pick(ui._menu.play_button)
	elif on == ui.kit_page:
		ui.show_kit(false)
	elif on == ui.shop:
		ui.shop.close()
	elif on == ui.yard_panel:
		ui.yard_panel.open = false
	elif on == ui._finish: # leaving takes a press of its own
		_pick(ui._finish.leave)
	elif on == ui._lobby:
		_pick(ui._lobby.leave_button)
	elif on == ui._vote or on == ui._routes:
		if ui._reopened != "":
			ui._reopened = ""
		elif on == ui._vote and ui._vote.doors.has(ui._vote.looking):
			_pick(ui._vote.doors[ui._vote.looking])


## The bumpers.
func _turn(on: Control, by: int) -> void:
	if on == ui.options:
		var names: Array = ui.options.tabs.keys()
		ui.options.show_section(names[posmod(names.find(ui.options.section) + by, names.size())])
		_pick(ui.options.tabs[ui.options.section])
	elif on == ui.shop:
		var other := "cards" if ui.shop.tab == "shop" else "shop"
		if ui.shop.tabs[other].visible:
			ui.shop.show_tab(other)
	elif on == ui._finish:
		ui._finish.turn()


# ---- the frame

func _draw_frame() -> void:
	if not is_instance_valid(picked) or not picked.is_visible_in_tree() or picked.get_meta("pad_plain", false):
		return
	var at := _rect(picked)
	var scroll := _scroller(picked)
	if scroll:
		at = at.intersection(_rect(scroll).grow(2))
	_frame.draw_style_box(_rim, at.grow(12))
	_frame.draw_style_box(_edge, at.grow(10))
	_frame.draw_style_box(_ring, at.grow(8))
