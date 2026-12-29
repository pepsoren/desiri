extends Node
## Autoload "Grapple": the line to grapple, the launcher that started the game. Loopback TCP, one JSON object a line,
## both ways; what is said is in GAMES_CONTRACT.md, section 5, of the grapple project. Started by hand, or with
## nobody at the other end, there is no line, and nothing in the game is any different.
##
## Whatever comes in is data from outside: a line that is broken or of the wrong kind is dropped, after a few of them,
## or one that is too long, it is over. The key and a pass's secret are never printed.

signal welcomed ## It answered: `me` is known.
signal friends_came ## `friends` is new.
signal invited(to: String, ok: bool, error: String) ## How an invitation of ours went.
signal passed(what: Dictionary) ## The pass that was asked for: {id, secret, expires}, or {error}.
signal notes_came ## `notes` is new.
signal answered(id: String, ok: bool, error: String) ## How an answer to one of them went.
signal added(ok: bool, error: String) ## And a friend request of ours.
signal join_came ## Somebody wants to go to a friend: see take_join().
signal closed

const Version := preload("res://net/version.gd")
const Names := preload("res://net/names.gd")
const JoinCode := preload("res://net/join_code.gd")

const WHERE := "GRAPPLE_LINK"
const KEY := "GRAPPLE_LINK_KEY"
const LINE := 262144 ## Bytes in a line from there, at most: a long list of friends.
const A_FRAME := 65536 # bytes read in one
const UNREAD := 65536 # bytes it may leave lying before it is given up
const PATIENCE := 20.0 # seconds for the first answer
const ANSWER := 15.0 # and for one to a question
const STRIKES := 5 # bad lines
const TELL_EVERY := 3.0 # seconds between two `state`
const NOTES := 50 # that many are kept
const FACES := 16 # friends looked through in a frame: each has a picture to open
const PICTURE := 2 << 20 # bytes of an avatar
const PICTURE_SIDE := 2048 # and its pixels

enum { NONE, CONNECTING, GREETED, LINKED }

var linked: bool: ## There is a line and grapple has answered.
	get:
		return _how == LINKED
var me := {} ## Who plays: {id, name, avatar}. Empty: not known, or signed out.
var friends: Array[Dictionary] = [] ## [{id, name, avatar, playing, online, doing}], since ask_friends(). `playing`: this game, now; `doing`: another one's name.
var notes: Array[Dictionary] = [] ## What waits for a yes or no: [{id, kind, from: {id, name, avatar}, expires}]. `kind`: "game" or "friend".
var can: Array[String] = [] ## What this grapple offers beyond the first ones: "presence", "invites", "requests", "add".

var _how := NONE
var _peer: StreamPeerTCP
var _key := ""
var _in := PackedByteArray()
var _out := PackedByteArray()
var _strikes := 0
var _until := 0.0
var _menu := false # it stands: `ready` may go
var _said_ready := false
var _join := ""
var _list: Array = [] # friends that have come and are not looked through yet,
var _made: Array[Dictionary] = [] # and those that are
var _asked := {} # "invite:<id>" or "pass" -> until when an answer is waited for
var _state := {} # what is to be told,
var _told := {} # and what was
var _tell_at := 0.0


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var where := OS.get_environment(WHERE)
	_key = OS.get_environment(KEY)
	for one: String in [WHERE, KEY]: # nothing this program starts should find them
		if OS.has_environment(one):
			OS.unset_environment(one)
	var said := OS.get_cmdline_user_args()
	if where == "" or "--server" in said or "--scripted" in said and not "--link" in said:
		return
	var form := RegEx.create_from_string("\\A127\\.0\\.0\\.1:([0-9]{1,5})\\z").search(where)
	if form and int(form.get_string(1)) in range(1, 65536) and RegEx.create_from_string("\\A[A-Za-z0-9_-]{43}\\z").search(_key):
		_peer = StreamPeerTCP.new()
		if _peer.connect_to_host("127.0.0.1", int(form.get_string(1))) == OK:
			_how = CONNECTING
			_until = _now() + PATIENCE
			_process(0.0) # it is there at once as a rule, and waits only 5 s for the first word: loading can take longer
			return
	_key = ""


func _ready() -> void:
	set_process(_how != NONE)


# ---- what the game asks for. Without a line all of it does nothing.

## The menu can be used. grapple keeps the build before this one until it hears that.
func menu_stands() -> void:
	_menu = true


