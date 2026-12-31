extends RefCounted
## Makes what the game tells its clients short. Some lines swallow every packet over about 1300 bytes, a VPN such
## as Hamachi among them, and a reliable message that never arrives holds up all that come after it. So: no
## names of fields on the way, long messages in pieces, and see Gate.TOGETHER for how much may travel at once.

const LONGEST := 800 ## Bytes in one piece.
const MOST := 1 << 17 ## Bytes of all its pieces.
## What every state has, in the order it travels. Whatever else is in one travels with its name.
const STATE := ["phase", "time_left", "round", "scores", "doors_open", "my_votes", "my_route", "enemy_route", "holder", "holder_route",
	"first_captor", "capture_crew", "capture", "steal", "cart_pos", "cart_xform", "cart_moving", "fought", "at_cart", "path_crew", "progress", "overtime", "grace",
	"tunnels_open", "enemy_tunnels_open", "result", "match_winner", "tick"]


static func short_state(s: Dictionary) -> Array:
	var rest := s.duplicate()
	var out := []
	for key: String in STATE:
		out.append(s[key])
		rest.erase(key)
	if rest:
		out.append(rest)
	return out


static func full_state(a: Array) -> Dictionary:
	var out := {}
	for i in mini(STATE.size(), a.size()):
		out[STATE[i]] = a[i]
	if a.size() > STATE.size():
		out.merge(a[-1])
	return out


## Rows that all have the same fields: the fields once, then only values.
static func short_rows(rows: Array) -> Array:
	return [rows[0].keys()] + rows.map(func(r: Dictionary) -> Array: return r.values()) if rows else []


static func full_rows(a: Array) -> Array:
	return a.slice(1).map(func(values: Array) -> Dictionary:
		var row := {}
		for i in values.size():
			row[a[0][i]] = values[i]
		return row)


static func pieces(what: Variant) -> Array[PackedByteArray]:
	var all := var_to_bytes(what)
	var out: Array[PackedByteArray] = []
	for from in range(0, all.size(), LONGEST):
		out.append(all.slice(from, from + LONGEST))
	return out
