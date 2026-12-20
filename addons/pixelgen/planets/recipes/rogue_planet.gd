@tool
extends PixelGenPaletteRecipe
## Colour recipe for Rogue planet: a cold starlight rim, near-black ground, frost, inner heat.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.55, 0.75)
	var heat := rng.range_f(-0.02, 0.06) if rng.next_u32() % 3 else rng.range_f(0.4, 0.55)
	return PackedColorArray([
		Color.from_hsv(hue, 0.35, 0.9), Color.from_hsv(hue, 0.3, 0.24), Color.from_hsv(hue, 0.3, 0.15), Color.from_hsv(hue, 0.35, 0.08),
		Color.from_hsv(hue, 0.08, 1.0), Color.from_hsv(fposmod(heat, 1.0), 0.75, 0.62),
	])
