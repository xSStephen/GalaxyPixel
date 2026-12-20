@tool
extends PixelGenPaletteRecipe
## Colour recipe for Mining world: rock lit -> dark, terraces, machinery, lights, ore.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 0.15) if rng.next_u32() % 2 else rng.range_f(0.0, 1.0)
	var ore := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(rock, 0.25, 0.7), Color.from_hsv(rock, 0.3, 0.46), Color.from_hsv(rock, 0.35, 0.24),
		Color.from_hsv(rock, 0.15, 0.85),
		Color.from_hsv(rng.range_f(0.1, 0.16), 0.7, 0.85),
		Color.from_hsv(rng.range_f(0.06, 0.12), 0.65, 1.0),
		Color.from_hsv(ore, 0.65, 0.9),
	])
