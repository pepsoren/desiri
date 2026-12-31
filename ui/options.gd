extends "res://ui/panel.gd"
## The settings page, over the menu or over a paused match: one section at a time. The controls are for the
## mouse and keys or for the pad, whichever was in the hand when the page opened.

signal changed(key: String) ## One setting is different now.
signal closed

const Settings := preload("res://ui/settings.gd")
const Binds := preload("res://player/binds.gd")
const Crosshair := preload("res://ui/crosshair.gd")
const Preview := preload("res://ui/preview.gd")
const Apply := preload("res://ui/apply.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Credits := preload("res://ui/credits.gd")

const PAGES := [["controls", "Controls"], ["crosshair", "Crosshair"], ["video", "Video"], ["sound", "Sound"],
		["interface", "Interface"], ["match", "Match"]]
## Actions in the order shown. What the project has beyond these comes after, under its own name.
const ACTIONS := {"move_forward": "Forward", "move_back": "Back", "move_left": "Left", "move_right": "Right", "jump": "Jump",
		"fire": "Attack", "ability_1": "Ability 1", "ability_2": "Ability 2", "ability_3": "Ability 3", "ultimate": "Ultimate",
		"reload": "Reload", "ping": "Ping", "scoreboard": "Scoreboard", "shop": "Shop", "abilities": "Abilities", "pause": "Menu", "vote_1": "Route 1", "vote_2": "Route 2",
		"vote_3": "Route 3", "slot_1": "Shop 1", "slot_2": "Shop 2", "slot_3": "Shop 3", "slot_4": "Shop 4", "slot_5": "Shop 5",
		"slot_6": "Shop 6", "slot_7": "Shop 7", "slot_8": "Shop 8",
		"choose": "Loadout", "practice_panel": "Practice panel"}
const WORDS := {
	"low": "Low", "medium": "Medium", "high": "High", "custom": "Custom", "off": "Off", "on": "On", "adaptive": "Adaptive",
	"windowed": "Window", "borderless": "Borderless", "fullscreen": "Fullscreen", "bilinear": "Off", "headphones": "Headphones", "speakers": "Speakers", "fsr1": "FSR 1", "fsr2": "FSR 2",
	"fxaa": "FXAA", "smaa": "SMAA", "msaa2": "MSAA 2x", "msaa4": "MSAA 4x", "taa": "TAA", "standard": "Standard",
	"deuteranopia": "Deuteranopia", "protanopia": "Protanopia", "tritanopia": "Tritanopia", "easy": "Easy", "normal": "Normal",
	"hard": "Hard", "cross": "Cross", "dot": "Dot", "circle": "Circle", "t": "T", "crossdot": "Cross and dot",
	"auto": "By the controller", "playstation": "PlayStation", "xbox": "Xbox",
}
## Shown as parts of a hundred.
const PERCENT := ["volume", "effects_volume", "interface_volume", "announcer_volume", "voices_volume", "music_volume", "hit_volume", "render_scale", "brightness", "hud_size",
		"minimap_size", "shake", "opacity", "outline_strength", "pad_deadzone"]
## Of the shop's numbers and the like the pad has none: it moves about the page.
const NOT_ON_PAD := ["slot_"]
## The enemy colour that goes best with each colour set.
const SET_ENEMY := {"standard": 0, "deuteranopia": 1, "protanopia": 1, "tritanopia": 0}
const FPS := [30, 60, 90, 120, 144, 165, 240, 360, 0]
const SURE := 3.0 ## Seconds a question waits for its second press.
const WIDE := 1420.0 # of the rows
const TOP := 160.0 # of the tabs and the rows, on the page
const NARROW := 880.0 # beside the crosshair preview

var settings: Settings
var section := "controls"
var hero := "" ## Whose keys, or whose crosshair; "" for everyone's.
var pad_view := false ## The controls shown are the pad's.
var tabs := {} ## section -> Button
var fields := {} ## setting (or "cross.shape" and the like) -> the control that sets it
var numbers := {} ## setting -> the LineEdit beside its slider
var keys := {} ## "action:0" -> the button for that key
var clears := {} ## "action:0" -> its x
var reset_button: Button
var preview: Preview

var _page := Control.new() # 1920x1080, by the left edge
var _scroll := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _waiting: Array = [] # [action, index] while the next key is wanted
var _width := WIDE
var _sure := 0.0 # seconds left in which a second press resets


func _init() -> void:
	super("Settings", 1920.0, 250.0, 80.0)


func _ready() -> void:
	super()
	backed.connect(close)
	theme = _theme()
	_page.size = Vector2(1920, 1080)
	_page.mouse_filter = MOUSE_FILTER_IGNORE # it reaches over the back arrow
	add_child(_page)
	var y := TOP
	for page: Array in PAGES:
		var b := Button.new()
		b.text = page[1].to_upper()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Look.font("black", 3))
		b.add_theme_font_size_override("font_size", 28)
		b.position = Vector2(80, y)
		b.size = Vector2(300, 62)
		b.pressed.connect(show_section.bind(page[0]))
		_page.add_child(b)
		tabs[page[0]] = b
		y += 74
	reset_button = Button.new()
	reset_button.text = "Reset"
	reset_button.position = Vector2(80, y + 16) # under the tabs: the top right corner is the doorway's arc
	reset_button.size = Vector2(160, 60)
	reset_button.pressed.connect(_ask_reset)
	_page.add_child(reset_button)
	_scroll.position = Vector2(440, TOP)
	_scroll.size = Vector2(1420, 840)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_rows.add_theme_constant_override("separation", 4)
	_scroll.add_child(_rows)
	_page.add_child(_scroll)
	preview = Preview.new()
	preview.position = Vector2(1360, TOP)
	preview.size = Vector2(480, 708)
	_page.add_child(preview)
	show_section(section)


