@tool
extends PixelGenPaletteRecipe
## Colour recipe for Chrome world: highlight, sky light -> dark, ground, seams, stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sky := rng.range_f(0.0, 1.0)
	var tint := rng.range_f(0.0, 0.35)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(sky, tint * 0.6, 0.9), Color.from_hsv(sky, tint, 0.6), Color.from_hsv(sky, tint + 0.1, 0.3),
		Color.from_hsv(fposmod(sky + 0.5, 1.0), tint + 0.15, 0.42),
		Color.from_hsv(sky, tint * 0.5, 0.2),
		Color.from_hsv(sky, 0.1, 1.0),
	])
