extends Resource
## How the tarp over one prize lies, blows and comes off, worked out beforehand by tools/crate/bake.gd: where every
## point of it is, 30 times a second. The first `blown` pictures are from the moment the crate comes apart, the rest
## from the moment somebody pulls.

const RATE := 30.0

@export var points := 46 ## along one side
@export var side := 3.0 ## metres
@export var blown := 0
@export var pulled := 0
@export var low := Vector3.ZERO ## the numbers are 0..65535 from here
@export var span := Vector3.ONE ## to here
@export var tall := 1.0 ## of what is under it
@export var crate := Vector3.ONE ## the crate it was made in: width, height, depth
@export var data: PackedByteArray ## points * points * 3 numbers per picture, each the change since the picture before


## Read back into what the shader takes. Slow, not for the main thread.
func picture() -> Image:
	var many := points * points
	var out := PackedByteArray()
	var packed := data.decompress(many * (blown + pulled) * 6, FileAccess.COMPRESSION_ZSTD)
	out.resize(many * (blown + pulled) * 8)
	var frames := blown + pulled
	var half := many * frames * 3
	var last := PackedInt32Array()
	last.resize(many * 3)
	var k := 0
	for f in frames:
		var to := f * many * 8
		for i in many:
			for a in 3:
				var j := i * 3 + a
				last[j] = (last[j] + (packed[k] | packed[half + k] << 8)) & 0xffff
				out.encode_u16(to, last[j])
				to += 2
				k += 1
			to += 2
	return Image.create_from_data(many, frames, false, Image.FORMAT_RGBA16, out)


func pack(frames: Array[PackedVector3Array]) -> void:
	low = frames[0][0]
	var high := low
	for f in frames:
		for p in f:
			low = low.min(p)
			high = high.max(p)
	span = high - low
	var many := points * points
	var half := many * frames.size() * 3
	var raw := PackedByteArray()
	raw.resize(half * 2)
	var last := PackedInt32Array()
	last.resize(many * 3)
	var k := 0
	for f in frames:
		for i in many:
			for a in 3:
				var v := roundi((f[i][a] - low[a]) / span[a] * 65535.0)
				var d := (v - last[i * 3 + a]) & 0xffff
				last[i * 3 + a] = v
				raw[k] = d & 255 # low and high halves apart: that packs better
				raw[half + k] = d >> 8
				k += 1
	data = raw.compress(FileAccess.COMPRESSION_ZSTD)
