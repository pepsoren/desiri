extends RefCounted
## The line between two players' machines when one of them hosts, with no server in between if their routers allow it.
## One socket faces the world, on both sides. It finds out what it is called out there (STUN), and once the meeting
## point (net/meet.gd) has introduced the two, both knock at each other's addresses at the same time, which opens
## both routers. From then on it carries the game's packets between that socket and ENet, which only talks to this
## machine. If the knocking leads nowhere the same packets go through the meeting point.
## A thread does all of it, so that no frame holds a packet up. Every byte from outside is a cheater's until the
## address it came from has proved that it knows the token of an introduction.
##
##   knock   "DESIRI&" version flags id(8) nonce(8) echo(8) HMAC-SHA256(token, all before)(16)
##           nonce: made for the very address the knock goes to. Who sends it back from there gets what is sent there
##   relay   "DESIRI~" version flags id(8) token(16), the first words to the meeting point. The same 7 letters come
##           back when the other one is there too, and from then on every message is one of the game's packets

const Address := preload("res://net/address.gd")

const VERSION := 1
const KNOCK := "DESIRI&"
const RELAY := "DESIRI~"
const KNOCK_SIZE := 49
const HOST := 1 ## Flags of a knock: it is the one who hosts,
const PROVEN := 2 ## and the address this goes to has proved itself.
const NOTHING: PackedByteArray = [0, 0, 0, 0, 0, 0, 0, 0] ## For a nonce: none has come yet.

const FINDING := 1.2 ## Seconds the outside address may take,
const FIND_AGAIN := 20.0 ## and between looking after it: also what keeps the router's door open while nobody is here.
const EVERY := 0.15 ## Seconds between knocks,
const KNOCKING := 5.0 ## and for how long.
const UNSURE := [0.0, 0.35, 0.9] ## When to knock where the meeting point cannot tell whose address that is. No more often: it could be a victim's.
const RELAY_AFTER := 2.0 ## Seconds of knocking before the other way is tried as well. The first that works is it.
const DOUBTFUL := 0.6 ## The same where one router gives a port for everybody: it rarely works.
const GIVE_UP := 12.0 ## Neither way.
const REDIAL := 12.0 ## Seconds in which a relay that broke off may come back.
const SILENT := 2.0 ## Seconds without a word: their address may have changed, knock again.
const QUIET := 15.0 ## Then they are gone, or this long after a goodbye:
const GOODBYE := 2.0
const NAP := 700 ## Microseconds between looks; with nobody there
const IDLE := 5000
const AT_ONCE := 512 ## Packets from outside looked at in one go, so that a flood does not keep ours waiting.
const PARTNERS := 24 ## Of a host, with those still knocking.
const ADDRESSES := 4 ## One partner may prove,
const HEARD := 16 ## and knock from.

# what one guest may send, as deploy/front has it
const PACKETS := 240.0 ## A second; an honest one sends about 70,
const BYTES := 48000.0 ## and 10 thousand bytes.
const BIGGEST := 1400
const SHORT := 1200 ## The longest packet the two ENets may agree on: not every line carries their own 1392.
const BAD := 150.0 ## Refused packets before they are out,
const BAD_FADES := 10.0 ## so many forgiven a second.


class Partner:
	var id := PackedByteArray()
	var token := PackedByteArray()
	var secret := PackedByteArray() # of our nonces for them
	var theirs := {} # "ip port" they knocked from -> their nonce for us there
	var sure: Array = [] # [ip, port]
	var unsure: Array = []
	var known := {} # "ip port" that proved itself -> [ip, port]
	var at: Array = [] # where to send
	var inner := PacketPeerUDP.new() # to ENet
	var inside := 0 # guest: ENet's port
	var began := 0.0
	var next := 0.0
	var tried := 0
	var heard := 0.0
	var hello := -1 # the number of their one ENet
	var bye := false
	var up := false
	var knocks := 30.0 # that are looked at
	var packets := PACKETS * 2.0
	var bytes := BYTES * 2.0
	var bad := 0.0
	var counted := 0.0
	var patience := 0.0 # with knocking. 0: not worth it
	var relayed := false # that is the way
	var web: WebSocketPeer
	var said := false
	var web_until := 0.0
	var web_next := 0.0