func open(page := "") -> void:
	pad_view = Binds.on_pad
	show_up(true)
	show_section(page if page else section)


func close() -> void:
	_waiting = []
	_close_popups()
	show_up(false)
	closed.emit()


func show_section(which: String) -> void:
	_close_popups()
	_waiting = []
	if _sure > 0.0:
		_unask()
	if which != section:
		hero = ""
	section = which
	for page: String in tabs:
		var on: bool = page == section or page == "sound" and section == "credits"
		var b: Button = tabs[page]
		b.add_theme_stylebox_override("normal", Look.box(Look.BONE if on else Color(0, 0, 0, 0), 18))
		b.add_theme_stylebox_override("hover", Look.box(Look.BONE if on else Look.LIFT, 18))
		b.add_theme_stylebox_override("pressed", Look.box(Look.BONE, 18))
		for color: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(color, Look.TEAL if on else Look.BONE)
	reset_button.visible = section != "credits"
	_build()
	_scroll.scroll_vertical = 0


## A whole page of choices goes with it: the first press only asks.
func _ask_reset() -> void:
	if _sure > 0.0:
		reset()
		return
	_sure = SURE
	reset_button.text = "Sure?"
	reset_button.add_theme_color_override("font_color", Look.AMBER)
	reset_button.add_theme_color_override("font_hover_color", Look.AMBER)
	reset_button.add_theme_color_override("font_focus_color", Look.AMBER)


func _unask() -> void:
	_sure = 0.0
	reset_button.text = "Reset"
	for color: String in ["font_color", "font_hover_color", "font_focus_color"]:
		reset_button.remove_theme_color_override(color)


func _tick(dt: float) -> void:
	if _sure > 0.0:
		_sure -= dt
		if _sure <= 0.0:
			_unask()


func reset() -> void:
	_unask()
	if section == "controls" and hero:
		settings.reset_keys(hero, pad_view)
		changed.emit("pad_hero_binds" if pad_view else "hero_binds")
	else:
		settings.reset(section)
		for key: String in Settings.SECTIONS[section]:
			changed.emit(key)
	_again()


