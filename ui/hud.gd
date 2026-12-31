extends Control
## Everything on screen while playing. Short words only, and the middle stays clear.

const Look := preload("res://ui/look.gd")
const Lejen := preload("res://abilities/lejen_state.gd")
const Faces := preload("res://ui/faces.gd")
const Board := preload("res://ui/board.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Ink := preload("res://vfx/ink.gd")
const Binds := preload("res://player/binds.gd")
const Player := preload("res://player/player.gd")
const Kit := preload("res://abilities/kit.gd")
const Ability := preload("res://abilities/ability.gd")
const Worn := preload("res://ui/worn.gd")
const Settings := preload("res://ui/settings.gd")
const Crosshair := preload("res://ui/crosshair.gd")
const DamageNumbers := preload("res://ui/damage_numbers.gd")
const Mending := preload("res://ui/mending.gd")
const Heads := preload("res://ui/heads.gd")
const PingMarks := preload("res://ui/ping_marks.gd")
const Feel := preload("res://ui/feel.gd")

const FEED_SECONDS := 6.0
const NOTE_SECONDS := 2.5
const NEAR := 10.0 # metres from which the cart needs no number: you are there
const GREY := "shader_type canvas_item;
uniform sampler2D behind : hint_screen_texture, filter_linear;
void fragment() {
	vec3 c = texture(behind, SCREEN_UV).rgb;
	COLOR = vec4(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), vec3(0.031, 0.086, 0.102), 0.62), 1.0);
}"

const SEEN := Color("f0fff2") # lamplight, all but white: the edge of the screen while an enemy lamp shows you (green is healing's)
const EAR := Color("c4a8f0") # Koshen's violet
const EARTH := Color("171019")

var game: Node
var board := false ## Scoreboard held open.
var counting := false ## A big number stands where the crosshair is.
var quiet := false ## A menu is open: nothing in the middle.
var camera: Camera3D ## The player's, set by ui.gd.
var cart_at := Vector3.ZERO ## Where the cart is drawn.
var map: Control ## The minimap, hidden with the scores up.
var hush := 0.0 ## Seconds the goal and the cart's mark stay out of the way of the doors' opening.
var mark_top := 320.0 ## The cart's mark stays below this, near the middle.
var cart_mark := Vector2.INF ## Where the cart's mark was drawn last, INF when it was not.
var settings: Settings = Settings.new() ## ui.gd gives the player's own.
var numbers := DamageNumbers.new()
var mending := Mending.new() ## Being healed.
var heads := Heads.new() ## Names and health over people.
var ping_marks := PingMarks.new() ## What the crew points out.

var _feed: Array = [] # [killer id or 0, victim id, names and sides, age]
var _hit := 0.0
var _kill := 0.0
var _pain := 0.0
var _from := Vector3.ZERO # who is shooting at me
var _from_for := 0.0
var _down_for := 0.0
var watch: Node ## Whose shoulder you look over while you are down (main/watch.gd), null for nobody's.
var _killer := {}
var _pains := [] # [hero, health they took] of those who brought me down, the most first
var _note := ""
var _note_color := Look.BONE
var _note_for := 0.0
var _grey := ColorRect.new()
var _refused := 0.0 # seconds left of saying why not
var _refused_seen := -1 # the tick of the last one
var _dull_at := -10 # the same, for a key that only clicks: once a press
var _why := ""
var _words := {} # what a hero says just now: {name, text, color}, only with captions on
var _words_for := 0.0
var _hold := 1 # commands somebody was held for when it began
var _seen_before := false
var _broken := 0.0 # seconds left of "interrupted"
var _stagger := 1 # ticks the stagger under way began with
var _kick := 0.0 # the crosshair's jump at a shot, dying away
var _spread := 0.0 # pixels of 1080p the gun's spread is wide right now
var _frames: Array[float] = [] # seconds each frame of the last second took


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shader := Shader.new()
	shader.code = GREY
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_grey.material = paint
	_grey.mouse_filter = MOUSE_FILTER_IGNORE
	_grey.set_anchors_preset(PRESET_FULL_RECT)
	_grey.show_behind_parent = true
	_grey.hide()
	add_child(_grey)
	heads.show_behind_parent = true
	add_child(heads)
	ping_marks.hud = self
	ping_marks.show_behind_parent = true
	add_child(ping_marks)
	add_child(mending)
	add_child(numbers)
	Session.told.connect(func(what: String, data: Array) -> void:
		if what == "healed":
			_healed(data[0], data[1], data[2])
		elif what == "down":
			_pains = []
			for i in range(1, data.size() - 1, 2):
				var p: Player = Session.players.get(data[i])
				if p:
					_pains.append([Heroes.hero(Heroes.shown(p, game.picks.hero_of(p.id))), data[i + 1]]))


func clear() -> void:
	_feed.clear()
	_hit = 0.0
	_kill = 0.0
	_pain = 0.0
	_from_for = 0.0
	_down_for = 0.0
	_note_for = 0.0
	_words_for = 0.0
	_refused = 0.0
	_refused_seen = -1
	_broken = 0.0
	board = false
	hush = 0.0
	mark_top = 320.0
	_kick = 0.0
	numbers.clear()
	mending.clear()
	heads.clear()


