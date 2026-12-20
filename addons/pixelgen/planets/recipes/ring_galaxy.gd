@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ring galaxy: warm core, young ring clusters, faint halo, stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ring := rng.range_f(0.0, 1.0)
	var core := ring + rng.range_f(0.35, 0.65)
	return PackedColorArray([
		Color.from_hsv(core, 0.15, 1.0), Color.from_hsv(core, 0.5, 0.85),
		Color.from_hsv(ring, 0.12, 1.0), Color.from_hsv(ring, 0.5, 0.95), Color.from_hsv(ring + 0.04, 0.6, 0.55),
		Color.from_hsv(ring + 0.08, 0.55, 0.25),
		Color.from_hsv(ring, 0.05, 1.0),
	])
