@tool
extends PixelGenPaletteRecipe
## Colour recipe for Glowing sea: sea, islands, cloud, plankton glow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.55, 0.68)
	var glow := rng.range_f(0.4, 0.52) if rng.next_u32() % 2 else rng.range_f(0.75, 0.88)
	return PackedColorArray([
		Color.from_hsv(sea, 0.55, 0.7), Color.from_hsv(sea + 0.04, 0.7, 0.3),
		Color.from_hsv(rng.range_f(0.12, 0.3), 0.45, 0.62), Color.from_hsv(0.2, 0.4, 0.3),
		Color.from_hsv(sea, 0.04, 0.97),
		Color.from_hsv(glow, 0.45, 1.0), Color.from_hsv(glow, 0.75, 0.7),
	])