# ---- told by ui.gd

## `healer` gave `friend` this much in the last moment: one of the two is you.
func _healed(healer: int, friend: int, amount: int) -> void:
	var me: Player = Session.local
	var other: Player = Session.players.get(friend if me and healer == me.id else healer)
	if not me or not other:
		return
	if friend == me.id:
		mending.add(healer, Heroes.hero(Heroes.shown(other, game.picks.hero_of(healer))), amount)
	elif amount > 0 and settings.damage_numbers:
		numbers.add(other, amount, true)


## A hero speaks, for those who read it.
func say(p: Player, foe: bool, text: String) -> void:
	_words = {"name": Heroes.hero(Heroes.shown(p, game.picks.hero_of(p.id))).title.to_upper(), "text": text, "color": Look.pale(Look.side(not foe))}
	_words_for = 1.6 + text.length() * 0.055


func did(moment: int) -> void:
	if moment == Ability.Moment.BREAK and Session.local and Session.local.alive:
		_broken = 1.2

func hit_landed() -> void:
	_hit = 0.14


## The weapon went off.
func kick() -> void:
	_kick = 1.0


func hurt() -> void:
	_pain = 0.4


func shot_from(at: Vector3) -> void:
	_from = at
	_from_for = 0.9


## The seconds left until you are back, from the shared clock.
func back_in(seconds: float) -> void:
	_down_for = seconds


## Seconds until you are back.
func back_seconds() -> float:
	return _down_for


func died(victim: int, killer: int) -> void:
	var me: Player = Session.local
	if not me:
		return
	var v := _who(victim)
	var k := _who(killer) if killer != victim else {}
	if v:
		_feed.append([k, v, 0.0])
		if _feed.size() > 5:
			_feed.pop_front()
	if victim == me.id:
		_down_for = game.practice.GONE_FOR / 60.0 if game.practice else Tuning.RESPAWN_TIME
		_killer = k
		_pains = [] # told in the same moment, see _ready()
	elif killer == me.id:
		_kill = 0.3


## {name, mine} as it should be written, empty for nobody.
func _who(id: int) -> Dictionary:
	var entry: Dictionary = game.roster.get(id, {})
	var me: Player = Session.local
	if not entry or not me:
		return {}
	return {"name": "You" if id == me.id else entry.name, "mine": entry.crew == me.crew}


func note(text: String, color: Color, seconds := NOTE_SECONDS) -> void:
	_note = text
	_note_color = color
	_note_for = seconds


func _process(dt: float) -> void:
	_hit -= dt
	_kill -= dt
	_pain -= dt
	_from_for -= dt
	_note_for -= dt
	_words_for -= dt
	_down_for -= dt
	_refused -= dt
	_broken -= dt
	hush -= dt
	for entry: Array in _feed:
		entry[2] += dt
	_feed = _feed.filter(func(e: Array) -> bool: return e[2] < FEED_SECONDS)
	var me: Player = Session.local
	if me and me.kit.refused_tick > _refused_seen:
		_refused_seen = me.kit.refused_tick
		_why = me.hero.abilities[me.kit.refused_slot].why_not(me)
		var fresh := _refused <= 0.0 # held down, it says so once
		_refused = 0.6 if _why else 0.0
		if _why and fresh and get_parent().get("sound"):
			get_parent().sound.play("refused")
		var dull: String = me.hero.abilities[me.kit.refused_slot].dull
		if dull and me.kit.refused_tick > _dull_at + 6 and get_parent().get("sound"):
			get_parent().sound.play(dull)
		_dull_at = me.kit.refused_tick
	if me: # heard once as it begins
		var seen: bool = Session.reveals.seen_me()
		var ui := get_parent()
		if seen and not _seen_before and ui.get("sound") and ui.sound.SOUNDS.has("seen_through"):
			ui.sound.play("seen_through")
		_seen_before = seen
		var held: int = me.kit.status[Kit.HELD]
		_hold = maxi(_hold, held) if held > 0 else 1
	if me:
		var silenced: int = me.kit.status[Kit.SILENCE]
		_stagger = maxi(_stagger, silenced) if silenced > 0 else 1
	if me and me.alive:
		_down_for = 0.0
	_kick = maxf(0.0, _kick - dt * 6.0)
	_spread = lerpf(_spread, _spread_of(me), minf(1.0, dt * 18.0)) if me else 0.0
	numbers.camera = camera if is_instance_valid(camera) else null
	numbers.visible = not quiet and not _board_up()
	mending.visible = numbers.visible and me != null and me.alive
	mending.numbers = settings.damage_numbers
	mending.big = settings.hud_size
	heads.camera = numbers.camera
	heads.game = game
	heads.visible = numbers.visible and settings.health_bars and me != null and (me.alive or watch != null)
	ping_marks.visible = numbers.visible and me != null and (me.alive or watch != null)
	_frames.append(dt)
	var sum := 0.0
	for i in range(_frames.size() - 1, -1, -1):
		sum += _frames[i]
		if sum > 1.0:
			_frames = _frames.slice(i)
			break
	_grey.visible = me != null and not me.alive and not watch and not board and _playing()
	if map:
		map.visible = not _board_up() and not game.practice
	queue_redraw()


