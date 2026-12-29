extends Node
## Autoload "Meet": games that run on a player's own computer. host() opens one here, which gets a code of four letters
## and, if wanted, a row in the list; join() goes to somebody else's by its code. The meeting point (deploy/front/meet.go)
## knows the codes and introduces the two, net/link.gd then finds the way between them.
## Without a meeting point a hosted game works all the same, only nobody else can come.

const Places := preload("res://net/places.gd")
const Version := preload("res://net/version.gd")
const JoinCode := preload("res://net/join_code.gd")
const Names := preload("res://net/names.gd")
const Link := preload("res://net/link.gd")
const Bots := preload("res://bots/level.gd")

enum State { OFF, LOOKING, THERE, AWAY }

const LETTERS := "BCDFGHJKMNPRSTWXYZ" ## A code is four of these, as meet.go makes them: no words, none like another.
const LETTERS_IN_CODE := 4
const LIST_EVERY := 3.0 ## Seconds.
const HERE_EVERY := 7.0 ## A word when there is nothing to say, so that both sides notice a dead line,
const DEAD := 16.0 ## which this one does after so long.
const TELL_EVERY := 0.5 ## Between what is new about a game hosted here.
const WORD_EVERY := 0.2 ## Between two words about guests: whoever comes and goes all the time must not make this line too loud to be borne.
const ASK_AGAIN := 15.0 ## For a code, when there was none to be had.
const REACH := 6.0 ## For the meeting point to answer.
const AGAIN := [0.5, 1.0, 2.0, 4.0, 8.0, 15.0] ## Before the line is dialled again, longer each time.
const MOMENTS := 9 ## Times to ask again for a game whose host is away for a moment, a second apart.
const MOST := 100 ## Games in the list.
const NONE := "No such game"
const OVER := "That match is over"
const OFFLINE := "Offline"
const NO_WAY := "No way through"
const STOPPED := "Stopped" ## The player went somewhere else meanwhile: nothing to show.
const WHY := {"none": NONE, "over": OVER, "full": "Full", "old": "Update", "later": "Too many tries", "moment": NO_WAY} ## By what the meeting point says.

signal changed ## Anything below is new.

var state := State.OFF ## Whether the meeting point can be reached. AWAY: "Offline".
var looking := false: ## Asks for the list while it is on.
	set(yes):
		if yes and not looking:
			_list_at = 0.0
			_hurry()
		looking = yes
var games: Array[Dictionary] = [] ## [{code, host, map, bots, people, places, playing, old, crews, score}], the newest first, without the one this machine is in. playing: the match is on. old: another version. crews: [people on the leader's side, on the other], if the host says so. score: in the same order, during a match
var playing := 0 ## People in all games.
var code := "" ## Of the game this machine hosts or is in, "" while there is none,
var secret := "" ## and what an invitation to it carries besides.
var listed := true: ## The game hosted here is in the list. May be changed at any time.
	set(yes):
		listed = yes
		_tell_at = 0.0
var way := "" ## How the game this machine joined is reached: "", "house", "direct", "relay".

var web := Places.WEB ## Tests put their own here,
var stars: Array = Places.STARS ## and here.
var game: Node ## main/game.gd, which says so itself.

var _web: WebSocketPeer
var _greeted := false
var _since := 0.0 # it was dialled
var _heard := 0.0
var _said := 0.0
var _again := 0.0
var _fails := 0
var _list_at := 0.0
var _tell_at := 0.0
var _told := {} # what the meeting point knows of our game
var _hosting := false
var _claim := "" # with which our game gets its code back
var _at: Variant = null # where this machine can be reached. null: not known yet
var _hard := false
var _link: Link # of the game this machine hosts or is in,
var _trying: Link # and of the one it wants to go to
var _guests := {} # host: port at which ENet sees them -> id of their introduction
var _words: Array[Dictionary] = [] # about them, for the meeting point,
var _word_at := 0.0 # and when it is told the next
var _trip := 0
var _joining := false
var _answer := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Session.left.connect(func(_why: String) -> void: _end())


func _exit_tree() -> void:
	stop_joining()
	_end()


static func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


# ---- hosting

