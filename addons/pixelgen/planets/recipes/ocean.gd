@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ocean world: deep water, a few small islands, heavy clouds.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.5, 0.68)
	var land := rng.range_f(0.17, 0.33)
	var cols := PackedColorArray()
	for i in 3: # water: shallow -> deep
		var t := i / 2.0
		cols.append(Color.from_hsv(sea + t * 0.05, 0.45 + t * 0.25, 0.92 - t * 0.6))
	for i in 4: # islands: beach -> forest -> shadow
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(land - 0.08 + t * 0.1, 1.0), 0.5 + t * 0.1, 0.9 - t * 0.62))
	for i in 4: # clouds
		var t := i / 3.0
		cols.append(Color.from_hsv(sea + 0.05, 0.04 + t * 0.3, 0.98 - t * 0.55))
	return cols
