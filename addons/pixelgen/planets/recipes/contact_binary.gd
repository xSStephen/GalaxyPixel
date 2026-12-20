@tool
extends PixelGenPaletteRecipe
## Colour recipe for Contact binary: rock light -> dark, crevices.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var sat := rng.range_f(0.08, 0.35)
	return PackedColorArray([
		Color.from_hsv(hue, sat, 0.8), Color.from_hsv(hue + 0.02, sat + 0.05, 0.52), Color.from_hsv(hue + 0.04, sat + 0.1, 0.3),
		Color.from_hsv(hue + 0.05, sat + 0.12, 0.16),
	])
