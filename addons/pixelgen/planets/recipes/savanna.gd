@tool
extends PixelGenPaletteRecipe
## Colour recipe for Savanna: golden grassland with green patches, dry riverbeds, light cloud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var grass := rng.range_f(0.1, 0.16)
	var green := rng.range_f(0.22, 0.32)
	return PackedColorArray([
		Color.from_hsv(grass, 0.45, 0.92), Color.from_hsv(grass + 0.02, 0.55, 0.75), Color.from_hsv(green, 0.5, 0.55),
		Color.from_hsv(green + 0.03, 0.55, 0.38), Color.from_hsv(grass - 0.03, 0.5, 0.28),
		Color.from_hsv(0.58, 0.04, 0.98), Color.from_hsv(0.58, 0.08, 0.86), Color.from_hsv(0.6, 0.15, 0.6), Color.from_hsv(0.62, 0.2, 0.42),
	])
