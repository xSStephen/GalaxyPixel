@tool
extends PixelGenPaletteRecipe
## Colour recipe for Black hole binary: holes, rims, disks bright -> dark, wave ripples.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var disk := rng.range_f(0.0, 0.14) if rng.next_u32() % 3 else rng.range_f(0.5, 0.72)
	return PackedColorArray([
		Color(0.02, 0.01, 0.04), Color.from_hsv(disk, 0.1, 1.0),
		Color.from_hsv(disk + 0.06, 0.25, 1.0), Color.from_hsv(disk + 0.02, 0.7, 0.95), Color.from_hsv(disk, 0.75, 0.5),
		Color.from_hsv(rng.range_f(0.5, 0.75), 0.4, 0.55),
	])
