@tool
extends PixelGenPaletteRecipe
## Colour recipe for Gas Giant 2 (from PixelPlanets' GasPlanetLayers.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 6 + rng.next_u32() % 4, rng.range_f(0.3,0.55), 1.4)
	var cols = []
	for i in 6:
		var new_col = seed_colors[i].darkened(i/7.0)
		new_col = new_col.lightened((1.0 - (i/6.0)) * 0.3)
		cols.append(new_col)

	return PackedColorArray(cols)
