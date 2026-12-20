@tool
extends PixelGenPaletteRecipe
## Colour recipe for Pulsating star: hot light/dark, cool light/dark, glow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hot := rng.range_f(0.1, 0.17) if rng.next_u32() % 2 else rng.range_f(0.55, 0.62)
	var cool := rng.range_f(-0.02, 0.06)
	return PackedColorArray([
		Color.from_hsv(hot, 0.15, 1.0), Color.from_hsv(hot, 0.45, 0.95),
		Color.from_hsv(fposmod(cool + 0.04, 1.0), 0.55, 1.0), Color.from_hsv(fposmod(cool, 1.0), 0.75, 0.75),
		Color.from_hsv(fposmod(cool + 0.08, 1.0), 0.4, 1.0),
	])
