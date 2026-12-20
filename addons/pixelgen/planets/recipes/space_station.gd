@tool
extends PixelGenPaletteRecipe
## Colour recipe for Space station: hull light -> dark, windows, beacon, solar panels.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hull := rng.range_f(0.0, 1.0)
	var tint := rng.range_f(0.03, 0.18)
	var lights := rng.range_f(0.08, 0.16) if rng.next_u32() % 2 else rng.range_f(0.48, 0.56)
	return PackedColorArray([
		Color.from_hsv(hull, tint, 0.92), Color.from_hsv(hull, tint + 0.05, 0.62), Color.from_hsv(hull, tint + 0.1, 0.32),
		Color.from_hsv(lights, 0.5, 1.0),
		Color.from_hsv(rng.range_f(0.95, 1.05) - floor(rng.range_f(0.95, 1.05)), 0.75, 1.0),
		Color.from_hsv(rng.range_f(0.58, 0.68), 0.6, 0.6),
	])
