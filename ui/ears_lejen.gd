extends Node
## What Lejen does, made audible, beyond the shots (ui/sound.gd) and the wind-ups that ui/ears.gd hears from everybody:
## his other hands loading the pistol, a kill that fills it at once, and the walk as it begins. His steps in the walk are
## ui/foley.gd's.

const Sound := preload("res://ui/sound.gd")
const Player := preload("res://player/player.gd")
const State := preload("res://abilities/lejen_state.gd")

## [share of the loading, sound]: heroes/lejen_own.gd is seen to do it at these times (FEEDS, and the push at the
## cylinder), each a little early for the slide before the round is home.
const LOADS := [[0.0, "lejen_open"], [0.257, "lejen_round"], [0.507, "lejen_round"], [0.743, "lejen_round"], [0.836, "lejen_shut"]]
const DONE := 0.93 # share of a loading from which it has run its course

var sound: Sound

var _all := {} # slot -> One


## What is remembered of one Lejen.
class One:
	var walks := false
	var loads := false
	var next := 0 # which of LOADS comes now
	var began := 0 # tick
	var takes := 1.0 # ticks
	var ammo := 0
	var alive := false


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	Session.cleared.connect(func() -> void: _all.clear())


func _process(_dt: float) -> void:
	if not Session.local:
		return
	for p: Player in Session.players.values():
		if p.hero.key != "lejen":
			_all.erase(p.slot)
			continue
		var one: One = _all.get(p.slot)
		if not one:
			one = One.new()
			one.ammo = p.ammo
			_all[p.slot] = one
		_walk(p, one)
		if p.is_local:
			_load_own(p, one)
		else:
			_load(p, one)
		one.alive = p.alive


func _say(what: String, p: Player) -> void:
	sound.heard(what, p.view.global_position + Vector3(0, 1.0, 0), 0.0, false, p.slot)


func _walk(p: Player, one: One) -> void:
	var walks := p.alive and State.bits_of(p) & State.WALKS != 0
	if walks and not one.walks:
		_say("lejen_walk", p)
	elif one.walks and not p.alive:
		sound.cut("lejen_walk", p.slot)
	one.walks = walks


## Your own, piece by piece: with a card it goes faster, and it can end at any moment.
func _load_own(p: Player, one: One) -> void:
	var loads := p.alive and p.reload_end >= 0
	if loads and not one.loads:
		one.next = 0
		one.began = p._tick
		one.takes = maxf(1.0, p.reload_end - p._tick)
	var share := (p._tick - one.began) / one.takes
	if loads:
		while one.next < LOADS.size() and share >= LOADS[one.next][0]:
			_say(LOADS[one.next][1], p)
			one.next += 1
	elif one.loads and share < DONE:
		for step: Array in LOADS:
			sound.cut(step[1], p.slot)
	# somebody fell to him. The walk and All hands fill it too, and have sounds of their own
	if p.alive and one.alive and p.ammo > one.ammo and not loads and not (one.loads and share >= DONE) and not State.walking(p.kit) and not State.all_hands(p.kit):
		_say("lejen_filled", p)
	one.loads = loads
	one.ammo = p.ammo


## Somebody else's is one sound: close by it is worth knowing.
func _load(p: Player, one: One) -> void:
	var loads := p.alive and p.is_reloading()
	if loads and not one.loads:
		one.began = Time.get_ticks_msec()
		_say("lejen_load", p)
	elif one.loads and not loads and Time.get_ticks_msec() - one.began < p.hero.gun.reload_ticks / 60.0 * 1000.0 * DONE:
		sound.cut("lejen_load", p.slot)
	one.loads = loads
