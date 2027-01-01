extends Node
## The music: what is going on here decides what is played (ui/music_order.gd), and it is mixed so that nothing that
## matters is hidden by it. Only on machines somebody listens at. Everything it goes by is known to this player anyway;
## what counts as a fight is in ui/music_fight.gd.

const Deck := preload("res://ui/music_deck.gd")
const Order := preload("res://ui/music_order.gd")
const Tracks := preload("res://ui/music_tracks.gd")
const Fight := preload("res://ui/music_fight.gd")
const Buses := preload("res://ui/buses.gd")
const Countdown := preload("res://ui/countdown.gd")
const List := preload("res://ui/sound_list.gd")
const Sound := preload("res://ui/sound.gd")
const Settings := preload("res://ui/settings.gd")
const Player := preload("res://player/player.gd")

const CEILING := -1.3 # dB: tails and fills add up
const IN_MENU := -3.0 # dB, with the slider at full
const IN_MATCH := -9.0 # so in a fight it is some 9 dB under what goes on, by a recorded match (tests/sound/music_match.gd)
const DUCK := 0.8 # of what the fight steps back for a voice, this much
const DUCK_MOST := -5.0
const CALL_DUCK := [-3.0, 1.2] # dB and seconds, for the calls: captured, stolen
const HUSH := -14.0 # dB, for what sound.gd asks a hush for
const DUCK_IN := 40.0 # dB a second
const DUCK_OUT := 9.0
const LEVEL_MOVES := 2.5 # dB a second between menu and match
const DIP := -4.5 # dB, under steps
const DIP_BANDS := [[150.0, 400.0], [2000.0, 5000.0]] # Hz: the thud and the scrape of a foot
const DIP_IN := 0.055 # seconds
const DIP_OUT := 0.38
const DIP_LEAST := 0.07 # seconds it stays, when the next eighth note is too close
const STEP_DB := -30.0 # as steps are played: below this hardly one is heard over a match, and the dip must not tell
const DOORS_OFF := 0.06 # seconds the doors may be elsewhere before the music is told
const DOORS_STEADY := 0.25 # seconds their time must have stood still
const STOLEN := 20.0 # seconds a steal keeps it high
const NEAR_HOME := [0.8, 0.72] # share of the cart's way from which it is high, and below which no more
const HIGH_HOLDS := 6.0
const SIGN_EVERY := 0.1 # seconds
const LAST_CAPTURE := 0.35 # of a capture that would win the match
const HEARD := 0.2 # the slider from which on the end of a round is the music's to tell

var game: Node
var sound: Sound
var settings: Settings
var hud: Control
var loading: Control

var enabled := false
var deck: Deck
var fight := Fight.new()
var told := "" ## What the music plays for: "menu", "yard", "pick", "play", "end", or "" for silence.

var _under_logo := false
var _in_match := false # what is on was chosen for this match
var _track_name := ""
var _gain := 0.0 # dB, its own
var _heard := "" # by the thread too: see Tracks.heard
var _low := 0.0 # dB, now: the place's level and the track's own
var _duck := 0.0
var _call_until := 0
var _amp := AudioEffectAmplify.new()
var _bands: Array = [] # [shelf down, shelf up] for each
var _dip_until := 0 # microseconds
var _dipped := 0.0
var _dip_at := 0
var _signs := 0 # of a fight, that the order knows of
var _sign_wait := 0.0
var _stolen_for := 0.0
var _high_for := 0.0
var _high := false # the order was told of a steal, and not yet that it is over
var _near_home := false
var _doors := 0.0 # seconds by the computer's clock
var _doors_for := 0.0 # and how long that has been so
var _doors_told := 0.0 # by the sound card's: it may lose time, when the machine is busy


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	if not sound.enabled or not (settings.keep or Sound.forced): # a scripted run with a window has none either
		return
	var tracks := Tracks.read(Tracks.FOLDERS + Tracks.extra)
	enabled = not tracks.is_empty()
	set_process(enabled)
	if not enabled:
		return
	_mix()
	deck = Deck.new()
	var before: Array[String] = []
	before.assign(settings.tracks_heard.split(",", false))
	deck.order = Order.new(tracks, before)
	deck.setup("MusicLow", "MusicHigh")
	deck.each = _dip
	add_child(deck)
	var logo := get_tree().root.get_node_or_null("Logo") # it has a sound of its own
	if logo:
		_under_logo = true
		logo.gone.connect(func() -> void: _under_logo = false)
	sound.played.connect(_on_played)
	game.happened.connect(_on_event)
	Session.player_added.connect(_on_player)
	Session.cleared.connect(_forget)


