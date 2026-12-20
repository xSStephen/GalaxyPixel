@tool
extends PixelGenPaletteRecipe
## Colour recipe for Binary star: a cool giant, a hot companion, the gas between them.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var cool := rng.range_f(0.0, 0.12)
	var hot := rng.range_f(0.52, 0.68)
	return PackedColorArray([
		Color.from_hsv(cool + 0.04, 0.45, 1.0), Color.from_hsv(cool, 0.7, 0.85),
		Color.from_hsv(hot, 0.08, 1.0), Color.from_hsv(hot, 0.45, 1.0),
		Color.from_hsv(cool + 0.06, 0.4, 1.0), Color.from_hsv(cool, 0.6, 0.7),
		Color.from_hsv(hot - 0.05, 0.3, 1.0),
	])
