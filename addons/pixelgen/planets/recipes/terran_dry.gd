@tool
extends PixelGenPaletteRecipe
## Colour recipe for Terran Dry (from PixelPlanets' DryTerran.gd randomize_colors).


func generate() -> PackedColorArray:
	var seed_colors = cosine_scheme(5 + randi()%3, randf_range(0.3, 0.65), 1.0)
	var cols=[]
	for i in 5:
		var new_col = seed_colors[i].darkened(i/5.0)
		new_col = new_col.lightened((1.0 - (i/5.0)) * 0.2)

		cols.append(new_col)

	return PackedColorArray(cols)
