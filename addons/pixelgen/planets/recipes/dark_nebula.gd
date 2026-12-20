@tool
extends PixelGenPaletteRecipe
## Colour recipe for Dark nebula: glowing gas, dark dust, rim, stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var gas := rng.range_f(0.0, 1.0)
	return PackedColorArray([
		Color.from_hsv(gas, 0.35, 1.0), Color.from_hsv(gas + 0.03, 0.6, 0.75), Color.from_hsv(gas + 0.06, 0.65, 0.42),
		Color.from_hsv(gas, 0.5, 0.05), Color.from_hsv(gas - 0.03, 0.25, 1.0),
		Color.from_hsv(gas, 0.05, 1.0),
	])
