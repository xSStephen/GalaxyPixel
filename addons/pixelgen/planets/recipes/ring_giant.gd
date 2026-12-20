@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ring giant: planet bands light -> dark, rings light -> dark, shadow.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors := cosine_scheme(rng, 6, rng.range_f(0.2, 0.35), 1.0)
	var cols := PackedColorArray()
	for i in 3:
		cols.append(seed_colors[i].lightened((1.0 - i / 2.0) * 0.3).darkened(i / 4.0))
	var ring := seed_colors[4]
	for i in 3:
		cols.append(Color.from_hsv(ring.h, clampf(ring.s * 0.6, 0.0, 0.45), 0.92 - i * 0.22))
	cols.append(Color.from_hsv(ring.h, 0.4, 0.15))
	return cols
