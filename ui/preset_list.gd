extends OptionButton
## The presets of one hero, to pick one in a match.

var shop: Node ## main/shop.gd
var hero := ""

var _shown := []


func _init() -> void:
	focus_mode = FOCUS_NONE
	fit_to_longest_item = false
	clip_text = true
	add_theme_font_size_override("font_size", 26)
	get_popup().add_theme_font_size_override("font_size", 26)
	item_selected.connect(func(i: int) -> void: shop.use_preset(hero, i))


## Every frame it shows: whose, and which is on.
func show_hero(key: String) -> void:
	hero = key
	var names: Array = shop.presets.of(key).map(func(p: Dictionary) -> String: return p.name)
	var at: int = shop.presets.current(key)
	if _shown == [key, names, at]:
		return
	_shown = [key, names, at]
	get_popup().hide()
	clear()
	for called: String in names:
		add_item(called)
	selected = at
