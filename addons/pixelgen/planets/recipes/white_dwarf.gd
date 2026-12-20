@tool
extends PixelGenPaletteRecipe
## Colour recipe for White dwarf: the star, its glow, lobes, waist ring and halo.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var gas := rng.range_f(0.0, 1.0)
	var rim := fposmod(gas + rng.range_f(0.4, 0.6), 1.0)
	return PackedColorArray([
		Color(1, 1, 1), Color.from_hsv(0.58, 0.15, 1.0),
		Color.from_hsv(rim, 0.55, 0.95), Color.from_hsv(gas, 0.5, 0.6), Color.from_hsv(rim, 0.35, 1.0),
		Color.from_hsv(gas, 0.45, 0.3),
	])
