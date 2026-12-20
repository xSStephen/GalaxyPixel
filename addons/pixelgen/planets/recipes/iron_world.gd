@tool
extends PixelGenPaletteRecipe
## Colour recipe for Iron world: rust plains and bare steel in the craters.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rust := rng.range_f(0.0, 0.08)
	var steel := rng.range_f(0.55, 0.65)
	return PackedColorArray([
		Color.from_hsv(rust + 0.03, 0.55, 0.72), Color.from_hsv(rust, 0.6, 0.48), Color.from_hsv(rust, 0.55, 0.28),
		Color.from_hsv(steel, 0.12, 0.62), Color.from_hsv(steel, 0.15, 0.36),
	])
