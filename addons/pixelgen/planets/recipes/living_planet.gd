@tool
extends PixelGenPaletteRecipe
## Colour recipe for Living planet: flesh light -> dark, veins, glowing pores, deep shadow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var flesh := rng.range_f(0.0, 1.0)
	var glow := fposmod(flesh + rng.range_f(0.3, 0.7), 1.0)
	return PackedColorArray([
		Color.from_hsv(flesh, 0.35, 0.85), Color.from_hsv(flesh + 0.02, 0.5, 0.62), Color.from_hsv(flesh + 0.04, 0.6, 0.4),
		Color.from_hsv(glow, 0.55, 1.0), Color.from_hsv(glow + 0.03, 0.75, 0.6),
		Color.from_hsv(glow - 0.03, 0.3, 1.0),
		Color.from_hsv(flesh + 0.06, 0.6, 0.18),
	])
