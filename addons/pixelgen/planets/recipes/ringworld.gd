@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ringworld: star, glow, land, sea, hull.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var star := rng.range_f(0.08, 0.16)
	var land := rng.range_f(0.18, 0.38)
	var sea := rng.range_f(0.5, 0.62)
	var hull := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(star, 0.1, 1.0), Color.from_hsv(star, 0.55, 1.0),
		Color.from_hsv(land, 0.5, 0.8), Color.from_hsv(land + 0.04, 0.55, 0.55), Color.from_hsv(sea, 0.6, 0.7),
		Color.from_hsv(hull, 0.12, 0.6), Color.from_hsv(hull, 0.2, 0.28),
	])
