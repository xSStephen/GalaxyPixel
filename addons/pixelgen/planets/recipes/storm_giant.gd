@tool
extends PixelGenPaletteRecipe
## Colour recipe for Storm giant: five bands from light to dark, the storm eye, lightning.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors := cosine_scheme(rng, 6, rng.range_f(0.25, 0.45), 1.3)
	var cols := PackedColorArray()
	for i in 5:
		cols.append(seed_colors[i].lightened((1.0 - i / 4.0) * 0.3).darkened(i / 6.0))
	var eye := seed_colors[5]
	cols.append(Color.from_hsv(eye.h, clampf(eye.s + 0.3, 0.0, 1.0), 0.25))
	cols.append(Color.from_hsv(fposmod(cols[0].h + 0.5, 1.0), 0.25, 1.0))
	return cols
