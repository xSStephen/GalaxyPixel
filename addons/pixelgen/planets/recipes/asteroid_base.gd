@tool
extends PixelGenPaletteRecipe
## Colour recipe for Asteroid base: rock light -> dark, dome glass and glow, lights, metal.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 1.0)
	var glass := rng.range_f(0.45, 0.6)
	var lamp := rng.range_f(0.06, 0.14)
	return PackedColorArray([
		Color.from_hsv(rock, 0.15, 0.72), Color.from_hsv(rock, 0.2, 0.46), Color.from_hsv(rock, 0.25, 0.25),
		Color.from_hsv(glass, 0.45, 0.95), Color.from_hsv(rng.range_f(0.1, 0.4), 0.35, 1.0),
		Color.from_hsv(lamp, 0.7, 1.0), Color.from_hsv(rock, 0.06, 0.82),
	])
