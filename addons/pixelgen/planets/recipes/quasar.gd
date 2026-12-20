@tool
extends PixelGenPaletteRecipe
## Colour recipe for Quasar: core, glow, disk bright -> dark, jets.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var disk := rng.range_f(0.0, 0.14)
	var jet := rng.range_f(0.52, 0.75)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(jet, 0.15, 1.0),
		Color.from_hsv(disk + 0.08, 0.2, 1.0), Color.from_hsv(disk + 0.03, 0.75, 1.0), Color.from_hsv(disk, 0.7, 0.6),
		Color.from_hsv(jet, 0.25, 1.0), Color.from_hsv(jet + 0.03, 0.7, 0.85),
	])
