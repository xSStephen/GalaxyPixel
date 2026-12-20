@tool
extends PixelGenPaletteRecipe
## Colour recipe for Hot Jupiter: a scorched under-layer and glowing bands.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var heat := rng.range_f(-0.04, 0.09)
	var cols := PackedColorArray()
	for i in 4: # deep layer
		cols.append(Color.from_hsv(fposmod(heat - 0.02 + i * 0.02, 1.0), 0.7, 0.4 - i * 0.08))
	for i in 4: # bands, bright -> dark
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(heat + 0.08 - t * 0.08, 1.0), 0.45 + t * 0.4, 1.0 - t * 0.35))
	return cols
