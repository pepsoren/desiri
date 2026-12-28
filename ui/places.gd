extends RefCounted
## The places shown while a match loads: a picture, what is known about it, and where it is.
## Built and photographed with tests/look/place.gd. `at` is the pin, in shares of the map's picture.

const ALL: Array[Dictionary] = [
	{key = "theria", name = "Theria", line = "You are tested once, when you are young. The rank stays for life.", map = "west", at = Vector2(0.251, 0.364)},
	{key = "derij", name = "Derij", line = "Smaller than Theria, and just as proud. The war changed neither.", map = "west", at = Vector2(0.197, 0.668)},
	{key = "amon", name = "Amon", line = "Built on top of ruins. In the war it sold to both sides.", map = "west", at = Vector2(0.858, 0.934)},
	{key = "southern-tip", name = "The southern tip", line = "One narrow road between the mountains and the sea. It is why Derij is still standing.", map = "west", at = Vector2(0.264, 0.802)},
	{key = "monastery", name = "The monastery", line = "The highest monks give up their faces. They live as Dandara.", map = "west", at = Vector2(0.500, 0.120)},
	{key = "mutant-camp", name = "The mutant camp", line = "Anka was sent to clear it out. She still isn't sure about all of them.", map = "west", at = Vector2(0.127, 0.757)},
	{key = "sellas-cave", name = "Sella's cave", line = "The scouts were looking for unowens. All they found here was a child.", map = "west", at = Vector2(0.108, 0.526)},
	{key = "sundays-town", name = "Sunday's town", line = "When the water came, the bell kept ringing until everyone else was out.", map = "whole", at = Vector2(0.057, 0.872)},
	{key = "koshens-home", name = "Koshen's home", line = "Ordinary people, only changed. He is the first of them anyone has met.", map = "whole", at = Vector2(0.555, 0.495)},
	{key = "merjensys-shelter", name = "Merjensy's shelter", line = "The doors closed and nobody came. One lamp was still burning.", map = "west", at = Vector2(0.843, 0.798)},
]

static var _left: Array[Dictionary] = []


## Every place once before any comes again.
static func next() -> Dictionary:
	if _left.is_empty():
		_left = ALL.duplicate()
		_left.shuffle()
	return _left.pop_back()


static func picture(key: String) -> String:
	return "res://ui/places/%s.webp" % key
