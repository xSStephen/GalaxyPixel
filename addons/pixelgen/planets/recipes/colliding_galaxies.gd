@tool
extends PixelGenPaletteRecipe
## Colour recipe for Colliding galaxies: cores, stars bright to dim, glow,
## starburst knots, field stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var stars := rng.range_f(0.0, 1.0)
	var burst := stars + rng.range_f(0.3, 0.7)
	return PackedColorArray([
		Color.from_hsv(stars + 0.5, 0.1, 1.0),
		Color.from_hsv(stars, 0.3, 1.0), Color.from_hsv(stars + 0.03, 0.5, 0.75), Color.from_hsv(stars + 0.06, 0.6, 0.48),
		Color.from_hsv(stars + 0.1, 0.55, 0.25),
		Color.from_hsv(burst, 0.55, 1.0),
		Color.from_hsv(stars, 0.05, 1.0),
	])
