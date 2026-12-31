extends RefCounted
## Whose colour is whose. The shaders make the pale heart and the dark edge from the one colour given.

const Look := preload("res://ui/look.gd")

const SUNDAY := Color("f3e3c4") # warm white, never amber
const SUNDAY_DEEP := Color("5b6fd6") # the navy of the vest, where it shines
const INES := Color("ff62b8")
const INES_PALE := Color("ffc9ea")
const MERJENSY := Color("3df07c")
const MERJENSY_PALE := Color("c9ffd9")
const KOSHEN := Color("9a6cf0")
const BONE := Color("e9e2d2")
const MORRA := Color("7cc8ff")
const MORRA_PALE := Color("d4f1ff")
const CLOTH := Color("efe9d8")
const MODA := Color("d6f27a") # pale lime, all of his
const REVA := preload("res://abilities/reva_blade.gd").COLOR
const AZZA := preload("res://abilities/azza_ink.gd").EDGE # her black fire's edge, see azza_ink.gd
const SELLA := Color("f29aa5") # her spores, round, soft and matt
const SELLA_PALE := Color("f6d3d8")
const SELLA_BONE := Color("ece7de")
const KORDA := Color("ff2fb0") # thin lines only: never soft, never round
const KORDA_TAPE := Color("1e1512") # glossy brown-black tape, flat strips
const ANKA := Color("7ff0c4") # thin light in cracks and arcs, always near iron: never a glow, never round
const ANKA_IRON := Color("4b5257") # the scrap: dark plates, bolts and bent bars
const ANKA_DARK := Color("262b2f") # the stroke of her hammer
const ANKA_STONE := Color("8f9290") # her left arm, and the dust off it
const MENDER := Color("2c8d97") # his creature's bruised teal: spit and what heals, always wet, never a glow
const MENDER_DEEP := Color("1d4a5c") # the same in its shade: strings, stains
const MENDER_CORAL := Color("e8806f") # its raw mouths: what hurts
const MENDER_SLATE := Color("39405c") # his wraps, and the dust the two of them throw up
const BALI := Color("7d9853") # dry moss: b7c56a as it looks once the light of the city, which makes all of it warmer and stronger, is on it
const BALI_LINEN := Color("dfe3c9") # the pale edge of his strokes, and his cloth
const BALI_OLIVE := Color("4c5a2b") # their shadow, and the cord
const LEJEN := Color("e6d98c") # straw bleached by the sun: dry, never as warm as the cart
const LEJEN_DUST := Color("b3a287") # the dust of his road
const LEJEN_SHADE := Color("2a2734") # the dark that goes with him in the walk
const LEJEN_EYE := Color("dff1f6") # what his eyes leave behind in the walk: as pale and cold as they are
const LEJEN_SMOKE := Color("8c8880") # old powder
const QUILL := Color("e4e2c4") # its quills, dirty white

const DUST := Color("7d847b")
const STONE := Color("938c80")
const WATER := Color("a8e0d6")
const IRON := Color("8a8790")
const CART := Color("ffb02e") # the cart alone
const DAZED := Color("b48cff")


static func side(mine: bool) -> Color:
	return Look.side(mine)


## Of player `p`, as whoever sits here sees them.
static func of(p: Node) -> Color:
	return Look.side(p.friendly or p.is_local)
