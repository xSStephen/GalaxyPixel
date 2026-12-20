@tool
extends PixelGenPaletteRecipe
## Colour recipe for Dyson sphere: the star, panels light -> dark, struts, glow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var star := rng.range_f(0.02, 0.16) if rng.next_u32() % 3 else rng.range_f(0.5, 0.62)
	var metal := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(star, 0.15, 1.0), Color.from_hsv(star, 0.6, 1.0),
		Color.from_hsv(metal, 0.12, 0.82), Color.from_hsv(metal, 0.18, 0.5), Color.from_hsv(metal, 0.25, 0.22),
		Color.from_hsv(metal, 0.1, 0.65),
		Color.from_hsv(star, 0.4, 1.0),
	])
