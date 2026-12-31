extends "res://tests/motion/own_flow.gd"
## Whether Lejen's pistols stay in his hands before his own eyes: how far each hand is from where it holds its pistol, 120
## times a second, looking about as with a mouse, running, shooting, loading and in All hands.
##   godot --headless --path . --script res://tests/motion/lejen_grip.gd [-- table]

const OFF := 0.0015 # metres
const TURNED := 0.6 # degrees
const PAST := 0.6 # degrees the pistol may swing past its place when he has stopped looking about


func _run() -> void:
	await process_frame
	Kit = load("res://abilities/kit.gd")
	show_all = "table" in OS.get_cmdline_user_args()
	var hero: RefCounted = load("res://heroes/lejen.gd").make()
	hero.ready(0)
	var film := Film.new()
	var chains := _chains(hero)
	var about := func(way: float, up: float) -> Array: return [[0.35, {"spin": 9.0 * way, "pitch": up}], [0.25, {}], [0.3, {"spin": -11.0 * way, "pitch": -up}], [0.5, {}]]
	chains["looking about"] = about.call(1.0, 2.0) + about.call(-1.0, -2.0) + about.call(1.6, 3.0)
	chains["looking about at a run"] = _with(chains["looking about"], {"move": Vector2(0.4, 1)})
	chains["looking about in the walk"] = _with(chains["looking about"], {"shown": 1, "move": Vector2(0, 0.55)})
	chains["looking about in all hands"] = [[0.6, {"slot": Kit.ULTIMATE, "phase": W, "hits": true}]] + _with(chains["looking about"], {"shown": 2})
	for chain: String in chains:
		_holds(chain, chains[chain], hero)
	print("RESULT %s" % ("passed" if failed == 0 else "%d of the chains fail" % failed))
	film.free()
	quit(mini(failed, 1))


func _holds(chain: String, parts: Array, hero: RefCounted) -> void:
	var Grips: GDScript = load("res://heroes/lejen_grips.gd")
	var p := Film.Stub.new()
	p.is_local = true
	p.hero = hero
	p.view = Node3D.new()
	p.add_child(p.view)
	p.view.add_child(p.head)
	p.head.position.y = hero.eye
	root.add_child(p)
	var body: Node3D = load("res://heroes/lejen_body.gd").new()
	body.player = p
	p.view.add_child(body)
	var spin := 0.0
	var pitch := 0.0
	var off := [0.0, 0.0, 0.0]
	var turned := [0.0, 0.0, 0.0]
	var when := [0.0, 0.0, 0.0]
	var bent := 0.0
	var folded := 0.0
	var swung := 0.0
	var past := 0.0
	var side := 0.0
	var sum := 0.0
	var n := 0
	var time := 0.0
	for part: Array in [[LEAD, {}]] + parts:
		var how: Dictionary = part[1]
		for f in roundi(part[0] * HZ):
			spin = move_toward(spin, how.get("spin", 0.0), 90.0 * DT)
			pitch = move_toward(pitch, how.get("pitch", 0.0), 40.0 * DT)
			p.view.rotation.y += spin * DT
			p.head.rotation.x = clampf(p.head.rotation.x + pitch * DT, -1.4, 1.4)
			var want: Vector2 = how.get("move", Vector2.ZERO)
			p.velocity = p.velocity.move_toward(p.view.basis * Vector3(want.x, 0, -want.y) * 7.0, 70.0 * DT)
			var slot: int = how.get("slot", -1)
			p.kit.now = (slot + 1) | int(how.get("phase", 0)) << 3 if slot >= 0 else 0
			p.kit.what = how.get("shown", 0)
			p.track.shown = p.kit.what
			p.reloading = how.has("reload")
			if how.has("shoot") and f == 0:
				p.shot.emit(p.head.global_position, p.head.global_position - p.head.global_basis.z * 20.0)
			body.show_act(slot, how.get("phase", 0), f * DT, DT)
			time += DT
			if time < LEAD:
				continue
			var lag := rad_to_deg(body.own.third._turn.x.y)
			swung = maxf(swung, absf(lag))
			if how.has("spin"):
				side = signf(lag)
			elif chain.begins_with("looking"):
				past = maxf(past, -lag * side)
			for i in 3:
				var arms: RefCounted = body.own.third if i == 2 else body.own.pair
				var rig: RefCounted = arms.rig
				var bone: int = rig.id["handL" if i == 1 else "handR"]
				var gun: Node3D = body.own._gun if i == 2 else body.own._guns[i]
				if not gun.visible or i < 2:
					continue
				# what is drawn: the gun on its bone, the hand on its own
				var g := Transform3D(Basis((rig.bent[rig.id.weapon] as Quaternion)), rig.at[rig.id.weapon])
				var at: Transform3D = g * Grips.hold(2)
				var d: float = (rig.at[bone] - at.origin).length()
				var a := rad_to_deg((rig.bent[bone] as Quaternion).angle_to(at.basis.get_rotation_quaternion()))
				if maxf(d / OFF, a / TURNED) > maxf(off[i] / OFF, turned[i] / TURNED):
					when[i] = time - LEAD
				off[i] = maxf(off[i], d)
				turned[i] = maxf(turned[i], a)
				bent = maxf(bent, absf(arms._rolled[0]))
				folded = maxf(folded, arms.folded[0])
				sum += arms.folded[0]
				n += 1
	var ok: bool = range(3).all(func(i: int) -> bool: return off[i] <= OFF and turned[i] <= TURNED) and past <= PAST
	failed += int(not ok)
	print("  %s  %s: third hand off by %.1f mm, %.1f degrees (at %.2f s), rolled %.2f, wrist bent %.2f, mostly %.2f; swings %.1f, past its place %.1f degrees" % ["ok  " if ok else "FAIL", chain, off[2] * 1000.0, turned[2], when[2], bent, folded, sum / n, swung, past])
	p.free()
