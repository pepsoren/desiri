extends Control
## What a hero can do, on one page: picture, health, and every ability with its key, what it does and how long
## it takes to come back. F1 in the match and on the pick page, "abilities" in the pause menu.
## The match goes on behind it, and so do you: only on the pick page does it take the mouse.
##
## The numbers come from the hero itself, before items and cards. In a text {name} is a property or a constant
## of that ability; a time in ticks is shown in seconds.

const Look := preload("res://ui/look.gd")
const Worn := preload("res://ui/worn.gd")
const Heroes := preload("res://main/heroes_link.gd")
const Built := preload("res://heroes/list.gd")
const Hero := preload("res://heroes/hero.gd")
const Ability := preload("res://abilities/ability.gd")
const Binds := preload("res://player/binds.gd")
const Kit := preload("res://abilities/kit.gd")
const Kite := preload("res://abilities/morra_kite.gd")
const Lamp := preload("res://abilities/merjensy_lamp.gd")
const Pod := preload("res://abilities/sella_pod.gd")
const Tape := preload("res://abilities/korda_tape.gd")
const Marks := preload("res://abilities/korda_marks.gd")
const Restart := preload("res://abilities/anka_state.gd")
const Quill := preload("res://abilities/mender_quill.gd")
const Fetch := preload("res://abilities/mender_fetch.gd")
const Vault := preload("res://abilities/bali_vault.gd")
const Throw := preload("res://abilities/bali_throw.gd")
const Spear := preload("res://abilities/bali_state.gd")

const Walk := preload("res://abilities/lejen_walk.gd")