func _playing() -> bool:
	return game.state.get("phase", -1) == RoundRules.Phase.PLAY


func _board_up() -> bool:
	return board or game.state.get("phase", -1) == RoundRules.Phase.MATCH_END


# ---- the one line that says what to do

## [words, colour] for `crew`, from what that crew knows.
static func objective(state: Dictionary, crew: int) -> Array:
	match state.phase:
		RoundRules.Phase.VOTE:
			return ["VOTE", Look.BONE]
		RoundRules.Phase.PLAY:
			if state.holder < 0:
				if state.capture_crew == 1 - crew and state.capture > 0.0:
					return ["STOP THEM", Look.foe]
				return ["CAPTURE", Look.BONE]
			if state.holder == crew:
				return ["STOP THEM", Look.foe] if state.steal > 0.0 else ["HAUL", Look.BLUE]
			return ["STOP THEM", Look.foe] if state.cart_moving or state.overtime else ["STEAL", Look.AMBER] # no steals in overtime
	return ["", Look.BONE]


# ---- drawing

## What is drawn from here on is HUD-size times as big, about `anchor`: a corner stays in its corner.
func _scaled(anchor: Vector2) -> void:
	var by := settings.hud_size
	draw_set_transform(anchor * (1.0 - by), 0.0, Vector2(by, by))


func _plain() -> void:
	draw_set_transform(Vector2.ZERO)


## Frames a second, the slowest frame of the last second and, on somebody else's server, the ping.
func _counter() -> void:
	if not settings.show_fps or _frames.is_empty():
		return
	var sum := 0.0
	var worst := 0.0
	for dt in _frames:
		sum += dt
		worst = maxf(worst, dt)
	var words := "%d FPS   worst %.1f ms" % [roundi(_frames.size() / maxf(sum, 0.001)), worst * 1000.0]
	var link := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if Session.client and link and link.get_peer(1):
		words += "   ping %d ms" % roundi(link.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	var y := 34.0
	if map and map.visible:
		y = map.position.y + map.size.y * map.scale.y + 30.0
	Look.text(self, Vector2(34, y), words, 20, Look.BONE, -1)


func _draw() -> void:
	cart_mark = Vector2.INF
	var me: Player = Session.local
	var state: Dictionary = game.state
	if not me or state.is_empty():
		return
	var mid := size / 2
	if state.phase == RoundRules.Phase.MATCH_END: # ui/finish.gd covers it
		if board:
			draw_rect(Rect2(Vector2.ZERO, size), Look.TEAL)
			Board.stacked(self, game, me, mid)
		return
	if board and not game.practice:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Look.TEAL, 0.72))
		Board.stacked(self, game, me, mid)
		return
	var top := Vector2(mid.x, 0)
	var top_right := Vector2(size.x, 0)
	var bottom_left := Vector2(0, size.y)
	var bottom_right := size
	var playing: bool = state.phase == RoundRules.Phase.PLAY
	var aiming := not quiet
	var low: bool = me.alive and me.health <= Heroes.max_health(me) / 3
	if me.alive and (_pain > 0 or low):
		_edges(Color(1.0, 0.18, 0.31, maxf(_pain * 1.4, 0.45 if low else 0.0)))
	if me.alive and me.kit.under > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(EARTH, 0.97 if me.kit.under > 4 else 0.5))
	if me.alive and playing and Session.reveals.seen_me(): # somebody sees us through walls
		_edges(Color(SEEN, 0.55))
	if not game.practice or game.practice.shows_match: # no round: no score, clock, goal or feed
		if playing and aiming and me.alive and hush <= 0.0:
			_cart_marker(me, state)
		_scaled(top)
		_top(me, state, mid)
		if not game.practice: # dummies going down is no news
			_scaled(top_right)
			_kill_feed()
	_plain()
	_counter()
	if me.alive:
		if aiming:
			if state.phase != RoundRules.Phase.RESULT and not counting:
				_crosshair(me, mid)
			_scaled(bottom_left)
			_vitals(me)
			_scaled(bottom_right)
			var taken := _kit(me) * settings.hud_size
			_scaled(bottom_left)
			Worn.hud(self, game, me, Worn.WIDE * settings.hud_size > size.x - taken)
			_plain()
			if playing:
				_scaled(mid)
				_status(me, mid)
				_plain()
				if Session.reveals.heard():
					_ear(mid + Vector2(120, 0))
				var own := me.look_node()
				if own and own.has_method("hud"): # what only this hero needs to keep an eye on
					own.hud(self)
	elif aiming and playing:
		if watch:
			_watching(me, mid)
		else:
			_scaled(mid)
			_down(mid)
		_scaled(bottom_right)
		_kit(me)
		_scaled(bottom_left)
		Worn.hud(self, game, me)
		_plain()
	if state.phase == RoundRules.Phase.RESULT:
		_result(me, state, mid)


