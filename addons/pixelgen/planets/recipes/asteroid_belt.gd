@tool
extends PixelGenPaletteRecipe
## Colour recipe for Asteroid belt: rock light -> dark, dust, ice glints.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var sat := rng.range_f(0.08, 0.3)
	return PackedColorArray([
		Color.from_hsv(hue, sat, 0.78), Color.from_hsv(hue + 0.02, sat + 0.06, 0.5), Color.from_hsv(hue + 0.04, sat + 0.1, 0.27),
		Color.from_hsv(hue, sat * 0.8, 0.52),
		Color.from_hsv(fposmod(hue + 0.5, 1.0), 0.15, 1.0),
	])
