@tool
extends PixelGenPaletteRecipe
## Colour recipe for Volcanic world: rock light -> dark, lava, ash.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 1.0)
	var hot := rng.range_f(-0.04, 0.1) if rng.next_u32() % 4 else rng.range_f(0.15, 0.35)
	return PackedColorArray([
		Color.from_hsv(rock, 0.15, 0.5), Color.from_hsv(rock, 0.2, 0.3), Color.from_hsv(rock, 0.25, 0.15),
		Color.from_hsv(fposmod(hot + 0.08, 1.0), 0.65, 1.0), Color.from_hsv(fposmod(hot, 1.0), 0.85, 0.8),
		Color.from_hsv(rock, 0.08, 0.6), Color.from_hsv(rock, 0.1, 0.32),
	])
