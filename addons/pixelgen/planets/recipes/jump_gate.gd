@tool
extends PixelGenPaletteRecipe
## Colour recipe for Jump gate: hull, running lights, energy field bright -> dark.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hull := rng.range_f(0.0, 1.0)
	var energy := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(hull, 0.12, 0.8), Color.from_hsv(hull, 0.18, 0.4),
		Color.from_hsv(rng.range_f(0.05, 0.15), 0.6, 1.0),
		Color.from_hsv(energy, 0.2, 1.0), Color.from_hsv(energy + 0.04, 0.6, 0.85), Color.from_hsv(energy + 0.08, 0.7, 0.4),
	])