## Opens a lobby on this machine and asks for a code. It works at once, with a code or without. `quiet`: for a crew
## that is still in the menu, see main/lobby.gd.
func host(on_list: bool, quiet := false) -> Error:
	stop_joining()
	var err: Error = game.lobby.open(0, "127.0.0.1") # only our own link gets to it
	if err != OK:
		return err
	game.lobby.quiet = quiet
	_hosting = true
	listed = on_list
	_hurry()
	if web:
		var link := Link.new()
		if link.start(stars, web, Session.enet.host.get_local_port()):
			_link = link
		Session.gate.put_out.connect(func(_id: int, port: int, _why: String) -> void:
			await get_tree().create_timer(0.5).timeout # they are told first
			if _link == link and link:
				link.drop(port))
	changed.emit()
	return OK


## For friends, by which they come to this very game and to no later one with the same code. "" if there is none.
func invite_code() -> String:
	return JoinCode.make(Places.MEET, code, secret) if code else ""


## Guest: the host says what the game is called now (main/lobby.gd).
func told(its_code: String, its_secret: String) -> void:
	if _link and not _hosting and _is_code(its_code) and JoinCode.make(Places.MEET, its_code, its_secret) and [code, secret] != [its_code, its_secret]:
		code = its_code
		secret = its_secret
		changed.emit()


## Host: that one was removed, and does not come back to this game.
func turn_away(id: int) -> void:
	var peer: ENetPacketPeer = Session.enet.get_peer(id) if _hosting and Session.enet else null
	if peer and _guests.has(peer.get_remote_port()):
		_words.push_front({"do": "out", "id": _guests[peer.get_remote_port()]})


## The game this machine hosted or was in is over.
func _end() -> void:
	if _hosting:
		_say({"do": "close"})
	_hosting = false
	_told = {}
	_guests = {}
	_words = []
	_claim = ""
	secret = ""
	_at = null
	if _link:
		_link.stop()
		_link = null
	if code or way:
		code = ""
		way = ""
		changed.emit()


func _about_ours() -> Dictionary:
	var lobby: Node = game.lobby
	var out := {"host": Names.clean(game.my_name), "map": lobby.map if lobby.on else MapData.key, "bots": lobby.bots if lobby.on else game.bot_level, "people": Session.people(),
			"places": Session.most, "playing": not lobby.on, "listed": listed and not lobby.quiet, "key": Version.key().hex_encode()}
	var crews := [0, 0]
	var first := 0 # the crew of the leader, who is this machine's player
	if lobby.on:
		crews = [lobby.side(0).size(), lobby.side(1).size()]
		first = lobby.people[1].crew if lobby.people.has(1) else 0
	else:
		for id: int in Session.players:
			if id > 0: # no bot
				crews[Session.players[id].crew] += 1
		first = Session.players[1].crew if Session.players.has(1) else Session.wishes.get(1, 0)
		if game.rules:
			out.score = [game.rules.scores[first], game.rules.scores[1 - first]]
	out.crews = [crews[first], crews[1 - first]]
	if _at != null:
		out.at = _at
		out.hard = _hard
	return out


# ---- joining

## Goes to the game with that code, of four letters or as an invitation ("desiri1:meet-KTMR-secret", with the first part
## or without). "": the way is open and Session is joining, listen to it for the rest. Else a short word to show.
func join(to: String) -> String:
	var asked := JoinCode.read(to)
	var wanted: String = asked.room if asked else to.strip_edges().to_upper()
	if asked and asked.server != Places.MEET:
		return OVER
	if not _is_code(wanted) or wanted == code:
		return NONE
	stop_joining()
	var mine := _trip
	_joining = true
	_hurry()
	var link := Link.new()
	_trying = link
	link.start(stars, web)
	var why := await _go(mine, link, wanted, asked.secret if asked else "")
	if mine == _trip:
		_joining = false
		_trying = null
	if why:
		link.stop()
	return why


## The player does not want to go there any more.
func stop_joining() -> void:
	_trip += 1
	_joining = false
	if _trying:
		_trying.stop() # its thread must not outlive it
		_trying = null