func _top(me: Player, state: Dictionary, mid: Vector2) -> void:
	Look.score(self, Rect2(mid.x - 172, 14, 86, 78), true, state.scores[me.crew])
	Look.score(self, Rect2(mid.x + 86, 14, 86, 78), false, state.scores[1 - me.crew])
	if not game.practice: # the tutorial's round has no clock
		draw_rect(Rect2(mid.x - 80, 26, 160, 66), Look.PANEL)
		if state.overtime:
			_overtime(me, state, mid.x)
		else:
			var left := ceili(state.time_left)
			var late: bool = state.phase == RoundRules.Phase.PLAY and left <= 30
			Look.plain(self, Vector2(mid.x, 76), "%d:%02d" % [left / 60, left % 60], 48, Look.pale(Look.foe) if late else Look.BONE, 0, "black")
	if state.phase != RoundRules.Phase.PLAY:
		return
	if hush <= 0.0:
		var goal: Array = [_note, _note_color] if _note_for > 0 else objective(state, me.crew)
		var tall := 40 if goal[0].length() > 16 else 46 # a whole line of it stays clear of the track
		Look.wall(self, Vector2(mid.x, 112), goal[0], tall, goal[1], 0, true)
	var under := 204.0
	var holder: int = state.holder
	if holder < 0:
		var crew: int = state.capture_crew
		_bar(Rect2(mid.x - 200, 176, 400, 16), state.capture, Look.side(crew == me.crew))
		Look.cart_chip(self, Vector2(mid.x, 184), 46)
	else:
		_track(me, state, mid.x - 250, 176.0, 500.0)
		if state.steal > 0.0:
			var color := Look.side(holder != me.crew)
			_bar(Rect2(mid.x - 150, 206, 300, 16), state.steal, color)
			Look.num(self, Vector2(mid.x + 164, 224), "%d%%" % roundi(state.steal * 100), 24, Look.pale(color), -1)
			under = 232.0
	# the tunnels are the chasing crew's: yours while you chase, theirs while you haul
	if state.tunnels_open:
		_tunnels(true, mid.x, under)
	elif state.enemy_tunnels_open:
		_tunnels(false, mid.x, under)


## In the clock's place: the word, and how long the holders may still be off the cart. Full while one is at it.
func _overtime(me: Player, state: Dictionary, x: float) -> void:
	Look.plain(self, Vector2(x, 61), "OVERTIME", 27, Look.pale(Look.foe), 0, "black")
	_bar(Rect2(x - 62, 72, 124, 8), state.grace, Look.side(state.holder == me.crew))


func _tunnels(mine: bool, x: float, y: float) -> void:
	var words := "YOUR TUNNELS" if mine else "ENEMY TUNNELS"
	var color := Look.pale(Look.side(mine))
	var wide := Look.width(words, 24, "text", 3) - 3 + 32
	Look.crew_mark(self, mine, Vector2(x - wide / 2.0 + 10, y + 14), 22, color)
	var f := Look.font("text", 3)
	var at := Vector2(x - wide / 2.0 + 32, y + 23)
	draw_string_outline(f, at + Vector2(0, 2), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(Look.TEAL, 0.85))
	draw_string(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)


## Where the cart is between the two bases: your door at the left end, their point at the right.
func _track(me: Player, state: Dictionary, x: float, y: float, wide: float) -> void:
	var mid := x + wide / 2.0
	var at: float = mid + (-wide / 2.0 if state.path_crew == me.crew else wide / 2.0) * state.progress
	var color := Look.side(state.holder == me.crew)
	_bar(Rect2(x, y, wide, 12), 0.0, color)
	draw_rect(Rect2(minf(at, mid), y, absf(at - mid), 12), color)
	draw_rect(Rect2(mid - 2, y - 5, 4, 22), Look.BONE)
	Look.icon(self, "crew", Vector2(x - 14, y + 4), 40, Look.BLUE)
	Look.icon(self, "foe", Vector2(x + wide + 16, y + 6), 40, Look.foe)
	Look.cart_chip(self, Vector2(at, y + 6), 46)


func _bar(at: Rect2, fill: float, color: Color) -> void:
	draw_rect(at.grow(3), Color(Look.TEAL, 0.7))
	draw_rect(at, Look.PANEL)
	draw_rect(Rect2(at.position, Vector2(at.size.x * clampf(fill, 0, 1), at.size.y)), color)


func _kill_feed() -> void:
	var y := 53.0
	for e: Array in _feed:
		var alpha := clampf((FEED_SECONDS - e[2]) * 2.0, 0, 1)
		var x := size.x - 48.0
		var wide := Look.width(e[1].name, 24) + 38.0 + 44.0 + (Look.width(e[0].name, 24) + 38.0 if e[0] else 0.0)
		draw_rect(Rect2(x - wide - 4, y - 28, wide + 20, 38), Color(Look.TEAL, 0.6 * alpha))
		for part: Variant in [e[1], "icon", e[0]]:
			if part is String:
				Look.icon(self, Heroes.SHOT_ICON, Vector2(x - 16, y - 8), 32, Color(Look.BONE, alpha))
				x -= 44
			elif part:
				var color := Color(Look.side(part.mine), alpha)
				x -= Look.text(self, Vector2(x, y), part.name, 24, color, 1) + 8
				Look.crew_mark(self, part.mine, Vector2(x - 9, y - 8), 18, color)
				x -= 30
		y += 44


