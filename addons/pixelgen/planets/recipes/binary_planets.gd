@tool
extends PixelGenPaletteRecipe
## Colour recipe for Binary planets: two worlds of different hues, and shadow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var big := cosine_scheme(rng, 4, rng.range_f(0.2, 0.4), 1.0)
	var hue := fposmod(big[1].h + rng.range_f(0.25, 0.75), 1.0)
	var cols := PackedColorArray()
	for i in 4:
		cols.append(big[i].lightened((1.0 - i / 3.0) * 0.25).darkened(i / 5.0))
	for i in 3:
		cols.append(Color.from_hsv(hue + i * 0.03, 0.35 + i * 0.12, 0.85 - i * 0.25))
	cols.append(Color.from_hsv(big[3].h, 0.4, 0.12))
	return cols
