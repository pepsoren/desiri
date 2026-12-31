extends Control
## Who somebody is, in a doorway: a hero's picture cropped on the face, or a friend's own picture.

const Look := preload("res://ui/look.gd")
const Shape := preload("res://ui/shape.gd")
const Heroes := preload("res://main/heroes_link.gd")

## Where each hero's face is in their wide picture, as a share of it.
const FACE := {
	"sunday": Vector2(0.50, 0.25), "ines": Vector2(0.455, 0.21), "koshen": Vector2(0.50, 0.30), "merjensy": Vector2(0.62, 0.28),
	"morra": Vector2(0.53, 0.29), "moda": Vector2(0.50, 0.22), "reva": Vector2(0.49, 0.28), "azza": Vector2(0.635, 0.28),
	"sella": Vector2(0.485, 0.40), "korda": Vector2(0.475, 0.24), "anka": Vector2(0.515, 0.22), "mender": Vector2(0.43, 0.23),
	"bali": Vector2(0.575, 0.17), "lejen": Vector2(0.656, 0.23),
}

static var _files := {} # a friend's picture, read once

var round_top := -1.0 ## -1: a full half round, as a doorway has it.
var round_foot := 0.0
var covered := 0.0: ## How much of its right side lies under the next one: a letter keeps to what is left.
	set(px):
		covered = px
		queue_redraw()
var _picture: Texture2D
var _from := Rect2() # the part of the picture that is shown
var _letter := "" # for one without a picture
var _what := ""


func _init(big := Vector2(60, 74)) -> void:
	size = big
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var cut := ShaderMaterial.new()
	cut.shader = load("res://ui/shaders/arch.gdshader")
	material = cut
	resized.connect(_shape)
	_shape()


func _shape() -> void:
	var cut: ShaderMaterial = material
	cut.set_shader_parameter("box", size)
	cut.set_shader_parameter("corner", size.x / 2.0 if round_top < 0.0 else round_top)
	cut.set_shader_parameter("foot", round_foot)
	queue_redraw()


## Greyed and dimmed, for somebody who is away.
func away(yes := true) -> void:
	var cut: ShaderMaterial = material
	cut.set_shader_parameter("gray", 1.0 if yes else 0.0)
	cut.set_shader_parameter("bright", 0.6 if yes else 1.0)


## A hero large: their face `down` the doorway, the picture `zoom` doorways high.
func hero(key: String, zoom: float, down: float) -> void:
	var what := "h:%s:%.2f:%.2f:%s" % [key, zoom, down, size]
	if what == _what:
		return
	_what = what
	_letter = ""
	var path := "res://ui/art/%s.webp" % key
	_picture = Look.picture(path) if key in FACE else null
	if _picture:
		var whole := _picture.get_size()
		var k := whole.y / (size.y * zoom) # picture pixels to one of the screen
		var seen := size * k
		var face: Vector2 = FACE[key] * whole
		var at := Vector2(face.x - seen.x / 2.0, maxf(0.0, face.y - seen.y * down))
		_from = Rect2(at.clamp(Vector2.ZERO, (whole - seen).max(Vector2.ZERO)), seen)
	queue_redraw()


## A hero small, from their icon.
func small(key: String) -> void:
	var path := "res://ui/art/icon-%s.webp" % key
	_show("i:" + key, Look.picture(path) if ResourceLoader.exists(path) else null, "")


## A friend: their picture's file, or else the first letter of their name.
func friend(path: String, called: String) -> void:
	if path != "" and not _files.has(path):
		var made: Texture2D = null
		if path.begins_with("res://"):
			made = load(path)
		else:
			var image := Image.new()
			if FileAccess.file_exists(path) and image.load(path) == OK:
				image.generate_mipmaps()
				made = ImageTexture.create_from_image(image)
		_files[path] = made
	_show("f:%s:%s" % [path, called], _files.get(path), called.left(1).to_upper())


func _show(what: String, picture: Texture2D, letter: String) -> void:
	if what + str(size) == _what:
		return
	_what = what + str(size)
	_picture = picture
	_letter = "" if picture else letter
	if picture: # covering the box, the middle of the picture in its middle
		var whole := picture.get_size()
		var k := minf(whole.x / size.x, whole.y / size.y)
		_from = Rect2((whole - size * k) / 2.0, size * k)
	queue_redraw()


func _draw() -> void:
	if _picture:
		draw_texture_rect_region(_picture, Rect2(Vector2.ZERO, size), _from)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
	if _letter:
		Shape.text(self, Vector2((size.x - covered) / 2.0, size.y * 0.68), _letter, roundi(size.x * 0.46), Look.BONE, 900, 0)
