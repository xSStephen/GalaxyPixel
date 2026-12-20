@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ice giant: deep blue under-layer and pale cyan bands.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.47, 0.64)
	var spread := rng.range_f(0.02, 0.08)
	var cols := PackedColorArray()
	for i in 4: # deep layer
		cols.append(Color.from_hsv(hue + i * spread * 0.5, 0.6 + i * 0.08, 0.32 - i * 0.07))
	for i in 4: # bands, light -> dark
		var t := i / 3.0
		cols.append(Color.from_hsv(hue - spread + t * spread, 0.12 + t * 0.4, 0.98 - t * 0.38))
	return cols
