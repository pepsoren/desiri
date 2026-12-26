extends Control
## The crosshair as it will look, on a dark ground, a light one and a real picture of the game, at its
## true size. It breathes as it would with spread, and now and then shows the hit mark.

const Look := preload("res://ui/look.gd")
const Crosshair := preload("res://ui/crosshair.gd")

const GROUNDS := [["Dark", Color("0a1417")], ["Light", Color("dfe6e2")], ["Game", null]]
const PICTURE := "res://ui/art/preview.webp"

var crosshair: Dictionary = Crosshair.USUAL
var _time := 0.0


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_time += dt
	queue_redraw()


func _draw() -> void:
	var each := (size.y - 2.0 * 12.0) / 3.0
	var shot := fposmod(_time, 2.4)
	var extra := 14.0 * exp(-shot * 5.0) if shot < 1.0 else 0.0
	for i in 3:
		var box := Rect2(0, i * (each + 12.0), size.x, each)
		var ground: Variant = GROUNDS[i][1]
		if ground == null:
			var picture := Look.picture(PICTURE)
			var scale_by := maxf(box.size.x / picture.get_width(), box.size.y / picture.get_height())
			var region := Rect2((picture.get_size() - box.size / scale_by) / 2.0, box.size / scale_by)
			draw_texture_rect_region(picture, box, region)
		else:
			draw_rect(box, ground)
		var mid := box.get_center()
		Crosshair.draw(self, mid, crosshair, extra)
		if shot > 0.0 and shot < 0.3:
			Crosshair.draw_hit(self, mid, crosshair, fposmod(_time, 7.2) > 4.8)
		var name_on: String = GROUNDS[i][0].to_upper()
		if i == 1:
			Look.plain(self, box.position + Vector2(14, 30), name_on, 18, Look.TEAL) # dark on light
		else:
			Look.text(self, box.position + Vector2(14, 30), name_on, 18, Look.BONE, -1)
