@tool
extends PixelGenPaletteRecipe
## Colour recipe for Devoured planet: hole, rim, disk bright -> dark, planet light -> dark.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var disk := rng.range_f(0.0, 0.14) if rng.next_u32() % 3 else rng.range_f(0.5, 0.75)
	var rock := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color(0.02, 0.01, 0.04), Color.from_hsv(disk, 0.1, 1.0),
		Color.from_hsv(disk + 0.06, 0.3, 1.0), Color.from_hsv(disk + 0.02, 0.7, 0.95), Color.from_hsv(disk, 0.8, 0.55),
		Color.from_hsv(rock, 0.3, 0.72), Color.from_hsv(rock, 0.35, 0.45), Color.from_hsv(rock, 0.4, 0.22),
	])
