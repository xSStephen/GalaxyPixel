@tool
extends PixelGenPaletteRecipe
## Colour recipe for Islands (from PixelPlanets' LandMasses.gd randomize_colors).


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var seed_colors = cosine_scheme(rng, rng.next_u32()%2+3, rng.range_f(0.7, 1.0), rng.range_f(0.45, 0.55))
	var land_colors = []
	var water_colors = []
	var cloud_colors = []
	for i in 4:
		var new_col = seed_colors[0].darkened(i/4.0)
		land_colors.append(Color.from_hsv(new_col.h + (0.2 * (i/4.0)), new_col.s, new_col.v))
	
	for i in 3:
		var new_col = seed_colors[1].darkened(i/5.0)
		water_colors.append(Color.from_hsv(new_col.h + (0.1 * (i/2.0)), new_col.s, new_col.v))
	
	for i in 4:
		var new_col = seed_colors[2].lightened((1.0 - (i/4.0)) * 0.8)
		cloud_colors.append(Color.from_hsv(new_col.h + (0.2 * (i/4.0)), new_col.s, new_col.v))

	return PackedColorArray(water_colors + land_colors + cloud_colors)
