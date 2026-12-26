extends RefCounted
## The one door to the effects:  Vfx.play("ring_up", at, {side = color, way = Vector3})
## Every moment has a name, listed in VFX.md and in the book_*.gd files. Vfx.stage.played tells whoever
## wants to add a sound to the same names. Without a screen nothing happens.

const Ink := preload("res://vfx/ink.gd")

static var stage: Node3D ## vfx/stage.gd, null on a server.
static var reduced := false ## Fewer pieces, no flashes of light, no shaking.
static var share := 1.0 ## Of the pieces, by the effects setting (ui/apply.gd).


static func play(moment: String, at: Vector3, more := {}) -> void:
	if is_instance_valid(stage):
		stage.play(moment, at, more)


## How many of `n` pieces to make.
static func some(n: int) -> int:
	return ceili(n * (0.4 if reduced else share))
