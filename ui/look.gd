extends RefCounted
## The one look: colours, fonts, the theme for controls and the shapes everything is drawn from.
## Sizes are for a 1920x1080 screen; the window scales them. Fonts and pictures are loaded when first
## drawn, never preloaded, so a server without a screen does not load them.

const Player := preload("res://player/player.gd")

const BONE := Color("ece5d3")
const TEAL := Color("0c2025")
const WALL_TEAL := Color("112a31")
const LIFT := Color("163239")
const FILL := Color("35565d") ## A doorway filling up.
const AMBER := Color("ffb02e") ## The cart, and the button that starts things.
const BLUE := Color("5cb3ff") ## Always your own crew.
const RED := Color("ff4f6d") ## The enemy, unless they chose otherwise: see foe.
const DIM := Color("a9b4ae")
const FAINT := Color("7d918f")
const WHITE := Color("ffffff")
const INK := TEAL
const PANEL := Color(0.047, 0.125, 0.145, 0.92)

## The colours an enemy can have, for eyes that lose red against blue or against the map.
const FOES: Array = [["Red", Color("ff4f6d")], ["Yellow", Color("ffe94a")], ["Purple", Color("c58bff")], ["White", Color("ffffff")]]

static var foe := RED
static var _cache := {}


## Lets go of the fonts and pictures, on the way out.
static func forget() -> void:
	_cache.clear()


static func set_foe(choice: int) -> void:
	foe = FOES[clampi(choice, 0, FOES.size() - 1)][1]
	Player.foe_color = Player.RED if choice == 0 else foe


static func side(mine: bool) -> Color:
	return BLUE if mine else foe


## A paler one for small text over the world.
static func pale(color: Color) -> Color:
	return color.lerp(WHITE, 0.3)


# ---- fonts

## "text" (bold), "black" (numbers) or "wall" (the heading letters, capitals only).
static func font(kind := "text", spacing := 0) -> Font:
	var key := "font:%s:%d" % [kind, spacing]
	if _cache.has(key):
		return _cache[key]
	var made: FontVariation = FontVariation.new()
	if kind == "wall":
		made.base_font = load("res://ui/fonts/desiri.otf")
		made.fallbacks = [font("black")]
	else:
		var ts := TextServerManager.get_primary_interface()
		made.base_font = load("res://ui/fonts/inter.ttf")
		var black := kind == "black"
		made.variation_opentype = {ts.name_to_tag("wght"): 900 if black else 700, ts.name_to_tag("opsz"): 32 if black else 18}
		if black:
			made.opentype_features = {ts.name_to_tag("tnum"): 1}
	made.spacing_glyph = spacing
	_cache[key] = made
	return made


## The text face at the weight and size a drawing names it by.
static func inter(weight: int, size: int, spacing := 0.0) -> Font:
	var optical := clampi(size, 14, 32)
	var key := "inter:%d:%d:%d" % [weight, optical, roundi(spacing)]
	if not _cache.has(key):
		var made := FontVariation.new()
		var ts := TextServerManager.get_primary_interface()
		made.base_font = load("res://ui/fonts/inter.ttf")
		made.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("opsz"): optical}
		made.spacing_glyph = roundi(spacing)
		_cache[key] = made
	return _cache[key]


static func width(what: String, size: int, kind := "text", spacing := 0) -> float:
	if what in SIGNS:
		return size * SIGN_WIDE
	return font(kind, spacing).get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Text with a dark edge so it reads over sky, floor and fog. `at` is the baseline: left, middle or