## What the player is doing, for their friends. Only changes are sent, and never many.
func tell(text: String, joinable := false) -> void:
	_state = {"text": text.left(64), "joinable": joinable}


## The answer is `friends_came`.
func ask_friends() -> void:
	_send({"t": "friends"})


## Asks a friend over, with a code from net/join_code.gd. False: that cannot be sent. The answer is `invited`.
func invite(id: String, code: String) -> bool:
	if not linked or not _is_id(id) or JoinCode.read(code).is_empty():
		return false
	_asked["invite:" + id] = _now() + ANSWER
	_send({"t": "invite", "to": id, "code": JoinCode.bare(code)})
	return true


## Yes or no to one of `notes`. Yes to a game brings its code by join_came. The answer is `answered`.
func answer(id: String, yes: bool) -> bool:
	if not linked or not notes.any(func(n: Dictionary) -> bool: return n.id == id):
		return false
	_asked["answer:" + id] = _now() + ANSWER
	_send({"t": "answer", "id": id, "yes": yes})
	return true


## Asks somebody to be a friend, by name. The answer is `added`.
func add(who: String) -> bool:
	var called := Names.clean(who, 32)
	if not linked or not "add" in can or called == "" or _asked.has("add"):
		return false
	_asked["add"] = _now() + ANSWER
	_send({"t": "add", "name": called})
	return true


## A pass says to a server who this is. The answer is `passed`.
func ask_pass(server: String) -> bool:
	if not linked or not _is_id(server):
		return false
	_asked["pass"] = _now() + ANSWER
	_send({"t": "pass", "server": server})
	return true


## The server has a newer build than this.
func too_old() -> void:
	_send({"t": "update"})


func join_waits() -> bool:
	return _join != ""


## The code somebody wants to follow, once. It can be a bad one: net/join_code.gd reads it.
func take_join() -> String:
	var code := _join
	_join = ""
	return code


# ---- the line

static func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


func _process(_dt: float) -> void:
	_peer.poll()
	var status := _peer.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING and _how == CONNECTING:
		if _now() > _until:
			_close()
		return
	if status != StreamPeerTCP.STATUS_CONNECTED:
		_close()
		return
	if _how == CONNECTING:
		_how = GREETED
		_peer.set_no_delay(true)
		_put({"t": "hello", "v": 1, "key": _key, "build": Version.number()})
		_key = ""
	_read()
	if _how == GREETED and _now() > _until:
		_close()
	if _how == LINKED:
		_look_through()
		_speak()
	if _how != NONE:
		_flush()


func _close() -> void:
	if _how == NONE:
		return
	var was := linked
	_how = NONE
	_key = ""
	_peer.disconnect_from_host()
	_in.clear()
	_out.clear()
	_list = []
	friends = []
	notes = []
	set_process(false)
	var open := _asked.keys()
	_asked.clear()
	for one: String in open:
		_no_answer(one)
	if was:
		closed.emit()


func _speak() -> void:
	if _menu and not _said_ready:
		_said_ready = true
		_send({"t": "ready"})
	if _state != _told and _now() >= _tell_at:
		_told = _state
		_tell_at = _now() + TELL_EVERY
		_send(_state.merged({"t": "state"}))
	for one: String in _asked.keys():
		if _now() > _asked[one]:
			_asked.erase(one)
			_no_answer(one)


func _no_answer(to: String) -> void:
	if to == "pass":
		passed.emit({"error": "No answer"})
	elif to == "add":
		added.emit(false, "No answer")
	elif to.begins_with("answer:"):
		answered.emit(to.trim_prefix("answer:"), false, "No answer")
	else:
		invited.emit(to.trim_prefix("invite:"), false, "No answer")


func _send(what: Dictionary) -> void:
	if linked:
		_put(what)


func _put(what: Dictionary) -> void:
	_out.append_array((JSON.stringify(what) + "\n").to_utf8_buffer())


## As much as goes without waiting.
func _flush() -> void:
	if _out.is_empty():
		return
	var sent: Array = _peer.put_partial_data(_out)
	if sent[0] == OK:
		_out = _out.slice(sent[1])
	if sent[0] != OK or _out.size() > UNREAD:
		_close()


func _read() -> void:
	var left := A_FRAME
	while _how in [GREETED, LINKED] and left > 0 and _peer.get_available_bytes() > 0:
		var got: Array = _peer.get_partial_data(mini(_peer.get_available_bytes(), left))
		if got[0] != OK or got[1].is_empty():
			return
		left -= got[1].size()
		_in.append_array(got[1])
		_cut()


