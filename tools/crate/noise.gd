extends SceneTree
## The brush noise the crate is painted with and the stencil on it, once: godot --headless --path . -s res://tools/crate/noise.gd

const N := 256


func _init() -> void:
	var a := _layers(4, 4, 11)
	var b := _layers(12, 3, 301)
	var d := PackedByteArray()
	for i in N * N:
		d.append(int(clampf((a[i] - 0.5) * 1.5 + 0.5, 0.0, 1.0) * 255.0))
		d.append(int(clampf((b[i] - 0.5) * 1.5 + 0.5, 0.0, 1.0) * 255.0))
	var image := Image.create_from_data(N, N, false, Image.FORMAT_RG8, d)
	image.generate_mipmaps()
	print(error_string(ResourceSaver.save(ImageTexture.create_from_image(image), "res://ui/crate/noise.res", ResourceSaver.FLAG_COMPRESS)))
	_stencil()
	quit()


## A door with a round top, worn.
func _stencil() -> void:
	var image := Image.create_empty(256, 340, false, Image.FORMAT_RGBA8)
	for y in 340:
		for x in 256:
			var a := 0.0
			for s in 16:
				var p := Vector2(x + (s % 4 + 0.5) / 4.0, y + (s / 4 + 0.5) / 4.0)
				var from := Vector2(p.x - 128.0, minf(p.y - 125.0, 0.0)).length()
				if p.y < 330.0 and from < 88.0 and from > 40.0:
					a += 1.0 / 16.0
			image.set_pixel(x, y, Color(Color("ece5d3"), a))
	seed(4)
	for i in 900:
		var at := Vector2(randf_range(0, 256), randf_range(0, 340))
		var r := Vector2(randf_range(0.5, 3.4), randf_range(1, 16))
		var much := randf_range(0.15, 0.8)
		for y in range(maxi(0, floori(at.y - r.y)), mini(340, ceili(at.y + r.y))):
			for x in range(maxi(0, floori(at.x - r.x)), mini(256, ceili(at.x + r.x))):
				var d := ((Vector2(x, y) + Vector2(0.5, 0.5) - at) / r).length()
				var c := image.get_pixel(x, y)
				c.a *= 1.0 - much * clampf((1.0 - d) * minf(r.x, 2.0) + 0.5, 0.0, 1.0)
				image.set_pixel(x, y, c)
	print(error_string(image.save_png("res://ui/crate/stencil.png")))


func _layers(first: int, many: int, seed: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(N * N)
	var much := 0.55
	var total := 0.0
	for o in many:
		var p := first << o
		var g := PackedFloat64Array()
		var q := seed + o * 97
		for i in p * p:
			q = (q * 16807) % 2147483647
			g.append(q / 2147483647.0)
		for y in N:
			var fy := float(y) / N * p
			var w := fy - int(fy)
			w = w * w * (3.0 - 2.0 * w)
			for x in N:
				var fx := float(x) / N * p
				var u := fx - int(fx)
				u = u * u * (3.0 - 2.0 * u)
				var i0 := int(fx) % p
				var i1 := (int(fx) + 1) % p
				var j0 := int(fy) % p * p
				var j1 := (int(fy) + 1) % p * p
				out[y * N + x] += much * lerpf(lerpf(g[j0 + i0], g[j0 + i1], u), lerpf(g[j1 + i0], g[j1 + i1], u), w)
		total += much
		much *= 0.5
	for i in N * N:
		out[i] /= total
	return out
