@tool
extends PixelGenPaletteRecipe
## Colour recipe for Habitat cylinder: land, windows, hull, lights.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var land := rng.range_f(0.18, 0.38)
	var hull := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(land, 0.5, 0.75), Color.from_hsv(land + 0.03, 0.55, 0.45),
		Color.from_hsv(rng.range_f(0.52, 0.62), 0.25, 1.0), Color.from_hsv(rng.range_f(0.58, 0.66), 0.55, 0.32),
		Color.from_hsv(hull, 0.08, 0.88), Color.from_hsv(hull, 0.14, 0.48),
		Color.from_hsv(rng.range_f(0.0, 0.1), 0.75, 1.0),
	])
