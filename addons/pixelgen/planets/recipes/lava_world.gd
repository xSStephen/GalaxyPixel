@tool
extends PixelGenPaletteRecipe
## Colour recipe for Lava World (from PixelPlanets' LavaWorld.gd randomize_colors).


func generate() -> PackedColorArray:
	var seed_colors = cosine_scheme(randi()%3+2, randf_range(0.6, 1.0), randf_range(0.7, 0.8))
	var land_colors = []
	var lava_colors = []
	for i in 3:
		var new_col = seed_colors[0].darkened(i/3.0)
		land_colors.append(Color.from_hsv(new_col.h + (0.2 * (i/4.0)), new_col.s, new_col.v))
	
	for i in 3:
		var new_col = seed_colors[1].darkened(i/3.0)
		lava_colors.append(Color.from_hsv(new_col.h + (0.2 * (i/3.0)), new_col.s, new_col.v))

	return PackedColorArray(land_colors + [land_colors[1], land_colors[2]] + lava_colors)
