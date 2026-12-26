extends Node3D
## Works out what the game needs to know about a terrain map from its triangles, see tools/hill_bake.sh.
## In order: base and gates, floor cells, tunnel rooms, ways, tables. Everything is made for both halves alike.

const Cells := preload("res://tools/bake/cells.gd")
const Doors := preload("res://tools/bake/doors.gd")
const Ways := preload("res://tools/bake/ways.gd")
const FENCE := 32

var plan := {}
var space: PhysicsDirectSpaceState3D
var _from := Time.get_ticks_msec()


func _ready() -> void:
	var key := "hill"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			key = a.trim_prefix("--map=")
	var folder := Terrain.folder(key)
	plan = JSON.parse_string(FileAccess.get_file_as_string(folder + "plan.json"))
	_body(1, Terrain.triangles(folder + "solid.bin"))
	_body(FENCE, Terrain.triangles(folder + "fence.bin"))
	for i in 2:
		await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	var cells := Cells.new(space, plan)
	var doors := Doors.new(space, plan, cells)
	doors.measure_base()
	say("base")
	cells.find()
	say("%d floor cells" % cells.ys.size())
	cells.connect_all()
	say("%d steps" % cells.steps)
	doors.find_rooms()
	say("rooms")
	var ways := Ways.new(self, cells, doors, plan)
	ways.make()
	say("%d places, %d ways" % [ways.points.size(), ways.links.size() / 3])
	var out := {"base": doors.base, "spawns": doors.spawns, "gates": doors.gates, "rooms": doors.rooms, "grid": cells.packed(),
			"nav": {"points": ways.points, "links": ways.links, "inside": ways.inside, "places": ways.places()}, "walks": ways.walks(), "spots": ways.spots()}
	var file := FileAccess.open_compressed(folder + "baked.bin", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(out)
	file.close()
	print("baked %s: %.0f KB" % [folder + "baked.bin", FileAccess.get_file_as_bytes(folder + "baked.bin").size() / 1024.0])
	get_tree().quit()


func say(what: String) -> void:
	print("%5.1f s  %s" % [(Time.get_ticks_msec() - _from) / 1000.0, what])


func _body(layer: int, points: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(points)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
