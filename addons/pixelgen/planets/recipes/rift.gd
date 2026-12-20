@tool
extends PixelGenPaletteRecipe
## Colour recipe for Rift: edges, glow, the void, shards, sparks.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var energy := rng.range_f(0.0, 1.0)
	var deep := fposmod(energy + rng.range_f(-0.15, 0.15), 1.0)
	return PackedColorArray([
		Color.from_hsv(energy, 0.15, 1.0), Color.from_hsv(energy, 0.65, 0.85),
		Color.from_hsv(deep, 0.6, 0.4), Color.from_hsv(deep, 0.7, 0.12),
		Color.from_hsv(rng.range_f(0.0, 1.0), 0.15, 0.55),
		Color.from_hsv(energy + 0.05, 0.3, 1.0),
	])