## How far off the next shot can go, in pixels of a 1080p screen.
func _spread_of(me: Player) -> float:
	if not camera:
		return 0.0
	var degrees := 0.0
	if me.hero.gun:
		degrees = me.hero.gun_spread(me)
	else:
		var weapon: Ability = me.hero.abilities[Kit.WEAPON]
		if weapon and "spread_deg" in weapon:
			degrees = weapon.spread_deg
	return tan(deg_to_rad(degrees)) / tan(deg_to_rad(camera.fov) / 2.0) * 540.0


func _crosshair(me: Player, mid: Vector2) -> void:
	var made := settings.crosshair_of(me.hero.key)
	Crosshair.draw(self, mid, made, _spread + _kick * 7.0)
	if _hit > 0 or _kill > 0:
		Crosshair.draw_hit(self, mid, made, _kill > 0)
	if _from_for > 0:
		var to := _from - me.global_position
		var angle := wrapf(atan2(-to.x, -to.z) - me.look.x, -PI, PI) # left of the view is positive
		var at := -angle - PI / 2
		var wedge := PackedVector2Array()
		for i in 17:
			wedge.append(mid + Vector2.from_angle(at - 0.52 + 1.04 * i / 16.0) * 216)
		for i in 17:
			wedge.append(mid + Vector2.from_angle(at + 0.52 - 1.04 * i / 16.0) * 164)
		var alpha := minf(1.0, _from_for * 1.6)
		draw_colored_polygon(wedge, Color(Look.foe, alpha))
		Look.outline(self, wedge, Color(Look.TEAL, alpha), 4.0)


## How much is left, 0 to 1, of what makes every blow on them worse (Ability.opens), 0 without.
func _open(me: Player) -> float:
	var left := 0.0
	for t in Session.things.all:
		if t.stands(me._tick) and t.ability.opens(t, me, me._tick) > 0.0:
			left = maxf(left, float(t.gone - me._tick) / maxf(1.0, t.gone - t.lands))
	return left


## Staggered, slowed, shut under a bell, cut off, nowhere to put it: said under the middle.
func _status(me: Player, mid: Vector2) -> void:
	var silenced: int = me.kit.status[Kit.SILENCE]
	if silenced > 0 or me.kit.status[Kit.SLOW] > 0:
		Look.wall(self, Vector2(mid.x, mid.y + 150), "STAGGERED" if silenced > 0 else "SLOWED", 46, Look.pale(Look.foe), 0, true)
		if silenced > 0:
			_bar(Rect2(mid.x - 90, mid.y + 208, 180, 10), float(silenced) / _stagger, Look.foe)
	if me.kit.status[Kit.HELD] > 0:
		Look.wall(self, Vector2(mid.x, mid.y + 230), "HELD", 46, Look.pale(Look.foe), 0, true)
		_bar(Rect2(mid.x - 90, mid.y + 288, 180, 10), float(me.kit.status[Kit.HELD]) / _hold, Look.foe)
	var open := _open(me)
	if open > 0.0:
		var y := mid.y + (150.0 if silenced <= 0 and me.kit.status[Kit.SLOW] <= 0 else 230.0 if me.kit.status[Kit.HELD] <= 0 else 310.0)
		Look.wall(self, Vector2(mid.x, y), "TAKING MORE DAMAGE", 36, Look.pale(Look.foe), 0, true)
		_bar(Rect2(mid.x - 90, y + 48, 180, 10), open, Look.foe)
	if _broken > 0.0:
		Look.wall(self, Vector2(mid.x, mid.y + 56), "INTERRUPTED", 36, Color(Look.BONE, minf(1.0, _broken * 3.0)), 0, true)
	elif _refused > 0.0:
		Look.wall(self, Vector2(mid.x, mid.y + 56), _why, 36, Color(Look.BONE, minf(1.0, _refused * 3.0)), 0, true)
	if _words_for > 0.0 and me.alive:
		_caption(Vector2(mid.x, size.y - 190.0))
	var bell = Session.things.over(me.global_position, me._tick)
	if bell:
		var y := size.y - 280.0 # clear of what you own and of a hero's own line
		var seconds := str(ceili((bell.gone - me._tick) / 60.0))
		var wide := Look.wall_width("UNDER THE BELL", 36) + 20 + Look.width(seconds, 40, "black")
		Look.wall(self, Vector2(mid.x - wide / 2.0, y), "UNDER THE BELL", 36, Look.BONE, -1, true)
		Look.num(self, Vector2(mid.x + wide / 2.0, y + 36), seconds, 40, Look.BONE, 1)
		_bar(Rect2(mid.x - 150, y + 58, 300, 14), float(bell.health) / Kit.Mods.whole(bell, bell.ability.health), Look.side(bell.crew == me.crew))


func _caption(at: Vector2) -> void:
	var fade := minf(1.0, _words_for * 4.0)
	var wide := Look.width(_words.name, 24, "text", 3) + 12 + Look.width(_words.text, 26, "text")
	var x := at.x - wide / 2.0
	for part: Array in [[_words.name, Look.font("text", 3), 24, _words.color, Look.width(_words.name, 24, "text", 3) + 12], [_words.text, Look.font("text"), 26, Look.BONE, 0.0]]:
		draw_string_outline(part[1], Vector2(x, at.y + 2), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], 8, Color(Look.TEAL, 0.85 * fade))
		draw_string(part[1], Vector2(x, at.y), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[2], Color(part[3], fade))
		x += part[4]