# ---- the rows of one section

## The other device is in the hand: the names on the buttons are read again.
func name_anew() -> void:
	if section == "controls" and not waiting():
		_again.call_deferred()

## Builds the section again, where it was scrolled to.
func _again() -> void:
	var at := _scroll.scroll_vertical
	_build()
	_scroll.set_deferred("scroll_vertical", at)


func _build() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	fields = {}
	numbers = {}
	keys = {}
	clears = {}
	_width = NARROW if section == "crosshair" else WIDE
	_rows.custom_minimum_size.x = _width # first: the scroll cannot be narrower than what was in it
	_scroll.size.x = _width + 20
	preview.visible = section == "crosshair"
	call("_build_" + section)
	_mind_preview()


func _build_controls() -> void:
	_choice("input", "Input", ["Mouse and keys", "Controller"], int(pad_view), func(i: int) -> void:
		pad_view = i == 1
		_again.call_deferred())
	_hero_choice("Buttons of" if pad_view else "Keys of", "controls")
	if not hero:
		if pad_view:
			_slider("pad_look_x", "Look sideways")
			_slider("pad_look_y", "Look up and down")
		else:
			_slider("sensitivity", "Sensitivity")
		_slider("aim_sensitivity", "Aiming sensitivity")
		if pad_view:
			_slider("pad_deadzone", "Stick deadzone")
			_toggle("pad_aim_help", "Aim help")
			_toggle("pad_vibration", "Vibration")
			_words("pad_signs", "Button signs", Settings.CHOICES.pad_signs)
		_toggle("invert_y", "Invert up and down")
		_toggle("invert_x", "Invert left and right")
		if not pad_view:
			_toggle("raw_mouse", "Raw mouse input")
		_choice("aim_toggle", "Aimed abilities", ["Hold", "Toggle"], int(settings.aim_toggle), func(i: int) -> void: _store("aim_toggle", i == 1))
		_gap()
	var names := {}
	if hero:
		for a: Dictionary in Heroes.hero(Heroes.find(hero)).abilities:
			var place := Binds.action(hero, a.slot)
			if place: # two abilities on one key, as Korda's two sides have, are both named
				names[place] = names[place] + " / " + a.title if names.has(place) else a.title
	else:
		names = ACTIONS.duplicate()
		for action in Binds.actions():
			if not names.has(action):
				names[action] = action.capitalize()
	var order: Array = ACTIONS.keys()
	order.append_array(names.keys().filter(func(a: String) -> bool: return not ACTIONS.has(a)))
	for action: String in order:
		if names.has(action) and action in Binds.actions() and not (pad_view and NOT_ON_PAD.any(func(n: String) -> bool: return action.begins_with(n))):
			_key_row(action, names[action])


func _build_crosshair() -> void:
	_toggle("cross_per_hero", "One per hero", func() -> void:
		hero = Heroes.list()[0].key if settings.cross_per_hero else ""
		_again.call_deferred())
	if settings.cross_per_hero:
		_hero_choice("Hero", "crosshair")
	else:
		hero = ""
	var c := settings.crosshair_of(hero)
	_choice("cross.shape", "Shape", Crosshair.SHAPES.map(func(s: String) -> String: return WORDS[s]), Crosshair.SHAPES.find(c.shape),
			func(i: int) -> void: _cross("shape", Crosshair.SHAPES[i]))
	_colour("color", "Colour")
	_cross_slider("opacity", "Opacity")
	_cross_slider("length", "Length")
	_cross_slider("thickness", "Thickness")
	_cross_slider("gap", "Gap")
	_cross_slider("dot", "Dot size")
	_cross_toggle("outline", "Outline")
	_cross_slider("outline_strength", "Outline strength")
	_cross_toggle("react", "Moves with spread")
	_gap()
	_cross_toggle("hit", "Hit mark")
	_cross_slider("hit_size", "Hit mark size")
	_colour("hit_color", "Hit mark colour")
	_slider("hit_volume", "Hit sound")
	_gap()
	_code_row()


