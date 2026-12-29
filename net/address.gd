extends RefCounted
## Addresses of the net as they are said to others: "1.2.3.4:5678", "[2001:db8::1]:5678". Those of other players
## come from outside, and this machine will send at them: only what can be somebody's house is one.

const LOWEST_PORT := 1024 ## A router gives away none below, and all that listens for strangers does so there.
const NOT_OURS := ["docker", "br-", "veth", "virbr", "vmnet", "vbox", "tun", "tap", "wg", "tailscale", "ham", "zt", "vethernet", "loopback"] ## Networks inside a machine, and tunnels.


## [ip, port], or [] if nothing should be sent there.
static func read(text: String) -> Array:
	var cut := text.rfind(":")
	if text.length() > 60 or cut < 1:
		return []
	var ip := text.left(cut)
	var port := text.substr(cut + 1)
	if ip.begins_with("[") == ip.contains(".") or not port.is_valid_int() or int(port) < LOWEST_PORT or int(port) > 65535:
		return []
	ip = plain(ip.trim_prefix("[").trim_suffix("]"))
	return [ip, int(port)] if is_private(ip) or is_public(ip) else []


## As Godot writes it: "2001:db8::1" is "2001:db8:0:0:0:0:0:1", so that one address is always the same text.
static func plain(ip: String) -> String:
	if ":" not in ip or "." in ip or not ip.is_valid_ip_address():
		return ip
	var half := ip.split("::")
	var out := Array(half[0].split(":", false))
	var end := Array(half[1].split(":", false)) if half.size() > 1 else []
	while out.size() + end.size() < 8:
		out.append("0")
	return ":".join((out + end).map(func(s: String) -> String: return "%x" % s.hex_to_int()))


static func write(ip: String, port: int) -> String:
	return "[%s]:%d" % [ip, port] if ":" in ip else "%s:%d" % [ip, port]


static func _parts(ip: String) -> Array:
	if not ip.is_valid_ip_address() or ":" in ip:
		return []
	return Array(ip.split(".")).map(func(s: String) -> int: return int(s))


## In somebody's house, and in many others too.
static func is_private(ip: String) -> bool:
	var p := _parts(ip)
	return p.size() == 4 and (p[0] == 10 or p[0] == 172 and p[1] >= 16 and p[1] < 32 or p[0] == 192 and p[1] == 168) and p[3] not in [0, 255]


## Out in the net, one machine or house and no other.
static func is_public(ip: String) -> bool:
	if ":" in ip: # 2000::/3 is all that is given out. In there: no v4 in disguise
		return ip.is_valid_ip_address() and ip.length() > 4 and ip[4] == ":" and ip[0] in ["2", "3"] and "." not in ip \
				and not ip.begins_with("2002:") and not ip.begins_with("2001:0:") and not ip.begins_with("2001::")
	var p := _parts(ip)
	return p.size() == 4 and not is_private(ip) and p[0] not in [0, 10, 127] and p[0] < 224 and not (p[0] == 169 and p[1] == 254) \
			and not (p[0] == 172 and p[1] >= 16 and p[1] < 32) and not (p[0] == 192 and p[1] == 168) \
			and not (p[0] == 100 and p[1] >= 64 and p[1] < 128) and not (p[0] == 198 and p[1] in [18, 19]) and not (p[0] == 192 and p[1] == 0 and p[2] == 0) # inside a carrier, for measuring, for the net itself


## Of this machine, for others in the same house. A few at most.
static func in_the_house(most := 4) -> PackedStringArray:
	var out := PackedStringArray()
	for one: Dictionary in IP.get_local_interfaces():
		var called: String = (str(one.friendly) + " " + str(one.name)).to_lower()
		if NOT_OURS.any(func(n: String) -> bool: return called.begins_with(n) or (" " + n) in called):
			continue
		for ip: String in one.addresses:
			if is_private(ip) and ip not in out and out.size() < most:
				out.append(ip)
	return out
