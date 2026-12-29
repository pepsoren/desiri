extends Node
## The game at the other end of tests/net/grapple_fake.py: does what it is told over UDP (--orders=PORT), and says what
## it sees, each in a line "SAW {...}".

const Link := preload("res://net/grapple.gd")
const JoinCode := preload("res://net/join_code.gd")
const Version := preload("res://net/version.gd")
const Main := preload("res://main/main.tscn")

class FakeMeet: ## Stands in for net/meet.gd: a code that comes a moment later, and nobody is really hosting.
	extends Node
	var late := 0.4
	var hosted := 0
	var given := ""

	func host(_on_list: bool, quiet := false) -> Error:
		hosted += int(quiet)
		var err: Error = Session.host(8869, "127.0.0.1")
		get_tree().create_timer(late).timeout.connect(func() -> void: given = "desiri1:meet-KTMR-" + "s3cret_-".repeat(3))
		return err

	func invite_code() -> String:
		return given


var _meet := FakeMeet.new()
var _orders := PacketPeerUDP.new()
var _links := {} # name -> a line of its own, for the hostile ones
var _main: Node
var _said := ""


func _ready() -> void:
	var port := 0
	var options := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		options[kv[0]] = kv[1] if kv.size() > 1 else "1"
	port = int(options.orders)
	_orders.bind(port, "127.0.0.1")
	saw({"what": "start", "env": OS.has_environment(Link.WHERE) or OS.has_environment(Link.KEY), "key": Version.key().hex_encode(), "codes": _codes()})
	_listen("", Grapple)
	if options.has("social"):
		add_child(_meet)
		Social.meet = _meet
		Social.changed.connect(func() -> void: saw({"what": "social", "on_": Social.on, "friends": Social.friends, "notes": Social.notes, "can_add": Social.can_add}))
		Social.said.connect(func(text: String, ok: bool) -> void: saw({"what": "said", "text": text, "ok": ok}))
	if options.has("menu"):
		_main = Main.instantiate()
		_main.options = options
		_main.stood.connect(func() -> void:
			saw({"what": "stood"}))
		_main.name = "Main" # where the server looks for it
		get_tree().root.add_child.call_deferred(_main)


func saw(what: Dictionary) -> void:
	print("SAW ", JSON.stringify(what))


func _listen(on: String, link: Node) -> void:
	link.welcomed.connect(func() -> void: saw({"what": "welcomed", "on": on, "me": link.me}))
	link.friends_came.connect(func() -> void: saw({"what": "friends", "on": on, "list": link.friends}))
	link.invited.connect(func(to: String, ok: bool, error: String) -> void: saw({"what": "invited", "on": on, "to": to, "ok": ok, "error": error}))
	link.passed.connect(func(pass_: Dictionary) -> void: saw({"what": "pass", "on": on, "error": pass_.get("error", ""), "id": pass_.get("id", ""), "long": str(pass_.get("secret", "")).length()}))
	link.join_came.connect(func() -> void: saw({"what": "join", "on": on, "long": link._join.length()}))
	link.answered.connect(func(id: String, ok: bool, error: String) -> void: saw({"what": "answered", "on": on, "id": id, "ok": ok, "error": error}))
	link.added.connect(func(ok: bool, error: String) -> void: saw({"what": "added", "on": on, "ok": ok, "error": error}))
	link.notes_came.connect(func() -> void: saw({"what": "notes", "on": on, "list": link.notes.map(func(n: Dictionary) -> String: return n.id)}))
	link.closed.connect(func() -> void: saw({"what": "closed", "on": on}))


func _process(_dt: float) -> void:
	while _orders.get_available_packet_count() > 0:
		_do(JSON.parse_string(_orders.get_packet().get_string_from_utf8()))
	if _main and _main.stands:
		var name_field: LineEdit = _main.ui._name
		var now := JSON.stringify({"what": "game", "doing": _main.get_node("WithGrapple").doing(), "says": _main.ui._menu.message.text,
				"name": name_field.text, "saved": _main.ui.settings.name, "called": _main.game.my_name, "there": Session.local != null, "client": Session.client != null})
		if now != _said:
			_said = now
			print("SAW ", now)


func _do(order: Dictionary) -> void:
	var link: Node = _links.get(order.get("on", ""), Grapple)
	match order["do"]:
		"open": # a new line, as at the start of a game
			OS.set_environment(Link.WHERE, order.where)
			OS.set_environment(Link.KEY, order.key)
			link = Link.new()
			_links[order.on] = link
			_listen(order.on, link)
			add_child(link)
			saw({"what": "open", "on": order.on, "tries": link._how != Link.NONE, "env": OS.has_environment(Link.KEY)})
		"how":
			saw({"what": "how", "on": order.on, "linked": link.linked, "up": link._how != Link.NONE})
		"friends":
			link.ask_friends()
		"invite":
			saw({"what": "asked", "ok": link.invite(order.to, order.code)})
		"pass":
			saw({"what": "asked", "ok": link.ask_pass(order.server)})
		"tell":
			link.tell(order.text)
		"practice":
			_main.ui.yard("sunday")
		"s-open":
			Social.open(order.yes)
		"s-invite":
			Social.invite(order.id)
		"s-answer":
			Social.answer(order.id, order.yes)
		"s-add":
			Social.add(order.name)
		"s-hosted":
			saw({"what": "hosted", "times": _meet.hosted})
		"s-leave":
			_meet.given = ""
			_meet.late = 99.0
			Session.leave()
		"quit":
			get_tree().quit()


## What is wrong with net/join_code.gd, "" if nothing is.
func _codes() -> String:
	var secret := "aB3_-xY9aB3_-xY9"
	var good := JoinCode.make("home", "r7", secret)
	var right := {"server": "home", "room": "r7", "secret": secret}
	if good != "desiri1:home-r7-" + secret or JoinCode.read(good) != right or JoinCode.read(JoinCode.bare(good)) != right:
		return "a good one"
	for parts: Array in [["ho-me", "r", secret], ["home", "r 7", secret], ["home", "r", "short"], ["", "r", secret], ["home", "", secret], ["home", "r", "é".repeat(20)], ["home", "r", "a".repeat(200)]]:
		if JoinCode.make(parts[0], parts[1], parts[2]) != "":
			return "made of " + str(parts)
	for bad: String in ["", "desiri1:", "desiri1:home", "desiri1:home-r", "desiri1:home-r-", "desiri1:-r-abc", "desiri2:home-r-abc", "desiri1:desiri1:home-r-abc",
			"home-r-abc\n", "home-r-a\nb", " home-r-abc", "home-r-a/b", "10.0.0.1-r-abc", "home-r-abc:8810", "home-r-ä", "home-r-" + "a".repeat(194)]:
		if not JoinCode.read(bad).is_empty():
			return "read " + bad.c_escape()
	if JoinCode.read("home-r-" + "a".repeat(193)).is_empty():
		return "200 letters"
	return ""
