@tool
extends PixelGenPaletteRecipe
## Colour recipe for Brown dwarf: a failed star, dim bands of magenta and brown glowing faintly.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.88, 1.06)
	var cols := PackedColorArray()
	for i in 3:
		cols.append(Color.from_hsv(fposmod(hue + i * 0.03, 1.0), 0.55 + i * 0.1, 0.85 - i * 0.2))
	for i in 3:
		cols.append(Color.from_hsv(fposmod(hue + 0.06 + i * 0.03, 1.0), 0.6, 0.38 - i * 0.1))
	return cols