class Star: # a STUN server
	var host := ""
	var port := 0
	var kind := IP.TYPE_IPV4
	var ip := ""
	var asking := -1
	var ask := PackedByteArray() # the id of what was asked last
	var next := 0.0
	var tries := 0
	var seen: Array = [] # what it calls us


var hosting := false
var port := 0 ## Guest: where ENet joins.
var relay := "" ## The meeting point's address.

var _udp := PacketPeerUDP.new()
var _thread := Thread.new()
var _lock := Mutex.new()
var _orders: Array[Callable] = []
var _news: Array = []
var _over := false
var _enet := 0
var _stars: Array[Star] = []
var _partners := {} # id as hex -> Partner
var _by_at := {} # "ip port" -> Partner
var _by_star := {} # "ip port" -> Star
var _found := false
var _said: Array = []
var _now := 0.0


# ---- for the main thread

## `stars`: STUN servers, "name:port". `enet`: the port of the game that is hosted here, 0 on a guest's machine.
func start(stars: Array, meeting := "", enet := 0) -> bool:
	hosting = enet > 0
	relay = meeting
	_enet = enet
	if _udp.bind(0) != OK:
		return false
	for i in stars.size(): # one of them is enough for the new kind of address: no router changes anything there
		for kind: IP.Type in ([IP.TYPE_IPV4, IP.TYPE_IPV6] if i == 0 else [IP.TYPE_IPV4]) as Array:
			var s := Star.new()
			var cut := (stars[i] as String).rfind(":")
			s.host = Address.plain((stars[i] as String).left(cut).trim_prefix("[").trim_suffix("]"))
			s.port = int((stars[i] as String).substr(cut + 1))
			s.kind = kind
			_stars.append(s)
	return _thread.start(_run) == OK


func stop() -> void:
	_over = true
	if _thread.is_started():
		_thread.wait_to_finish()
	_udp.close()


## What happened since this was last asked: ["found", addresses, hard], ["up", id, how, port of theirs towards ENet],
## ["failed", id, port], ["gone", id, port].
## `hard`: a router that gives this machine another port for everyone it talks to.
func take_news() -> Array:
	_lock.lock()
	var out := _news
	_news = []
	_lock.unlock()
	return out


## The two have been introduced. `sure`: addresses the meeting point knows to be theirs, "ip:port", `unsure` others.
## `patience`: seconds before the other way is tried as well. 0: at once, and no knocking.
func meet(id: String, token: String, sure: Array, unsure: Array, patience := RELAY_AFTER) -> void:
	var p := Partner.new()
	p.id = id.hex_decode()
	p.token = token.hex_decode()
	p.sure = _readable(sure, 6)
	p.unsure = _readable(unsure, 2)
	p.patience = patience if p.sure or p.unsure else 0.0
	if p.id.size() != 8 or p.token.size() != 16 or p.inner.bind(0, "127.0.0.1") != OK:
		_tell(["failed", id, 0]) # somebody waits for it
		return
	if hosting:
		p.inner.set_dest_address("127.0.0.1", _enet)
	else:
		port = p.inner.get_local_port()
	_do(_add.bind(p))


## Host: that guest asks for the way through the meeting point.
func through_the_middle(id: String) -> void:
	_do(func() -> void:
		var p: Partner = _partners.get(id)
		if p and not p.web:
			_dial(p))


## Host: out with whoever comes to ENet from that port.
func drop(from_port: int) -> void:
	_do(func() -> void:
		for p: Partner in _partners.values():
			if p.inner.get_local_port() == from_port:
				_forget(p))


static func _readable(texts: Array, most: int) -> Array:
	var out := []
	for t: Variant in texts:
		var at := Address.read(str(t))
		if at and out.size() < most and at not in out:
			out.append(at)
	return out


