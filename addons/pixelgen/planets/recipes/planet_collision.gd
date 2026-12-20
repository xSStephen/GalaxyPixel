@tool
extends PixelGenPaletteRecipe
## Colour recipe for Planet collision: two worlds, molten rock, debris.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var a := rng.range_f(0.0, 1.0)
	var b := fposmod(a + rng.range_f(0.25, 0.75), 1.0)
	var hot := rng.range_f(0.0, 0.1)
	return PackedColorArray([
		Color.from_hsv(a, 0.35, 0.75), Color.from_hsv(a, 0.4, 0.38),
		Color.from_hsv(b, 0.3, 0.7), Color.from_hsv(b, 0.35, 0.36),
		Color.from_hsv(hot + 0.08, 0.6, 1.0), Color.from_hsv(hot, 0.85, 0.75),
		Color.from_hsv(a, 0.2, 0.5),
	])