func _build_video() -> void:
	_words("preset", "Preset", ["low", "medium", "high", "custom"], func(value: String) -> void:
		if value == "custom":
			return
		settings.use_preset(value)
		changed.emit("preset")
		for key: String in Settings.PRESETS[value]:
			changed.emit(key)
		_again.call_deferred())
	_words("window", "Window", Settings.CHOICES.window)
	var screens := range(maxi(1, DisplayServer.get_screen_count())).map(func(i: int) -> String:
		var size_of := DisplayServer.screen_get_size(i)
		return "%d  (%d x %d)" % [i + 1, size_of.x, size_of.y] if size_of.x > 0 else str(i + 1))
	_choice("screen", "Screen", screens, mini(settings.screen, screens.size() - 1), func(i: int) -> void: _store("screen", i))
	_slider("render_scale", "Resolution scale")
	if Apply.upscales():
		_words("upscaler", "Upscaler", Settings.CHOICES.upscaler)
	var limits := FPS.duplicate()
	if not settings.fps_cap in limits:
		limits.insert(limits.size() - 1, settings.fps_cap)
	_choice("fps_cap", "Frame limit", limits.map(func(f: int) -> String: return "None" if f == 0 else str(f)), limits.find(settings.fps_cap),
			func(i: int) -> void: _store("fps_cap", limits[i]))
	_words("vsync", "V-sync", Settings.CHOICES.vsync)
	_gap()
	_words("shadows", "Shadows", Settings.CHOICES.shadows)
	_words("effects", "Effects", Settings.CHOICES.effects)
	_words("aa", "Anti-aliasing", Settings.CHOICES.aa)
	_gap()
	_slider("view", "Field of view")
	_slider("brightness", "Brightness")
	_toggle("show_fps", "Show FPS and ping")


func _build_sound() -> void:
	_slider("volume", "Master")
	_slider("music_volume", "Music")
	_slider("effects_volume", "Effects")
	_slider("interface_volume", "Interface")
	if ResourceLoader.exists("res://sounds/voice/won.ogg"): # once there is somebody to hear
		_slider("announcer_volume", "Announcer")
	_slider("voices_volume", "Heroes")
	var devices := Array(AudioServer.get_output_device_list())
	_choice("device", "Output", devices, maxi(0, devices.find(settings.device)), func(i: int) -> void: _store("device", devices[i]))
	_words("ears", "Playing through", Settings.CHOICES.ears)
	_toggle("captions", "Captions")
	_toggle("mute_unfocused", "Mute in background")
	var credits := Button.new()
	credits.text = "Credits"
	credits.flat = true
	credits.add_theme_font_size_override("font_size", 18)
	credits.add_theme_color_override("font_color", Look.DIM)
	credits.pressed.connect(show_section.bind("credits"))
	_gap()
	_row("", [credits])


## Reached from the sound's page. What the licences of others ask for, no more: all of it is in CREDITS.md.
func _build_credits() -> void:
	_small(Credits.MUSIC)
	_gap()
	for line: Array in Credits.RECORDINGS:
		_small("%s   %s" % [line[0], line[1]], Look.BONE)
		_small("%s   %s" % [line[2], line[3]])
		_gap()


func _small(text: String, color := Look.DIM) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", color)
	_rows.add_child(label)


