extends RefCounted
## Which key presses which ability, and what that key is called on screen. Every text that names a key asks
## here, so it is always the player's real one.
##
## An input action is a place on the hand: attack, ability 1, ability 2, ability 3, ultimate. Which kit slot
## each place presses differs per hero; the slots themselves never change.
## Keys are written as "K:<physical keycode>" or "M:<mouse button>". The defaults are project.godot's.
## The pad has a table of its own beside it: "J:<pad button>" or "A:<axis>:<sign>", defaults below. What is
## named on screen is whichever of the two was touched last (player/pad.gd says which).

const Kit := preload("res://abilities/kit.gd")
const Command := preload("res://net/command.gd")

const ATTACK := "fire"
const FIRST := "ability_1" # right click
const SECOND := "ability_2" # Q
const THIRD := "ability_3" # F, only Koshen has one
const ULT := "ultimate" # E
const PLACES: Array[String] = [ATTACK, FIRST, SECOND, THIRD, ULT]

## hero key -> {kit slot: place}. The attack is always WEAPON. Passive slots have no key.
const HEROES := {
	"sunday": {Kit.ONE: FIRST, Kit.TWO: SECOND, Kit.ULTIMATE: ULT},
	"ines": {Kit.ONE: FIRST, Kit.TWO: SECOND, Kit.ULTIMATE: ULT},
	"koshen": {Kit.ALT: FIRST, Kit.TWO: SECOND, Kit.ONE: THIRD, Kit.ULTIMATE: ULT},
	"merjensy": {Kit.TWO: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"morra": {Kit.ONE: FIRST, Kit.TWO: SECOND, Kit.ULTIMATE: ULT},
	"moda": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"reva": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"azza": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"sella": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"korda": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.TWO: SECOND, Kit.ULTIMATE: ULT}, # Q is by the side
	"anka": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"mender": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"bali": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
	"lejen": {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.ULTIMATE: ULT},
}
## A hero not in the table above.
const USUAL := {Kit.ALT: FIRST, Kit.ONE: SECOND, Kit.TWO: THIRD, Kit.ULTIMATE: ULT}

const MOUSE := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_XBUTTON1: "M4",
		MOUSE_BUTTON_XBUTTON2: "M5", MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DN",
		MOUSE_BUTTON_WHEEL_LEFT: "WHEEL L", MOUSE_BUTTON_WHEEL_RIGHT: "WHEEL R"}
