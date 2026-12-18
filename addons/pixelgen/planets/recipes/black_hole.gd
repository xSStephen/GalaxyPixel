@tool
extends PixelGenPaletteRecipe
## Colour recipe for Black Hole (from PixelPlanets' BlackHole.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, 5 + rng.next_u32()%2, rng.range_f(0.3, 0.5), 2.0)
	var cols= []
	for i in 5:
		var new_col = seed_colors[i].darkened((i/5.0) * 0.7)
		new_col = new_col.lightened((1.0 - (i/5.0)) * 0.9)

		cols.append(new_col)

	return PackedColorArray([Color("272736")] + [cols[0], cols[3]] + cols)