const TIMES := ["windup", "active", "wait", "cost", "stay", "hold", "stagger", "STAKED_TICKS", "HANG", "LIFE", "HEAT_FULL", "LASTS", "CUT", "STAND", "FLOAT", "PLAYS", "WINDOW"]
const GUNS := {"a_wild_one": "_emptied", "all_three": "_three"} # a hero's other ways to fire
const TEXTS := {
	"sunday": {
		Kit.WEAPON: "Swing the clapper on its chain. {damage} damage to everyone in front of you.",
		Kit.ONE: "Stops enemy shots at a {shield} m ring around you for {active} s. Half of what it stops heals you, {MOST} at most.",
		Kit.TWO: "Drop the bell on a spot for {active} s. Nothing gets in or out: save a friend or trap an enemy.",
		Kit.ULTIMATE: "One huge toll. Enemies within {reach} m, even behind walls, are slowed and can't use abilities for {stagger} s."},
	"ines": {
		Kit.WEAPON: "{damage} damage at any distance. A shot that misses stays hanging in the air for {LIFE} s.",
		Kit.ONE: "Your hanging shots fly back to you, through anyone in the way. {damage} damage each.",
		Kit.TWO: "Aim at one of your hanging shots to be pulled to it. You swing on past it the way you look.",
		Kit.ULTIMATE: "Plant your feet and fire {SHOTS} huge blasts, one after the other. {damage} damage each, through everyone in line."},
	"koshen": {
		Kit.WEAPON: "Rip everyone right in front of you. {damage} damage.",
		Kit.ALT: "Throw a lump of stone in an arc. {damage} damage, less from far away.",
		Kit.TWO: "Dig a tunnel to a spot nearby, even behind a wall. Open for {stay} s, to anyone.",
		Kit.ONE: "Stand still and listen. Your crew sees every enemy who moves within {reach} m, through walls.",
		Kit.ULTIMATE: "The ground cracks for {windup} s, then caves in. {damage} damage, and enemies are stuck for {hold} s."},
	"merjensy": {
		Kit.WEAPON: "Hold it on an enemy for {a_second} damage a second. Hold it on your own lamp to make it heal more.",
		Kit.TWO: "Throw a lamp, {COUNT} at most. Friends in its light heal, enemies in it are seen by your crew.",
		Kit.ONE: "Look at one of your lamps to burst it. {damage} damage around it.",
		Kit.ULTIMATE: "For {active} s your lamps reach further and heal more, and your crew sees enemies near them through walls."},
	"morra": {
		Kit.WEAPON: "{DAMAGE} damage. Grows to {CHARGED} the longer your kite has been flying.",
		Kit.MOVE: "Follows you by itself and heals friends under it. Enemies can shoot it down. A low roof folds it.",
		Kit.ONE: "Peg the kite to the ground or the cart. It stays there for {STAKED_TICKS} s while you go elsewhere.",
		Kit.TWO: "Get pulled up to the kite and glide slowly under it for {HANG} s, shooting. Jump to let go. Needs open sky.",
		Kit.ULTIMATE: "The kite opens to its full size for {active} s. Heals more and protects everyone under it. Needs open sky."},
	"moda": {
		Kit.WEAPON: "Spins up, then {SHOTS} shots a second. You walk slowly, and {HEAT_FULL} s of firing overheats it.",
		Kit.ALT: "A wide blast, strong up close. Land most of it and they are pushed back.",
		Kit.ONE: "A {HEALTH} health wall of light for {active} s. Enemy shots stop on it, yours go through, and your hits heal you. Rides the cart.",
		Kit.ULTIMATE: "You and friends within {REACH} m get {EXTRA} extra health and are faster for {LASTS} s."},
	"reva": {
		Kit.WEAPON: "{damage} damage on the way out and again on the way back. Nothing to throw until you catch it.",
		Kit.ALT: "Dash {METRES} m the way you look. A catch on the way brings it back {CUT} s sooner.",
		Kit.ONE: "Run {PERCENT}% faster for {active} s, with quiet steps.",
		Kit.ULTIMATE: "Unseen until you throw, {active} s at most. Close up they see a shimmer. Your first hit after does {PERCENT}% more."},
	"azza": {
		Kit.WEAPON: "A ball of black fire. {DAMAGE} damage, {SPLASH} to others within {BURST} m of the burst. One a second.",
		Kit.ALT: "Frost creeps over a spot you pick and holds for {HOLD} s. Enemies in it are slowed.",
		Kit.ONE: "A slow orb. It takes {DAMAGE} from the first enemy it touches and flies back to heal you {HEAL}.",
		Kit.ULTIMATE: "A great black orb. Press again to burst it. Up to {MIDDLE} damage, then black flames for {BURNS} s."},
	"sella": {
		Kit.WEAPON: "Lob a spore pod. {DIRECT} damage on a person. Elsewhere it sticks, {MOST} at most. Once ripe it pops for {SMALL} when an enemy comes close.",
		Kit.ALT: "All your pods swell and burst for {BIG} each, ripe or not. At most {ALL_MOST} on one enemy.",
		Kit.ONE: "Sling a big pod. It bursts for {DIRECT} damage, {NEAR} close by, and breaks into {PIECES} of your pods.",
		Kit.ULTIMATE: "Float under a seed head for {FLOAT} s while ripe pods rain where you look. {TEAR} damage tears it."},
	"korda": {
		Kit.WEAPON: "Thread: {DAMAGE} damage needles; four in a row tie an enemy, slowed and shown. Lash: {LASH_DAMAGE} up close, and it tears.",
		Kit.ALT: "Turn the tape over. To Lash: shoves enemies off. To Thread: sheds slows and adds {GUARD} health.",
		Kit.ONE: "Thread side. A tape machine plays for {PLAYS} s. Your crew's waits run faster there; enemies are caught once.",
		Kit.TWO: "Lash side. Mark an enemy and an echo stands where they were. Shoot it to hurt them.",
		Kit.ULTIMATE: "A dome for {active} s. Enemies see grey. Inside it your Lash is quicker, ties and never runs out."},
	"anka": {
		Kit.WEAPON: "Slow, wide swings. {DAMAGE} damage to everyone in front of you, double to anything built.",
		Kit.ALT: "Hold to catch their ranged basic attacks from the front, {active} s at most. Half of it heals you. Let go to blast the scrap back out. The fuller, the harder.",
		Kit.ONE: "Run {METRES} m straight ahead with the first enemy you meet. {DAMAGE} damage, {SLAM} more against a wall.",
		Kit.ULTIMATE: "Only just after you die: press within {WINDOW} s. You stand up with {HEALTH} health, a blast of {WIDE} m, and Magnet and Charge ready."},
	"mender": {
		Kit.WEAPON: "Pinto spits in an arc. {DAMAGE} damage to whoever it hits.",
		Kit.ALT: "A friend it sticks in heals {HEALS} a second for {QUILL_S} s, and you half that. Missed, the wait is half.",
		Kit.ONE: "Hop, then Pinto throws you both far, the way you look.",
		Kit.ULTIMATE: "Send Pinto to a spot. The quills hit for {DAMAGE} and enemies take {MORE_PC}% more for {FETCH_S} s. Until it is back you only walk."},
	"bali": {
		Kit.WEAPON: "One straight thrust, {THRUST_REACH} m. {DAMAGE} damage to the first it meets.",
		Kit.ALT: "Fly the way you look, spear first. {DAMAGE} damage to the first you meet, and you stop there.",
		Kit.ONE: "Throw the spear: {DAMAGE} damage, they are pinned and take {SPEAR_PC}% more from you. Fists and kicks for {SPEAR_S} s; press again beside it to pull it out for {OUT}.",
		Kit.ULTIMATE: "Vault up, then dive where you look; attack to dive sooner. {HARM} damage, {NEAR_HARM} within {NEAR} m. Miss and you are stuck a moment."},
	"lejen": {
		Kit.WEAPON: "{mag} slow, heavy shots, {damage} damage each. It loads while the gun stays up, and a kill fills it at once.",
		Kit.ALT: "Fire everything left in the pistol in a second. {a_wild_one} damage a shot, wild, best up close.",
		Kit.ONE: "Walk for {active} s. Nothing slows, holds or pushes you, you take {TAKES_PC}% damage and the pistol never runs dry.",
		Kit.ULTIMATE: "A gun in every hand. {CLICKS} clicks, each fires all three for {all_three} damage. {active} s at most."},
}
## What a text needs from somewhere else than its own ability.
static var _more := {"STAKED_TICKS": Kite.STAKED_TICKS, "COUNT": Lamp.COUNT, "LIFE": 480, "ALL_MOST": Pod.ALL_MOST, "BIG": Pod.BIG, "LASH_DAMAGE": Tape.LASH_DAMAGE, "GUARD": Marks.GUARD_HEALTH, "WINDOW": Restart.WINDOW,
		"QUILL_S": Quill.LASTS, "FETCH_S": Fetch.LASTS, "MORE_PC": Fetch.MORE * 100.0,
		"THRUST_REACH": Spear.THRUST_REACH, "SPEAR_PC": Throw.MORE * 100.0, "SPEAR_S": Spear.LASTS / 60.0,
		"TAKES_PC": Walk.TAKES * 100.0}

