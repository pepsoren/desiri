extends SceneTree
## A hero's body from outside and from their own eyes at moments of what they do:
## tools/window_m.sh 60 <log> --script res://tests/look/body.gd -- <folder> <hero> [own|seen|both] [moment,moment]
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const W := Ability.Phase.WINDUP
const R := Ability.Phase.RECOVER
const A := Ability.Phase.ACTIVE
class Stub extends Node3D:
	signal shot(from: Vector3, to: Vector3)
	var is_local := false
	var friendly := true
	var alive := true
	var grounded := true
	var slot := 0
	var velocity := Vector3.ZERO
	var reloading := false
	var head := Node3D.new()
	var view: Node3D = self
	func is_reloading() -> bool: return reloading
# name, slot, phase, seconds in, pitch in degrees, [what]
const MOMENTS := {
	"ines": [["rest", -1, 0, 0.3, 0], ["fire", -1, 0, 0.04, 0, "shot"], ["reload1", -1, 0, 0.55, 0, "reload"], ["reload2", -1, 0, 1.0, 0, "reload"],
		["recall", Kit.ONE, W, 0.4, 0], ["up", -1, 0, 0.3, 40], ["down", -1, 0, 0.3, -40], ["run", -1, 0, 0.5, 0, "run"], ["strafe", -1, 0, 0.5, 0, "strafe"]],
	"koshen": [["rest", -1, 0, 0.3, 0], ["back", Kit.WEAPON, W, 0.14, 0], ["hit", Kit.WEAPON, R, 0.07, 0], ["lift", Kit.ALT, W, 0.24, 0], ["fling", Kit.ALT, R, 0.09, 0],
		["listen", Kit.ONE, W, 0.6, 0], ["dig", Kit.TWO, W, 0.2, 0], ["raise", Kit.ULTIMATE, W, 0.45, 0], ["slam", Kit.ULTIMATE, W, 0.8, 0], ["up", -1, 0, 0.3, 40], ["down", -1, 0, 0.3, -40], ["run", -1, 0, 0.5, 0, "run"]],
	"merjensy": [["rest", -1, 0, 0.3, 0], ["beam", Kit.WEAPON, A, 0.4, 0], ["burst", Kit.ONE, W, 0.72, 0], ["throw", Kit.TWO, W, 0.15, 0], ["thrown", Kit.TWO, R, 0.1, 0], ["every", Kit.ULTIMATE, W, 0.8, 0],
		["up", -1, 0, 0.3, 40], ["down", -1, 0, 0.3, -40], ["run", -1, 0, 0.5, 0, "run"]],
	"morra": [["rest", -1, 0, 0.3, 0], ["fire", Kit.WEAPON, R, 0.04, 0], ["stake", Kit.ONE, W, 0.4, 0], ["ride", Kit.TWO, W, 0.35, 0], ["hang", Kit.TWO, A, 0.5, 0], ["cloth", Kit.ULTIMATE, W, 1.0, 0],
		["up", -1, 0, 0.3, 40], ["down", -1, 0, 0.3, -40], ["run", -1, 0, 0.5, 0, "run"]],
}
const EYE := {"ines": 1.72, "koshen": 1.52, "merjensy": 2.0, "morra": 1.55}
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	DirAccess.make_dir_recursive_absolute(a[0])
	var key := a[1]
	var view := SubViewport.new()
	view.size = Vector2i(960, 640)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(load("res://map/map.tscn").instantiate())
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.current = true
	var hero: RefCounted = null
	if FileAccess.file_exists("res://heroes/%s.gd" % key):
		hero = load("res://heroes/%s.gd" % key).make()
	for own: bool in ([false, true] if a.size() < 3 or a[2] == "both" else [a[2] == "own"]):
		var p := Stub.new()
		p.is_local = own
		p.head.position.y = hero.eye if hero else EYE[key]
		p.add_child(p.head)
		view.add_child(p)
		var body: Node3D = load("res://heroes/%s_body.gd" % key).new()
		body.player = p
		p.add_child(body)
		for m: Array in MOMENTS[key]:
			var what: String = m[5] if m.size() > 5 else ""
			if own and what in ["strafe"] or a.size() > 3 and not m[0] in a[3].split(","):
				continue
			p.position = Vector3(-66, 0.0, 0)
			p.rotation.y = -PI / 2
			p.head.rotation.x = deg_to_rad(m[4])
			p.reloading = false
			p.velocity = Vector3(7, 0, 0) if what == "run" else Vector3.ZERO
			for lead in 24: # settle
				if what in ["run", "strafe"]:
					p.position += Vector3(0.1, 0, 0) if what == "run" else Vector3(0, 0, 0.1)
				body.show_act(-1, 0, 1.0, 1 / 60.0)
				await process_frame
			if what == "shot":
				p.shot.emit(Vector3.ZERO, Vector3.ZERO)
			p.reloading = what == "reload"
			for f in int(m[3] * 60.0) + 1:
				if what in ["run", "strafe"]:
					p.position += Vector3(0.1, 0, 0) if what == "run" else Vector3(0, 0, 0.1)
				body.show_act(m[1], m[2], f / 60.0, 1 / 60.0)
				await process_frame
			if own:
				camera.fov = 75
				camera.global_transform = p.head.global_transform
			else:
				camera.fov = 40
				camera.look_at_from_position(p.position + Vector3(cos(0.62) * 4.6, 1.7, sin(0.62) * 4.6), p.position + Vector3(0, 1.15, 0))
			await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_jpg(a[0].path_join("%s-%s.jpg" % ["own" if own else "seen", m[0]]), 0.92)
			print("saved ", m[0])
		p.queue_free()
		await process_frame
	quit()
