extends RefCounted
## What a name may be, whoever it comes from.

const LONGEST := 16


## Nothing that draws nothing, turns the line round or climbs out of it.
static func clean(text: String, longest := LONGEST) -> String:
	var out := ""
	for letter in text.left(longest * 4):
		var c := letter.unicode_at(0)
		if c >= 32 and (c < 0x7F or c > 0x9F) and (c < 0x300 or c > 0x36F) and (c < 0x200B or c > 0x200F) and (c < 0x2028 or c > 0x202E) \
				and (c < 0x2060 or c > 0x206F) and (c < 0xD800 or c > 0xF8FF) and (c < 0xFE00 or c > 0xFE0F) and c != 0xFEFF and (c < 0xFFF0 or c > 0xFFFF) and c < 0xE0000:
			out += letter
	return out.strip_edges().left(longest).strip_edges()
