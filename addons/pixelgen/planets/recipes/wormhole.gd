@tool
extends PixelGenPaletteRecipe
## Colour recipe for Wormhole: dark throat, bent stars, swirl bright -> faint, rim.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var rim := fposmod(hue + rng.range_f(-0.12, 0.12), 1.0)
	return PackedColorArray([
		Color.from_hsv(hue, 0.6, 0.06), Color(1, 1, 1),
		Color.from_hsv(hue, 0.25, 1.0), Color.from_hsv(hue + 0.04, 0.6, 0.8), Color.from_hsv(hue + 0.08, 0.7, 0.45),
		Color.from_hsv(rim, 0.15, 1.0),
	])