## Whole lines out of what has come.
func _cut() -> void:
	var from := 0
	while _how != NONE:
		var end := _in.find(10, from)
		if (end if end >= 0 else _in.size()) - from > LINE:
			_close()
		elif end < 0:
			break
		else:
			_line(_in.slice(from, end))
			from = end + 1
	_in = _in.slice(from)


func _bad() -> void:
	_strikes += 1
	if _how == GREETED or _strikes >= STRIKES: # whoever does not even answer right is not grapple
		_close()


func _line(bytes: PackedByteArray) -> void:
	var json := JSON.new() # says nothing about what it cannot read
	if not _is_text(bytes) or json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary or not json.data.get("t") is String:
		_bad()
		return
	var what: Dictionary = json.data
	if _how == GREETED and what.t != "welcome":
		_bad()
		return
	var fine := true
	match what.t:
		"welcome":
			fine = _how == GREETED and _welcome(what)
		"me": # signed in or out meanwhile
			fine = _who_plays(what)
			if fine:
				if me.is_empty():
					friends = []
					notes = []
				welcomed.emit()
		"friends":
			fine = _friends(what.get("list"))
		"join":
			fine = what.get("code") is String and what.code != ""
			if fine:
				_join_to(what.code)
		"invited":
			fine = _is_id(what.get("to")) and what.get("ok") is bool
			if fine and _asked.erase("invite:" + what.to): # nobody asked, or it is too late: nothing to say
				invited.emit(what.to, what.ok, _short(what.get("error")))
		"invites":
			fine = _notes(what.get("list"))
		"answered":
			fine = _is_id(what.get("id")) and what.get("ok") is bool
			if fine and _asked.erase("answer:" + what.id):
				answered.emit(what.id, what.ok, _short(what.get("error")))
		"added":
			fine = what.get("ok") is bool
			if fine and _asked.erase("add"):
				added.emit(what.ok, _short(what.get("error")))
		"pass":
			fine = _pass(what)
	if not fine:
		_bad()


# ---- what it says

func _welcome(what: Dictionary) -> bool:
	if not (what.get("v") is float and what.v == 1.0):
		return false
	if not _who_plays(what):
		return false
	_how = LINKED
	welcomed.emit()
	if what.get("join") is String and what.join != "":
		_join_to(what.join)
	return true


## Who is signed in over there and what that lets them do. Nobody: null.
func _who_plays(what: Dictionary) -> bool:
	var who: Variant = what.get("me")
	var known := {} if who == null else _person(who)
	if who != null and known.is_empty():
		return false
	me = known
	can = []
	if what.get("can") is Array:
		for one: Variant in what.can.slice(0, 16):
			if _is_word(one, 16):
				can.append(one)
	return true


func _join_to(code: String) -> void:
	_join = code.left(JoinCode.PREFIX.length() + JoinCode.MOST + 1) # longer than that it is bad as well
	join_came.emit()


func _friends(list: Variant) -> bool:
	if not list is Array:
		return false
	_list = list
	_made = []
	if _list.is_empty():
		friends = []
		friends_came.emit()
	return true


func _look_through() -> void:
	if _list.is_empty():
		return
	for one: Variant in _list.slice(0, FACES):
		var who := _person(one)
		if not who.is_empty(): # one that is wrong does not cost the others
			who.playing = one.get("playing") is bool and one.playing
			who.doing = _short(one.get("doing"))
			who.online = who.playing or who.doing != "" or one.get("online") is bool and one.online
			_made.append(who)
	_list = _list.slice(FACES)
	if _list.is_empty():
		friends = _made
		friends_came.emit()


func _notes(list: Variant) -> bool:
	if not list is Array:
		return false
	notes = []
	for one: Variant in list.slice(0, NOTES):
		if not one is Dictionary or not _is_id(one.get("id")) or not one.get("kind") in ["game", "friend"]:
			continue
		var from := _person(one.get("from"))
		if not from.is_empty() and not (one.kind == "game" and one.get("joinable") is bool and not one.joinable): # one without a code leads nowhere
			notes.append({"id": one.id, "kind": one.kind, "from": from, "expires": one.expires if one.get("expires") is float else INF})
	notes_came.emit()
	return true