func _build_interface() -> void:
	_slider("hud_size", "HUD size")
	_slider("minimap_size", "Minimap size")
	var enemy := _choice("enemy", "Enemy colour", Look.FOES.map(func(f: Array) -> String: return f[0]), settings.enemy,
			func(i: int) -> void: _store("enemy", i))
	for i in Look.FOES.size():
		enemy.set_item_icon(i, _swatch(Look.FOES[i][1]))
	_words("colours", "Colour vision", Settings.CHOICES.colours, func(value: String) -> void:
		_store("colours", value)
		_store("enemy", SET_ENEMY[value])
		_again.call_deferred())
	_toggle("damage_numbers", "Damage and healing numbers")
	_toggle("health_bars", "Health bars")
	_slider("shake", "Screen shake")
	_toggle("reduce_flashes", "Reduce flashes")
	var field := LineEdit.new()
	field.text = settings.shown_name()
	field.max_length = 16
	field.custom_minimum_size = Vector2(420, 46)
	var keep := func() -> void:
		var typed := field.text.strip_edges()
		if typed and typed != settings.shown_name():
			_store("name", typed)
	field.text_changed.connect(func(_t: String) -> void: keep.call())
	field.focus_exited.connect(func() -> void: field.text = settings.shown_name())
	fields.name = field
	_row("Name shown", [field])


func _build_match() -> void:
	_choice("map", "Map", MapData.MAPS.map(func(m: String) -> String: return MapData.TITLES[m]), MapData.MAPS.find(settings.map),
			func(i: int) -> void: _store("map", MapData.MAPS[i]))
	_words("bots", "Bots", Settings.CHOICES.bots)


# ---- widgets

