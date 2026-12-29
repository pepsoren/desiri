extends RefCounted
## An invitation as it travels between friends: "desiri1:<server>-<room>-<secret>". The server is a name out of
## net/places.gd and never an address, so that a code can send nobody to a stranger's machine. It comes from outside:
## whatever is not exactly this is no code at all.

const PREFIX := "desiri1:" ## In a message between friends. grapple says the code without it.
const MOST := 200 ## Characters behind it.
const SECRET := 16 ## A secret of ours has at least this many: about 95 bits.

static var _form: RegEx


## {server, room, secret}, or {} if it is not one. With PREFIX or without.
static func read(text: String) -> Dictionary:
	var code := bare(text)
	if code.length() > MOST:
		return {}
	if not _form: # only the secret may have a "-" in it. \z: "$" would let a line end through
		_form = RegEx.create_from_string("\\A([A-Za-z0-9_]+)-([A-Za-z0-9_]+)-([A-Za-z0-9_-]+)\\z")
	var found := _form.search(code)
	return {"server": found.get_string(1), "room": found.get_string(2), "secret": found.get_string(3)} if found else {}


## "" if it cannot be made of these.
static func make(server: String, room: String, secret: String) -> String:
	var code := "%s%s-%s-%s" % [PREFIX, server, room, secret]
	return code if secret.length() >= SECRET and read(code) == {"server": server, "room": room, "secret": secret} else ""


## As it goes over net/grapple.gd's line.
static func bare(code: String) -> String:
	return code.trim_prefix(PREFIX)
