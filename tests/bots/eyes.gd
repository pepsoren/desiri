extends Node
## Bots at play as somebody in the match sees them: hosts a real match at 1080p, plays along with its crew as the average
## person of person.gd, and saves a picture whenever there is something to see. Needs a window:
##   tools/window_m.sh 100 <log> res://tests/bots/eyes.tscn -- [--hero=ines] [--level=normal] [--cart=0.3] [--out=DIR]

const MAIN := preload("res://main/main.tscn")
const Command := preload("res://net/command.gd")
const Player := preload("res://player/player.gd")
const Brain := preload("res://bots/brain.gd")
const Person := preload("res://tests/bots/person.gd")

const EVERY := 210 # ticks between pictures
const MOST := 26

var args := {hero = "ines", level = "normal", out = "res://screens/bots/"}
var main: Node3D
var screen: SubViewport
var brain: Brain
var person := Person.new()
var saved := 0
var _last := 0
var _busy := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	screen = SubViewport.new()
	screen.size = Vector2i(1920, 1080)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Session._root.reparent(screen)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.options = {"map": "city", "scripted": "1", "name": "You", "hero": args.hero, "bots": args.level}
	screen.add_child(main)
	Session.local_brain = _think
	await get_tree().create_timer(1.5).timeout
	main.ui.play(8761)
	await get_tree().create_timer(1.5).timeout
	main.game.rules.time_left = 1.5
	if args.has("cart"):
		await get_tree().create_timer(14.0).timeout
		main.game.rules.debug_set_cart(0, float(args.cart))


func _think(p: Player, c: Command) -> void:
	c.yaw = p.yaw
	c.pitch = p.pitch
	var game: Node = main.game
	if not game.bots or not p.hero or game.rules.phase != RoundRules.Phase.PLAY:
		return
	if not brain:
		brain = Brain.new()
		brain.nav = game.bots.nav
		brain.others = func() -> Array: return Session.players.values()
		brain.rng.seed = 4
		person.setup(brain, 4)
	brain.ken = game.bots.crews[p.crew].ken
	if c.tick % 20 == 0:
		_follow(p, game)
	person.think(p, c)
	_look(p, c.tick)


## Goes with the mate who has the most company.
func _follow(p: Player, game: Node) -> void:
	var best: Player = null
	var most := -1.0
	for q: Player in Session.players.values():
		if q.crew != p.crew or q == p or not q.alive:
			continue
		var n := -q.global_position.distance_to(p.global_position) * 0.05
		for o: Player in Session.players.values():
			n += float(o.crew == p.crew and o != p and o.alive and o.global_position.distance_to(q.global_position) < 10.0)
		if n > most:
			most = n
			best = q
	if best:
		var back := Vector3(-2.5 if p.crew == 0 else 2.5, 0, 1.5)
		brain.goal = Session.cart.outside(best.global_position + back, 0.6, game.now) if best.global_position.distance_to(p.global_position) > 4.0 else brain.goal
		brain.holding = true
		brain.roam = 1.5
		brain.leash = 7.0


func _look(p: Player, tick: int) -> void:
	if _busy or saved >= MOST or tick - _last < EVERY or not p.alive:
		return
	var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var seen := 0
	var near := 99.0
	for q: Player in Session.players.values():
		if q == p or not q.alive:
			continue
		var to := q.global_position - p.global_position
		if to.length() < 32.0 and ahead.angle_to(Vector3(to.x, 0, to.z)) < 0.7 and brain._sees(p, q):
			seen += 3 if q.crew != p.crew else 1
			near = minf(near, to.length())
	if seen >= 5 or seen >= 3 and near < 18.0:
		_last = tick
		_busy = true
		_save("%02d_%ds_seen%d" % [saved, int(240 - main.game.rules.time_left), seen])


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	screen.get_texture().get_image().save_png(String(args.out).path_join(shot + ".png"))
	print("saved ", shot)
	saved += 1
	_busy = false
	if saved >= MOST:
		get_tree().quit()