func _do(order: Callable) -> void:
	_lock.lock()
	_orders.append(order)
	_lock.unlock()


# ---- the thread. All below is its own

func _tell(news: Array) -> void:
	_lock.lock()
	_news.append(news)
	_lock.unlock()


func _run() -> void:
	var began := Time.get_ticks_usec() * 0.000001
	while true:
		var last := _over
		_now = Time.get_ticks_usec() * 0.000001
		_lock.lock()
		var orders := _orders
		_orders = []
		_lock.unlock()
		for order in orders:
			order.call()
		_find(_now - began)
		_hear()
		for p: Partner in _partners.values():
			_serve(p)
		if last: # once more after it was said: ENet's goodbye goes out
			break
		OS.delay_usec(NAP if _partners else IDLE)
	for p: Partner in _partners.values():
		_forget(p)
	for s in _stars:
		if s.asking >= 0:
			IP.erase_resolve_item(s.asking)


## Everything that waits at the socket that faces the world.
func _hear() -> void:
	for i in AT_ONCE:
		if _udp.get_available_packet_count() <= 0:
			return
		var b := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var from := "%s %d" % [ip, _udp.get_packet_port()]
		var p: Partner = _by_at.get(from)
		if b.size() == KNOCK_SIZE and b[0] == 0x44 and b[6] == 0x26 and b.slice(0, 7).get_string_from_ascii() == KNOCK: # "D", "&": no packet of ENet's begins so
			_knocked(b, ip, _udp.get_packet_port(), from)
		elif p:
			p.at = p.known[from]
			p.relayed = false
			_inward(p, b)
		elif _by_star.has(from):
			_starred(_by_star[from], b)


# ---- what this machine is called outside

func _find(age: float) -> void:
	for s in _stars:
		if s.ip == "":
			_look_up(s)
		elif _now >= s.next and (s.tries < 6 or hosting):
			s.tries += 1
			s.next = _now + (0.25 if s.seen.is_empty() and s.tries < 6 else FIND_AGAIN)
			if s.ask.is_empty(): # the same one until it is answered: the answer may take longer than our patience
				s.ask = Crypto.new().generate_random_bytes(12)
			_udp.set_dest_address(s.ip, s.port)
			_udp.put_packet(PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]) + s.ask)
	if not _found and (age > FINDING or _stars.all(func(s: Star) -> bool: return not s.seen.is_empty())):
		_found = true
		_say_where()


func _look_up(s: Star) -> void:
	if s.tries < 0:
		return
	if s.host.is_valid_ip_address():
		s.ip = s.host if (":" in s.host) == (s.kind == IP.TYPE_IPV6) else ""
	elif s.asking < 0:
		s.asking = IP.resolve_hostname_queue_item(s.host, s.kind)
		return
	else:
		var how := IP.get_resolve_item_status(s.asking)
		if how == IP.RESOLVER_STATUS_WAITING:
			return
		if how == IP.RESOLVER_STATUS_DONE:
			s.ip = IP.get_resolve_item_address(s.asking)
		IP.erase_resolve_item(s.asking)
		s.asking = -1
	if s.ip == "":
		s.tries = -1 # it has no such address
		s.seen = [""]
	else:
		_by_star["%s %d" % [s.ip, s.port]] = s


## An answer to what was asked, and to nothing else.
func _starred(s: Star, b: PackedByteArray) -> void:
	if s.ask.is_empty() or b.size() < 20 or b.size() > 600 or b.slice(0, 2) != PackedByteArray([1, 1]) or b.slice(4, 8) != PackedByteArray([0x21, 0x12, 0xA4, 0x42]) or b.slice(8, 20) != s.ask:
		return
	s.ask = PackedByteArray()
	var seen := read_star(b)
	if seen and seen != s.seen:
		s.seen = seen
		if _found:
			_say_where()