func _pass(what: Dictionary) -> bool:
	var made := {"error": _short(what.get("error"))}
	if made.error == "":
		var expires: Variant = what.get("expires")
		if not (_is_word(what.get("id"), 128) and _is_word(what.get("secret"), 256) and expires is float):
			return false
		made = {"id": what.id, "secret": what.secret, "expires": expires}
	if _asked.erase("pass"):
		passed.emit(made)
	return true


## {id, name, avatar}, {} if it is nobody.
static func _person(from: Variant) -> Dictionary:
	if not from is Dictionary or not _is_id(from.get("id")) or not from.get("name") is String:
		return {}
	return {"id": from.id, "name": Names.clean(from.name), "avatar": picture_at(from.get("avatar"))}


static func _short(text: Variant) -> String:
	return Names.clean(text, 64) if text is String else ""


static func _is_id(id: Variant) -> bool:
	return _is_word(id, 64, "A-Za-z0-9_.:-")


static func _is_word(text: Variant, longest: int, letters := "A-Za-z0-9_+/=.:-") -> bool:
	return text is String and text.length() in range(1, longest + 1) and RegEx.create_from_string("\\A[%s]+\\z" % letters).search(text) != null


## `path` if it is a picture on this machine that can safely be opened, "" otherwise. Its size is read from its first
## bytes: a small file can hold a picture that fills the memory.
static func picture_at(path: Variant) -> String:
	if not path is String or path.length() > 1024 or "://" in path or not path.is_absolute_path() or path.begins_with("//") or path.begins_with("\\\\"):
		return "" # the last two are other machines, to Windows
	var file := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if not file or file.get_length() < 32 or file.get_length() > PICTURE:
		return ""
	var side := _side(file)
	return path if side.x in range(1, PICTURE_SIDE + 1) and side.y in range(1, PICTURE_SIDE + 1) else ""


## Of a PNG, a JPEG or a WebP. Zero: none of these.
static func _side(file: FileAccess) -> Vector2i:
	var b := file.get_buffer(32)
	if b.slice(0, 8).hex_encode() == "89504e470d0a1a0a":
		file.big_endian = true
		file.seek(16)
		return Vector2i(file.get_32(), file.get_32())
	if b.slice(0, 4).get_string_from_ascii() == "RIFF" and b.slice(8, 12).get_string_from_ascii() == "WEBP":
		match b.slice(12, 16).get_string_from_ascii():
			"VP8 ":
				return Vector2i(b.decode_u16(26) & 0x3FFF, b.decode_u16(28) & 0x3FFF)
			"VP8L":
				var bits := b.decode_u32(21)
				return Vector2i((bits & 0x3FFF) + 1, (bits >> 14 & 0x3FFF) + 1)
			"VP8X":
				return Vector2i((b.decode_u32(24) & 0xFFFFFF) + 1, (b.decode_u32(26) >> 8 & 0xFFFFFF) + 1)
	if b[0] == 0xFF and b[1] == 0xD8:
		file.big_endian = true
		file.seek(2)
		for i in 64: # from part to part, to the one that has the size
			if file.get_8() != 0xFF:
				break
			var part := file.get_8()
			var long := file.get_16()
			if part in range(0xC0, 0xD0) and part not in [0xC4, 0xC8, 0xCC]:
				file.get_8()
				var tall := file.get_16()
				return Vector2i(file.get_16(), tall)
			file.seek(file.get_position() + maxi(long - 2, 0))
	return Vector2i.ZERO


## Whether it is right UTF-8 without a zero in it. The engine reads the rest too, but complains aloud.
static func _is_text(bytes: PackedByteArray) -> bool:
	var i := 0
	var n := bytes.size()
	while i < n:
		if i + 8 <= n and bytes.decode_u64(i) & -0x7F7F7F7F7F7F7F80 == 0: # eight plain letters at once
			i += 8
			continue
		var b := bytes[i]
		var more := 0 if b < 0x80 else 1 if b >= 0xC2 and b < 0xE0 else 2 if b >= 0xE0 and b < 0xF0 else 3 if b >= 0xF0 and b < 0xF5 else -1
		if more < 0 or i + more >= n:
			return false
		for k in range(1, more + 1):
			if bytes[i + k] & 0xC0 != 0x80:
				return false
		if b == 0xE0 and bytes[i + 1] < 0xA0 or b == 0xED and bytes[i + 1] > 0x9F or b == 0xF0 and bytes[i + 1] < 0x90 or b == 0xF4 and bytes[i + 1] > 0x8F:
			return false
		i += more + 1
	return bytes.find(0) < 0
