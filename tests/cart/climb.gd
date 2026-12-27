extends "res://tests/cart/cart_test.gd"
## What somebody can walk or hop up who runs into it from the floor: slopes, and corners of two walls.

var body: StaticBody3D

func _init() -> void:
	parts = ["climb"]


func _slab(angle: float, turn: float, at: Vector3, high := 8.0) -> void:
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6, high * 2, 1.0)
	s.shape = b
	# front face leans back from the floor at `angle` from level
	var t := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -(PI / 2 - angle)), at)
	s.transform = t.translated_local(Vector3(0, 0, -0.5))
	body.add_child(s)


func _climb() -> void:
	for hop: bool in [false, true]:
		var best := 0.0
		var easy := INF
		for deg: int in [40, 55, 65, 75, 88]:
			for corner: bool in [false, true]:
				var top := 0.0
				for side: float in [0.0, 0.35, 0.8, 1.2]:
					fresh()
					var o := YARD + Vector3(0, 60, 0)
					if body:
						body.free()
					body = StaticBody3D.new()
					body.collision_layer = 1
					var f := CollisionShape3D.new()
					var fb := BoxShape3D.new()
					fb.size = Vector3(20, 1, 20)
					f.shape = fb
					f.position = o - Vector3(0, 0.5, 0)
					body.add_child(f)
					if corner:
						_slab(deg_to_rad(deg), 0.7, o + Vector3(1.6, 0, -2))
						_slab(deg_to_rad(deg), -0.7, o + Vector3(-1.6, 0, -2))
					else:
						_slab(deg_to_rad(deg), 0.0, o + Vector3(0, 0, -2))
					add_child(body)
					run(2)
					var p := someone(0, o + Vector3(0, 0, 0))
					p.safe_until = 0
					run(5)
					aims[p.id] = p.eye() + Vector3(sin(side), 0, -cos(side)) * 100.0
					for i in 150:
						aims[p.id] = p.eye() + Vector3(sin(side), 0, -cos(side)) * 100.0
						keys[p.id] = Command.FORWARD | (Command.JUMP if hop and i % 25 == 5 else 0)
						run(1)
						top = maxf(top, p.global_position.y - o.y)
					keys[p.id] = 0
				if deg == 40:
					easy = minf(easy, top)
				else:
					best = maxf(best, top)
		check(easy > 4.0, "a slope of 40 degrees is walked up (%.1f m)" % easy)
		if hop:
			check(best < 2.25, "hopping at anything steeper gets nobody higher than a wall jump (%.2f m)" % best)
		else:
			check(best < 0.3, "running at anything steeper gets nobody up (%.2f m)" % best)