func _row(title: String, widgets: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.custom_minimum_size.y = 48
	var label := Label.new()
	label.text = title.to_upper()
	label.custom_minimum_size.x = 340
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_override("font", Look.font("text", 3))
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", Look.DIM)
	row.add_child(label)
	for widget: Control in widgets:
		widget.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(widget)
	_rows.add_child(row)
	return row


func _gap() -> void:
	var space := Control.new()
	space.custom_minimum_size.y = 10
	_rows.add_child(space)


func _store(key: String, value: Variant) -> void:
	settings.set(key, value)
	if Settings.PRESETS.high.has(key):
		settings.mind_preset()
		if fields.has("preset"):
			fields.preset.selected = Settings.CHOICES.preset.find(settings.preset)
		changed.emit("preset")
	changed.emit(key)
	_mind_preview()


func _cross(key: String, value: Variant) -> void:
	settings.set_crosshair(hero, key, value)
	changed.emit("hero_crosshairs" if hero else "crosshair")
	_mind_preview()
	_mind_code()


static func _shown(key: String, value: float) -> String:
	if key.trim_prefix("cross.") in PERCENT:
		return "%d" % roundi(value * 100.0)
	if key in ["sensitivity", "aim_sensitivity", "pad_look_x", "pad_look_y"]:
		return "%.2f" % value
	return ("%d" % roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


## A slider and beside it the number, which can be typed over.
func _number_row(key: String, title: String, limits: Array, value: float, use: Callable) -> void:
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = limits[2]
	slider.value = value
	slider.custom_minimum_size = Vector2(_width - 340 - 130 - 70, 36)
	slider.scrollable = false # the wheel scrolls the page
	var field := LineEdit.new()
	field.set_meta("pad_skip", true) # a pad moves the slider
	field.custom_minimum_size = Vector2(130, 44)
	field.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	field.text = _shown(key, value)
	field.select_all_on_focus = true
	slider.value_changed.connect(func(v: float) -> void:
		field.text = _shown(key, v)
		use.call(v))
	var typed := func() -> void:
		var text := field.text.strip_edges().trim_suffix("%").replace(",", ".")
		if text.is_valid_float() and text != _shown(key, slider.value):
			var number := text.to_float() / (100.0 if key.trim_prefix("cross.") in PERCENT else 1.0)
			slider.value = clampf(number, slider.min_value, slider.max_value)
		field.text = _shown(key, slider.value)
	field.text_submitted.connect(func(_t: String) -> void:
		typed.call()
		field.release_focus())
	field.focus_exited.connect(typed)
	fields[key] = slider
	numbers[key] = field
	_row(title, [slider, field])


func _slider(key: String, title: String) -> void:
	_number_row(key, title, Settings.RANGES[key], settings.get(key), func(v: float) -> void: _store(key, v))


func _cross_slider(key: String, title: String) -> void:
	_number_row("cross." + key, title, Crosshair.RANGES[key], settings.crosshair_of(hero)[key], func(v: float) -> void: _cross(key, v))


func _choice(key: String, title: String, options: Array, selected: int, use: Callable) -> OptionButton:
	var list := OptionButton.new()
	for i in options.size():
		list.add_item(options[i], i)
	list.selected = selected
	list.custom_minimum_size = Vector2(420, 46)
	list.clip_text = true
	list.fit_to_longest_item = false
	list.item_selected.connect(use)
	fields[key] = list
	_row(title, [list])
	return list


## A dropdown of the values of a setting, by their words.
func _words(key: String, title: String, values: Array, use := Callable()) -> void:
	_choice(key, title, values.map(func(v: String) -> String: return WORDS[v]), values.find(settings.get(key)), func(i: int) -> void:
		if use.is_valid():
			use.call(values[i])
		else:
			_store(key, values[i]))


func _switch(on: bool, use: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = on
	b.text = "On" if on else "Off"
	b.custom_minimum_size = Vector2(150, 46)
	b.toggled.connect(func(now: bool) -> void:
		b.text = "On" if now else "Off"
		use.call(now))
	return b


func _toggle(key: String, title: String, after := Callable()) -> void:
	var b := _switch(settings.get(key), func(on: bool) -> void:
		_store(key, on)
		if after.is_valid():
			after.call())
	fields[key] = b
	_row(title, [b])


func _cross_toggle(key: String, title: String) -> void:
	var b := _switch(settings.crosshair_of(hero)[key], func(on: bool) -> void: _cross(key, on))
	fields["cross." + key] = b
	_row(title, [b])


## The colours by name, and any other one from the picker.
func _colour(key: String, title: String) -> void:
	var now: String = settings.crosshair_of(hero)[key]
	var list := OptionButton.new()
	var picker := ColorPickerButton.new()
	for i in Crosshair.COLOURS.size():
		list.add_icon_item(_swatch(Color(Crosshair.COLOURS[i][1])), Crosshair.COLOURS[i][0], i)
	list.add_item("Custom", Crosshair.COLOURS.size())
	var named := func(hex: String) -> int:
		for i in Crosshair.COLOURS.size():
			if Crosshair.COLOURS[i][1] == hex:
				return i
		return Crosshair.COLOURS.size()
	list.selected = named.call(now)
	list.custom_minimum_size = Vector2(300, 46)
	picker.color = Color(now)
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(102, 46)
	var wheel := picker.get_picker()
	wheel.presets_visible = false
	wheel.sampler_visible = false
	wheel.color_modes_visible = false
	list.item_selected.connect(func(i: int) -> void:
		if i < Crosshair.COLOURS.size():
			picker.color = Color(Crosshair.COLOURS[i][1])
			_cross(key, Crosshair.COLOURS[i][1])
		else:
			picker.get_popup().popup(Rect2i(Vector2i(picker.get_screen_position()), Vector2i(320, 420))))
	picker.color_changed.connect(func(color: Color) -> void:
		var hex := color.to_html(false)
		list.selected = named.call(hex)
		_cross(key, hex))
	fields["cross." + key] = list
	fields["pick." + key] = picker
	_row(title, [list, picker])


func _hero_choice(title: String, page: String) -> void:
	var list := Heroes.list()
	var names: Array = list.map(func(h: Dictionary) -> String: return h.title)
	var values: Array = list.map(func(h: Dictionary) -> String: return h.key)
	if page == "controls":
		names.push_front("All heroes")
		values.push_front("")
	_choice("hero", title, names, maxi(0, values.find(hero)), func(i: int) -> void:
		hero = values[i]
		_again.call_deferred())


# ---- keys, or the pad's buttons

func _key_row(action: String, title: String) -> void:
	var pair := settings.keys_of(action, hero, pad_view)
	var theirs: Dictionary = settings.pad_hero_binds if pad_view else settings.hero_binds
	var widgets: Array = []
	var inherited: bool = hero != "" and not theirs.get(hero, {}).has(action)
	for i in 2:
		var b := Button.new()
		b.custom_minimum_size = Vector2(230, 46)
		b.clip_text = true
		b.add_theme_font_override("font", Look.font("black"))
		b.add_theme_font_size_override("font_size", 26)
		if inherited or not pair[i]:
			b.add_theme_color_override("font_color", Look.FAINT)
		var locked: bool = action == "pause" and i == 0
		b.disabled = locked
		b.pressed.connect(wait_for.bind(action, i))
		b.draw.connect(_draw_sign.bind(b))
		_key_text(b, Binds.name_of(pair[i]) if pair[i] else "-")
		keys["%s:%d" % [action, i]] = b
		var x := Button.new()
		x.text = "x"
		x.custom_minimum_size = Vector2(44, 46)
		x.disabled = locked or not pair[i]
		x.modulate.a = 0.0 if x.disabled else 1.0
		x.pressed.connect(func() -> void: _bind(action, i, ""))
		clears["%s:%d" % [action, i]] = x
		var both := HBoxContainer.new()
		both.add_theme_constant_override("separation", 2)
		both.add_child(b)
		both.add_child(x)
		widgets.append(both)
	var shared := settings.clashes(action, hero, pad_view)
	if shared:
		var mark := Label.new()
		mark.text = "also " + ", ".join(shared.map(func(a: String) -> String: return ACTIONS.get(a, a.capitalize())))
		mark.add_theme_font_size_override("font_size", 22)
		mark.add_theme_color_override("font_color", Look.pale(Look.RED))
		mark.custom_minimum_size.x = 470
		mark.clip_text = true
		mark.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		widgets.append(mark)
		for i in 2:
			var b: Button = keys["%s:%d" % [action, i]]
			if pair[i]:
				b.add_theme_color_override("font_color", Look.pale(Look.RED))
		fields["clash:" + action] = mark
	_row(title, widgets)


## A pad's shape is drawn, not written (ui/look.gd).
func _key_text(b: Button, words: String) -> void:
	if words in Look.SIGNS:
		b.text = ""
		b.set_meta("sign", words)
	else:
		b.text = words
		b.remove_meta("sign")
	b.queue_redraw()


func _draw_sign(b: Button) -> void:
	if b.has_meta("sign"):
		var color := b.get_theme_color("font_color")
		Look.plain(b, Vector2(b.size.x / 2.0, b.size.y / 2.0 + 10), b.get_meta("sign"), 30, color, 0)


## The next key or mouse button goes here, or on the pad's page the pad's next. Esc keeps what was there,
## and so does the pad's Menu.
func wait_for(action: String, index: int) -> void:
	_waiting = [action, index]
	var b: Button = keys["%s:%d" % [action, index]]
	_key_text(b, "press")
	b.add_theme_color_override("font_color", Look.AMBER)
	b.add_theme_color_override("font_focus_color", Look.AMBER)


func waiting() -> bool:
	return not _waiting.is_empty()


func _bind(action: String, index: int, code: String) -> void:
	settings.set_key(action, index, code, hero, pad_view)
	changed.emit(("pad_" if pad_view else "") + ("hero_binds" if hero else "binds"))
	_again()


func _input(event: InputEvent) -> void:
	if not up or _waiting.is_empty():
		return
	var from_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if not (from_pad or event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled() # nothing else hears it, Esc neither
	var action: String = _waiting[0]
	var code := ""
	if event is InputEventJoypadMotion:
		# a stick only for walking, pushed right over; the triggers come as buttons, from player/pad.gd
		if not (pad_view and action.begins_with("move_") and absf(event.axis_value) > 0.8):
			return
		code = Binds.code(event)
		if not code:
			return
	elif not event.pressed or event.is_echo():
		return
	elif event is InputEventKey and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		pass
	elif event is InputEventJoypadButton:
		# Menu keeps what was there; on the keys' page B does too, so that a pad is never stuck
		if event.button_index != JOY_BUTTON_START and (pad_view or event.button_index != JOY_BUTTON_B):
			if not pad_view:
				return
			code = Binds.code(event)
	elif not pad_view:
		code = Binds.code(event)
	var index: int = _waiting[1]
	_waiting = []
	if code:
		_bind.call_deferred(action, index, code)
	else:
		_again.call_deferred()


# ---- the crosshair's code and preview

var _code: LineEdit


func _code_row() -> void:
	_code = LineEdit.new()
	_code.set_meta("pad_skip", true) # Copy and Paste do it
	_code.custom_minimum_size = Vector2(522, 46)
	_code.text = Crosshair.encode(settings.crosshair_of(hero))
	_code.add_theme_font_size_override("font_size", 26)
	_code.select_all_on_focus = true
	_code.text_submitted.connect(func(text: String) -> void: use_code(text))
	var copy := Button.new()
	copy.text = "Copy"
	copy.custom_minimum_size = Vector2(150, 46)
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(_code.text))
	var paste := Button.new()
	paste.text = "Paste"
	paste.custom_minimum_size = Vector2(150, 46)
	paste.pressed.connect(func() -> void: use_code(DisplayServer.clipboard_get()))
	fields.code = _code
	fields.copy = copy
	fields.paste = paste
	_row("Share code", [_code])
	_row("", [copy, paste])


## Takes a friend's crosshair. False if the text is not a code.
func use_code(text: String) -> bool:
	var made := Crosshair.decode(text)
	if made.is_empty():
		_code.text = "not a code"
		return false
	settings.use_crosshair(hero, made)
	changed.emit("hero_crosshairs" if hero else "crosshair")
	_again()
	return true


func _mind_code() -> void:
	if section == "crosshair" and is_instance_valid(_code):
		_code.text = Crosshair.encode(settings.crosshair_of(hero))


func _mind_preview() -> void:
	if preview and section == "crosshair":
		preview.crosshair = settings.crosshair_of(hero)
		preview.queue_redraw()


# ---- drawing

func _close_popups() -> void:
	for popup: Node in find_children("*", "Popup", true, false):
		popup.hide()
	for list: Node in find_children("*", "OptionButton", true, false):
		list.get_popup().hide()


static func _swatch(color: Color) -> ImageTexture:
	var image := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


static func _theme() -> Theme:
	var t := Look.theme()
	for type: String in ["Button", "OptionButton"]:
		t.set_font_size("font_size", type, 26)
		t.set_color("font_disabled_color", type, Look.FAINT)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var style: StyleBoxFlat = t.get_stylebox(state, type).duplicate()
			style.content_margin_top = 4
			style.content_margin_bottom = 4
			t.set_stylebox(state, type, style)
	t.set_font_size("font_size", "LineEdit", 28)
	var rail := Look.box(Look.LIFT, 0)
	rail.content_margin_left = 6
	rail.content_margin_right = 6
	var grab := Look.box(Look.FILL, 0)
	t.set_stylebox("scroll", "VScrollBar", rail)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", Look.box(Look.DIM, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", Look.box(Look.BONE, 0))
	return t


func _sized() -> void:
	_page.position = Vector2(0, lower() + 40) # under the title


## Over a paused match: the game dimmed past the arc.
func _behind() -> void:
	if Session.local:
		var screen_wide := get_viewport_rect().size.x
		draw_rect(Rect2(-position.x, 0, screen_wide, size.y), Color(Look.TEAL, 0.6 * slide.value))


func _paint() -> void:
	var from := _page.position.y + 140
	draw_rect(Rect2(0, from, 410, size.y - from), Look.TEAL.lerp(Look.WALL_TEAL, 0.35))
