@tool
extends PixelGenPaletteRecipe
## Colour recipe for Gas Giant 1 (from PixelPlanets' GasPlanet.gd randomize_colors).


func generate() -> PackedColorArray:
	var seed_colors = cosine_scheme(8 + randi()%4, randf_range(0.3, 0.8), 1.0)
	var cols1= []
	var cols2= []
	for i in 4:
		var new_col = seed_colors[i].darkened(i/6.0).darkened(0.7)
#		new_col = new_col.lightened((1.0 - (i/4.0)) * 0.2)
		cols1.append(new_col)
	
	for i in 4:
		var new_col = seed_colors[i+4].darkened(i/4.0)
		new_col = new_col.lightened((1.0 - (i/4.0)) * 0.5)
		cols2.append(new_col)

	return PackedColorArray(cols1 + cols2)
