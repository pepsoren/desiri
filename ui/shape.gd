extends RefCounted
## What the menu's drawings are made of, at their own measures: half doorways and half pills with smooth edges, and
## words placed the way a browser places them, so a size read off a drawing is the size here.

const Look := preload("res://ui/look.gd")

const HOOK := Color("4ade80") ## Grapple's green.

static var _box := StyleBoxFlat.new() # drawing one is recorded at once, so one does for all


## A rectangle with its corners rounded: [top left, top right, bottom right, bottom left].
static func block(on: CanvasItem, at: Rect2, color: Color, corners: Array = [0, 0, 0, 0], ring := 0.0, glow := 0.0, glow_color := Color(0, 0, 0, 0)) -> void:
	_box.draw_center = ring <= 0.0
	_box.bg_color = color
	_box.border_color = color
	_box.set_border_width_all(roundi(ring))
	var most := minf(at.size.x, at.size.y)
	_box.corner_radius_top_left = roundi(minf(corners[0], most))
	_box.corner_radius_top_right = roundi(minf(corners[1], most))
	_box.corner_radius_bottom_right = roundi(minf(corners[2], most))
	_box.corner_radius_bottom_left = roundi(minf(corners[3], most))
	var round_by: float = corners.max()
	_box.corner_detail = clampi(roundi(round_by / 6.0), 6, 20)
	_box.anti_aliasing = round_by > 0.0
	_box.anti_aliasing_size = 0.9
	_box.shadow_size = roundi(glow)
	_box.shadow_color = glow_color
	on.draw_style_box(_box, at)


## The half pill out of an edge: flat on the left, a half round on the right.
static func half_pill(on: CanvasItem, at: Rect2, color: Color) -> void:
	var r := at.size.y / 2.0
	block(on, at, color, [0, r, r, 0])


## A doorway: straight sides under a half round top.
static func door(on: CanvasItem, at: Rect2, color: Color, ring := 0.0) -> void:
	var r := at.size.x / 2.0
	block(on, at, color, [r, r, 0, 0], ring)