var up := false
var index := -1 ## The hero shown.
var pointer := false: ## A click closes it: on the pick page.
	set(yes):
		pointer = yes
		mouse_filter = MOUSE_FILTER_STOP if yes else MOUSE_FILTER_IGNORE

var _page := Control.new() # 1920x1080, centred


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pointer = false
	_page.size = Vector2(1920, 1080)
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	_page.draw.connect(_draw_page)
	add_child(_page)
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_page.position = ((size - _page.size) / 2.0).floor()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		up = false
		accept_event()


## Every frame, from ui.gd. `hero`: whose page it would be, `free`: nothing more important is on the screen.
func mind(hero: int, free: bool, pick: bool) -> void:
	if hero < 0:
		up = false
	visible = up and free
	if not visible:
		return
	pointer = pick
	if index != hero:
		index = hero
	queue_redraw()
	_page.queue_redraw()


## The interface has them in another order.
static func _built(key: String) -> Hero:
	for hero: Hero in Built.all():
		if hero.key == key:
			return hero
	return null


## [{title, icon, key, text, wait, ultimate}] in the order of the keys, a passive after the attack.
static func rows(at: int) -> Array:
	var info := Heroes.hero(at)
	if info.is_empty() or not TEXTS.has(info.key):
		return []
	var hero: Hero = _built(info.key)
	var out: Array = []
	for a: Dictionary in info.abilities:
		out.append(_row(info.key, hero, a.slot, a.title, a.icon))
	if TEXTS[info.key].has(Kit.MOVE):
		out.insert(1, _row(info.key, hero, Kit.MOVE, "Kite", "morra-kite"))
	return out


static func _row(key: String, hero: Hero, slot: int, title: String, icon: String) -> Dictionary:
	var a: Ability = hero.abilities[slot] if slot < hero.abilities.size() else null
	var passive := a != null and a.passive and not (slot == Kit.WEAPON and hero.gun != null) # a gun has its key
	return {"title": title, "icon": icon, "key": "" if passive else Binds.key(key, slot), "text": _fill(TEXTS[key][slot], hero, a),
			"wait": a.wait / 60.0 if a and not passive else 0.0, "ultimate": slot == Kit.ULTIMATE, "passive": passive}