## [ip, port] out of a good answer, else [].
static func read_star(b: PackedByteArray) -> Array:
	var o := 20
	var plain := []
	while o + 4 <= b.size():
		var kind := b[o] << 8 | b[o + 1]
		var size := b[o + 2] << 8 | b[o + 3]
		if o + 4 + size > b.size():
			return plain
		var hidden := kind == 0x20
		if (hidden or kind == 1) and size in [8, 20] and b[o + 5] == (1 if size == 8 else 2):
			var a := b.slice(o + 6, o + 4 + size) # port, address
			if hidden: # under the cookie and the id of what was asked
				for i in a.size():
					a[i] ^= b[4 + i] if i < 2 else b[4 + i - 2]
			var ip := "%d.%d.%d.%d" % [a[2], a[3], a[4], a[5]] if size == 8 else ":".join(range(8).map(func(i: int) -> String: return "%x" % (a[2 + i * 2] << 8 | a[3 + i * 2])))
			if hidden:
				return [ip, a[0] << 8 | a[1]]
			plain = [ip, a[0] << 8 | a[1]]
		o += 4 + (size + 3 & ~3)
	return plain


func _say_where() -> void:
	var out := []
	var ports := {}
	for s in _stars:
		if s.seen.size() == 2:
			if s.kind == IP.TYPE_IPV4:
				ports[Address.write(s.seen[0], s.seen[1])] = true
			var at := Address.write(s.seen[0], s.seen[1])
			if Address.read(at) and at not in out and (s.kind == IP.TYPE_IPV6 or ports.size() == 1):
				out.append(at)
	for ip in Address.in_the_house():
		out.append(Address.write(ip, _udp.get_local_port()))
	var now := [out, ports.size() > 1]
	if now != _said:
		_said = now
		_tell(["found"] + now)


# ---- knocking

func _add(p: Partner) -> void:
	var id := p.id.hex_encode()
	if _partners.has(id) or _partners.size() >= PARTNERS:
		_tell(["failed", id, p.inner.get_local_port()])
		p.inner.close()
		return
	p.began = _now
	p.counted = _now
	p.heard = _now
	p.secret = Crypto.new().generate_random_bytes(32)
	_partners[id] = p


func _knock(p: Partner, to: Array) -> void:
	var there := "%s %d" % to
	var b := KNOCK.to_ascii_buffer()
	b.append(VERSION)
	b.append((HOST if hosting else 0) | (PROVEN if p.known.has(there) else 0))
	b.append_array(p.id)
	b.append_array(_nonce(p, there))
	b.append_array(p.theirs.get(there, NOTHING))
	b.append_array(_sign(p, b))
	_udp.set_dest_address(to[0], to[1])
	_udp.put_packet(b)


static func _nonce(p: Partner, there: String) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, p.secret, there.to_ascii_buffer()).slice(0, 8)


static func _sign(p: Partner, b: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, p.token, b.slice(0, 33)).slice(0, 16)


## A knock with our nonce for the address it came from proves that address: whoever sent it has the token, and hears what
## is sent there. With a nonce for elsewhere it may be anybody's address, written on the packet by a guest who means harm.
func _knocked(b: PackedByteArray, ip: String, from_port: int, from: String) -> void:
	var p: Partner = _partners.get(b.slice(9, 17).hex_encode())
	if not p or p.knocks < 1.0 or b[7] != VERSION or (b[8] & HOST != 0) == hosting:
		return
	p.knocks -= 1.0
	if not Crypto.new().constant_time_compare(_sign(p, b), b.slice(33)):
		return
	if p.theirs.size() >= HEARD and not p.theirs.has(from):
		p.theirs.erase(p.theirs.keys()[0])
	p.theirs[from] = b.slice(17, 25)
	var fresh := false
	if not p.known.has(from) and Crypto.new().constant_time_compare(_nonce(p, from), b.slice(25, 33)):
		fresh = true
		if p.known.size() >= ADDRESSES:
			for old: String in p.known:
				if p.known[old] != p.at:
					_unlist(p, old)
					break
		if _by_at.has(from): # it was somebody else's before a router gave it to this one
			_unlist(_by_at[from], from)
		p.known[from] = [ip, from_port]
		_by_at[from] = p
	if p.known.has(from):
		p.heard = _now
		if not p.up and (hosting or b[8] & PROVEN): # a guest's first packet must not come too early
			_come_up(p, [ip, from_port])
	if fresh or not b[8] & PROVEN or not p.known.has(from): # the last: their router has given them another port
		_knock(p, [ip, from_port])


