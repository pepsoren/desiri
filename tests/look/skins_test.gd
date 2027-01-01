extends Node
## What everybody wears: every combination of outfit and weapon is built from the right files, and nobody's skins are
## seen on anybody else. Headless: tests/look/skins.sh

const MAIN := preload("res://main/main.tscn")
const PLAYER := preload("res://player/player.tscn")
const Film := preload("res://tests/motion/film.gd")
const Skins := preload("res://main/skins.gd")
const Figure := preload("res://desiri_look/figure.gd")
const Heroes := preload("res://heroes/list.gd")
const Link := preload("res://main/heroes_link.gd")
const Kit := preload("res://abilities/kit.gd")
const P := RoundRules.Phase


class Who extends Film.Stub:
	var skins := {"outfit": "", "weapon": ""}


var main: Node3D
var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	passed += int(ok)
	print(("  ok    " if ok else "  FAIL  ") + what)


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return what.call()


func _ready() -> void:
	get_tree().create_timer(100).timeout.connect(func() -> void: get_tree().quit(1))
	_files()
	_bodies()
	await _player()
	main = MAIN.instantiate()
	main.name = "Main"
	main.options = {"map": "city", "scripted": "1", "no-pick": "1", "name": "You", "hero": "merjensy"}
	get_tree().root.add_child.call_deferred(main)
	await main.stood
	await _menu()
	await _yard()
	await _match()
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(int(failed > 0))


func _files() -> void:
	var gun := "res://art/ines_gun.glb"
	var both := {"outfit": "winter", "weapon": "winter"}
	check(Skins.file(gun, "weapon", both) == "res://art/ines_winter_gun.glb" and Skins.file(gun, "weapon", {"outfit": "winter", "weapon": ""}) == gun, "the rifle goes by the weapon's skin alone")
	for bad: Variant in ["nope", "white", "rain", "../winter", "winter_gun", "WINTER", "winter".repeat(100000), 7, null, ["winter"]]:
		check(Skins.file(gun, "weapon", {"weapon": bad}) == gun, "no such skin of hers: %s" % str(bad).left(20))
	var rain := {"outfit": "", "weapon": "rain"}
	for part: String in ["pod", "seed"]:
		check(Skins.file("res://art/sella_%s.glb" % part, "weapon", rain) == "res://art/sella_rain_%s.glb" % part and Skins.file("res://art/sella_%s.glb" % part, "weapon", {"outfit": "rain", "weapon": ""}) == "res://art/sella_%s.glb" % part, "her %s goes by the weapon's skin alone" % part)
	var needs := Skins.scenes("sella", rain)
	check(needs.has("res://art/sella_rain_pod.glb") and needs.has("res://art/sella_rain_seed.glb"), "and both are read in beforehand")
	check(Skins.file("res://art/korda_torn_rigged.glb", "outfit", both) == "res://art/korda_torn_rigged.glb", "nor somebody else's")
	check(Skins.scenes("merjensy", {"outfit": "", "weapon": "white"}).has("res://art/merjensy_white_lamp.glb") and Skins.scenes("ines", both).size() == 3, "what has to be read in beforehand")
	check(Skins.scenes("ines", {}).is_empty() and Skins.scenes("ines", {"outfit": "", "weapon": "white"}).is_empty() and Skins.scenes("", both).is_empty(), "and nothing for nobody")


func _who(key: String, outfit: String, weapon: String, own: bool) -> Node3D:
	var who := Who.new()
	who.hero = load("res://heroes/%s.gd" % key).make()
	who.is_local = own
	who.skins = {"outfit": outfit, "weapon": weapon}
	who.view = Node3D.new()
	who.add_child(who.view)
	who.view.add_child(who.head)
	who.head.position.y = who.hero.eye
	add_child(who)
	var body: Node3D = load("res://heroes/%s.gd" % ("bali_own" if key == "bali" and own else key + "_body")).new()
	body.player = who
	who.view.add_child(body)
	return body


static func _named(hero: String, skin: String, part: String) -> String:
	return "res://art/%s_%s.glb" % [hero + ("_" + skin if skin else ""), part]


