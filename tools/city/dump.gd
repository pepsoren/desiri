extends SceneTree
## The layout of the city as JSON, for tools/city/city.py: godot --headless --path . -s res://tools/city/dump.gd
func _v(p: Vector3) -> Array: return [p.x, p.y, p.z]
func _b(a: AABB) -> Array: return [a.position.x, a.end.x, a.position.y, a.end.y, a.position.z, a.end.z]
func _initialize() -> void:
	var o := {"solids": [], "ramps": [], "hulls": [], "doors": [], "water": [], "barriers": [], "stalls": MapData.STALLS}
	for s in MapData.solid_items(): o.solids.append([s.kind] + _b(s.box))
	for r in MapData.ramps(): o.ramps.append({"box": _b(r.box), "rise": _v(r.rise)})
	for h in MapData.hulls(): o.hulls.append({"kind": h.kind, "points": Array(h.points).map(_v)})
	for d in MapData.doors(): o.doors.append(_b(d.box))
	for w in MapData.water_areas(): o.water.append(_b(w))
	for x in MapData.barriers(): o.barriers.append(_b(x.box))
	DirAccess.make_dir_recursive_absolute("res://build")
	var f := FileAccess.open("res://build/layout.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(o))
	f.close()
	quit()
