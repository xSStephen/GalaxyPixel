@tool
extends PixelGenPaletteRecipe
## Colour recipe for Supernova remnant: filaments, shock front, inner glow, core.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var shock := fposmod(hue + rng.range_f(0.35, 0.65), 1.0)
	return PackedColorArray([
		Color.from_hsv(hue, 0.35, 1.0), Color.from_hsv(hue + 0.04, 0.7, 0.85),
		Color.from_hsv(shock, 0.55, 0.9),
		Color.from_hsv(hue + 0.08, 0.6, 0.4),
		Color.from_hsv(shock, 0.1, 1.0),
	])