func _bodies() -> void:
	for key: String in Skins.ALL:
		for outfit: Array in [["", ""]] + Skins.of(key, "outfit"):
			for weapon: Array in [["", ""]] + Skins.of(key, "weapon"):
				var label := "%s in %s with %s" % [key, outfit[0] if outfit[0] else "her own", weapon[0] if weapon[0] else "her own"]
				for own: bool in [false, true]:
					var body := _who(key, outfit[0], weapon[0], own)
					var figure: Figure = body.figure
					var right := figure.get_child(0).scene_file_path == _named(key, outfit[0], "arms" if own else "rigged")
					if key == "ines":
						right = right and body.gun.scene_file_path == _named(key, weapon[0], "gun")
						right = right and figure._meshes.size() == 2
					if key == "merjensy":
						right = right and body._held.scene_file_path == _named(key, weapon[0], "lamp")
						if not own:
							right = right and _rack(figure, _named(key, outfit[0], "rigged"), _named(key, weapon[0], "rigged"))
					if key == "sella":
						right = right and body.cord.pod.scene_file_path == _named(key, weapon[0], "pod")
						right = right and (not own or body.held.scene_file_path == _named(key, weapon[0], "pod"))
					check(right, label + (", her own view" if own else ""))
					body.player.free()
	for hero: RefCounted in Heroes.all():
		if Skins.ALL.has(hero.key) or not hero.look:
			continue
		for own: bool in [false, true]:
			var body := _who(hero.key, "winter", "white", own) # skins of other heroes
			var files: Array = body.player.find_children("*", "", true, false).map(func(n: Node) -> String: return n.scene_file_path)
			check(files.has(_named(hero.key, "", "arms" if own else "rigged")), "%s as ever%s" % [hero.key, ", own view" if own else ""])
			body.player.free()


## The lanterns on her back are cut out of the one model and the rest of her out of the other, and nothing is lost.
func _rack(figure: Figure, outfit: String, weapon: String) -> bool:
	if outfit == weapon:
		return figure._meshes.size() == 1 and figure._meshes[0].mesh.resource_path.begins_with(outfit)
	var of := {}
	for id: Array in Figure._cuts:
		of[Figure._cuts[id]] = id
	var body: Array = of[figure._meshes[0].mesh]
	var rack: Array = of[figure._meshes[1].mesh]
	var whole := _corners(body[0])
	return figure._meshes.size() == 2 and not body[1] and rack[1] \
			and (body[0] as Mesh).resource_path.begins_with(outfit) and (rack[0] as Mesh).resource_path.begins_with(weapon) \
			and _corners(figure._meshes[0].mesh) + _corners(figure._meshes[1].mesh) == whole \
			and figure._meshes[1].get_node(figure._meshes[1].skeleton) == figure.skeleton \
			and range(figure._meshes[1].skin.get_bind_count()).all(func(i: int) -> bool:
				return figure._meshes[0].skin.get_bind_name(i) == figure._meshes[1].skin.get_bind_name(i) and figure._meshes[0].skin.get_bind_bone(i) == figure._meshes[1].skin.get_bind_bone(i))


