@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ash world: grey ground and craters, dim ember cracks, ash clouds.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var tint := rng.range_f(0.0, 1.0)
	var ember := rng.range_f(-0.03, 0.08)
	var cols := PackedColorArray()
	var ground := []
	for i in 3:
		ground.append(Color.from_hsv(tint, 0.06 + i * 0.03, 0.55 - i * 0.17))
	cols.append_array(PackedColorArray(ground))
	cols.append_array(PackedColorArray([ground[1], ground[2]])) # craters
	for i in 3:
		cols.append(Color.from_hsv(fposmod(ember + i * 0.02, 1.0), 0.8 + i * 0.05, 0.95 - i * 0.3))
	for i in 4: # ash clouds
		var t := i / 3.0
		cols.append(Color.from_hsv(tint, 0.05, 0.75 - t * 0.45))
	return cols
