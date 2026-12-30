extends Node
## A whole match of ten bots, seen and heard through the eyes of one of them, as a film:
##   tests/motion/window.sh 900 <log> --fixed-fps 30 --resolution 1280x720 --write-movie <file.avi> res://tests/look/bot_match.tscn -- --map=ring --hero=bali [--seconds=40] [--level=normal] [--skip=1] [--rounds=1: ends with that round]
## It ends some seconds after the match does, or after --seconds of play. What happens is written down, with the second of the film.

const MAIN := preload("res://main/main.tscn")
const Brain := preload("res://bots/brain.gd")
const Sound := preload("res://ui/sound.gd")

## The match goes by the film's own time, however long a picture takes to draw.
class Whole extends NetworkClocks.SystemClock:
	func get_raw_time() -> float:
		return 1000.0 + Engine.get_physics_frames() / 60.0


class Steps extends NetworkClocks.SteppingClock:
	func get_raw_time() -> float:
		return 1000.0 + Engine.get_physics_frames() / 60.0


var main: Node3D
var opts := {"map": "ring", "hero": "bali", "seconds": "1500", "level": "normal", "seed": "7"}
var brain: Brain
var _frames := 0
var _fps := 60.0
var _phase := -1
var _lives := -1
var _kills := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	seed(int(opts.seed))
	_fps = float(opts.get("fps", "30")) # the same as --fixed-fps
	Sound.forced = true
	NetworkTimeSynchronizer._clock = Whole.new()
	NetworkTime._clock = Steps.new()
	main = MAIN.instantiate()
	main.options = {"map": opts.map, "scripted": "1", "name": "You", "hero": opts.hero, "bots": opts.level}
	Session.local_brain = _think
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.ui.play(8960 + OS.get_process_id() % 10)
	while not Session.local or not Session.server or not main.game.bots:
		await get_tree().process_frame
	main.game.happened.connect(func(e: Dictionary) -> void:
		_say("%s, %s" % [e.type, main.game.state.get("scores", "")])
		if e.type == "match_end":
			_end(14.0))
	_say("starts")
	if opts.has("skip"): # straight to the doors
		main.game.test.skip_vote = true
	while main.game.state.get("phase", -1) != RoundRules.Phase.PLAY:
		await get_tree().process_frame
	_say("doors")
	await get_tree().create_timer(float(opts.seconds)).timeout
	_end(0.0)


func _end(after: float) -> void:
	await get_tree().create_timer(after).timeout
	_say("ends")
	get_tree().quit()


func _say(what: String) -> void:
	print("%.1f %s" % [_frames / _fps, what])


func _process(_dt: float) -> void:
	_frames += 1
	var phase: int = main.game.state.get("phase", -1) if main and main.game else -1
	if phase != _phase:
		_phase = phase
		_say("phase %d" % phase)
		if phase == RoundRules.Phase.RESULT and opts.has("rounds"):
			opts.rounds = str(int(opts.rounds) - 1)
			if opts.rounds == "0":
				_end(5.0)
	var p: Node = Session.local
	if p and p.life != _lives:
		_lives = p.life
		_say("life %d" % _lives)


## The same head as any other bot of its crew, only in the body this machine looks out of.
func _think(p: Node, c: RefCounted) -> void:
	var bots: RefCounted = main.game.bots
	if not brain:
		brain = Brain.new()
		brain.nav = bots.nav
		brain.others = func() -> Array: return Session.players.values()
		brain.rng.seed = int(opts.seed)
	if bots.brains.get(p.id) != brain:
		brain.ken = bots.crews[p.crew].ken
		brain.level = bots.crews[p.crew].level
		brain.goal = p.global_position
		bots.brains[p.id] = brain
	brain.think(p, c)