func _unlist(p: Partner, at: String) -> void:
	p.known.erase(at)
	if _by_at.get(at) == p:
		_by_at.erase(at)


## `at` []: through the meeting point.
func _come_up(p: Partner, at: Array) -> void:
	p.up = true
	p.at = at
	p.heard = _now
	p.relayed = at.is_empty()
	if at and p.web:
		p.web.close()
		p.web.poll()
		p.web = null
	_tell(["up", p.id.hex_encode(), "relay" if at.is_empty() else "house" if Address.is_private(at[0]) else "direct", p.inner.get_local_port()])


func _forget(p: Partner) -> void:
	if p.web:
		p.web.close()
		p.web.poll()
	p.inner.close()
	_partners.erase(p.id.hex_encode())
	for at: String in p.known.keys():
		_unlist(p, at)


# ---- each of them, all the time

func _serve(p: Partner) -> void:
	var dt := _now - p.counted
	p.counted = _now
	p.knocks = minf(30.0, p.knocks + 15.0 * dt)
	p.packets = minf(PACKETS * 2.0, p.packets + PACKETS * dt)
	p.bytes = minf(BYTES * 2.0, p.bytes + BYTES * dt)
	p.bad = maxf(0.0, p.bad - BAD_FADES * dt)
	if p.web:
		_middle(p)
	elif p.web_next > 0.0 and _now >= p.web_next and _now < p.web_until and (p.relayed or not p.up):
		_dial(p)
	if not p.up:
		_try(p)
	elif not p.relayed and _now - p.heard > SILENT and _now >= p.next:
		p.next = _now + EVERY * 2.0
		_knock(p, p.at)
	var silent := _now - p.heard
	if silent > QUIET or p.bye and silent > GOODBYE or not hosting and not p.up and silent > GIVE_UP or p.bad > BAD:
		_tell(["gone" if p.up else "failed", p.id.hex_encode(), p.inner.get_local_port()])
		_forget(p)
		return
	for i in AT_ONCE:
		if p.inner.get_available_packet_count() <= 0:
			return
		var b := p.inner.get_packet()
		if not hosting:
			if p.inside == 0:
				p.inside = p.inner.get_packet_port()
				p.inner.set_dest_address("127.0.0.1", p.inside)
			elif p.inner.get_packet_port() != p.inside:
				continue
		if p.relayed:
			if p.web and p.web.get_ready_state() == WebSocketPeer.STATE_OPEN and p.web.get_current_outbound_buffered_amount() < 16384: # behind: the newest is all that matters
				p.web.send(b)
		elif p.up:
			_udp.set_dest_address(p.at[0], p.at[1])
			_udp.put_packet(b)


func _try(p: Partner) -> void:
	var age := _now - p.began
	if p.patience > 0.0 and age < KNOCKING:
		if _now >= p.next:
			p.next = _now + EVERY
			for to: Array in p.sure:
				_knock(p, to)
		if p.tried < UNSURE.size() and age >= UNSURE[p.tried]:
			p.tried += 1
			for to: Array in p.unsure:
				_knock(p, to)
	if not hosting and not p.web and p.web_next == 0.0 and age >= p.patience:
		_dial(p)


# ---- through the meeting point

func _dial(p: Partner) -> void:
	p.said = false
	p.web_next = _now + 1.0
	if p.web_until == 0.0:
		p.web_until = _now + REDIAL
	p.web = WebSocketPeer.new()
	p.web.inbound_buffer_size = 1 << 18
	p.web.outbound_buffer_size = 1 << 17
	p.web.max_queued_packets = 1024
	if relay == "" or p.web.connect_to_url(relay) != OK:
		p.web = null


