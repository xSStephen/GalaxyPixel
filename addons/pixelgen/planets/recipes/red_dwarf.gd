@tool
extends PixelGenPaletteRecipe
## Colour recipe for Red dwarf: a small, dim red star and its flares.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(-0.03, 0.06)
	var star := PackedColorArray()
	for i in 4:
		star.append(Color.from_hsv(fposmod(hue + i * 0.015, 1.0), 0.55 + i * 0.13, 1.0 - i * 0.2))
	return PackedColorArray([star[0].lightened(0.4)] + Array(star) + [star[1], star[0]])
