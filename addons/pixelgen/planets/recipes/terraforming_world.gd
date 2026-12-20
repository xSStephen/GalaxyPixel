@tool
extends PixelGenPaletteRecipe
## Colour recipe for Terraforming world: bare rock, new green land, sea, terraformers, clouds.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 0.1)
	var green := rng.range_f(0.22, 0.38)
	return PackedColorArray([
		Color.from_hsv(rock, 0.45, 0.72), Color.from_hsv(rock, 0.5, 0.42),
		Color.from_hsv(green, 0.55, 0.72), Color.from_hsv(green + 0.03, 0.6, 0.42),
		Color.from_hsv(rng.range_f(0.52, 0.62), 0.6, 0.62),
		Color.from_hsv(rng.range_f(0.45, 0.55), 0.4, 1.0),
		Color.from_hsv(0.6, 0.04, 0.98),
	])