func _middle(p: Partner) -> void:
	p.web.poll()
	match p.web.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not p.said:
				p.said = true
				p.web.set_no_delay(true)
				var hello := RELAY.to_ascii_buffer()
				hello.append(VERSION)
				hello.append(HOST if hosting else 0)
				p.web.send(hello + p.id + p.token)
			while p.web and p.web.get_available_packet_count() > 0:
				var b := p.web.get_packet()
				if b.size() == 7 and b.get_string_from_ascii() == RELAY:
					p.web_until = 0.0
					if not p.up:
						_come_up(p, [])
				elif p.up:
					p.relayed = true
					_inward(p, b)
		WebSocketPeer.STATE_CLOSED:
			p.web = null
			p.web_next = maxf(p.web_next, _now + 0.5)
			if p.web_until == 0.0:
				p.web_until = _now + REDIAL


# ---- in to ENet

func _inward(p: Partner, b: PackedByteArray) -> void:
	if hosting:
		var size := b.size()
		var fine := size <= BIGGEST and p.packets >= 1.0 and p.bytes >= size
		if fine:
			p.packets -= 1.0
			p.bytes -= size
			var how := look(b)
			var hello := hello_of(b)
			# a second ENet would hold a second place. Who comes back after a drop is introduced again
			fine = how != NONSENSE and (hello < 0 or p.hello in [-1, hello])
			if fine:
				p.bye = how == BYE
				p.hello = maxi(p.hello, hello)
		if not fine:
			p.bad += 1.0
			return
		shorten(b)
	elif p.inside == 0 or b.size() > BIGGEST:
		return
	p.heard = _now
	p.inner.put_packet(b)


enum { NONSENSE, FINE, BYE }

## Reads one datagram the way ENet will, as deploy/front/wire.go does. Refuses what this game never sends to a server:
## pieces of big packets (they reserve memory), commands that do not add up, anything unknown.
static func look(b: PackedByteArray) -> int:
	var all := b.size()
	if all < 2 or b[0] & 0x40: # compressed: not used
		return NONSENSE
	var o := 4 if b[0] & 0x80 else 2
	if all <= o:
		return FINE if all == o else NONSENSE
	var out := FINE
	var start := o
	while o < all:
		if all - o < 4:
			return NONSENSE
		var size := 0
		var data := -1
		match b[o] & 15:
			1: size = 8 # acknowledge
			2: # connect: nobody says anything before that
				size = 48 if o == start else all
			4: # disconnect
				size = 8
				out = BYE
			5: size = 4 # ping
			6: # reliable
				size = 6
				data = 4
			7, 9: # unreliable, unsequenced
				size = 8
				data = 6
			10: size = 12 # bandwidth limit
			11: size = 16 # throttle
			_: return NONSENSE
		if all - o < size:
			return NONSENSE
		if data >= 0:
			size += b[o + data] << 8 | b[o + data + 1]
		o += size
	return out if o == all else NONSENSE


## The number an ENet gives the connection it asks for, if that is a hello that look() found good, else -1.
static func hello_of(b: PackedByteArray) -> int:
	var o := 4 if b[0] & 0x80 else 2
	return b.decode_u32(o + 40) if b.size() >= o + 48 and b[o] & 15 == 2 else -1


## Both ends keep to the size in the guest's hello, so a smaller one is written into it.
static func shorten(b: PackedByteArray) -> void:
	var o := 4 if b[0] & 0x80 else 2
	if b.size() >= o + 48 and b[o] & 15 == 2 and (b[o + 8] << 24 | b[o + 9] << 16 | b[o + 10] << 8 | b[o + 11]) > SHORT:
		b[o + 8] = 0
		b[o + 9] = 0
		b[o + 10] = SHORT >> 8
		b[o + 11] = SHORT & 255
