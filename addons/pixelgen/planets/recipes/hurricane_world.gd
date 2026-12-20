@tool
extends PixelGenPaletteRecipe
## Colour recipe for Hurricane world: ocean, land, white and grey cloud, the eye's shadow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.52, 0.64)
	var land := rng.range_f(0.08, 0.32)
	return PackedColorArray([
		Color.from_hsv(sea, 0.5, 0.72), Color.from_hsv(sea + 0.03, 0.6, 0.42),
		Color.from_hsv(land, 0.45, 0.68), Color.from_hsv(land + 0.03, 0.5, 0.4),
		Color.from_hsv(sea, 0.03, 0.98), Color.from_hsv(sea, 0.1, 0.7),
		Color.from_hsv(sea + 0.05, 0.6, 0.25),
	])
