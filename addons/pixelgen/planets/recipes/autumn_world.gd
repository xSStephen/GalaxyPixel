@tool
extends PixelGenPaletteRecipe
## Colour recipe for Autumn world: forests in reds, oranges and golds, blue rivers, crisp cloud.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var leaf := rng.range_f(0.0, 0.11)
	var river := rng.range_f(0.52, 0.62)
	var cols := PackedColorArray()
	for i in 4: # forest light -> dark
		cols.append(Color.from_hsv(fposmod(leaf + 0.03 - i * 0.012, 1.0), 0.6 + i * 0.08, 0.95 - i * 0.2))
	cols.append(Color.from_hsv(river, 0.5, 0.65))
	cols.append(Color.from_hsv(river + 0.04, 0.5, 0.38))
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(leaf + 0.05, 0.03 + t * 0.12, 0.99 - t * 0.42))
	return cols