## MusicLow is kick and sub, which never move; the rest makes room for steps in MusicHigh.
func _mix() -> void:
	if AudioServer.get_bus_index("Music") < 0:
		Buses.add("Music", "Master")
	var music := AudioServer.get_bus_index("Music")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING
	AudioServer.add_bus_effect(music, limiter)
	AudioServer.add_bus_effect(music, _amp)
	_low = IN_MENU
	_amp.volume_db = _low
	Buses.add("MusicLow", "Music")
	var high := Buses.add("MusicHigh", "Music")
	for band: Array in DIP_BANDS:
		var pair := []
		for hz: float in band:
			var shelf := AudioEffectHighShelfFilter.new()
			shelf.cutoff_hz = hz
			shelf.gain = 1.0
			AudioServer.add_bus_effect(high, shelf)
			pair.append(shelf)
		_bands.append(pair)


## Whether music tells how a round has ended, instead of the short tune of ui/sound_list.gd: both together are out of tune.
func tells() -> bool:
	return enabled and told != "" and settings.music_volume >= HEARD


## Whether anything is heard of it.
func plays() -> bool:
	return enabled and told != ""


func _forget() -> void:
	fight.forget()
	_in_match = false
	_calm_down()
	_set_high(false)
	_dip_until = 0


func _calm_down() -> void:
	_signs = fight.signs
	_stolen_for = 0.0
	_high_for = 0.0
	_near_home = false


func _process(dt: float) -> void:
	fight.step(dt, hud.heads)
	_stolen_for = maxf(0.0, _stolen_for - dt)
	if _under_logo:
		return
	if settings.music_volume <= 0.0 or settings.volume <= 0.0:
		if told:
			told = ""
			_high = false
			deck.tell(deck.order.stop)
	else:
		_follow(dt)
	_levels(dt)
	if _heard != "" and _heard != settings.tracks_heard:
		settings.tracks_heard = _heard


# ---- what is going on

func _follow(dt: float) -> void:
	var me: Player = Session.local
	var state: Dictionary = game.state
	var order := deck.order
	if not me or state.is_empty() or loading.up or state.phase in [RoundRules.Phase.PICK, RoundRules.Phase.GATHER]:
		_say("menu", order.menu)
		return
	if game.practice: # the yard and the tutorial: no match is on
		_say("yard", func(now: float) -> void:
			order.loose = true
			order.walk(now))
		return
	match state.phase:
		RoundRules.Phase.VOTE:
			_choosing(state, dt)
		RoundRules.Phase.PLAY:
			if told == "pick" or not told in ["", "play"] and state.time_left > Tuning.PLAY_TIME - 3.0:
				_say("play", order.opened, true)
			else:
				_say("play", order.walk, true) # has come late, or turned the music up
			_playing(state, dt)
		RoundRules.Phase.RESULT:
			if told != "": # not for one who has only come for that
				var won: bool = state.result.get("winner", -1) == me.crew
				_say("end", func(now: float) -> void: order.finish(won, now))
		_:
			_in_match = false
			_say("menu", order.menu)


## Something else begins: `what` tells the order. What was on is over with it, a steal too.
func _say(to: String, what: Callable, in_match := false) -> void:
	if told == to:
		return
	# a track for every round: the one before has had its end
	var fresh := in_match and (not _in_match or to == "pick" and told != "")
	told = to
	fight.forget()
	_calm_down()
	_in_match = _in_match or in_match
	var order := deck.order
	deck.tell(func(now: float) -> void:
		order.loose = false
		if fresh:
			order.new_round()
		what.call(now)
		_note(order))
	_set_high(false)


## The time the doors open is worked out anew every frame. It can stand still while others are loading, and it
## comes closer at once when everybody is ready.
func _choosing(state: Dictionary, dt: float) -> void:
	var left := Countdown.phase_left(state)
	var at := Time.get_ticks_usec() / 1000000.0 + left
	if absf(at - _doors) > DOORS_OFF:
		_doors = at
		_doors_for = 0.0
	_doors_for += dt
	var steady := _doors_for >= DOORS_STEADY
	var there := deck.moment(at * 1000000.0)
	if told == "pick":
		if absf(there - _doors_told) <= DOORS_OFF or not steady and there - _doors_told < 1.0:
			return
	elif not steady and left > 3.0: # what was on goes on
		if told == "":
			_say("menu", deck.order.menu)
		return
	_doors_told = there
	var opens := func(now: float) -> void: deck.order.open_at(deck.moment(at * 1000000.0), now)
	if told == "pick":
		deck.tell(opens)
	else:
		_say("pick", opens, true)


