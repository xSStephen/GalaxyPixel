@tool
extends PixelGenPaletteRecipe
## Colour recipe for Terran Dry (from PixelPlanets' DryTerran.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 5 + rng.next_u32()%3, rng.range_f(0.3, 0.65), 1.0)
	var cols=[]
	for i in 5:
		var new_col = seed_colors[i].darkened(i/5.0)
		new_col = new_col.lightened((1.0 - (i/5.0)) * 0.2)

		cols.append(new_col)

	return PackedColorArray(cols)
