extends Node
## Autoload "Social": friends, as the pages show them, and what can be asked of them. All of it comes from grapple
## (net/grapple.gd); without an account there `on` is false and nothing of it is shown.

const JoinCode := preload("res://net/join_code.gd")

const FRESH := 15.0 ## Seconds from one look at the friends to the next while they are on the screen,
const STALE := 60.0 ## and while they are not. grapple tells by itself what changes; this is for one that does not.
const ASKED := 60.0 ## Seconds until the same friend can be asked again.
const CODE_PATIENCE := 8.0 ## Seconds an invitation waits for the game's code.
const WORDS := {
	"signed_out": "Signed out", "not_allowed": "Allow invites in grapple", "cannot_invite": "Takes no invites",
	"too_many": "Too many, try later", "unknown": "No such name", "No answer": "No answer",
}
const FAILED := "Did not work"

signal changed ## Any of the below.
signal said(text: String, ok: bool) ## A short word about what was just asked.

var on: bool: ## There is an account.
	get:
		return Grapple.linked and not Grapple.me.is_empty()
var me: Dictionary: ## {id, name, avatar}
	get:
		return Grapple.me
var friends: Array[Dictionary] = [] ## [{id, name, avatar, online, playing, doing, asked}], those who are here first.
var notes: Array[Dictionary] = [] ## [{id, kind, name, avatar}], the newest first.
var can_add: bool:
	get:
		return on and "add" in Grapple.can
var meet: Node ## Where a game gets its code: the autoload "Meet". Tests bring their own.

var _open := false
var _next := 0.0
var _asked := {} # friend's id -> until when they count as asked
var _put_away := {} # note's id -> answered, and not to be seen again unless that goes wrong


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	meet = get_node_or_null("/root/Meet")
	Grapple.welcomed.connect(func() -> void: # also when somebody else is signed in there now
		_next = 0.0
		_sort())
	Grapple.friends_came.connect(_sort)
	Grapple.notes_came.connect(_sort)
	Grapple.closed.connect(func() -> void:
		_asked.clear()
		_put_away.clear()
		_sort())
	Grapple.invited.connect(_invited)
	Grapple.answered.connect(_answered)
	Grapple.added.connect(func(ok: bool, error: String) -> void: said.emit("Sent" if ok else _word(error), ok))


## The list is on the screen: it is kept fresh.
func open(yes: bool) -> void:
	if yes and not _open:
		_next = 0.0
	_open = yes


func _process(dt: float) -> void:
	if not on:
		return
	_next -= dt
	if _next <= 0.0:
		_next = FRESH if _open else STALE
		Grapple.ask_friends()
	var now := Time.get_ticks_msec() * 0.001
	var date := Time.get_unix_time_from_system()
	var over := Grapple.notes.any(func(n: Dictionary) -> bool: return n.expires <= date and _shown(n.id))
	for id: String in _asked.keys():
		if now > _asked[id]:
			_asked.erase(id)
			over = true
	if over:
		_sort()


func _shown(id: String) -> bool:
	return notes.any(func(n: Dictionary) -> bool: return n.id == id)


func _sort() -> void:
	friends = []
	notes = []
	if on:
		for one in Grapple.friends:
			if one.id != me.id:
				friends.append(one.merged({"asked": _asked.has(one.id)}))
		friends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var x := _rank(a)
			var y := _rank(b)
			return x < y or x == y and a.name.naturalnocasecmp_to(b.name) < 0)
		var date := Time.get_unix_time_from_system()
		for one in Grapple.notes:
			if not _put_away.has(one.id) and one.expires > date:
				notes.append({"id": one.id, "kind": one.kind, "name": one.from.name, "avatar": one.from.avatar})
		for id: String in _put_away.keys(): # gone over there too
			if not Grapple.notes.any(func(n: Dictionary) -> bool: return n.id == id):
				_put_away.erase(id)
	changed.emit()


static func _rank(who: Dictionary) -> int:
	return 0 if who.playing else 1 if who.online else 2


static func _word(error: String) -> String:
	return WORDS.get(error, FAILED)


# ---- what the player does

## Asks a friend over. In no game yet: a crew begins, and its code goes along as soon as it is there.
func invite(id: String) -> void:
	if not on or not meet or _asked.has(id):
		return
	_mark(id, true)
	if not Session.server and not Session.client:
		if meet.host(false, true) != OK:
			_mark(id, false)
			said.emit(FAILED, false)
			return
	var until := Time.get_ticks_msec() * 0.001 + CODE_PATIENCE
	while meet.invite_code() == "" and (Session.server or Session.client) and Time.get_ticks_msec() * 0.001 < until:
		await get_tree().process_frame
	var code: String = meet.invite_code()
	if code == "" or not Grapple.invite(id, code):
		_mark(id, false)
		if Session.server or Session.client: # they did not just leave
			said.emit("Offline", false)


func _mark(id: String, yes: bool) -> void:
	if yes:
		_asked[id] = Time.get_ticks_msec() * 0.001 + ASKED
	else:
		_asked.erase(id)
	_sort()


func _invited(id: String, ok: bool, error: String) -> void:
	if not ok:
		_mark(id, false)
	said.emit("Sent" if ok else _word(error), ok)


## It is off the list at once, and back if that did not work.
func answer(id: String, yes: bool) -> void:
	if not Grapple.answer(id, yes):
		return
	_put_away[id] = true
	_sort()


func _answered(id: String, ok: bool, error: String) -> void:
	if not ok:
		_put_away.erase(id)
		_sort()
		said.emit(_word(error), false)


func add(called: String) -> void:
	if not Grapple.add(called):
		said.emit(FAILED, false)
