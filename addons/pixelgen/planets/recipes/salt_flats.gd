@tool
extends PixelGenPaletteRecipe
## Colour recipe for Salt flats: salt, cracks, brine pools, mud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var salt := rng.range_f(0.05, 0.15) if rng.next_u32() % 2 else rng.range_f(0.55, 0.65)
	return PackedColorArray([
		Color.from_hsv(salt, 0.05, 0.97), Color.from_hsv(salt, 0.1, 0.72),
		Color.from_hsv(salt, 0.15, 0.55),
		Color.from_hsv(rng.range_f(0.9, 1.0), 0.45, 0.85), Color.from_hsv(rng.range_f(0.45, 0.52), 0.5, 0.7),
		Color.from_hsv(rng.range_f(0.06, 0.12), 0.35, 0.4),
	])