## Somebody has an ear to the ground: stand still.
func _ear(at: Vector2) -> void:
	draw_circle(at, 28.0, Color(Look.TEAL, 0.85), true, -1.0, true)
	draw_arc(at + Vector2(0, -4), 14.0, deg_to_rad(150), deg_to_rad(400), 24, EAR, 5.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(10.7, 5), at + Vector2(3.5, 13), at + Vector2(1, 18), at + Vector2(-7, 17)]), EAR, 5.0, true)
	draw_arc(at + Vector2(0, -3), 6.0, deg_to_rad(160), deg_to_rad(370), 14, EAR, 3.5, true)


## What is carried, over its key: full, being made (filling up) or out in the world (a ring).
func _pips(pips: PackedFloat32Array, x: float, y: float) -> void:
	for i in pips.size():
		var c := Vector2(x + (i - (pips.size() - 1) / 2.0) * 26.0, y)
		draw_circle(c, 11.0, Color(Look.TEAL, 0.92), true, -1.0, true)
		if pips[i] >= 1.0:
			draw_circle(c, 7.5, Look.BONE, true, -1.0, true)
		elif pips[i] < 0.0:
			draw_arc(c, 6.5, 0, TAU, 24, Look.BLUE, 3.0, true)
		else:
			draw_arc(c, 6.5, -PI / 2, -PI / 2 + TAU * pips[i], 24, Look.FAINT, 4.0, true)


func _vitals(me: Player) -> void:
	var hero := Heroes.hero(Heroes.shown(me, game.picks.hero_of(me.id)))
	var full := Heroes.max_health(me)
	var low := me.health <= full / 3
	var face := Rect2(48, size.y - 180, 112, 140)
	if hero:
		Faces.draw(self, hero, face)
	draw_rect(Rect2(face.position.x, face.end.y, face.size.x, 7), Look.BLUE)
	var wide := Look.num(self, Vector2(184, size.y - 90), str(me.health), 76, Look.pale(Look.RED) if low else Look.BONE, -1)
	var after := 184 + wide + 10 + Look.text(self, Vector2(184 + wide + 10, size.y - 90), "/ %d" % full, 30, Color("c3ccc5"), -1)
	var extra: int = Session.things.extra_health(me, me._tick) # on top of full, lost first
	if extra > 0:
		Look.num(self, Vector2(after + 16, size.y - 90), "+%d" % extra, 44, Ink.MODA, -1)
	var parts := ceili(full / 50.0)
	var each := (430.0 - 5.0 * (parts - 1)) / (full / 50.0)
	for i in parts: # the last is shorter if it stands for less
		var share := minf(1.0, full / 50.0 - i)
		_bar(Rect2(184 + i * (each + 5), size.y - 70, each * share, 30), (me.health - i * 50) / 50.0 / share, Look.RED if low else Look.BONE)
	if extra > 0:
		_bar(Rect2(184 + 430 + 11, size.y - 70, extra / 50.0 * each, 30), 1.0, Ink.MODA)


## Bottom right: the attack, the abilities and the ultimate, and the gun's rounds. Returns how far in from
## the edge it reaches.
func _kit(me: Player) -> float:
	var all := Heroes.abilities(me)
	var ultimate: Array = all.filter(func(a: Dictionary) -> bool: return a.ultimate)
	var rest: Array = all.filter(func(a: Dictionary) -> bool: return not a.ultimate)
	for a: Dictionary in ultimate:
		_ultimate(a, Rect2(size.x - 212, size.y - 212, 140, 164))
	Worn.key(self, Vector2(size.x - 60, size.y - 76), Binds.label("abilities"), 28.0, Color(Look.TEAL, 0.8), Color("c3ccc5")) # what they all do
	if not me.alive:
		return 232.0
	var right := size.x - 232.0 # where the next one ends
	for i in range(rest.size() - 1, -1, -1):
		var attack := i == 0
		var box := Rect2(right - (76 if attack else 100), size.y - (140 if attack else 168), 76 if attack else 100, 92 if attack else 120)
		_door(rest[i], box)
		_pips(rest[i].pips, box.get_center().x, box.position.y - 20)
		if rest[i].count >= 0:
			var at := Vector2(box.end.x - 8, box.position.y + 12)
			draw_circle(at, 18.0, Look.TEAL, true, -1.0, true)
			Look.num(self, at + Vector2(0, 10), str(rest[i].count), 28, Look.BONE, 0)
		right = box.position.x - (22 if i == 1 else 18)
	var ammo := Heroes.ammo(me)
	if ammo and me.hero.endless(me) and not Lejen.all_hands(me.kit): # The walk: it does not run dry
		right -= 8.0 + _endless(Vector2(right - 8.0, size.y - 48))
	elif ammo:
		var x := right - 8.0
		x -= Look.text(self, Vector2(x, size.y - 48), "/ %d" % ammo[1], 30, Color("c3ccc5"), 1) + 8
		x -= Look.num(self, Vector2(x, size.y - 48), str(ammo[0]), 76, Look.pale(Look.RED) if ammo[0] <= ammo[1] / 5 else Look.BONE, 1)
		right = x
	return size.x - right


