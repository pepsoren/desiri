extends RefCounted
## The crosshair: what it is made of, how it is drawn sharp at every size, and the short code to share one.
## Lengths are in pixels of a 1080p screen.

const Look := preload("res://ui/look.gd")

const SHAPES := ["cross", "dot", "circle", "t", "crossdot"]
const USUAL := {"shape": "crossdot", "length": 10.0, "thickness": 3.0, "gap": 9.0, "dot": 5.0, "outline": true,
		"outline_strength": 1.0, "color": "ffffff", "opacity": 1.0, "react": true, "hit": true, "hit_size": 13.0,
		"hit_color": "ffffff"}
## [least, most, step]
const RANGES := {"length": [2.0, 40.0, 0.5], "thickness": [1.0, 10.0, 0.5], "gap": [0.0, 40.0, 0.5], "dot": [1.0, 14.0, 0.5],
		"outline_strength": [0.1, 1.0, 0.05], "opacity": [0.1, 1.0, 0.05], "hit_size": [4.0, 32.0, 0.5]}
const COLOURS := [["White", "ffffff"], ["Green", "4dff86"], ["Cyan", "45f0ff"], ["Yellow", "ffe94a"], ["Amber", "ffb02e"],
		["Red", "ff4f6d"], ["Pink", "ff7ad9"], ["Purple", "c58bff"], ["Blue", "5cb3ff"], ["Black", "000000"]]
const PREFIX := "DX1-"


## `found` made into a crosshair that can be drawn: what is missing or wrong is as it came.
static func sound(found: Variant) -> Dictionary:
	var out := USUAL.duplicate()
	if not found is Dictionary:
		return out
	for key: String in USUAL:
		var value: Variant = found.get(key)
		var usual: Variant = USUAL[key]
		if usual is bool:
			if value is bool:
				out[key] = value
		elif usual is float:
			if (value is float or value is int) and not is_nan(value) and not is_inf(value):
				out[key] = clampf(value, RANGES[key][0], RANGES[key][1])
		elif value is String:
			if key == "shape":
				if value in SHAPES:
					out[key] = value
			elif value.length() == 6 and value.is_valid_hex_number():
				out[key] = value.to_lower()
	return out


# ---- the code

## A short text that holds the whole look, to give to a friend.
static func encode(c: Dictionary) -> String:
	var bytes := PackedByteArray([SHAPES.find(c.shape), roundi(c.length * 2), roundi(c.thickness * 2), roundi(c.gap * 2),
			roundi(c.dot * 2), int(c.outline) | int(c.react) << 1 | int(c.hit) << 2, roundi(c.outline_strength * 100),
			roundi(c.opacity * 100), roundi(c.hit_size * 2)])
	for hex: String in [c.color, c.hit_color]:
		bytes.append_array(hex.hex_decode())
	var sum := 0
	for b in bytes:
		sum = (sum * 31 + b) % 256
	bytes.append(sum)
	return PREFIX + Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").rstrip("=")


## The crosshair a code holds, empty for anything that is not one.
static func decode(text: String) -> Dictionary:
	var code := text.strip_edges()
	if not code.begins_with(PREFIX) or code.length() > 40:
		return {}
	var body := code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	var pattern := RegEx.create_from_string("^[A-Za-z0-9+/]+$")
	if not pattern.search(body) or body.length() % 4 == 1:
		return {}
	while body.length() % 4 != 0:
		body += "="
	var b := Marshalls.base64_to_raw(body)
	if b.size() != 16:
		return {}
	var sum := 0
	for i in 15:
		sum = (sum * 31 + b[i]) % 256
	if sum != b[15] or b[0] >= SHAPES.size():
		return {}
	return sound({"shape": SHAPES[b[0]], "length": b[1] / 2.0, "thickness": b[2] / 2.0, "gap": b[3] / 2.0, "dot": b[4] / 2.0,
			"outline": b[5] & 1 != 0, "react": b[5] & 2 != 0, "hit": b[5] & 4 != 0, "outline_strength": b[6] / 100.0,
			"opacity": b[7] / 100.0, "hit_size": b[8] / 2.0, "color": b.slice(9, 12).hex_encode(),
			"hit_color": b.slice(12, 15).hex_encode()})


