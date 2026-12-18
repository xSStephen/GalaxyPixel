@tool
extends PixelGenPaletteRecipe
## Colour recipe for Galaxy (from PixelPlanets' Galaxy.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 6 , rng.range_f(0.5,0.8), 1.4)
	var cols = []
	for i in 6:
		var new_col = seed_colors[i].darkened(i/7.0)
		new_col = new_col.lightened((1.0 - (i/6.0)) * 0.6)
		cols.append(new_col)

	return PackedColorArray(cols)
