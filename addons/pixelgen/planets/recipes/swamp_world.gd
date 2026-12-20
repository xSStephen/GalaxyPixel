@tool
extends PixelGenPaletteRecipe
## Colour recipe for Swamp world: murky water, mossy land, low fog.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var water := rng.range_f(0.2, 0.42)
	var moss := rng.range_f(0.14, 0.3)
	var cols := PackedColorArray()
	for i in 3: # water: shallow -> deep
		cols.append(Color.from_hsv(water + i * 0.03, 0.4 + i * 0.1, 0.5 - i * 0.14))
	for i in 4: # land
		cols.append(Color.from_hsv(moss + i * 0.02, 0.5 + i * 0.05, 0.62 - i * 0.14))
	for i in 4: # fog
		var t := i / 3.0
		cols.append(Color.from_hsv(water, 0.12 + t * 0.12, 0.8 - t * 0.38))
	return cols