func _go(mine: int, link: Link, wanted: String, with: String) -> String:
	var here := [Session.server, Session.client]
	var gone := func() -> bool: return mine != _trip or here != [Session.server, Session.client]
	var until := _now() + REACH
	var at: Array = []
	while state != State.THERE or at.is_empty():
		await get_tree().process_frame
		if gone.call():
			return STOPPED
		for n: Array in link.take_news():
			if n[0] == "found":
				at = [n[1], n[2]]
		if web == "" or state == State.AWAY or _now() > until:
			return OFFLINE
	for i in MOMENTS:
		_answer = {}
		_say({"do": "find", "code": wanted, "pass": with, "key": Version.key().hex_encode(), "at": at[0], "hard": at[1], "ask": str(mine)})
		until = _now() + REACH
		while _answer.is_empty():
			await get_tree().process_frame
			if gone.call():
				return STOPPED
			if _now() > until or state != State.THERE:
				return OFFLINE
		if _answer.is_empty() or _answer.get("why") != "moment":
			break
		await get_tree().create_timer(1.0).timeout
	if _answer.get("is") != "meet":
		return WHY.get(_answer.get("why"), OFFLINE)
	var answer := _answer
	_introduce(link, answer)
	while true: # the link gives up by itself
		await get_tree().process_frame
		if gone.call():
			return STOPPED
		for n: Array in link.take_news():
			if n[0] == "failed":
				return NO_WAY
			if n[0] == "up":
				if game.join_link(link.port) != OK: # leaves whatever this machine was in
					return NO_WAY
				_link = link
				way = n[2]
				code = wanted
				secret = str(answer.get("pass", ""))
				changed.emit()
				return ""
	return NO_WAY


static func _introduce(link: Link, words: Dictionary) -> void:
	var sure: Variant = words.get("sure")
	var unsure: Variant = words.get("unsure")
	link.meet(str(words.get("id", "")), str(words.get("token", "")), sure if sure is Array else [], unsure if unsure is Array else [],
			0.0 if words.get("direct") != true else Link.DOUBTFUL if words.get("hard") == true else Link.RELAY_AFTER)


static func _is_code(text: String) -> bool:
	return text.length() == LETTERS_IN_CODE and Array(text.split("")).all(func(c: String) -> bool: return c in LETTERS)


# ---- the line to the meeting point

func _process(_dt: float) -> void:
	if _link:
		_hear_link()
	if not looking and not _hosting and not _joining:
		if _web or state != State.OFF:
			_hang_up()
			_set_state(State.OFF)
		return
	var now := _now()
	if web == "":
		_set_state(State.AWAY)
		return
	if not _web:
		if now >= _again:
			_dial(now)
		return
	_web.poll()
	match _web.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _greeted:
				_greeted = true
				_heard = now
				_web.set_no_delay(true)
				_told = _about_ours() if _hosting else {}
				_say(_host_words() if _hosting else {"do": "list"} if looking else {"do": "here"}, "DESIRI@")
				_list_at = now + LIST_EVERY
			while _web and _web.get_available_packet_count() > 0:
				_heard = now
				_hear(_web.get_packet())
		WebSocketPeer.STATE_CLOSED:
			_lost()
			return
	if now - (_heard if _greeted else _since) > (DEAD if _greeted and state == State.THERE else REACH):
		_lost()
		return
	if not _web or state != State.THERE:
		return
	if looking and now >= _list_at:
		_list_at = now + LIST_EVERY
		_say({"do": "list"})
	if _hosting and now >= _tell_at:
		_tell_at = now + TELL_EVERY
		var ours := _about_ours()
		if _told.is_empty():
			_say(_host_words())
			_told = ours
		elif ours != _told:
			_told = ours
			_say({"do": "now"}.merged(ours))
	if _hosting and _told and _words and now >= _word_at: # it knows which game is meant
		_word_at = now + WORD_EVERY
		_say(_words.pop_front())
	if now - _said > HERE_EVERY:
		_say({"do": "here"})


func _host_words() -> Dictionary:
	return {"do": "host", "code": code, "secret": _claim}.merged(_about_ours())