# ---- drawing

## Draws it on `on` around `at`, `extra` pixels wider (spread and recoil). Every edge lands on a pixel of
## the screen itself, whatever the window is scaled to.
static func draw(on: CanvasItem, at: Vector2, c: Dictionary, extra := 0.0) -> void:
	var screen := on.get_screen_transform()
	var scale := screen.get_scale().y
	var thick := maxf(1.0, roundf(c.thickness * scale))
	var middle := screen * at
	# an odd width is centred on a pixel, an even one between two
	var centre := middle.floor() + Vector2(0.5, 0.5) if int(thick) % 2 == 1 else middle.round()
	var edge := maxf(1.0, roundf(2.0 * scale)) if c.outline else 0.0
	var color := Color(c.color, c.opacity)
	var ink := Color(Look.TEAL, c.opacity * c.outline_strength)
	var gap := roundf((c.gap + (extra if c.react else 0.0)) * scale)
	var length := maxf(1.0, roundf(c.length * scale))
	var half := thick / 2.0
	var rects: Array[Rect2] = []
	if c.shape in ["cross", "crossdot", "t"]:
		rects.append(Rect2(centre.x + gap, centre.y - half, length, thick))
		rects.append(Rect2(centre.x - gap - length, centre.y - half, length, thick))
		rects.append(Rect2(centre.x - half, centre.y + gap, thick, length))
		if c.shape != "t":
			rects.append(Rect2(centre.x - half, centre.y - gap - length, thick, length))
	on.draw_set_transform_matrix(screen.affine_inverse())
	for r in rects:
		if edge > 0.0:
			on.draw_rect(r.grow(edge), ink)
	if c.shape == "circle":
		var radius := maxf(thick + 1.0, gap + length / 2.0)
		if edge > 0.0:
			on.draw_arc(centre, radius, 0, TAU, 96, ink, thick + edge * 2.0, true)
		on.draw_arc(centre, radius, 0, TAU, 96, color, thick, true)
	for r in rects:
		on.draw_rect(r, color)
	if c.shape in ["dot", "crossdot"]:
		var dot := maxf(1.0, roundf(c.dot * scale))
		var spot := middle.floor() + Vector2(0.5, 0.5) if int(dot) % 2 == 1 else middle.round()
		if dot <= 3.0: # too small to be round
			var square := Rect2(spot - Vector2(dot, dot) / 2.0, Vector2(dot, dot))
			if edge > 0.0:
				on.draw_rect(square.grow(edge), ink)
			on.draw_rect(square, color)
		else:
			if edge > 0.0:
				on.draw_circle(spot, dot / 2.0 + edge, ink, true, -1.0, true)
			on.draw_circle(spot, dot / 2.0, color, true, -1.0, true)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)


## Four strokes around `at` once a hit is confirmed. A kill's are longer and in the enemy's colour.
static func draw_hit(on: CanvasItem, at: Vector2, c: Dictionary, kill: bool) -> void:
	if not c.hit:
		return
	var screen := on.get_screen_transform()
	var scale := screen.get_scale().y
	var centre := (screen * at).round()
	var mark := Look.foe if kill else Color(c.hit_color)
	var from: float = 14.0 * scale
	var reach: float = from + (c.hit_size + (7.0 if kill else 0.0)) * scale
	on.draw_set_transform_matrix(screen.affine_inverse())
	for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var way := d.normalized()
		on.draw_line(centre + way * (from - scale), centre + way * (reach + scale), Look.TEAL, 8.0 * scale, true)
		on.draw_line(centre + way * from, centre + way * reach, mark, 4.0 * scale, true)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)
