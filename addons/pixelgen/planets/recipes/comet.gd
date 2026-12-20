@tool
extends PixelGenPaletteRecipe
## Colour recipe for Comet: icy rock light -> dark, coma, dust tail, ion tail, sparks.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 1.0)
	var dust := rng.range_f(0.06, 0.16)
	var ion := rng.range_f(0.5, 0.75)
	return PackedColorArray([
		Color.from_hsv(rock, 0.12, 0.8), Color.from_hsv(rock, 0.18, 0.5), Color.from_hsv(rock, 0.25, 0.25),
		Color.from_hsv(ion, 0.1, 1.0),
		Color.from_hsv(dust, 0.45, 0.95),
		Color.from_hsv(ion, 0.6, 0.95),
		Color(1, 1, 1),
	])