func _dial(now: float) -> void:
	_web = WebSocketPeer.new()
	_web.inbound_buffer_size = 1 << 17
	_web.max_queued_packets = 256
	_greeted = false
	_since = now
	if state == State.OFF:
		_set_state(State.LOOKING)
	if _web.connect_to_url(web) != OK:
		_lost()


## Whoever wants something now does not wait until it is dialled again by itself.
func _hurry() -> void:
	if web and state != State.THERE:
		_again = 0.0
		_fails = 0
		_set_state(State.LOOKING)


func _hang_up() -> void:
	if _web:
		_web.close()
		_web.poll()
		_web = null
	_again = 0.0
	_fails = 0


func _lost() -> void:
	var was := state
	_web = null
	_again = _now() + AGAIN[mini(_fails, AGAIN.size() - 1)]
	_fails += 1
	_told = {}
	_set_state(State.LOOKING if was == State.THERE else State.AWAY)


func _set_state(to: State) -> void:
	if to != state:
		state = to
		if to != State.THERE and to != State.LOOKING and (games or playing):
			games = []
			playing = 0
		changed.emit()


func _say(what: Dictionary, first := "") -> void:
	if not _web or _web.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var b := first.to_ascii_buffer()
	if first:
		b.append(1)
	_web.send(b + JSON.stringify(what).to_utf8_buffer())
	_said = _now()


func _hear(b: PackedByteArray) -> void:
	var what: Variant = JSON.parse_string(b.get_string_from_utf8())
	if what is not Dictionary:
		return
	_fails = 0
	_set_state(State.THERE)
	match what.get("is"):
		"list":
			_read_list(what)
		"hosting":
			if _hosting and _is_code(str(what.get("code", ""))):
				_claim = str(what.get("secret", ""))
				if [code, secret] != [what.code, str(what.get("pass", ""))]:
					code = what.code
					secret = str(what.get("pass", ""))
					game.lobby.tell_code()
					changed.emit()
		"guest":
			if _hosting and _link:
				_introduce(_link, what)
		"relay":
			if _hosting and _link:
				_link.through_the_middle(str(what.get("id", "")))
		"meet", "no" when what.has("ask"):
			if _joining and str(what.ask) == str(_trip): # not for where they wanted to go before that
				_answer = what
		"no":
			if _hosting and code == "": # no place for another game: later, perhaps
				_told = {}
				_tell_at = _now() + ASK_AGAIN


func _read_list(what: Dictionary) -> void:
	var rows: Variant = what.get("games")
	var now: Array[Dictionary] = []
	for row: Variant in rows if rows is Array else []:
		if row is not Dictionary or now.size() >= MOST or not _is_code(str(row.get("code", ""))) or row.code == code:
			continue
		var map := str(row.get("map", ""))
		var bots := str(row.get("bots", ""))
		now.append({"code": row.code, "host": game._clean(str(row.get("host", ""))), "map": map if map in MapData.MAPS else "", "bots": bots if bots in Bots.NAMES else "",
				"people": clampi(int(row.get("people", 0)), 0, Session.MAX_PLAYERS), "places": clampi(int(row.get("places", 0)), 0, Session.MAX_PLAYERS),
				"playing": row.get("playing") == true, "old": str(row.get("key", "")) != Version.key().hex_encode()})
		for what_of: String in ["crews", "score"] if now[-1].playing else ["crews"]:
			var two: Variant = row.get(what_of)
			if two is Array and two.size() == 2 and two.all(func(n: Variant) -> bool: return n is float):
				now[-1][what_of] = two.map(func(n: float) -> int: return int(clampf(n, 0.0, 5.0)))
	var many := maxi(0, int(what.get("playing", 0)))
	if now != games or many != playing:
		games = now
		playing = many
		changed.emit()


func _hear_link() -> void:
	for n: Array in _link.take_news():
		if n[0] == "found" and _hosting:
			_at = Array(n[1])
			_hard = n[2]
			_tell_at = 0.0
		elif n[0] == "up" and _hosting:
			_guests[n[3]] = n[1]
			_words.append({"do": "up", "id": n[1]})
		elif n[0] in ["gone", "failed"] and _guests.erase(n[2]):
			_words.append({"do": "gone", "id": n[1]})
