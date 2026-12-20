@tool
extends PixelGenPaletteRecipe
## Colour recipe for Evaporating giant: bands light -> dark, the boiling edge, the tail.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors := cosine_scheme(rng, 4, rng.range_f(0.2, 0.4), 1.2)
	var tail := rng.range_f(0.5, 0.7)
	var cols := PackedColorArray()
	for i in 4:
		cols.append(seed_colors[i].lightened((1.0 - i / 3.0) * 0.3).darkened(i / 5.0))
	cols.append(Color.from_hsv(rng.range_f(0.05, 0.12), 0.4, 1.0))
	cols.append(Color.from_hsv(tail, 0.4, 0.95))
	cols.append(Color.from_hsv(tail + 0.04, 0.55, 0.6))
	return cols