static func _fill(text: String, hero: Hero, a: Ability) -> String:
	var found := {}
	var from: Object = a if a else hero.gun
	for part in text.split("{").slice(1):
		var name := part.get_slice("}", 0)
		var value: Variant = from.get(name) if from else null
		if name == "a_second":
			value = a.get("damage") * 60.0 / (a.active + a.recover)
		elif name in GUNS:
			value = hero.get(GUNS[name]).damage
		elif value == null and a and a.get_script().get_script_constant_map().has(name):
			value = a.get_script().get_script_constant_map()[name]
		elif value == null:
			value = _more.get(name)
		if value == null:
			continue
		found[name] = String.num(value / 60.0 if name in TIMES else float(value), 1).trim_suffix(".0")
	return text.format(found)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.TEAL, 0.9 if pointer else 0.8))


func _draw_page() -> void:
	var info := Heroes.hero(index)
	if info.is_empty():
		return
	var hero: Hero = _built(info.key)
	var list := rows(index)
	var door := Rect2(130, 150, 440, 792)
	Look.portrait(_page, info, door, 1.0)
	Look.outline(_page, Look.arch(door, -4), Look.BONE, 8.0, false)
	var x := 660.0
	Look.wall(_page, Vector2(x, 150), info.title, 76)
	Look.icon(_page, "role-" + info.role, Vector2(x + 13, 268), 26, Look.DIM)
	var after := x + 36 + Look.caps(_page, Vector2(x + 36, 277), Heroes.ROLES[info.role], 25, Look.DIM)
	Look.caps(_page, Vector2(after + 36, 277), "%d health" % hero.health, 25, Look.DIM)
	var ping := Binds.label("ping") # everyone's, whichever the hero
	if ping != "":
		var wide := maxf(32.0, Look.width(ping, 21, "black") + 13.0)
		Look.caps(_page, Vector2(1790 - wide - 14, 277), "Ping", 25, Look.DIM, 1)
		Worn.key(_page, Vector2(1790 - wide, 252), ping, 32.0, Look.FILL, Look.BONE)
	var each := minf(134.0, 640.0 / maxi(list.size(), 1))
	var y := 310.0
	for a: Dictionary in list:
		_draw_row(a, Rect2(x, y, 1130, each - 8))
		y += each
	var close := Binds.pad_name(JOY_BUTTON_B) if Binds.on_pad and pointer else Binds.label("abilities")
	Worn.key(_page, Vector2(1790 - maxf(40.0, Look.width(close, 26, "black") + 16), 150), close, 40.0, Look.FILL, Look.BONE)


func _draw_row(a: Dictionary, box: Rect2) -> void:
	_page.draw_rect(box, Look.LIFT if not a.ultimate else Look.FILL)
	var middle := box.get_center().y
	Look.icon(_page, a.icon, Vector2(box.position.x + 58, middle), 64)
	var x := box.position.x + 118
	var lines := _even(a.text, 25, box.size.x - 118 - 130)
	var top := middle - (34 + lines.size() * 31) / 2.0
	var wide := Look.plain(_page, Vector2(x, top + 26), a.title, 30, Look.BONE, -1, "black")
	if a.key:
		Worn.key(_page, Vector2(x + wide + 16, top), a.key, 32.0)
	else:
		Look.caps(_page, Vector2(x + wide + 16, top + 25), "Always on", 20, Look.DIM)
	for i in lines.size():
		Look.plain(_page, Vector2(x, top + 62 + i * 31), lines[i], 25, Color("cfd3c6"))
	if a.wait > 1.0:
		Look.plain(_page, Vector2(box.end.x - 28, middle + 12), "%d s" % roundi(a.wait), 34, Look.BONE, 1, "black")
	elif a.ultimate:
		Look.caps(_page, Vector2(box.end.x - 28, middle + 8), "Ult", 24, Look.BONE, 1)


static func _wrap(text: String, size_of: int, wide: float, font: Font = null) -> PackedStringArray:
	if not font:
		font = Look.font()
	var out := PackedStringArray([""])
	for word in text.split(" "):
		var more := word if out[-1] == "" else out[-1] + " " + word
		if out[-1] != "" and font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of).x > wide:
			out.append(word)
		else:
			out[-1] = more
	return out


## The same, without one lost word on the last line.
static func _even(text: String, size_of: int, wide: float, font: Font = null) -> PackedStringArray:
	var units := RegEx.create_from_string("(\\d) (s|m)\\b")
	text = units.sub(text, "$1\u00a0$2", true)
	var best := _wrap(text, size_of, wide, font)
	while best.size() > 1:
		wide -= 20.0
		var narrower := _wrap(text, size_of, wide, font)
		if narrower.size() > best.size():
			break
		best = narrower
	return best