## In place of the rounds: a loop without an end, as high as their number is wide. `at`: its lower right corner. Returns how wide it is.
func _endless(at: Vector2) -> float:
	const WIDE := 92.0
	var middle := at + Vector2(-WIDE / 2.0 - 4.0, -27.0)
	var line := PackedVector2Array()
	for i in 49:
		var a := i * TAU / 48.0
		line.append(middle + Vector2(cos(a), sin(a) * cos(a) * 1.15) / (1.0 + sin(a) ** 2) * WIDE / 2.0)
	draw_polyline(line, Look.BONE, 11.0, true)
	return WIDE + 14.0


## Ready: lit bone. Waiting: dark, filling, with seconds. In use: blue, draining. Blocked: cracked.
func _door(a: Dictionary, box: Rect2) -> void:
	var shape := Look.arch(box)
	draw_colored_polygon(Look.arch(Rect2(box.position + Vector2(0, 5), box.size)), Color(0, 0, 0, 0.3))
	var ink := Look.TEAL
	match a.state:
		"ready":
			draw_colored_polygon(shape, Look.BONE)
		"wait":
			draw_colored_polygon(shape, Color(Look.TEAL, 0.92))
			Look.arch_fill(self, box, a.fill, Look.FILL)
			ink = Color("5f7a80")
		"use":
			draw_colored_polygon(shape, Color(Look.TEAL, 0.92))
			Look.arch_fill(self, box, a.fill, Look.BLUE)
			Look.outline(self, shape, Look.BONE, 6.0)
		_:
			draw_colored_polygon(shape, Color(Look.TEAL, 0.92))
			ink = Color("5d7378")
	Look.icon(self, a.icon, Vector2(box.get_center().x, box.position.y + box.size.y * 0.2 + box.size.x * 0.28), box.size.x * 0.56, ink)
	if a.left > 0.0:
		var shown := "%.1f" % a.left if a.left < 3.0 else str(ceili(a.left))
		var big := roundi(box.size.x * 0.46)
		Look.num(self, Vector2(box.get_center().x, box.position.y + box.size.y * 0.34 + big * 0.85), shown, big, Look.WHITE, 0)
	if a.state == "blocked":
		var crack := PackedVector2Array()
		for p: Vector2 in [Vector2(100, 14), Vector2(100, 38), Vector2(62, 60), Vector2(68, 66), Vector2(30, 86), Vector2(2, 108),
				Vector2(0, 104), Vector2(24, 80), Vector2(48, 62), Vector2(42, 56)]:
			crack.append(box.position + p / Vector2(100, 120) * box.size)
		draw_colored_polygon(crack, Look.BONE)
	Look.num(self, Vector2(box.get_center().x, box.end.y + 32), a.key, 26, Look.BONE if a.state == "ready" else Color("c3ccc5"), 0)
	if a.has("beside"): # what the other side's on this key still waits
		var at := Vector2(box.end.x - 6, box.position.y + 10)
		draw_circle(at, 17.0, Color(Look.TEAL, 0.95), true, -1.0, true)
		Look.num(self, at + Vector2(0, 9), str(ceili(a.beside)), 24, Color("c3ccc5"), 0)


## A bigger doorway; charge rises like light filling it.
func _ultimate(a: Dictionary, box: Rect2) -> void:
	if a.state == "ready":
		var frame := Rect2(box.position - Vector2(10, 10), box.size + Vector2(20, 18))
		for i in 4:
			Look.outline(self, Look.arch(frame), Color(Look.BONE, 0.09), 26.0 - i * 5.0, false)
		Look.outline(self, Look.arch(frame), Look.BONE, 6.0, false)
	_door(a, box)
	if a.state == "wait" and a.left <= 0.0:
		Look.num(self, Vector2(box.get_center().x, box.position.y + box.size.y * 0.68 + 26), "%d%%" % roundi(a.fill * 100), 30, Look.WHITE, 0)


func _down(mid: Vector2) -> void:
	var own: Node = Session.local.look_node() if Session.local else null
	if own and own.has_method("hud_down") and own.hud_down(self, mid): # this one can get up again
		return
	Look.wall(self, Vector2(mid.x, mid.y - 160), "down", 120, Look.BONE, 0, true)
	Look.num(self, Vector2(mid.x, mid.y + 96), str(ceili(maxf(_down_for, 0.0))), 120, Look.BONE, 0)
	if _killer:
		var color := Look.pale(Look.side(_killer.mine))
		var wide := Look.width(_killer.name, 32) + 36
		var x := mid.x - wide / 2.0
		Look.crew_mark(self, _killer.mine, Vector2(x + 12, mid.y + 150), 24, color)
		Look.text(self, Vector2(x + 36, mid.y + 162), _killer.name, 32, color, -1)
	const EACH := 160.0
	var left := mid.x - EACH * _pains.size() / 2.0
	for pain: Array in _pains:
		if pain[0]:
			Faces.draw(self, pain[0], Rect2(left + 8, mid.y + 188, 44, 55))
		Look.num(self, Vector2(left + 62, mid.y + 230), str(pain[1]), 34, Look.pale(Look.RED), -1)
		left += EACH


