@tool
extends PixelGenPaletteRecipe
## Colour recipe for Blue giant: a huge, hot blue-white star and its flares.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.55, 0.66)
	var star := PackedColorArray()
	for i in 4:
		star.append(Color.from_hsv(hue + i * 0.01, 0.15 + i * 0.2, 1.0 - i * 0.18))
	return PackedColorArray([Color(1, 1, 1)] + Array(star) + [star[1], star[0]])
