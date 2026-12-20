@tool
extends PixelGenPaletteRecipe
## Colour recipe for Reef world: bright shallows, coral atolls, light cloud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var sea := rng.range_f(0.44, 0.54)
	var coral := rng.range_f(-0.05, 0.1)
	var cols := PackedColorArray([Color.from_hsv(sea, 0.35, 0.95), Color.from_hsv(sea + 0.03, 0.65, 0.78), Color.from_hsv(sea + 0.08, 0.7, 0.45)])
	cols.append(Color.from_hsv(0.13, 0.25, 0.98)) # sand
	for i in 3: # coral
		cols.append(Color.from_hsv(fposmod(coral + i * 0.03, 1.0), 0.45 + i * 0.1, 0.95 - i * 0.22))
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(sea, 0.04 + t * 0.15, 1.0 - t * 0.4))
	return cols