## Down, and looking over somebody's shoulder: who it is, how to change that, and the seconds left.
func _watching(me: Player, mid: Vector2) -> void:
	if watch.fresh > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, watch.fresh * watch.fresh * 0.9))
	var who: Player = watch.at
	_scaled(Vector2(mid.x, size.y))
	var y := size.y - 148.0 # clear of the coins and items, however long the name
	var color := Look.pale(Look.side(true))
	var called: String = game.roster.get(who.id, {}).get("name", who.hero.title) if who and is_instance_valid(who) else "The cart"
	var wide := Look.width(called, 34)
	Look.text(self, Vector2(mid.x, y), called, 34, color if who else Look.BONE, 0)
	Look.text(self, Vector2(mid.x - wide / 2.0 - 26, y - 2), "%s  <" % Binds.label(Binds.PLACES[1]), 22, Color(Look.BONE, 0.75), 1)
	Look.text(self, Vector2(mid.x + wide / 2.0 + 26, y - 2), ">  %s" % Binds.label("fire"), 22, Color(Look.BONE, 0.75), -1)
	Look.num(self, Vector2(mid.x, y - 52), str(ceili(maxf(_down_for, 0.0))), 84, Look.BONE, 0)
	_plain()


func _cart_marker(me: Player, state: Dictionary) -> void:
	if not camera or not camera.is_inside_tree():
		return
	var world := cart_at + Vector3(0, 2.7, 0)
	var metres := (watch.camera if watch else me as Node3D).global_position.distance_to(cart_at)
	var local := camera.global_transform.affine_inverse() * world
	var at: Vector2
	var margin := Vector2(66, 90)
	var mid := size / 2
	if local.z < -0.1:
		at = camera.unproject_position(world) - Vector2(0, 45) # above where you aim
		# the camera answers in its viewport's units, the same as this control's
	else: # behind: point to the side it is on
		var d := Vector2(local.x, -local.y)
		if d.length() < 0.01:
			d = Vector2.DOWN
		at = mid + d.normalized() * size.length()
	var beyond := local.z >= -0.1 # out of view: an arrow would do, the number says how far to turn back for
	if at.x < margin.x or at.y < margin.y or at.x > size.x - margin.x or at.y > size.y - margin.y or local.z >= -0.1:
		beyond = true
		var d := at - mid
		var room := mid - margin
		at = mid + d * minf(room.x / maxf(absf(d.x), 0.001), room.y / maxf(absf(d.y), 0.001))
	# clear of the score and the track at the top, the map and the numbers in the corners
	if absf(at.x - mid.x) < 340 and at.y < mark_top:
		at.y = mark_top
	if at.x < 540 and at.y < 250:
		at.y = 250
	if at.y > size.y - 270 and (at.x < 700 or at.x > size.x - 700):
		at.y = size.y - 270
	var alpha := 0.7 if at.distance_to(mid) < 90 else 1.0 # thinner near your aim
	var holder: int = state.holder
	if holder >= 0:
		Look.crew_mark(self, holder == me.crew, at + Vector2(0, -46), 28, Color(Look.side(holder == me.crew), alpha))
	Look.cart_chip(self, at, 58, alpha)
	cart_mark = at
	if beyond or metres >= NEAR and alpha == 1.0: # beside it, and never where you aim
		var left := at.x > size.x - 200.0
		Look.num(self, at + Vector2(-38 if left else 38, 9), "%d m" % roundi(metres), 26, Color(Look.AMBER.lerp(Look.WHITE, 0.25), alpha), 1 if left else -1)


func _edges(color: Color) -> void:
	if Feel.calm: # a dim frame, no flare
		color.a = minf(color.a, 0.22)
	var clear := Color(color, 0.0)
	var d := 160.0
	var w := size.x
	var h := size.y
	for quad: Array in [[Vector2(0, 0), Vector2(w, 0), Vector2(w - d, d), Vector2(d, d)],
			[Vector2(0, h), Vector2(w, h), Vector2(w - d, h - d), Vector2(d, h - d)],
			[Vector2(0, 0), Vector2(0, h), Vector2(d, h - d), Vector2(d, d)],
			[Vector2(w, 0), Vector2(w, h), Vector2(w - d, h - d), Vector2(w - d, d)]]:
		draw_polygon(PackedVector2Array(quad), PackedColorArray([color, color, clear, clear]))


func _result(me: Player, state: Dictionary, mid: Vector2) -> void:
	var result: Dictionary = state.result
	if result.is_empty():
		return
	draw_rect(Rect2(0, mid.y - 280, size.x, 270), Look.PANEL)
	var winner: int = result.winner
	var color := Look.BONE if winner < 0 else Look.side(winner == me.crew)
	var title := "NO CAPTURE"
	if result.reason == "delivered":
		title = "DELIVERED" if winner == me.crew else "LOST THE CART"
	elif result.reason == "captured":
		title = "CAPTURED"
	elif winner >= 0:
		title = "TIME"
	Look.wall(self, Vector2(mid.x, mid.y - 240), title, 110, color, 0)
	if winner >= 0:
		var points := "+%d" % result.points[winner]
		var wide := Look.width(points, 56, "black") + 60
		Look.crew_mark(self, winner == me.crew, Vector2(mid.x - wide / 2.0 + 22, mid.y - 66), 46)
		Look.plain(self, Vector2(mid.x - wide / 2.0 + 60, mid.y - 46), points, 56, color, -1, "black")
