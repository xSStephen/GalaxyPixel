@tool
extends PixelGenPaletteRecipe
## Colour recipe for Star (from PixelPlanets' Star.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 4, rng.range_f(0.2, 0.4), 2.0)
	var cols = []
	for i in 4:
		var new_col = seed_colors[i].darkened((i/4.0) * 0.9)
		new_col = new_col.lightened((1.0 - (i/4.0)) * 0.8)

		cols.append(new_col)
	cols[0] = cols[0].lightened(0.8)

	return PackedColorArray([cols[0]] + cols + [cols[1], cols[0]])
