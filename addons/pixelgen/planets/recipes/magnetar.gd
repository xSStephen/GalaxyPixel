@tool
extends PixelGenPaletteRecipe
## Colour recipe for Magnetar: core, surface, field lines, flares.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var field := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(field, 0.2, 1.0),
		Color.from_hsv(field, 0.3, 1.0), Color.from_hsv(field + 0.05, 0.7, 0.75),
		Color.from_hsv(rng.range_f(0.05, 0.14), 0.5, 1.0),
	])
