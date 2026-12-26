extends RefCounted
## Whether each crew can use its tunnel rooms. Shut, they are of no use: nobody gets in and nobody is safe
## in there, but whoever is inside can always walk out. The server tells every change NOTICE ticks before it
## counts, so that each machine applies it to its own player on the same command as the server does.

const NOTICE := 12 # ticks: covers a one-way trip of 200 ms
const BYTES := 2

var _open := [true, true] # what counts from tick _from on, the opposite before
var _from := [0, 0]


## Without a game to say otherwise they are open.
func reset(open := true) -> void:
	_open = [open, open]
	_from = [0, 0]


func open(crew: int, tick: int) -> bool:
	return _open[crew] == (tick >= _from[crew])


## Server, every tick: how it should be.
func want(crew: int, open_now: bool, now: int) -> void:
	if _open[crew] != open_now and now >= _from[crew]:
		_open[crew] = open_now
		_from[crew] = now + NOTICE


func write(now: int) -> PackedByteArray:
	var b := PackedByteArray([0, 0])
	for crew in 2:
		b[crew] = int(_open[crew]) << 7 | clampi(_from[crew] - now, 0, 127)
	return b


func read(b: PackedByteArray, o: int, tick: int) -> void:
	for crew in 2:
		var is_open := b[o + crew] & 128 != 0
		var ahead := b[o + crew] & 127
		if ahead > 0 or _open[crew] != is_open:
			_open[crew] = is_open
			_from[crew] = tick + ahead