static func disc(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	on.draw_circle(at, radius, color, true, -1.0, true)


# ---- words

## The baseline of one line of `size` whose box is centred on `middle`, as `line-height: 1` has it.
static func baseline(font: Font, size: int, middle: float) -> float:
	return roundf(middle + (font.get_ascent(size) - font.get_descent(size)) / 2.0)


static func wall_width(what: String, size: int) -> float:
	return Look.font("wall").get_string_size(what.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## The heading letters, `size` as the drawing names it, centred on `at.y`. align: -1 from at.x, 0 around, 1 up to it.
static func wall(on: CanvasItem, at: Vector2, what: String, size: int, color: Color, align := -1) -> float:
	var f := Look.font("wall")
	var wide := wall_width(what, size)
	var from := Vector2(at.x - wide * (align + 1) / 2.0, baseline(f, size, at.y))
	on.draw_string(f, from, what.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return wide


static func text_width(what: String, size: int, weight := 700, spacing := 0.0) -> float:
	return Look.inter(weight, size, spacing).get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x - roundi(spacing)


## Plain words with their baseline at `at.y`.
static func text(on: CanvasItem, at: Vector2, what: String, size: int, color: Color, weight := 700, align := -1, spacing := 0.0) -> float:
	var wide := text_width(what, size, weight, spacing)
	on.draw_string(Look.inter(weight, size, spacing), Vector2(at.x - wide * (align + 1) / 2.0, at.y), what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return wide


## The small tracked capitals that head a part: `top` is the top of their line.
static func label(on: CanvasItem, at: Vector2, what: String, align := -1, color := Look.DIM) -> float:
	return text(on, at + Vector2(0, 17), what.to_upper(), 18, color, 700, align, 1.8)


## `what` cut down with two dots until it fits `room`.
static func cut(what: String, size: int, room: float, weight := 700) -> String:
	if text_width(what, size, weight) <= room:
		return what
	while what.length() > 1 and text_width(what + "..", size, weight) > room:
		what = what.left(-1)
	return what.strip_edges() + ".."


# ---- marks

## The back arrow's point, its tip at the left, 12 by 24 of the drawing's 40 box.
static func chevron(on: CanvasItem, middle: Vector2, color: Color) -> void:
	var k := 40.0 / 24.0
	var line := PackedVector2Array([middle + Vector2(3, -9) * k, middle + Vector2(-6, 0) * k, middle + Vector2(3, 9) * k])
	on.draw_polyline(line, color, 4.5 * k, true)


static func cross(on: CanvasItem, middle: Vector2, size: float, color: Color) -> void:
	var r := size * 9.0 / 24.0
	var wide := size * 4.5 / 24.0
	on.draw_line(middle + Vector2(-r, -r), middle + Vector2(r, r), color, wide, true)
	on.draw_line(middle + Vector2(r, -r), middle + Vector2(-r, r), color, wide, true)


## The point down of a list: 18 by 12.
static func point_down(on: CanvasItem, middle: Vector2, color: Color, k := 1.0) -> void:
	var shape := PackedVector2Array([middle + Vector2(-9, -6) * k, middle + Vector2(9, -6) * k, middle + Vector2(0, 6) * k])
	on.draw_colored_polygon(shape, color)
	shape.append(shape[0])
	on.draw_polyline(shape, color, 1.0, true)


static func plus(on: CanvasItem, middle: Vector2, size: float, color: Color) -> void:
	var arm := size / 2.0
	var wide := size * 0.21
	on.draw_rect(Rect2(middle.x - arm, middle.y - wide / 2.0, size, wide), color)
	on.draw_rect(Rect2(middle.x - wide / 2.0, middle.y - arm, wide, size), color)


## Grapple's hook, in a `size` square from `at`.
static func hook(on: CanvasItem, at: Vector2, size: float, color := HOOK) -> void:
	var k := size / 82.0
	var origin := at + Vector2((size - 72.0 * k) / 2.0, 0) - Vector2(14, 12) * k
	var p := func(x: float, y: float) -> Vector2: return origin + Vector2(x, y) * k
	var blade := PackedVector2Array([p.call(75.0, 65.72), p.call(71.24, 18.0), p.call(28.0, 18.0), p.call(21.0, 67.0), p.call(29.26, 52.6),
			p.call(41.75, 49.91), p.call(33.8, 44.68), p.call(41.65, 31.0), p.call(59.27, 31.0), p.call(62.0, 65.72)])
	on.draw_colored_polygon(blade, color)
	blade.append(blade[0])
	on.draw_polyline(blade, color, maxf(0.6, k), true)
	on.draw_arc(p.call(68.5, 71.5), 7.4 * k, 0.0, TAU, 32, color, 6.2 * k, true)
	on.draw_line(p.call(67.86, 72.14), p.call(46.0, 94.0), color, 4.2 * k, true)


# ---- shade

## A rectangle that runs from one colour into another, left to right or bottom to top, along [[share, color]] stops.
static func slope(on: CanvasItem, at: Rect2, stops: Array, across := true) -> void:
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		var points: PackedVector2Array
		if across:
			var x0: float = at.position.x + at.size.x * a[0]
			var x1: float = at.position.x + at.size.x * b[0]
			points = PackedVector2Array([Vector2(x0, at.position.y), Vector2(x1, at.position.y), Vector2(x1, at.end.y), Vector2(x0, at.end.y)])
			on.draw_polygon(points, PackedColorArray([a[1], b[1], b[1], a[1]]))
		else:
			var y0: float = at.end.y - at.size.y * a[0]
			var y1: float = at.end.y - at.size.y * b[0]
			points = PackedVector2Array([Vector2(at.position.x, y1), Vector2(at.end.x, y1), Vector2(at.end.x, y0), Vector2(at.position.x, y0)])
			on.draw_polygon(points, PackedColorArray([b[1], b[1], a[1], a[1]]))


# ---- what is picked

## The ring round a button that draws its own shape, while keys or a pad are on it.
static func halo(on: CanvasItem, at: Rect2, corners: Array, color := Look.BONE) -> void:
	var out: Array = corners.map(func(r: float) -> float: return r + 7.0 if r > 0.0 else 0.0)
	block(on, at.grow(7), color, out, 3.0)
