extends RefCounted
## What a real mouse meets where a button is drawn. A test that presses buttons from code never notices when
## something invisible lies over one: the back arrows of Settings and Heroes were dead to the mouse that way.


## Of `wanted`, whatever the mouse does not get at in its middle, and what is in the way there.
## `pad_menu` rests meanwhile: it scrolls back to what the pad is on. Then the mouse goes there too.
static func hidden(tree: SceneTree, wanted: Array, pad_menu: Node = null) -> Array:
	var out := []
	if pad_menu:
		pad_menu.set_process(false)
	for c: Control in wanted:
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var lists := []
		var up := c.get_parent()
		while up:
			if up is ScrollContainer:
				lists.append([up, up.scroll_vertical])
				up.ensure_control_visible(c)
			up = up.get_parent()
		if lists:
			await tree.process_frame
			await tree.process_frame
		if not is_instance_valid(c):
			continue
		await point(tree, c)
		var met := c.get_viewport().gui_get_hovered_control()
		if met != c and not (met and c.is_ancestor_of(met)):
			await tree.create_timer(0.4).timeout # it may be fading out: what the mouse left may shut behind it
			if not is_instance_valid(c) or not c.is_visible_in_tree():
				continue
			await point(tree, c)
			met = c.get_viewport().gui_get_hovered_control()
		if met != c and not (met and c.is_ancestor_of(met)):
			out.append("%s under %s" % [_named(c), _named(met) if met else "nothing"])
		for list: Array in lists:
			list[0].scroll_vertical = list[1]
		if lists: # laid out again before the next one is brought into view from there
			await tree.process_frame
	if pad_menu:
		pad_menu.set_process(true)
		var on: Variant = pad_menu.get_script().picked
		if is_instance_valid(on):
			await point(tree, on)
	return out


## A screen of the shape most people have. The headless one is a tall one, where things lie apart that lie over
## each other on a real one.
static func wide(tree: SceneTree) -> void:
	tree.root.size = Vector2i(1920, 1080)


## The mouse is put on the middle of `c`. It does not count as moved: a pad in the hand stays in the hand.
static func point(tree: SceneTree, c: Control) -> void:
	var e := InputEventMouseMotion.new()
	e.position = c.get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size / 2.0))
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await tree.process_frame


## A press and a release of the left button on the middle of `c`, whatever is on top there.
static func click(tree: SceneTree, c: Control) -> void:
	await point(tree, c)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0 as MouseButtonMask
		e.pressed = down
		e.position = c.get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size / 2.0))
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await tree.process_frame


static func _named(c: Control) -> String:
	for property: String in ["word", "text", "title"]:
		var said: Variant = c.get(property)
		if said:
			return "%s '%s'" % [c.get_class(), said]
	return "%s at %s, %s" % [c.get_class(), c.get_global_rect().position, c.get_global_rect().size]