static func _corners(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	return n


func _player() -> void:
	var p: CharacterBody3D = PLAYER.instantiate()
	add_child(p)
	await get_tree().process_frame
	var gun: Node3D = p.get_node("View/Head/Gun")
	var none := {"outfit": "", "weapon": ""}
	p.wear("ines", "winter", "winter")
	check(p.skins == none, "nothing of a hero they are not yet")
	p.set_hero(Heroes.find("merjensy"))
	check(p.skins == none, "nor as another one")
	p.set_hero(Heroes.find("ines"))
	check(p.skins == {"outfit": "winter", "weapon": "winter"}, "it is on as soon as the hero is known")
	var plain := gun.visible
	gun.visible = not plain
	p.wear("ines", "winter", "winter")
	check(gun.visible != plain, "the same again builds nothing")
	p.wear("ines", "winter", "no such rifle")
	check(p.skins == {"outfit": "winter", "weapon": ""} and gun.visible == plain, "a change does, and an unknown name is her own rifle")
	p.wear("ines", "winter".repeat(100000), "white")
	check(p.skins == none, "nor does a name as long as a book, or another hero's")
	p.wear("ines", "winter", "")
	p.set_hero(Heroes.find("sella"))
	check(p.skins == none, "another hero starts without")
	p.free()


## The heroes behind the menu stand there in what this machine's player wears.
func _menu() -> void:
	var stage: Node = main.view._stage
	await until(func() -> bool: return main.view._stage != null and main.view._stage.coming() == 0, 8.0)
	stage = main.view._stage
	for name: String in ["ines/outfit/winter", "merjensy/weapon/white"]:
		main.game.locker.won[name] = true
	main.game.locker.wear("ines", "outfit", "winter")
	main.game.locker.wear("merjensy", "weapon", "white")
	check(not main.game.locker.wear("merjensy", "outfit", "white"), "what is not won is not worn")
	stage.open(MapData.key, ["ines", "merjensy"] as Array[String])
	await until(func() -> bool: return stage.coming() == 0, 8.0)
	var look := func() -> Dictionary:
		var out := {}
		for one: Dictionary in stage._here:
			if not one.gone:
				out[one.hero] = one.mate.skins
		return out
	check(look.call() == {"ines": {"outfit": "winter", "weapon": ""}, "merjensy": {"outfit": "", "weapon": "white"}}, "behind the menu stand yours %s" % look.call())
	main.game.locker.wear("ines", "outfit", "")
	await until(func() -> bool: return stage.coming() == 0 and look.call().get("ines", {}) == {"outfit": "", "weapon": ""}, 4.0)
	check(look.call().get("ines", {}) == {"outfit": "", "weapon": ""}, "and they change when you do")
	stage.crew([{"id": 1, "name": "You", "hero": "merjensy", "you": true}, {"id": 2, "name": "Bo", "hero": "ines", "you": false}])
	main.game.locker.wear("ines", "outfit", "winter")
	stage.step(0.1)
	await until(func() -> bool: return stage.coming() == 0, 4.0)


func _yard() -> void:
	main.ui.yard("ines")
	await until(func() -> bool: return main.game.practice != null and Session.local != null, 6.0)
	var me: Node = Session.local
	check(me.hero.key == "ines" and me.skins == {"outfit": "winter", "weapon": ""}, "practising in what you wear")
	main.game.practice.set_hero("merjensy")
	check(me.skins == {"outfit": "", "weapon": "white"}, "as every hero")
	main.game.locker.wear("merjensy", "weapon", "")
	await until(func() -> bool: return me.skins.weapon == "", 1.0)
	check(me.skins.weapon == "", "and at once in something else")
	Session.leave()
	await get_tree().create_timer(0.3).timeout


func _pick(p: Node, hero: String, outfit: String, weapon: String) -> void:
	var rules: RefCounted = main.game.picks.rules
	rules.picks[p.id].merge({"hero": Link.find(hero), "locked": true, "outfit": outfit, "weapon": weapon}, true)
	rules.revision += 1
	Session.set_hero(p, Heroes.find(hero))


func _match() -> void:
	var game: Node = main.game
	main.ui.play(8877, "127.0.0.1")
	await until(func() -> bool: return Session.local != null and not game.state.is_empty() and Session.players.size() == 10, 8.0)
	game.rules.debug_skip_vote()
	await until(func() -> bool: return game.state.phase == P.PLAY and game.picks.view.size() == 10, 4.0)
	var me: Node = Session.local
	var bots: Array = Session.players.values().filter(func(p: Node) -> bool: return p != me)
	for p: Node in bots:
		p.brain = func(_p: Node, _c: RefCounted) -> void: pass
	var foe: Node = bots.filter(func(p: Node) -> bool: return p.crew != me.crew)[0]
	var mate: Node = bots.filter(func(p: Node) -> bool: return p.crew == me.crew)[0]
	_pick(me, "merjensy", "", "white")
	_pick(foe, "merjensy", "white", "")
	_pick(mate, "ines", "winter", "winter")
	await until(func() -> bool: return mate.skins.weapon == "winter", 1.0)
	check(me.skins == {"outfit": "", "weapon": "white"} and foe.skins == {"outfit": "white", "weapon": ""} and mate.skins.outfit == "winter", "each in their own")
	check(bots.all(func(p: Node) -> bool: return p in [foe, mate] or p.skins == {"outfit": "", "weapon": ""}), "and nobody else in any")
	var view: Node = get_tree().get_first_node_in_group("things_view")
	var now: int = NetworkTime.tick
	var mine: RefCounted = Session.things.add(me, Kit.TWO, me.global_position + Vector3(1, 0, 0), now, now + 10, now + 6000, 75)
	var theirs: RefCounted = Session.things.add(foe, Kit.TWO, foe.global_position + Vector3(1, 0, 0), now, now + 10, now + 6000, 75)
	mine.extra = 0
	var lamp := func(t: RefCounted, part: String) -> String: return view._drawn[t][1][part].scene_file_path if view._drawn.has(t) else "none"
	await until(func() -> bool: return view._drawn.has(mine) and view._drawn.has(theirs), 1.0)
	for part: String in ["lantern", "flight"]:
		check(lamp.call(mine, part) == _named("merjensy", "white", "lamp") and lamp.call(theirs, part) == _named("merjensy", "", "lamp"), "a %s is its owner's, and the two do not mix" % part)
	me.alive = false
	me.life += 1
	await get_tree().process_frame
	await get_tree().process_frame
	check(lamp.call(mine, "lantern") == _named("merjensy", "white", "lamp"), "it stays so while she is dead")
	me.alive = true
	_pick(foe, "merjensy", "white", "white")
	await until(func() -> bool: return lamp.call(theirs, "lantern") == _named("merjensy", "white", "lamp"), 1.0)
	check(lamp.call(theirs, "lantern") == _named("merjensy", "white", "lamp"), "one that stood before its owner's skin was known puts it on")
	foe.set_hero(Heroes.find("ines"))
	await get_tree().process_frame
	await get_tree().process_frame
	check(foe.skins == {"outfit": "", "weapon": ""}, "as another hero they wear nothing of hers")
	check(not view._drawn.has(theirs) or lamp.call(theirs, "lantern") == _named("merjensy", "white", "lamp"), "what stands there keeps it")
	await _sellas(me, bots, view)
	var vote: Dictionary = game.picks.view.duplicate()
	vote.erase(mate.id)
	game.picks._apply(vote)
	check(mate.skins.outfit == "winter", "a vote in which nothing is said of them takes nothing off")
	var finish: Node = main.ui._finish
	finish._gather(me)
	var stood := {}
	for i in finish._mates.size():
		stood[finish._crew[i][0]] = finish._mates[i][1].figure.get_child(0).scene_file_path
	check(stood.get(mate.id) == _named("ines", "winter", "rigged") and stood.get(me.id) == _named("merjensy", "", "rigged"), "the winners stand there as they played")
	finish.clear()
	Session.leave()
	await get_tree().create_timer(0.3).timeout


## Two of them on different sides, one with a skin for what she throws: pods in the air and standing, and what she
## hangs under.
func _sellas(me: Node, bots: Array, view: Node) -> void:
	var free := bots.filter(func(p: Node) -> bool: return p.skins == {"outfit": "", "weapon": ""})
	var rainy: Node = free.filter(func(p: Node) -> bool: return p.crew != me.crew)[0]
	var plain: Node = free.filter(func(p: Node) -> bool: return p.crew == me.crew)[0]
	_pick(rainy, "sella", "", "rain")
	_pick(plain, "sella", "rain", "")
	await until(func() -> bool: return rainy.skins.weapon == "rain" and plain.skins.outfit == "rain", 1.0)
	var pod := {rainy: _named("sella", "rain", "pod"), plain: _named("sella", "", "pod")}
	var now: int = NetworkTime.tick
	var stands := {}
	for p: Node in pod:
		stands[p] = Session.things.add(p, Kit.WEAPON, p.global_position + Vector3(2, 0, 0), now, now, now + 6000, 75)
	var file := func(p: Node) -> String: return view._drawn[stands[p]][1].holder.get_child(0).scene_file_path if view._drawn.has(stands[p]) else "none"
	await until(func() -> bool: return file.call(rainy) != "none" and file.call(plain) != "none", 1.0)
	check(pod.keys().all(func(p: Node) -> bool: return file.call(p) == pod[p]), "a pod that stands is as its owner's are")
	var air: Node = view.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://abilities/sella_world.gd"))[0]
	var thrown := func(p: Node, piece: bool) -> bool:
		air._throw([p.slot, now, p.global_position + Vector3(0, 1, 0), Vector3.FORWARD, 10.0, now, 2 if piece else 0])
		return air._pods[-1].slot == p.slot and air._pods[-1].node.scene_file_path == pod[p]
	check(pod.keys().all(func(p: Node) -> bool: return thrown.call(p, false) and thrown.call(p, true)), "and so is one in the air, or a piece of the big one")
	var looks := {} # headless nobody is given one
	for p: Node in pod:
		looks[p] = load(p.hero.look).new()
		looks[p].player = p
		p.view.add_child(looks[p])
		looks[p].set_process(false)
	check(pod.keys().all(func(p: Node) -> bool: return looks[p]._head.get_child(0).scene_file_path == (pod[p] as String).replace("_pod", "_seed")), "and what she hangs under")
	check(looks[rainy]._fork != null and looks[plain]._fork == null, "only a cap has a stem for her hands")
	var hers: Node = looks[rainy]
	var fork: Node3D = hers._fork
	for i in 40:
		hers._seed_head(2, i, 0.05, false, false)
	var rig: RefCounted = hers._body.figure.mover.rig
	var near := [0, 1].all(func(i: int) -> bool:
		var fist: Vector3 = hers._body.figure.global_transform * hers._body._grasp(rig, i, hers._body.GRASP_SEEN)
		return Array(fork._at).any(func(v: Vector3) -> bool: return (fork.global_transform * v).distance_to(fist) < 0.03))
	check(fork.visible and near and fork.global_position.distance_to(hers._head.global_position) < 0.001, "it reaches from the cap into both fists")
	hers._seed_head(8, 41, 0.016, false, false)
	check(not fork.visible and not hers._head.visible, "torn, it is gone with the cap")
	for p: Node in pod:
		looks[p].free()
	rainy.set_hero(Heroes.find("ines"))
	await get_tree().process_frame
	await get_tree().process_frame
	check(file.call(rainy) == pod[rainy], "a pod stays as it is when its owner plays somebody else")
