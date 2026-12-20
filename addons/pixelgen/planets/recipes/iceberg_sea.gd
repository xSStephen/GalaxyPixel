@tool
extends PixelGenPaletteRecipe
## Colour recipe for Iceberg sea: cold sea, ice, cap edges, cloud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.52, 0.62)
	var ice := rng.range_f(0.5, 0.58)
	return PackedColorArray([
		Color.from_hsv(sea, 0.55, 0.6), Color.from_hsv(sea + 0.04, 0.65, 0.3),
		Color.from_hsv(ice, 0.06, 0.98), Color.from_hsv(ice, 0.2, 0.7),
		Color.from_hsv(ice, 0.35, 0.82),
		Color.from_hsv(sea, 0.03, 0.95),
	])
