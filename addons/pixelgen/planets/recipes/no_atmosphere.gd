@tool
extends PixelGenPaletteRecipe
## Colour recipe for No Atmosphere (from PixelPlanets' NoAtmosphere.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 3 + rng.next_u32()%2, rng.range_f(0.3, 0.6), 0.7)
	var cols= []
	for i in 3:
		var new_col = seed_colors[i].darkened(i/3.0)
		new_col = new_col.lightened((1.0 - (i/3.0)) * 0.2)

		cols.append(new_col)

	return PackedColorArray(cols + [cols[1], cols[2]])
