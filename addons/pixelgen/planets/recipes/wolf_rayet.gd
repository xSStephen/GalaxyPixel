@tool
extends PixelGenPaletteRecipe
## Colour recipe for Wolf-Rayet star: core, surface, shells, wind.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hot := rng.range_f(0.55, 0.68)
	var gas := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(hot, 0.3, 1.0),
		Color.from_hsv(gas, 0.5, 0.95), Color.from_hsv(gas + 0.04, 0.65, 0.6),
		Color.from_hsv(hot, 0.35, 0.7),
	])
