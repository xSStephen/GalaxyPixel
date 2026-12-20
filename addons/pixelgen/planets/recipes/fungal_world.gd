@tool
extends PixelGenPaletteRecipe
## Colour recipe for Fungal world: ground, two kinds of cap, highlight, night glow, spores.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ground := rng.range_f(0.0, 1.0)
	var cap_a := rng.range_f(0.0, 1.0)
	var cap_b := fposmod(cap_a + rng.range_f(0.1, 0.3), 1.0)
	var glow := rng.range_f(0.3, 0.55)
	return PackedColorArray([
		Color.from_hsv(ground, 0.3, 0.42), Color.from_hsv(ground, 0.35, 0.22),
		Color.from_hsv(cap_a, 0.55, 0.85), Color.from_hsv(cap_b, 0.5, 0.75), Color.from_hsv(cap_a, 0.2, 1.0),
		Color.from_hsv(glow, 0.65, 1.0), Color.from_hsv(cap_b, 0.2, 0.9),
	])
