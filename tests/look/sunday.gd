extends SceneTree
## Sunday from outside and from their own eyes at moments of each ability: tools/window_m.sh 50 <log> --script res://tests/look/sunday.gd -- <folder>
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const W := Ability.Phase.WINDUP
const R := Ability.Phase.RECOVER
class Stub extends Node3D:
	var is_local := false
	var friendly := true
	var alive := true
	var grounded := true
	var slot := 0
	var velocity := Vector3.ZERO
	var hero: RefCounted
	var head := Node3D.new()
const MOMENTS := [["rest", -1, 0, 0.0], ["back", Kit.WEAPON, W, 0.12], ["hit", Kit.WEAPON, W, 0.25], ["after", Kit.WEAPON, R, 0.1],
	["ring", Kit.ONE, W, 0.3], ["heave", Kit.TWO, W, 0.3], ["toll", Kit.ULTIMATE, W, 0.9], ["stroke", Kit.ULTIMATE, W, 1.47], ["run", -2, 0, 0.0], ["strafe", -3, 0, 0.0]]
var out := ""
func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run()
func _run() -> void:
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(960, 640)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(load("res://map/map.tscn").instantiate())
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.current = true
	for own: bool in [false, true]:
		var p := Stub.new()
		p.is_local = own
		p.hero = load("res://heroes/sunday.gd").make()
		p.head.position.y = 1.72
		p.add_child(p.head)
		view.add_child(p)
		var look: Node3D = load("res://heroes/sunday_look.gd").new()
		look.player = p
		p.add_child(look)
		look.set_crew(Color("3d8bfd"))
		var now := 1000.0
		for m: Array in MOMENTS:
			if own and m[1] < -1:
				continue
			p.position = Vector3(-66, 0.0, 0)
			p.rotation.y = -PI / 2
			for lead in 24: # settle, then up to the moment
				now += 1
				if m[1] < -1:
					p.position += Vector3(0.1, 0, 0) if m[1] == -2 else Vector3(0, 0, 0.1)
				look.show_act(0, now)
				await process_frame
			if m[1] >= 0:
				var act: int = (m[1] + 1) | m[2] << 3
				for f in int(m[3] * 60.0) + 1:
					look.show_act(act, now + f)
					await process_frame
				now += 200
			if own:
				camera.fov = 75
				camera.global_transform = p.head.global_transform
			else:
				camera.fov = 40
				var turn := 0.5 if m[1] != Kit.ONE and m[1] != Kit.ULTIMATE else 2.2
				camera.look_at_from_position(p.position + Vector3(cos(turn) * 5.6, 1.9, sin(turn) * 5.6), p.position + Vector3(0, 1.25, 0))
			await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_jpg(out.path_join("%s-%s.jpg" % ["own" if own else "seen", m[0]]), 0.92)
			print("saved ", m[0])
		p.queue_free()
		await process_frame
	quit()
