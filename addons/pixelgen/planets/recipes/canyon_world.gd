@tool
extends PixelGenPaletteRecipe
## Colour recipe for Canyon world: plateau, rock layers, shadowed wall, river, haze.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var rock := rng.range_f(0.0, 0.12)
	var layer := fposmod(rock + rng.range_f(-0.06, 0.06), 1.0)
	return PackedColorArray([
		Color.from_hsv(rock + 0.03, 0.45, 0.85), Color.from_hsv(rock, 0.5, 0.55),
		Color.from_hsv(layer, 0.6, 0.7), Color.from_hsv(layer + 0.04, 0.4, 0.55), Color.from_hsv(layer, 0.55, 0.28),
		Color.from_hsv(rng.range_f(0.45, 0.6), 0.55, 0.7),
		Color.from_hsv(rock + 0.05, 0.25, 0.92),
	])
