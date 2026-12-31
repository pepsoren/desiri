extends RefCounted
## Every hero, in the order of their index. Add new ones at the end.
## Full order once all are in: gunner, sunday, ines, koshen, merjensy, morra, moda, reva, azza, sella, korda, anka, mender, bali, lejen.

const Hero := preload("res://heroes/hero.gd")
const FILES := [preload("res://heroes/gunner.gd"), preload("res://heroes/sunday.gd"), preload("res://heroes/ines.gd"),
		preload("res://heroes/koshen.gd"), preload("res://heroes/merjensy.gd"), preload("res://heroes/morra.gd"),
		preload("res://heroes/moda.gd"), preload("res://heroes/reva.gd"),
		preload("res://heroes/azza.gd"), preload("res://heroes/sella.gd"),
		preload("res://heroes/korda.gd"), preload("res://heroes/anka.gd"),
		preload("res://heroes/mender.gd"), preload("res://heroes/bali.gd"),
		preload("res://heroes/lejen.gd")]

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		for i in FILES.size():
			var h: Hero = FILES[i].make()
			h.ready(i)
			_all.append(h)
	return _all


## The index for a name, -1 if there is none.
static func find(key: String) -> int:
	for h: Hero in all():
		if h.key == key:
			return h.index
	return -1