const SHORT := {"Escape": "ESC", "Control": "CTRL", "Shift": "SHIFT", "Space": "SPACE", "Tab": "TAB", "Alt": "ALT",
		"CapsLock": "CAPS", "Enter": "ENTER", "Backspace": "BACK", "PageUp": "PG UP", "PageDown": "PG DN", "Delete": "DEL",
		"Insert": "INS", "QuoteLeft": "`", "Minus": "-", "Equal": "=", "BracketLeft": "[", "BracketRight": "]",
		"Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".", "Slash": "/", "BackSlash": "\\"}

## The pad as it comes. Actions with no entry are reached another way: the shop's numbers by moving about the page.
const PAD_DEFAULTS := {
	"move_forward": ["A:1:-1"], "move_back": ["A:1:1"], "move_left": ["A:0:-1"], "move_right": ["A:0:1"],
	"fire": ["A:5:1"], "ability_1": ["A:4:1"], "ability_2": ["J:10"], "ability_3": ["J:9"], "ultimate": ["J:3"],
	"jump": ["J:0"], "reload": ["J:2"], "scoreboard": ["J:4", "J:20"], "pause": ["J:6"], "shop": ["J:12"],
	# D-pad up in play; while a route vote is up it is the vote's
	"ping": ["J:11"],
	"vote_1": ["J:11"], "vote_2": ["J:13"], "vote_3": ["J:14"],
	# one button for both: a match's vote and the practice yard never meet
	"choose": ["J:7"], "practice_panel": ["J:7"], "abilities": ["J:8"],
}
## A trigger is an axis, but it is pressed and let go like a button: player/pad.gd makes this button of it.
const TRIGGER := 100 # plus the axis
const TRIGGERS := [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
## The sticks' axes that can be bound. The right stick turns the view and cannot.
const STICK := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]

## [Xbox, PlayStation]. The single signs are drawn by ui/look.gd.
const PAD_NAMES := {
	JOY_BUTTON_A: ["A", "✕"], JOY_BUTTON_B: ["B", "○"], JOY_BUTTON_X: ["X", "□"], JOY_BUTTON_Y: ["Y", "△"],
	JOY_BUTTON_BACK: ["⧉", "CREATE"], JOY_BUTTON_GUIDE: ["GUIDE", "PS"], JOY_BUTTON_START: ["≡", "≡"],
	JOY_BUTTON_LEFT_STICK: ["L3", "L3"], JOY_BUTTON_RIGHT_STICK: ["R3", "R3"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1"],
	JOY_BUTTON_DPAD_UP: ["↑", "↑"], JOY_BUTTON_DPAD_DOWN: ["↓", "↓"], JOY_BUTTON_DPAD_LEFT: ["←", "←"], JOY_BUTTON_DPAD_RIGHT: ["→", "→"],
	JOY_BUTTON_MISC1: ["MISC", "MIC"], JOY_BUTTON_PADDLE1: ["P1", "P1"], JOY_BUTTON_PADDLE2: ["P2", "P2"],
	JOY_BUTTON_PADDLE3: ["P3", "P3"], JOY_BUTTON_PADDLE4: ["P4", "P4"], JOY_BUTTON_TOUCHPAD: ["PAD", "PAD"],
}
const AXIS_NAMES := {"A:4:1": ["LT", "L2"], "A:5:1": ["RT", "R2"], "A:0:-1": ["L LEFT", "L LEFT"], "A:0:1": ["L RIGHT", "L RIGHT"],
		"A:1:-1": ["L UP", "L UP"], "A:1:1": ["L DOWN", "L DOWN"]}

static var everyone := {} ## action -> [codes]: what the player changed for all heroes
static var own := {} ## hero key -> {action -> [codes]}: what they changed for one hero
static var pad_everyone := {} ## The same two for the pad.
static var pad_own := {}
static var on_pad := false ## The pad was touched last: what is named on screen is its buttons.
static var playstation := false ## And it has PlayStation's names.
static var create := true ## Its button left of the touchpad is called Create, not Share.


# ---- which place presses what

static func table(hero: String) -> Dictionary:
	return HEROES.get(hero, USUAL)


## The action that presses kit slot `slot` of this hero, "" for none.
static func action(hero: String, slot: int) -> String:
	return ATTACK if slot == Kit.WEAPON else str(table(hero).get(slot, ""))


## The kit slot a place presses for this hero, -1 for none.
static func slot_at(hero: String, place: String) -> int:
	if place == ATTACK:
		return Kit.WEAPON
	var slots := table(hero)
	for slot: int in slots:
		if slots[slot] == place:
			return slot
	return -1


## For the keyboard: action -> command bit, without the attack, which it treats on its own.
static func buttons(hero: String) -> Dictionary:
	var out := {}
	var slots := table(hero)
	for slot: int in slots:
		out[slots[slot]] = int(out.get(slots[slot], 0)) | Kit.BUTTONS[slot] # two may share a key, see Ability.keyed()
	return out


## Where a slot stands in a row of them: attack first, ultimate last.
static func order(hero: String, slot: int) -> int:
	var at := PLACES.find(action(hero, slot))
	return at if at >= 0 else PLACES.size() + slot


# ---- what is bound

## Every rebindable action of the project, ui_* left out.
static func actions() -> Array[String]:
	var out: Array[String] = []
	for property: Dictionary in ProjectSettings.get_property_list():
		var name: String = property.name
		if name.begins_with("input/") and not name.begins_with("input/ui_"):
			out.append(name.trim_prefix("input/"))
	return out


static func defaults(name: String) -> Array:
	var out := []
	for event: InputEvent in ProjectSettings.get_setting("input/" + name, {}).get("events", []):
		var written := code(event)
		if written:
			out.append(written)
	return out


## The keys of an action, for one hero or for all.
static func codes(name: String, hero := "") -> Array:
	if hero and own.get(hero, {}).has(name):
		return own[hero][name]
	return everyone[name] if everyone.has(name) else defaults(name)


static func pad_defaults(name: String) -> Array:
	return PAD_DEFAULTS.get(name, []).duplicate()


## The pad's buttons of an action.
static func pad_codes(name: String, hero := "") -> Array:
	if hero and pad_own.get(hero, {}).has(name):
		return pad_own[hero][name]
	return pad_everyone[name] if pad_everyone.has(name) else pad_defaults(name)


## Puts the keys and buttons of `hero` into the engine's input map.
static func apply(hero := "") -> void:
	for name in actions():
		if not InputMap.has_action(name):
			InputMap.add_action(name)
		InputMap.action_erase_events(name)
		for written: String in codes(name, hero) + pad_codes(name, hero):
			# walking by stick is read by player/pad.gd itself: round, not one axis at a time
			if name.begins_with("move_") and written.begins_with("A:") and int(written.get_slice(":", 1)) in STICK:
				continue
			var e := event(written)
			if e:
				InputMap.action_add_event(name, e)


static func code(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		var pressed: int = e.button_index
		if pressed - TRIGGER in TRIGGERS:
			return "A:%d:1" % (pressed - TRIGGER)
		return "J:%d" % pressed if pressed >= 0 and pressed < JOY_BUTTON_SDL_MAX else ""
	if e is InputEventJoypadMotion:
		return "A:%d:%d" % [e.axis, 1 if e.axis_value > 0.0 else -1] if e.axis in STICK else ""
	if e is InputEventKey:
		var key: int = e.physical_keycode if e.physical_keycode else e.keycode
		return "K:%d" % key if key else ""
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_NONE:
		return "M:%d" % e.button_index
	return ""


static func event(written: String) -> InputEvent:
	if written.begins_with("J:") or written.begins_with("A:"):
		return _pad_event(written)
	var number := written.substr(2).to_int()
	if number <= 0:
		return null
	if written.begins_with("K:"):
		var key := InputEventKey.new()
		key.physical_keycode = number as Key
		return key
	if written.begins_with("M:") and MOUSE.has(number):
		var button := InputEventMouseButton.new()
		button.button_index = number as MouseButton
		return button
	return null


static func _pad_event(written: String) -> InputEvent:
	var parts := written.split(":")
	if not parts[1].is_valid_int():
		return null
	var number := int(parts[1])
	if parts[0] == "A":
		if parts.size() != 3 or not (parts[2] == "1" or parts[2] == "-1"):
			return null
		if number in STICK:
			var motion := InputEventJoypadMotion.new()
			motion.device = -1 # whichever pad
			motion.axis = number as JoyAxis
			motion.axis_value = float(parts[2])
			return motion
		if not number in TRIGGERS or parts[2] != "1":
			return null
		number += TRIGGER
	elif parts.size() != 2 or number < 0 or number >= JOY_BUTTON_SDL_MAX:
		return null
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = number as JoyButton
	return button


static func valid(written: Variant) -> bool:
	return written is String and (written.begins_with("K:") or written.begins_with("M:")) and event(written) != null


static func pad_valid(written: Variant) -> bool:
	return written is String and (written.begins_with("J:") or written.begins_with("A:")) and event(written) != null


## A key as it is written on screen: short, in capitals, by the player's own keyboard layout. A pad's
## button by the pad's own names.
static func name_of(written: String) -> String:
	var which := 1 if playstation else 0
	if written.begins_with("A:"):
		return AXIS_NAMES[written][which] if AXIS_NAMES.has(written) else ""
	if written.begins_with("J:"):
		if playstation and not create and written == "J:%d" % JOY_BUTTON_BACK:
			return "SHARE"
		return PAD_NAMES.get(written.substr(2).to_int(), ["?", "?"])[which]
	var number := written.substr(2).to_int()
	if written.begins_with("M:"):
		return MOUSE.get(number, "")
	if DisplayServer.get_name() != "headless":
		var mapped := DisplayServer.keyboard_get_keycode_from_physical(number as Key)
		if mapped != KEY_NONE:
			number = mapped
	var text := OS.get_keycode_string(number as Key)
	return SHORT.get(text, text.to_upper())


## The first key of an action, or the pad's button while the pad is in the hand. "" when nothing is bound.
static func label(name: String, hero := "") -> String:
	if name == "":
		return ""
	var list := pad_codes(name, hero) if on_pad else codes(name, hero)
	return name_of(list[0]) if list else ""


## A button that means the same on every page, for the pages that name it: "A" or "B".
static func pad_name(button: JoyButton) -> String:
	return name_of("J:%d" % button)


## The key that presses kit slot `slot` of this hero.
static func key(hero: String, slot: int) -> String:
	return label(action(hero, slot), hero)
