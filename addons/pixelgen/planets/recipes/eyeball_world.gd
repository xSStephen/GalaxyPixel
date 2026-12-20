@tool
extends PixelGenPaletteRecipe
## Colour recipe for Eyeball world: scorched day side, a living ring, an icy night side.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hot := rng.range_f(0.0, 0.1)
	var life := rng.range_f(0.2, 0.42)
	var sea := rng.range_f(0.52, 0.65)
	var ice := rng.range_f(0.5, 0.7)
	return PackedColorArray([
		Color.from_hsv(hot + 0.05, 0.55, 1.0), Color.from_hsv(hot, 0.75, 0.75), # scorched
		Color.from_hsv(life, 0.55, 0.75), Color.from_hsv(life + 0.04, 0.6, 0.45), # land
		Color.from_hsv(sea, 0.6, 0.65), # water
		Color.from_hsv(ice, 0.12, 0.92), Color.from_hsv(ice + 0.03, 0.35, 0.45), # ice, ice in shadow
		Color.from_hsv(sea, 0.05, 1.0), # clouds
	])
