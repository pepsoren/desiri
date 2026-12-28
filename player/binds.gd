extends RefCounted
## Which key presses which ability, and what that key is called on screen. Every text that names a key asks
## here, so it is always the player's real one.
##
## An input action is a place on the hand: attack, ability 1, ability 2, ability 3, ultimate. Which kit slot
## each place presses differs per hero; the slots themselves never change.
## Keys are written as "K:<physical keycode>" or "M:<mouse button>". The defaults are project.godot's.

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

static var everyone := {} ## action -> [codes]: what the player changed for all heroes
static var own := {} ## hero key -> {action -> [codes]}: what they changed for one hero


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


## Puts the keys of `hero` into the engine's input map.
static func apply(hero := "") -> void:
	for name in actions():
		if not InputMap.has_action(name):
			InputMap.add_action(name)
		InputMap.action_erase_events(name)
		for written: String in codes(name, hero):
			var e := event(written)
			if e:
				InputMap.action_add_event(name, e)


static func code(e: InputEvent) -> String:
	if e is InputEventKey:
		var key: int = e.physical_keycode if e.physical_keycode else e.keycode
		return "K:%d" % key if key else ""
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_NONE:
		return "M:%d" % e.button_index
	return ""


static func event(written: String) -> InputEvent:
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


static func valid(written: Variant) -> bool:
	return written is String and event(written) != null


## A key as it is written on screen: short, in capitals, by the player's own keyboard layout.
static func name_of(written: String) -> String:
	var number := written.substr(2).to_int()
	if written.begins_with("M:"):
		return MOUSE.get(number, "")
	if DisplayServer.get_name() != "headless":
		var mapped := DisplayServer.keyboard_get_keycode_from_physical(number as Key)
		if mapped != KEY_NONE:
			number = mapped
	var text := OS.get_keycode_string(number as Key)
	return SHORT.get(text, text.to_upper())


## The first key of an action, "" when nothing is bound.
static func label(name: String, hero := "") -> String:
	if name == "":
		return ""
	var list := codes(name, hero)
	return name_of(list[0]) if list else ""


## The key that presses kit slot `slot` of this hero.
static func key(hero: String, slot: int) -> String:
	return label(action(hero, slot), hero)
