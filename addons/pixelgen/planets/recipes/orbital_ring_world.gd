@tool
extends PixelGenPaletteRecipe
## Colour recipe for Orbital ring world: ocean, land, clouds, the ring, its lights.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.52, 0.64)
	var land := rng.range_f(0.15, 0.35)
	var metal := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(sea, 0.55, 0.65),
		Color.from_hsv(land, 0.5, 0.65), Color.from_hsv(land + 0.03, 0.55, 0.4),
		Color.from_hsv(sea, 0.04, 0.98),
		Color.from_hsv(metal, 0.1, 0.88), Color.from_hsv(metal, 0.15, 0.45),
		Color.from_hsv(rng.range_f(0.08, 0.16), 0.6, 1.0),
	])