## Every sign of a fight is told, not only the first: how they are spread says whether it is one.
func _playing(state: Dictionary, dt: float) -> void:
	_high_for = HIGH_HOLDS if _is_high(state) else maxf(0.0, _high_for - dt)
	_set_high(_high_for > 0.0)
	_sign_wait -= dt
	if fight.signs != _signs and _sign_wait <= 0.0:
		_signs = fight.signs
		_sign_wait = SIGN_EVERY
		deck.tell(deck.order.sign)


## Whatever ends a steal ends it here, so that the order always hears of both.
func _set_high(on: bool) -> void:
	if on == _high:
		return
	_high = on
	deck.tell(deck.order.steal if on else deck.order.safe)


## A steal, the last stretch, overtime, or a capture that would win the match. All of it is on everybody's screen.
func _is_high(state: Dictionary) -> bool:
	if state.overtime or _stolen_for > 0.0:
		return true
	if state.holder < 0:
		return state.capture_crew >= 0 and state.capture > LAST_CAPTURE and state.scores[state.capture_crew] + Tuning.POINTS_CAPTURED >= Tuning.SCORE_TO_WIN
	_near_home = state.holder == state.path_crew and state.progress >= NEAR_HOME[int(_near_home)]
	return _near_home and (state.cart_moving or state.steal > 0.0 or state.at_cart != 0)


func _on_event(e: Dictionary) -> void:
	if e.type == "stolen":
		_stolen_for = STOLEN


func _on_player(p: Player) -> void:
	if p.is_local:
		p.hit_landed.connect(func(_victim: int, _damage: int) -> void: fight.blow("hit"))
		p.hurt.connect(func(_damage: int) -> void: fight.blow("hurt"))


## Which tracks have been heard, for the settings. The thread does it: the order is its.
func _note(order: Order) -> void:
	(func(names: String) -> void: _heard = names).call_deferred(",".join(order.tracks.heard))


# ---- the mix

func _on_played(what: String, who: int, _at: Vector3, db: float, metres: float) -> void:
	if what in List.CALLS:
		_call_until = Time.get_ticks_msec() + int(CALL_DUCK[1] * 1000.0)
	if who < 0 or not Session.local or who == Session.local.slot:
		return
	fight.heard(what, who, db, metres)
	if db > STEP_DB and is_step(what):
		var p: Player = Session.by_slot(who)
		if p and p.crew != Session.local.crew:
			_make_way()


static func is_step(what: String) -> bool:
	return what == "jump" or what.begins_with("step_") or what.begins_with("land_") or what.ends_with("_coat") or what.ends_with("_cape")


## An enemy's step is being heard: until the next eighth note.
func _make_way() -> void:
	var wait := deck.next_eighth()
	_dip_until = Time.get_ticks_usec() + int((wait if wait > DIP_LEAST else maxf(DIP_LEAST, wait + deck.eighth())) * 1000000.0)


## By the thread: two shelves for each band, one takes away from its lower end on, the other gives it back.
func _dip() -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _dip_at) / 1000000.0, 0.05)
	_dip_at = now
	var on := now < _dip_until
	var next := move_toward(_dipped, 1.0 if on else 0.0, dt / (DIP_IN if on else DIP_OUT))
	if next == _dipped:
		return
	_dipped = next
	var gain := pow(10.0, DIP * _dipped / 40.0) # Godot squares it
	for pair: Array in _bands:
		pair[0].gain = gain
		pair[1].gain = 1.0 / gain


func _levels(dt: float) -> void:
	var on := deck.on()
	var place := IN_MENU if told in ["menu", ""] else IN_MATCH
	if on:
		_gain = on.track.gain
	if on and on.track.name != _track_name: # its own level, before anything of it is loud
		_track_name = on.track.name
		_low = place + _gain
	_low = move_toward(_low, place + _gain, LEVEL_MOVES * dt)
	var want := maxf(DUCK * sound.talk(), DUCK_MOST)
	if Time.get_ticks_msec() < _call_until:
		want = minf(want, CALL_DUCK[0])
	if sound.hush:
		want = HUSH
	_duck = move_toward(_duck, want, (DUCK_IN if want < _duck else DUCK_OUT) * dt)
	_amp.volume_db = _low + _duck
