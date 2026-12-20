@tool
extends PixelGenPaletteRecipe
## Colour recipe for Einstein ring: the lens galaxy, the bent arcs, background stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var lens := rng.range_f(0.06, 0.14)
	var arc := rng.range_f(0.5, 0.72)
	return PackedColorArray([
		Color.from_hsv(lens, 0.2, 1.0), Color.from_hsv(lens, 0.45, 0.6),
		Color.from_hsv(arc, 0.15, 1.0), Color.from_hsv(arc, 0.5, 0.9), Color.from_hsv(arc + 0.04, 0.65, 0.5),
		Color.from_hsv(arc, 0.05, 1.0),
	])
