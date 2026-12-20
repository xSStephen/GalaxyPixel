@tool
extends PixelGenPaletteRecipe
## Colour recipe for Pulsar: white-hot core, its glow, the beams, a faint nebula.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var neb := fposmod(hue + rng.range_f(-0.15, 0.15), 1.0)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(hue, 0.2, 1.0), Color.from_hsv(hue, 0.45, 0.85),
		Color.from_hsv(hue, 0.25, 1.0), Color.from_hsv(hue, 0.6, 0.8),
		Color.from_hsv(neb, 0.55, 0.35),
	])
