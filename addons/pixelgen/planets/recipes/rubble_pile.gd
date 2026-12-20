@tool
extends PixelGenPaletteRecipe
## Colour recipe for Rubble pile: rock light -> dark, dust.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var sat := rng.range_f(0.08, 0.3)
	return PackedColorArray([
		Color.from_hsv(hue, sat, 0.78), Color.from_hsv(hue + 0.02, sat + 0.05, 0.5), Color.from_hsv(hue + 0.04, sat + 0.1, 0.26),
		Color.from_hsv(hue, sat * 0.7, 0.45),
	])
