@tool
extends PixelGenPaletteRecipe
## Colour recipe for Obsidian world: black glass, sheen, highlight, lava.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sheen := rng.range_f(0.55, 0.85)
	var lava := rng.range_f(0.0, 0.1) if rng.next_u32() % 3 else rng.range_f(0.3, 0.5)
	return PackedColorArray([
		Color.from_hsv(sheen, 0.35, 0.07), Color.from_hsv(sheen, 0.4, 0.17),
		Color.from_hsv(sheen, 0.05, 1.0), Color.from_hsv(sheen, 0.35, 0.5),
		Color.from_hsv(fposmod(lava + 0.06, 1.0), 0.7, 1.0), Color.from_hsv(fposmod(lava, 1.0), 0.85, 0.6),
	])
