@tool
extends PixelGenPaletteRecipe
## Colour recipe for Dust world: dry ground under a planet-wide dust storm.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.02, 0.12)
	var cols := PackedColorArray()
	for i in 5:
		var t := i / 4.0
		cols.append(Color.from_hsv(hue, 0.45 + t * 0.15, 0.78 - t * 0.55))
	for i in 4: # dust
		var t := i / 3.0
		cols.append(Color.from_hsv(hue + 0.02, 0.3 + t * 0.15, 0.92 - t * 0.4))
	return cols
