@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ice moon: ice lit -> shadow, rusty cracks, the ocean's glow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ice := rng.range_f(0.05, 0.15) if rng.next_u32() % 2 else rng.range_f(0.52, 0.62)
	var rust := rng.range_f(0.0, 0.08)
	var ocean := rng.range_f(0.45, 0.58)
	return PackedColorArray([
		Color.from_hsv(ice, 0.06, 0.97), Color.from_hsv(ice, 0.12, 0.75), Color.from_hsv(ice + 0.02, 0.2, 0.45),
		Color.from_hsv(rust, 0.5, 0.62), Color.from_hsv(rust, 0.55, 0.38),
		Color.from_hsv(ocean, 0.6, 1.0),
	])
