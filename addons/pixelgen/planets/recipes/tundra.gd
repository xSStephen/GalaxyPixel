@tool
extends PixelGenPaletteRecipe
## Colour recipe for Tundra: patchy snow over brown-green ground, dark meltwater lakes, thin cloud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ground := rng.range_f(0.06, 0.2)
	var water := rng.range_f(0.52, 0.64)
	return PackedColorArray([
		Color.from_hsv(water, 0.05, 0.95), Color.from_hsv(ground, 0.3, 0.55), Color.from_hsv(ground + 0.03, 0.35, 0.32),
		Color.from_hsv(water, 0.45, 0.5), Color.from_hsv(water + 0.03, 0.5, 0.35), Color.from_hsv(water + 0.05, 0.5, 0.22),
		Color.from_hsv(water, 0.04, 0.98), Color.from_hsv(water, 0.08, 0.85), Color.from_hsv(water + 0.02, 0.15, 0.6), Color.from_hsv(water + 0.04, 0.2, 0.4),
	])
