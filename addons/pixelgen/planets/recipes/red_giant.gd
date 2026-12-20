@tool
extends PixelGenPaletteRecipe
## Colour recipe for Red giant: a huge, swollen, orange-red star and its flares.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 0.08)
	var star := PackedColorArray()
	for i in 4:
		star.append(Color.from_hsv(fposmod(hue + 0.04 - i * 0.015, 1.0), 0.45 + i * 0.15, 1.0 - i * 0.2))
	return PackedColorArray([star[0].lightened(0.35)] + Array(star) + [star[1], star[0]])
