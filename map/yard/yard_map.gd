extends "res://map/map.gd"
## The practice yard as a map: the bodies of what map/yard/yard.gd writes down. How it looks is in
## map/yard/look.gd, which a machine that draws calls once; without it the ground is grey.

const Yard := preload("res://map/yard/yard.gd")
const GREY := {"floor": "floor", "wall": "wall", "deck": "raised", "sacks": "cover", "old": "inner", "block": "block"}

var terrain: Yard


func _enter_tree() -> void:
	terrain.space = get_world_3d().direct_space_state


func _ready() -> void:
	var world := _body("World")
	var drawn := DisplayServer.get_name() != "headless"
	var dressed := drawn and ResourceLoader.exists("res://map/yard/look.gd")
	for item in terrain.boxes:
		if dressed:
			_add_collision(world, item.box)
		else:
			_add_box(world, GREY[item.kind], item.box)
	for r in terrain.ramps:
		if dressed:
			var hull := ConvexPolygonShape3D.new()
			hull.points = MapData.ramp_points(r)
			var collision := CollisionShape3D.new()
			collision.shape = hull
			world.add_child(collision)
		else:
			_add_hull(world, "ramp", MapData.ramp_points(r))
	_add_edge()
	if dressed:
		load("res://map/yard/look.gd").dress(self)
	elif drawn:
		_add_sky()


## Unseen, over the walls: whatever is thrown or flung stays inside, shots go on.
func _add_edge() -> void:
	var edge := _body("Fence")
	edge.collision_layer = MapData.FENCE
	var x := Yard.HALF.x
	var z := Yard.HALF.y
	var tall := Yard.SKY - Yard.WALL
	for side: AABB in [AABB(Vector3(-x - 1, Yard.WALL, -z - 1), Vector3(2 * x + 2, tall, 1)), AABB(Vector3(-x - 1, Yard.WALL, z), Vector3(2 * x + 2, tall, 1)),
			AABB(Vector3(-x - 1, Yard.WALL, -z), Vector3(1, tall, 2 * z)), AABB(Vector3(x, Yard.WALL, -z), Vector3(1, tall, 2 * z))]:
		_add_collision(edge, side)


func mark_door(_home_crew: int, _room: int, _door: int) -> void:
	pass
