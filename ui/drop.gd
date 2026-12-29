extends Button
## A dropdown in the drawings' shape: a half pill that says what is chosen, and a list that unfolds from it. Keys and
## a pad move in the open list as in any page. It reads and writes like an OptionButton.

signal item_selected(index: int)

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Glide := preload("res://ui/glide.gd")
const PadMenu := preload("res://ui/pad_menu.gd")

const ROW := 60.0

static var open_one: Control ## The list that is out, null when none is.
static var clicked := Callable() ## The sound of a row taken.

var items: Array[String] = []
var selected := 0: set = select
var bare := false ## No ground: ink words on the amber pill.
var fixed := false ## Shows the choice, is not to be changed: for a guest.
var rows: Array[Button] = [] ## Of the open list.
var _out: Control # catches every click beside the list
var _list: Control
var _tall := Glide.new(0.0, 0.25)


func _init(words: Array = [], big := Vector2(240, 64), no_ground := false) -> void:
	bare = no_ground
	size = big
	custom_minimum_size = big
	for word: String in words:
		items.append(word)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		s.connect(queue_redraw)
	pressed.connect(func() -> void:
		if not fixed:
			show_list(_list == null or _out == null))
	visibility_changed.connect(func() -> void: show_list(false))
	set_meta("pad_plain", bare)


func select(index: int) -> void:
	selected = clampi(index, 0, maxi(0, items.size() - 1))
	queue_redraw()


func add_item(word: String) -> void:
	items.append(word)
	queue_redraw()


func opened() -> bool:
	return _out != null


## Unfolds or folds the list. Folding up it is already out of reach.
func show_list(yes: bool) -> void:
	if not yes:
		_fold()
		return
	if _out or items.is_empty() or not is_inside_tree():
		return
	if open_one and is_instance_valid(open_one):
		open_one.show_list(false)
	if _list: # still folding away
		_list.get_parent().queue_free()
	open_one = self
	var on: Node = self
	while on.get_parent() is Control:
		on = on.get_parent()
	var host: Node = on.get_parent() # beside the pages, so nothing covers the list
	_out = Control.new()
	_out.theme = Look.theme()
	_out.mouse_filter = MOUSE_FILTER_STOP
	_out.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			show_list(false))
	host.add_child(_out)
	_out.size = get_viewport_rect().size
	var seen := get_global_rect()
	var whole := items.size() * ROW + 16.0
	var above := seen.end.y + 6.0 + whole > _out.size.y
	_list = Control.new()
	_list.clip_contents = true
	_list.size = Vector2(maxf(seen.size.x, 200.0), 0)
	_list.position = Vector2(seen.position.x, seen.position.y - 6.0 if above else seen.end.y + 6.0)
	_list.set_meta("above", above)
	_list.set_meta("foot", _list.position.y)
	var list := _list # its own: it draws on for a frame after it has been let go
	list.draw.connect(func() -> void: Shape.block(list, Rect2(Vector2.ZERO, list.size), Look.LIFT.lightened(0.05), [0, 28, 28, 0]))
	_out.add_child(_list)
	rows.clear()
	for i in items.size():
		rows.append(_row(i))
	for i in rows.size(): # up and down stay in the list
		var near := rows[i]
		near.focus_neighbor_top = near.get_path_to(rows[posmod(i - 1, rows.size())])
		near.focus_neighbor_bottom = near.get_path_to(rows[(i + 1) % rows.size()])
		near.focus_neighbor_left = near.get_path_to(near)
		near.focus_neighbor_right = near.get_path_to(near)
		near.focus_next = near.focus_neighbor_bottom
		near.focus_previous = near.focus_neighbor_top
	_tall.jump(0.0)
	_tall.to(whole)
	_unfold()
	if has_focus():
		rows[selected].grab_focus()
	queue_redraw()


func _row(i: int) -> Button:
	var row := Button.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	row.size = Vector2(_list.size.x, ROW)
	row.position = Vector2(0, 8 + i * ROW)
	row.set_meta("pad_plain", true)
	row.set_meta("says", items[i])
	for s: Signal in [row.mouse_entered, row.mouse_exited, row.focus_entered, row.focus_exited]:
		s.connect(row.queue_redraw)
	row.draw.connect(func() -> void:
		var lit := PadMenu.lit(row) or row.has_focus()
		if lit:
			Shape.half_pill(row, Rect2(0, 2, row.size.x - 8, ROW - 4), Look.FILL)
		Shape.text(row, Vector2(26, ROW / 2.0 + 9), items[i], 25, Look.AMBER if i == selected else Look.BONE))
	row.pressed.connect(func() -> void:
		if clicked.is_valid():
			clicked.call()
		var back := row.has_focus() or PadMenu.picked == row
		selected = i
		show_list(false)
		if back and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			grab_focus()
		item_selected.emit(i))
	_list.add_child(row)
	return row


func _fold() -> void:
	if not _out:
		return
	if open_one == self:
		open_one = null
	var out := _out
	_out = null
	out.mouse_filter = MOUSE_FILTER_IGNORE
	out.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	out.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	rows.clear()
	_tall.to(0.0)
	queue_redraw()
	if not is_visible_in_tree():
		out.queue_free()
		_list = null


## The catcher of the open list: what a pad moves about on.
func catcher() -> Control:
	return _out


func _unfold() -> void:
	_list.size.y = _tall.value
	if _list.get_meta("above"):
		_list.position.y = float(_list.get_meta("foot")) - _tall.value
	_list.queue_redraw()


func _process(dt: float) -> void:
	if not _list or not _tall.step(dt):
		return
	_unfold()
	if not _out and _tall.value <= 0.5:
		_list.get_parent().queue_free()
		_list = null


func _exit_tree() -> void:
	if open_one == self:
		open_one = null


func _draw() -> void:
	var lit := (PadMenu.lit(self) or has_focus()) and not fixed
	var word: String = items[selected] if selected < items.size() else ""
	if bare:
		var wide := Shape.text(self, Vector2(0, size.y / 2.0 + 9), word, 24, Look.TEAL, 600)
		Shape.point_down(self, Vector2(wide + 22, size.y / 2.0 + 1), Look.TEAL, 0.85)
		if lit or opened():
			draw_rect(Rect2(0, size.y / 2.0 + 17, wide + 31, 4), Look.TEAL)
		return
	Shape.half_pill(self, Rect2(Vector2.ZERO, size), Look.FILL if lit or opened() else Look.LIFT)
	var room := size.x - (52.0 if fixed else 96.0)
	Shape.text(self, Vector2(26, size.y / 2.0 + 9), Shape.cut(word, 25, room), 25, Look.BONE)
	if not fixed:
		Shape.point_down(self, Vector2(size.x - 26 - 9, size.y / 2.0 + 1), Look.BONE)