## right end of the text depending on `align` (-1, 0, 1).
static func text(on: CanvasItem, at: Vector2, what: String, size: int, color := BONE, align := 0, kind := "text") -> float:
	if what in SIGNS:
		_sign(on, at + Vector2(1, 2), what, size, Color(TEAL, color.a * 0.8), align)
		return _sign(on, at, what, size, color, align)
	var f := font(kind)
	var wide := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := at - Vector2(wide * (align + 1) / 2.0, 0)
	on.draw_string_outline(f, from + Vector2(0, 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, clampi(size / 4, 6, 14), Color(TEAL, color.a * 0.35))
	on.draw_string_outline(f, from + Vector2(0, 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, clampi(size / 10, 3, 5), Color(TEAL, color.a * 0.8))
	on.draw_string(f, from, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return wide


static func num(on: CanvasItem, at: Vector2, what: String, size: int, color := BONE, align := 0) -> float:
	return text(on, at, what, size, color, align, "black")


## Text on a flat ground: no edge. `spacing` for the tracked capitals.
static func plain(on: CanvasItem, at: Vector2, what: String, size: int, color := BONE, align := -1, kind := "text", spacing := 0) -> float:
	if what in SIGNS:
		return _sign(on, at, what, size, color, align)
	var f := font(kind, spacing)
	var wide := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x - spacing
	on.draw_string(f, at - Vector2(wide * (align + 1) / 2.0, 0), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return wide


static func caps(on: CanvasItem, at: Vector2, what: String, size: int, color := DIM, align := -1) -> float:
	return plain(on, at, what.to_upper(), size, color, align, "text", roundi(size * 0.12))


# ---- the pad's shapes

## The buttons of a pad that are shapes and not letters (Binds.PAD_NAMES), drawn by hand wherever one is the
## whole of what is written.
const SIGNS := ["✕", "○", "□", "△", "↑", "↓", "←", "→", "≡", "⧉"]
const SIGN_WIDE := 0.8 # of the size of the letters


## Stands where the letters would: `at` on their baseline. Returns how wide it is.
static func _sign(on: CanvasItem, at: Vector2, what: String, size: int, color: Color, align: int) -> float:
	var wide := size * SIGN_WIDE
	var c := Vector2(at.x - wide * (align + 1) / 2.0 + wide / 2.0, at.y - size * 0.36)
	var r := size * 0.33
	var line := maxf(2.0, size * 0.11)
	match what:
		"✕":
			on.draw_line(c - Vector2(r, r) * 0.9, c + Vector2(r, r) * 0.9, color, line, true)
			on.draw_line(c - Vector2(r, -r) * 0.9, c + Vector2(r, -r) * 0.9, color, line, true)
		"○":
			on.draw_arc(c, r, 0.0, TAU, 32, color, line, true)
		"□":
			on.draw_rect(Rect2(c - Vector2(r, r) * 0.88, Vector2(r, r) * 1.76), color, false, line)
		"△":
			var up := Vector2(0, -r * 1.1)
			var shape := PackedVector2Array([c + up, c + up.rotated(TAU / 3), c + up.rotated(-TAU / 3), c + up])
			for i in shape.size():
				shape[i].y += r * 0.18
			on.draw_polyline(shape, color, line, true)
		"↑", "↓", "←", "→": # the pad's cross with that arm filled
			var arm := r * 0.72
			var way: Vector2 = {"↑": Vector2.UP, "↓": Vector2.DOWN, "←": Vector2.LEFT, "→": Vector2.RIGHT}[what]
			var faint := Color(color, color.a * 0.35)
			on.draw_rect(Rect2(c.x - arm / 2, c.y - r * 1.15, arm, r * 2.3), faint)
			for side: float in [-1.0, 1.0]:
				on.draw_rect(Rect2(c.x + (arm / 2 if side > 0 else -r * 1.15), c.y - arm / 2, r * 1.15 - arm / 2, arm), faint)
			var tip := c + way * r * 1.15
			var root := c + way * arm / 2
			var half := way.orthogonal().abs() * arm / 2
			on.draw_rect(Rect2(tip.min(root) - half, (tip - root).abs() + half * 2), color)
		"≡":
			for i in 3:
				on.draw_line(c + Vector2(-r, (i - 1) * r * 0.75), c + Vector2(r, (i - 1) * r * 0.75), color, line, true)
		"⧉":
			on.draw_rect(Rect2(c + Vector2(-r, -r * 0.3), Vector2(r, r) * 1.3), color, false, line)
			on.draw_rect(Rect2(c + Vector2(-r * 0.3, -r), Vector2(r, r) * 1.3), color, false, line)
	return wide


# ---- the heading letters

static func wall_width(what: String, tall: float) -> float:
	var size := roundi(tall / 0.7)
	return font("wall").get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x - size * 0.058 # no gap after the last


## `at` is the top of the capitals: left, middle or right by `align`. `tall` is the capitals' height.
static func wall(on: CanvasItem, at: Vector2, what: String, tall: float, color := BONE, align := -1, edge := false) -> float:
	var size := roundi(tall / 0.7)
	var wide := wall_width(what, tall)
	var from := Vector2(at.x - wide * (align + 1) / 2.0, at.y + tall)
	var f := font("wall")
	if edge:
		on.draw_string_outline(f, from + Vector2(0, 3), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, Color(TEAL, color.a * 0.35))
		on.draw_string_outline(f, from + Vector2(0, 3), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(TEAL, color.a))
	on.draw_string(f, from, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return wide


# ---- pictures

static func picture(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


## A 64x64 symbol from ui/icons, centred on `at`, `size` across.
static func icon(on: CanvasItem, name: String, at: Vector2, size: float, color := BONE) -> void:
	on.draw_texture_rect(picture("res://ui/icons/%s.png" % name), Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), false, color)


## Your crew is a doorway, the enemy a point down: told apart without colour.
static func crew_mark(on: CanvasItem, mine: bool, at: Vector2, size: float, color := Color(0, 0, 0, 0)) -> void:
	icon(on, "crew" if mine else "foe", at, size, side(mine) if color.a == 0.0 else color)


## A doorway: straight sides, round top, `at` in screen units. `grow` widens it all round.
static func arch(at: Rect2, grow := 0.0) -> PackedVector2Array:
	var box := at.grow(grow)
	var r := minf(box.size.x / 2.0, box.size.y)
	var out := PackedVector2Array([Vector2(box.position.x, box.end.y)])
	for i in 33:
		var a := PI + PI * i / 32.0
		out.append(Vector2(box.get_center().x + cos(a) * box.size.x / 2.0, box.position.y + r + sin(a) * r))
	out.append(box.end)
	return out


## Fills `shape` with the part of a doorway below `level` (0 top, 1 bottom) of `box`.
static func arch_fill(on: CanvasItem, box: Rect2, share: float, color: Color) -> void:
	if share <= 0.0:
		return
	var top := box.end.y - box.size.y * clampf(share, 0.0, 1.0)
	var cut := PackedVector2Array([Vector2(box.position.x - 1, top), Vector2(box.end.x + 1, top), box.end + Vector2(1, 1), Vector2(box.position.x - 1, box.end.y + 1)])
	for piece in Geometry2D.intersect_polygons(arch(box), cut):
		on.draw_colored_polygon(piece, color)


static func outline(on: CanvasItem, shape: PackedVector2Array, color: Color, wide: float, closed := true) -> void:
	var line := shape.duplicate()
	if closed:
		line.append(shape[0])
		line.append(shape[1])
	on.draw_polyline(line, color, wide, true)


## The picture at `path` shown through `shape`, placed at `image` (screen units).
static func through(on: CanvasItem, shape: PackedVector2Array, path: String, image: Rect2, tint := WHITE) -> void:
	var uvs := PackedVector2Array()
	for p in shape:
		uvs.append((p - image.position) / image.size)
	on.draw_colored_polygon(shape, tint, uvs, picture(path))


## Where a hero's picture goes so their figure sits at (cx, cy) of `box`, `zoom` boxes tall, always covering it.
static func crop(focus: Vector3, box: Rect2, zoom: float, cx := 0.5, cy := 0.55) -> Rect2:
	var high := maxf(maxf(box.size.y * zoom, box.size.x * 9.0 / 16.0), box.size.y)
	var wide := high * 16.0 / 9.0
	var x := minf(0.0, maxf(box.size.x - wide, box.size.x * cx - focus.x * wide))
	var y := minf(0.0, maxf(box.size.y - high, box.size.y * cy - focus.y * high))
	return Rect2(box.position + Vector2(x, y), Vector2(wide, high))


static func portrait(on: CanvasItem, hero: Dictionary, box: Rect2, zoom: float, cx := 0.5, cy := 0.56, tint := WHITE) -> void:
	if hero.get("art", "") == "":
		on.draw_colored_polygon(arch(box), Color("0a1a1e"))
		return
	if hero.get("door", "") != "" and box.size.y > box.size.x: # a picture made for the arch, 0.742 as wide as high
		var size := Vector2(0.742, 1.0) * maxf(box.size.y, box.size.x / 0.742)
		var x := clampf(box.size.x * 0.5 - size.x * 0.46, box.size.x - size.x, 0.0)
		through(on, arch(box), hero.door, Rect2(box.position + Vector2(x, 0), size), tint)
		return
	through(on, arch(box), hero.art, crop(hero.focus, box, zoom, cx, cy), tint)


## The cart's mark: an amber diamond with the cart in it.
static func cart_chip(on: CanvasItem, at: Vector2, size: float, alpha := 1.0) -> void:
	var r := size / 2.0
	var shape := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	on.draw_colored_polygon(shape, Color(AMBER, alpha))
	outline(on, shape, Color(TEAL, alpha), maxf(2.0, size / 14.0))
	icon(on, "cart", at, size * 0.48, Color(TEAL, alpha))


## The amber button: flat at the left, a half round at the right.
static func pill(box: Rect2) -> PackedVector2Array:
	var r := box.size.y / 2.0
	var out := PackedVector2Array([box.position])
	for i in 25:
		var a := -PI / 2 + PI * i / 24.0
		out.append(Vector2(box.end.x - r, box.position.y + r) + Vector2(cos(a), sin(a)) * r)
	out.append(Vector2(box.position.x, box.end.y))
	return out


static func pennant(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), Vector2(box.end.x, box.position.y + box.size.y * 0.62),
			Vector2(box.get_center().x, box.end.y), Vector2(box.position.x, box.position.y + box.size.y * 0.62)])


## A score: yours stands as a doorway, theirs hangs as a point.
static func score(on: CanvasItem, box: Rect2, mine: bool, value: int) -> void:
	on.draw_colored_polygon(arch(box) if mine else pennant(box), side(mine))
	plain(on, Vector2(box.get_center().x, box.position.y + box.size.y * (0.79 if mine else 0.62)), str(value), roundi(box.size.y * 0.62), TEAL, 0, "black")


## Cuts `what` down until it is no wider than `room`, which only the longest names need.
static func cut(what: String, size: int, room: float, kind := "text") -> String:
	if width(what, size, kind) <= room:
		return what
	while what.length() > 1 and width(what + "..", size, kind) > room:
		what = what.left(-1)
	return what.strip_edges() + ".."


## Smaller first, down to `least`, then cut: [words, size].
static func fit(what: String, size: int, room: float, kind := "text", least := 18) -> Array:
	while size > least and width(what, size, kind) > room:
		size -= 1
	return [cut(what, size, room, kind), size]


## A number with its thousands apart.
static func thousands(value: int) -> String:
	return "%d %03d" % [value / 1000, value % 1000] if value >= 1000 else str(value)


# ---- controls

## The point down of everything that opens a list.
static func arrow() -> Texture2D:
	if not _cache.has("arrow"):
		var image := Image.create(20, 13, false, Image.FORMAT_RGBA8)
		for y in 13:
			for x in 20:
				var inside := 10.0 * (1.0 - y / 13.0) - absf(x + 0.5 - 10.0)
				image.set_pixel(x, y, Color(1, 1, 1, clampf(inside + 0.5, 0.0, 1.0)))
		_cache.arrow = ImageTexture.create_from_image(image)
	return _cache.arrow



static func box(color: Color, pad := 10) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = color
	out.set_content_margin_all(pad)
	return out


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 30
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := box(LIFT, 16)
		if state == "hover" or state == "pressed":
			style.bg_color = FILL
		elif state == "focus":
			style.bg_color = Color(0, 0, 0, 0)
			style.set_border_width_all(3)
			style.border_color = AMBER
		t.set_stylebox(state, "Button", style)
		t.set_stylebox(state, "OptionButton", style)
	for type: String in ["Button", "OptionButton"]:
		for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(color, type, BONE)
	t.set_icon("arrow", "OptionButton", arrow())
	t.set_constant("arrow_margin", "OptionButton", 16)
	t.set_constant("modulate_arrow", "OptionButton", 1)
	t.set_constant("h_separation", "OptionButton", 14)
	t.set_constant("h_separation", "PopupMenu", 14)
	var line := box(Color(0, 0, 0, 0), 2)
	line.border_width_bottom = 5
	line.border_color = BONE
	t.set_stylebox("normal", "LineEdit", line)
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	t.set_stylebox("read_only", "LineEdit", line)
	t.set_font("font", "LineEdit", font("black"))
	t.set_font_size("font_size", "LineEdit", 36)
	t.set_color("font_color", "LineEdit", BONE)
	t.set_color("caret_color", "LineEdit", AMBER)
	var track := box(LIFT, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var full := box(BONE, 0)
	full.content_margin_top = 6
	full.content_margin_bottom = 6
	var lit := full.duplicate()
	lit.bg_color = AMBER
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", full)
	t.set_stylebox("grabber_area_highlight", "HSlider", lit)
	for grab: Array in [["grabber", BONE], ["grabber_highlight", AMBER], ["grabber_disabled", DIM]]:
		var dot := Image.create(18, 36, false, Image.FORMAT_RGBA8)
		dot.fill(grab[1])
		t.set_icon(grab[0], "HSlider", ImageTexture.create_from_image(dot))
	t.set_stylebox("panel", "PopupMenu", box(LIFT, 10))
	t.set_stylebox("hover", "PopupMenu", box(FILL, 6))
	t.set_color("font_color", "PopupMenu", BONE)
	t.set_color("font_hover_color", "PopupMenu", WHITE)
	t.set_font_size("font_size", "PopupMenu", 30)
	t.set_constant("v_separation", "PopupMenu", 14)
	return t
