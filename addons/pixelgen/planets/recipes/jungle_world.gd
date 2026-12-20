@tool
extends PixelGenPaletteRecipe
## Colour recipe for Jungle world: dense greens, dark rivers, steamy clouds.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var green := rng.range_f(0.22, 0.4)
	var river := rng.range_f(0.45, 0.58)
	var cols := PackedColorArray()
	for i in 4: # canopy light -> dark
		cols.append(Color.from_hsv(green + i * 0.02, 0.6 + i * 0.06, 0.78 - i * 0.17))
	cols.append(Color.from_hsv(river, 0.5, 0.55)) # rivers
	cols.append(Color.from_hsv(river + 0.04, 0.55, 0.3)) # rivers in shadow
	for i in 4: # steam
		var t := i / 3.0
		cols.append(Color.from_hsv(green + 0.1, 0.08 + t * 0.2, 0.96 - t * 0.45))
	return cols
